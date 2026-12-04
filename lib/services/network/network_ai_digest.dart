// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../../data/radio/radio_types.dart' show RadioProtocol;
import '../../utils/constants.dart';
import '../ai_analysis.dart' show AiAnalysisResult;
import 'network_story.dart';

// The AI reading of a Survey (Andy, 2026-11-27: "Network scans need AI
// analysis"). Same rule as the comparison digest for positions: never a
// position, a node number or a key. Node names ARE sent (Andy, 2026-11-28:
// "Node names can be sent. Hold locations."), so the answer can talk about
// "Cedar Roof Node". A name that carries a position itself (coordinates
// typed into it) is held back: that node goes out as its label only
// ("N3"), the app's own summary is written with the label, and the label
// in the answer is turned back into the name here before it is shown or
// saved.

/// A node name that must stay on the phone: it holds coordinates.
bool networkAiNameWithheld(String name) => _coordinates.hasMatch(name);

/// The longest name sent (the backend's cap).
const networkAiMaxName = 60;

final _coordinates = RegExp(r'-?\d{1,3}\.\d{3,}\s*[,;/ ]\s*-?\d{1,3}\.\d{3,}');

/// `kind` of the request (the backend's Survey route).
const networkAiKind = 'networkSurvey';

/// Nodes listed one by one; the rest are only counted (`nodesOmitted`).
const networkAiMaxNodes = 40;

/// The backend's cap on the typed question.
const networkAiMaxQuestion = 300;

/// A Survey's digest and the labels that stand for its nodes' names.
class NetworkAiDigest {
  final Map<String, dynamic> json;

  /// Label ("N3") → the node's name as the summary shows it.
  final Map<String, String> names;

  const NetworkAiDigest(this.json, this.names);

  /// [json] with the typed question on top (trimmed, capped).
  Map<String, dynamic> withQuestion(String? question) {
    final q = question?.trim() ?? '';
    return {
      ...json,
      if (q.isNotEmpty)
        'question': q.length > networkAiMaxQuestion
            ? q.substring(0, networkAiMaxQuestion)
            : q,
    };
  }

  /// [text] with every label put back as the node's name.
  String named(String text) => text.replaceAllMapped(
      _labelPattern, (m) => names[m.group(0)!] ?? m.group(0)!);

  /// [r] with the labels in every sentence put back as names.
  AiAnalysisResult namedResult(AiAnalysisResult r) => AiAnalysisResult(
        headline: named(r.headline),
        bullets: [for (final b in r.bullets) named(b)],
        caveats: [for (final c in r.caveats) named(c)],
        nextStep: named(r.nextStep),
        model: r.model,
      );
}

final _labelPattern = RegExp(r'\bN\d{1,3}\b');

double _r1(double v) => (v * 10).round() / 10;
int _minutes(Duration d) => (d.inSeconds / 60).round();

/// The digest of [facts]. [rangeSettings]: each mesh's range settings
/// (`sessions.lora_preset`) in the order recorded.
NetworkAiDigest buildNetworkAiDigest(
  NetworkStoryFacts facts, {
  Map<RadioProtocol, List<String>> rangeSettings = const {},
}) {
  // Strongest first, direct before relayed: the story's own order.
  final story = NetworkStory.of(facts);
  final ordered = [...story.direct, ...story.viaRelay];
  final labelOf = <StoryNode, String>{
    for (var i = 0; i < ordered.length; i++) ordered[i]: 'N${i + 1}',
  };
  final names = {for (final e in labelOf.entries) e.value: e.key.name};
  // A relay is named in `viaName` and a reading by `name`: the first node
  // of that name stands for it; a name no listed node has stays out.
  final labelOfName = <String, String>{};
  for (final e in labelOf.entries) {
    labelOfName.putIfAbsent(e.key.name, () => e.value);
  }

  // The app's own summary. Where a name is held back (coordinates in it)
  // it is written again from the same facts with labels for those names.
  final withheld = {
    for (final n in facts.nodes)
      if (networkAiNameWithheld(n.name)) n.name,
    for (final n in facts.nodes)
      if (n.viaName case final v? when networkAiNameWithheld(v)) v,
    for (final r in [
      ...facts.temperatures,
      ...facts.lowBatteries,
      ...facts.busyChannels
    ])
      if (networkAiNameWithheld(r.name)) r.name,
  };
  final anonymous = withheld.isEmpty
      ? story
      : NetworkStory.of(_relabelled(facts, labelOf, labelOfName, withheld));

  List<Map<String, dynamic>> readings(List<StoryReading> rs, String field) => [
        for (final r in rs)
          if (labelOfName[r.name] case final label?)
            {'label': label, field: _r1(r.value)},
      ];

  final temperatures = readings(facts.temperatures, 'celsius');
  final lowBatteries = readings(facts.lowBatteries, 'percent');
  final busyChannels = readings(facts.busyChannels, 'percent');
  final listed = ordered.take(networkAiMaxNodes).toList();

  final json = <String, dynamic>{
    'schema': 1,
    'kind': networkAiKind,
    'units': facts.miles ? 'miles' : 'km',
    'drives': facts.drives,
    'routeM': facts.routeM.round(),
    'durationMin': _minutes(facts.duration),
    'meshes': [
      for (final m in facts.meshes)
        {
          'mesh': m.name,
          if ((rangeSettings[m] ?? const []).isNotEmpty)
            'rangeSettings': rangeSettings[m]!.take(4).toList(),
          'nodes': facts.heardOn(m).total,
          'direct': facts.heardOn(m).direct,
          'viaRelayOnly': facts.heardOn(m).total - facts.heardOn(m).direct,
          'seenOnlyAsRelay': facts.heardOn(m).relayOnly,
        },
    ],
    'nodes': [
      for (final n in listed)
        {
          'label': labelOf[n],
          if (!networkAiNameWithheld(n.name))
            'name': n.name.length > networkAiMaxName
                ? n.name.substring(0, networkAiMaxName)
                : n.name,
          'mesh': n.mesh.name,
          'direct': n.direct,
          if (n.bestMarginDb != null) 'bestMarginDb': _r1(n.bestMarginDb!),
          if (n.band != null) 'band': n.band!.name,
          'fewestRelays': n.minHops,
          if (labelOfName[n.viaName] case final via?) 'via': via,
          // To the nearest 100 m: how far, never where.
          if (n.distanceM != null)
            'farthestHeardM': (n.distanceM! / 100).round() * 100,
          'packets': n.packets,
        },
    ],
    if (ordered.length > listed.length)
      'nodesOmitted': ordered.length - listed.length,
    if (facts.directCoveredPercent != null)
      'routeCoveredDirectPct': facts.directCoveredPercent!.round(),
    if (facts.heardCoveredPercent != null)
      'routeCoveredAnyPct': facts.heardCoveredPercent!.round(),
    if (facts.quietAtStart != null)
      'quietAtStartMin': _minutes(facts.quietAtStart!),
    if (facts.longestQuiet != null)
      'longestQuietMin': _minutes(facts.longestQuiet!),
    if (facts.longestQuietAfter != null)
      'longestQuietStartedAtMin': _minutes(facts.longestQuietAfter!),
    'traceRoutesSent': facts.tracesSent,
    'traceRoutesAnswered': facts.tracesAnswered,
    'stops': facts.stops.length,
    if (facts.stops.isNotEmpty)
      'stoppedMin': _minutes(facts.stops.fold(Duration.zero, (a, b) => a + b)),
    'bluetoothLinkDrops': facts.linkGaps,
    if (facts.linkGaps > 0) 'bluetoothLinkDownMin': _minutes(facts.linkDown),
    if (temperatures.isNotEmpty) 'temperatures': temperatures,
    if (lowBatteries.isNotEmpty) 'lowBatteries': lowBatteries,
    if (busyChannels.isNotEmpty) 'busyChannels': busyChannels,
    'packetsDirect': facts.directPackets,
    'packetsRelayed': facts.relayedPackets,
    'appReading': {
      'headline': anonymous.headline,
      'findings': anonymous.findings,
      if (anonymous.nextStep != null) 'nextStep': anonymous.nextStep,
      if (anonymous.more.isNotEmpty) 'also': anonymous.more.take(8).toList(),
    },
  };
  return NetworkAiDigest(json, names);
}

/// [f] with every name in [withheld] replaced by its label (one whose
/// node isn't listed becomes "another node").
NetworkStoryFacts _relabelled(
    NetworkStoryFacts f,
    Map<StoryNode, String> labelOf,
    Map<String, String> labelOfName,
    Set<String> withheld) {
  const other = 'another node';
  String safe(String name, String? label) =>
      withheld.contains(name) ? label ?? other : name;
  List<StoryReading> rs(List<StoryReading> list) => [
        for (final r in list)
          StoryReading(safe(r.name, labelOfName[r.name]), r.value)
      ];
  return NetworkStoryFacts(
    miles: f.miles,
    drives: f.drives,
    routeM: f.routeM,
    duration: f.duration,
    meshes: f.meshes,
    nodes: [
      for (final n in f.nodes)
        StoryNode(
          nodeNum: n.nodeNum,
          mesh: n.mesh,
          name: safe(n.name, labelOf[n]),
          direct: n.direct,
          bestMarginDb: n.bestMarginDb,
          minHops: n.minHops,
          viaName: n.viaName == null
              ? null
              : safe(n.viaName!, labelOfName[n.viaName]),
          distanceM: n.distanceM,
          packets: n.packets,
        ),
    ],
    relays: f.relays,
    directCoveredPercent: f.directCoveredPercent,
    heardCoveredPercent: f.heardCoveredPercent,
    quietAtStart: f.quietAtStart,
    longestQuiet: f.longestQuiet,
    longestQuietAfter: f.longestQuietAfter,
    tracesSent: f.tracesSent,
    tracesAnswered: f.tracesAnswered,
    stops: f.stops,
    linkGaps: f.linkGaps,
    linkDown: f.linkDown,
    temperatures: rs(f.temperatures),
    lowBatteries: rs(f.lowBatteries),
    busyChannels: rs(f.busyChannels),
    directPackets: f.directPackets,
    relayedPackets: f.relayedPackets,
  );
}

/// Where a Survey's saved answer lives: one per map (or drive) and number
/// of drives, so a new drive on the map asks again. Under the prefix
/// Settings → Privacy deletes.
String networkAiCacheKey(int mapId, {int? sessionId, int drives = 1}) =>
    '${AppConstants.prefAiAnalysisPrefix}network_${mapId}_'
    '${sessionId ?? 'all'}_$drives';
