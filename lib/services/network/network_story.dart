// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import '../../data/radio/radio_types.dart' show RadioProtocol;
import '../../utils/link_margin.dart';
import '../live/nodes_heard.dart';
import '../units.dart' show formatDistance;
import 'network_coverage.dart';
import 'network_meshes.dart'
    show driveRouteGroups, mergedRouteDrive, relayByteOfNode;
import 'network_paintable.dart';
import 'network_stops.dart';
import 'network_types.dart';

// The written summary of a Survey map or drive (live view 1.1, package E;
// `docs/design/live-view-research/README.md` section C). Facts in,
// sentences out, all pure Dart:
//
//   buildNetworkStoryFacts(...)  drives, names, readings → NetworkStoryFacts
//   NetworkStory.of(facts)       → headline, paragraph, more lines, groups
//
// The node count is the foundation's one definition (`NodesHeard`): every
// node a packet was received from, those heard with no relay "direct", and
// relays known only by a partial id kept apart ("seen only as a relay").
// Two meshes are counted apart and never merged. Wording rules: second
// person, plain words, numbers a person can check against the node list,
// never a bare zero as the story, a thin drive still reads as a result
// with one next step taken from the data.

// ─── Facts ──────────────────────────────────────────────

/// One node heard (a sender: it counts in [NodesHeard.total]).
class StoryNode {
  final int nodeNum;
  final RadioProtocol mesh;

  /// How it is named (its own name, else its short id).
  final String name;

  /// Heard with no relay at least once.
  final bool direct;

  /// The best link margin heard from it directly (direct nodes; dB), or of
  /// the last link (relay → you) for a node heard only through a relay.
  /// Null when no reading carried a signal.
  final double? bestMarginDb;

  /// The fewest relays its packets passed (0 = direct).
  final int minHops;

  /// The named node that passed most of its packets on to you (nodes heard
  /// only through a relay); null when the relay couldn't be named.
  final String? viaName;

  /// The farthest it was heard directly from, by the position it reports
  /// (metres); null when it reports none or wasn't heard directly with a
  /// GPS fix.
  final double? distanceM;

  /// Packets heard from it.
  final int packets;

  const StoryNode({
    required this.nodeNum,
    this.mesh = RadioProtocol.meshtastic,
    required this.name,
    required this.direct,
    this.bestMarginDb,
    this.minHops = 0,
    this.viaName,
    this.distanceM,
    this.packets = 1,
  });

  MarginBand? get band =>
      bestMarginDb == null ? null : MarginBand.of(bestMarginDb!);
}

/// A relay seen only by the last byte of its id: it passed other nodes'
/// packets on but never sent one of its own, so it can't be named and is
/// not counted.
class StoryRelay {
  final RadioProtocol mesh;
  final int relayByte;

  /// Distinct nodes whose packets it passed on.
  final int brought;

  const StoryRelay(
      {this.mesh = RadioProtocol.meshtastic,
      required this.relayByte,
      this.brought = 1});

  /// "Relay …3f".
  String get label =>
      'Relay …${(relayByte & 0xff).toRadixString(16).padLeft(2, '0')}';
}

/// A node's reading worth a line: its temperature, a low battery or a busy
/// channel (`node_readings`).
class StoryReading {
  final String name;
  final double value;
  const StoryReading(this.name, this.value);
}

/// Everything the summary says, already worked out. Build it with
/// [buildNetworkStoryFacts] (or directly in tests).
class NetworkStoryFacts {
  final bool miles;

  /// Drives (outings): sessions recorded at the same time by two nodes are
  /// one drive.
  final int drives;

  /// Route driven (m) and time spent, over every drive.
  final double routeM;
  final Duration duration;

  /// The meshes recorded (a mesh with nothing heard is still here).
  final List<RadioProtocol> meshes;

  final List<StoryNode> nodes;
  final List<StoryRelay> relays;

  /// Share of the known route (0..100) where something reached you with no
  /// relay / where anything at all was heard; null without a known route.
  final double? directCoveredPercent;
  final double? heardCoveredPercent;

  /// Silence before the first packet (one drive only), and the longest
  /// silence between two packets with when it started (from the start).
  final Duration? quietAtStart;
  final Duration? longestQuiet;
  final Duration? longestQuietAfter;

  /// Trace routes sent / answered.
  final int tracesSent;
  final int tracesAnswered;

  /// Stops (each one's length).
  final List<Duration> stops;

  /// Bluetooth link drops and their total length.
  final int linkGaps;
  final Duration linkDown;

  /// Temperatures (°C, newest per node), low batteries (%), busy channels
  /// (% channel use), one per node.
  final List<StoryReading> temperatures;
  final List<StoryReading> lowBatteries;
  final List<StoryReading> busyChannels;

  /// Packets heard straight from their sender / through other nodes.
  final int directPackets;
  final int relayedPackets;

  /// Nodes that sent a Meshtastic Neighbor Info report (which nodes they
  /// hear), by name, and how many nodes they named in all.
  final List<String> neighborReporters;
  final int neighborsNamed;

  const NetworkStoryFacts({
    this.miles = true,
    this.drives = 1,
    this.routeM = 0,
    this.duration = Duration.zero,
    this.meshes = const [RadioProtocol.meshtastic],
    this.nodes = const [],
    this.relays = const [],
    this.directCoveredPercent,
    this.heardCoveredPercent,
    this.quietAtStart,
    this.longestQuiet,
    this.longestQuietAfter,
    this.tracesSent = 0,
    this.tracesAnswered = 0,
    this.stops = const [],
    this.linkGaps = 0,
    this.linkDown = Duration.zero,
    this.temperatures = const [],
    this.lowBatteries = const [],
    this.busyChannels = const [],
    this.directPackets = 0,
    this.relayedPackets = 0,
    this.neighborReporters = const [],
    this.neighborsNamed = 0,
  });

  /// The one count ("17 nodes (5 direct)"), per mesh in [NodesHeard.byMesh].
  NodesHeard get heard {
    var sum = NodesHeard.none;
    final byMesh = <String, NodesHeard>{};
    for (final m in meshes) {
      final n = heardOn(m);
      byMesh[m.name] = n;
      sum = sum + n;
    }
    return NodesHeard(
        total: sum.total,
        direct: sum.direct,
        relayOnly: sum.relayOnly,
        byMesh: byMesh);
  }

  NodesHeard heardOn(RadioProtocol mesh) {
    final ns = [
      for (final n in nodes)
        if (n.mesh == mesh) n
    ];
    return NodesHeard(
      total: ns.length,
      direct: ns.where((n) => n.direct).length,
      relayOnly: relays.where((r) => r.mesh == mesh).length,
    );
  }

  bool get twoMeshes => meshes.length > 1;
}

// ─── Building the facts ────────────────────────────────

/// A session of the map: its mesh and range setting.
class StorySession {
  final int id;
  final RadioProtocol mesh;

  /// `sessions.lora_preset`, for the margin scale.
  final String? presetId;

  const StorySession(
      {required this.id, this.mesh = RadioProtocol.meshtastic, this.presetId});
}

/// What the app knows of a node: its name and the position it reports.
class StoryNodeInfo {
  final String name;
  final double? lat, lon;
  const StoryNodeInfo(this.name, {this.lat, this.lon});
}

/// One `node_readings` row, the parts the summary uses.
class StoryTelemetry {
  final int nodeNum;
  final DateTime time;
  final double? temperatureC;
  final int? batteryPct;
  final double? channelUtilPct;
  const StoryTelemetry(
      {required this.nodeNum,
      required this.time,
      this.temperatureC,
      this.batteryPct,
      this.channelUtilPct});
}

/// A battery at or under this (%) is worth a line.
const storyLowBatteryPct = 20;

/// Channel use at or over this (%) is worth a line (firmware polite limit,
/// as the radio stats readout).
const storyBusyChannelPct = 25.0;

/// Silence at the start worth a line, and in the middle.
const storyQuietAtStart = Duration(minutes: 5);
const storyQuietMiddle = Duration(minutes: 10);

/// A node position farther than this from where it was heard is taken to
/// be wrong (a stale or made-up position), never a distance.
const storyMaxNodeDistanceM = 300000.0;

/// The facts of a map's (or one drive's) [drives]: one [NetworkDrive] per
/// session in [sessions]. [nodes]: names and reported positions by node
/// number; [telemetry]: `node_readings` of those sessions; [traces]: one
/// bool per trace route sent (answered or not); [own]: our own nodes.
NetworkStoryFacts buildNetworkStoryFacts({
  required List<StorySession> sessions,
  required List<NetworkDrive> drives,
  Map<int, StoryNodeInfo> nodes = const {},
  List<StoryTelemetry> telemetry = const [],
  List<bool> traces = const [],
  Set<int> own = const {},
  List<({int reporter, int neighbor})> neighborLinks = const [],
  required bool miles,
}) {
  final meshOf = {for (final s in sessions) s.id: s.mesh};
  final scaleOf = {
    for (final s in sessions) s.id: MarginScale.forPresetId(s.presetId)
  };
  final meshes = <RadioProtocol>[
    for (final m in RadioProtocol.values)
      if (sessions.any((s) => s.mesh == m)) m
  ];
  if (meshes.isEmpty) meshes.add(RadioProtocol.meshtastic);

  // Every reception that counts (not our own), by mesh.
  final recsByMesh = <RadioProtocol, List<NetReception>>{};
  for (final d in drives) {
    final mesh = meshOf[d.sessionId] ?? RadioProtocol.meshtastic;
    for (final r in d.receptions) {
      if (own.contains(r.fromNodeNum)) continue;
      (recsByMesh[mesh] ??= []).add(r);
    }
  }

  String nameOf(int node, RadioProtocol mesh) {
    final n = nodes[node]?.name.trim() ?? '';
    return n.isNotEmpty ? n : _shortId(node, mesh);
  }

  final storyNodes = <StoryNode>[];
  final storyRelays = <StoryRelay>[];
  var directPackets = 0, relayedPackets = 0;
  for (final mesh in meshes) {
    final recs = recsByMesh[mesh] ?? const <NetReception>[];
    final paintable = NetworkPaintable(directlyHeardNodes(recs, exclude: own),
        exclude: own, mesh: mesh.name);
    final bySender = <int, List<NetReception>>{};
    for (final r in recs) {
      (bySender[r.fromNodeNum] ??= []).add(r);
      if (r.direct) {
        directPackets++;
      } else {
        relayedPackets++;
      }
    }
    final known = <int>{for (final n in own) relayByteOfNode(n, mesh.name)};
    for (final e in bySender.entries) {
      final node = e.key;
      known.add(relayByteOfNode(node, mesh.name));
      final list = e.value;
      final direct = list.any((r) => r.direct);
      double? best;
      double? far;
      final via = <int, int>{};
      final info = nodes[node];
      for (final r in list) {
        if (direct && !r.direct) continue;
        final m = (scaleOf[r.sessionId] ?? MarginScale.fallback)
            .marginDb(snr: r.snr, rssi: r.rssi);
        if (m != null && (best == null || m > best)) best = m;
        if (r.direct &&
            r.hasPosition &&
            info?.lat != null &&
            info?.lon != null &&
            !(info!.lat == 0 && info.lon == 0)) {
          final d = geoDistanceM(r.lat!, r.lon!, info.lat!, info.lon!);
          if (d <= storyMaxNodeDistanceM && (far == null || d > far)) far = d;
        }
      }
      if (!direct) {
        for (final r in list) {
          final b = r.relayNode;
          if (b == null) continue;
          final relay = paintable.relayFor(b, originNum: node, mesh: mesh.name);
          if (relay != null) via[relay] = (via[relay] ?? 0) + 1;
        }
      }
      int? viaNode;
      for (final v in via.entries) {
        if (viaNode == null ||
            v.value > via[viaNode]! ||
            (v.value == via[viaNode]! && v.key < viaNode)) {
          viaNode = v.key;
        }
      }
      storyNodes.add(StoryNode(
        nodeNum: node,
        mesh: mesh,
        name: nameOf(node, mesh),
        direct: direct,
        bestMarginDb: best,
        minHops: list.map((r) => r.hops).reduce(math.min),
        viaName: viaNode == null ? null : nameOf(viaNode, mesh),
        distanceM: far,
        packets: list.length,
      ));
    }
    // Relays seen only by a byte: the foundation's rule (NodesHeard.ofMesh).
    final brought = <int, Set<int>>{};
    for (final r in recs) {
      if (r.direct || r.relayNode == null) continue;
      final b = r.relayNode! & 0xff;
      if (known.contains(b)) continue;
      (brought[b] ??= {}).add(r.fromNodeNum);
    }
    for (final e in brought.entries) {
      storyRelays.add(
          StoryRelay(mesh: mesh, relayByte: e.key, brought: e.value.length));
    }
  }
  storyNodes.sort(_nodeOrder);
  storyRelays.sort((a, b) {
    final m = a.mesh.index.compareTo(b.mesh.index);
    if (m != 0) return m;
    final c = b.brought.compareTo(a.brought);
    return c != 0 ? c : a.relayByte.compareTo(b.relayByte);
  });

  // Drives: sessions recorded together (a two-node Survey, one per mesh)
  // are one drive on one route, as on the map (package D's groups).
  final named = [
    for (final d in drives)
      NetworkDrive(
        sessionId: d.sessionId,
        protocol: (meshOf[d.sessionId] ?? RadioProtocol.meshtastic).name,
        start: d.start,
        end: d.end,
        track: d.track,
        receptions: d.receptions,
        linkDown: d.linkDown,
      ),
  ];
  final groups = driveRouteGroups(named);
  var routeM = 0.0, knownM = 0.0, directM = 0.0, heardM = 0.0;
  var duration = Duration.zero;
  final stops = <Duration>[];
  for (final g in groups) {
    final route = mergedRouteDrive(g);
    final all = [
      for (final r in route.receptions)
        if (!own.contains(r.fromNodeNum)) r
    ];
    NetworkDrive along(Iterable<NetReception> recs) => NetworkDrive(
          sessionId: route.sessionId,
          start: route.start,
          end: route.end,
          track: route.track,
          receptions: [for (final r in recs) _asDirect(r)],
          linkDown: route.linkDown,
        );
    final heardCov =
        routeCoverage(along(all), paintable: NetworkPaintable(const []));
    final directCov = routeCoverage(along(all.where((r) => r.direct)),
        paintable: NetworkPaintable(const []));
    routeM += heardCov.totalM;
    knownM += heardCov.knownM;
    heardM += heardCov.coveredM;
    directM += directCov.coveredM;
    duration += g.first.duration;
    for (final s in findStops(g.first.track)) {
      stops.add(s.duration);
    }
  }

  // Silence (one drive only: several drives don't share a clock).
  Duration? quietAtStart, longestQuiet, longestQuietAfter;
  if (groups.length == 1) {
    final g = groups.single;
    final start = g.first.start;
    final times = [
      for (final d in g)
        for (final r in d.receptions)
          if (!own.contains(r.fromNodeNum)) r.time
    ]..sort();
    if (times.isNotEmpty) {
      final first = times.first.difference(start);
      if (first >= storyQuietAtStart) quietAtStart = first;
      for (var i = 1; i < times.length; i++) {
        final gap = times[i].difference(times[i - 1]);
        if (gap >= storyQuietMiddle &&
            (longestQuiet == null || gap > longestQuiet)) {
          longestQuiet = gap;
          longestQuietAfter = times[i - 1].difference(start);
        }
      }
    }
  }

  var gaps = 0;
  var down = Duration.zero;
  for (final d in drives) {
    for (final s in d.linkDown) {
      gaps++;
      down += s.duration;
    }
  }

  // Readings: the newest of each kind per node heard.
  final heardNodes = {for (final n in storyNodes) n.nodeNum: n};
  final newest = [...telemetry]..sort((a, b) => b.time.compareTo(a.time));
  final temps = <int, double>{}, batt = <int, int>{}, busy = <int, double>{};
  for (final t in newest) {
    if (!heardNodes.containsKey(t.nodeNum)) continue;
    if (t.temperatureC != null) {
      temps.putIfAbsent(t.nodeNum, () => t.temperatureC!);
    }
    if (t.batteryPct != null && t.batteryPct! > 0) {
      batt.putIfAbsent(t.nodeNum, () => t.batteryPct!);
    }
    if (t.channelUtilPct != null) {
      busy.update(t.nodeNum, (v) => math.max(v, t.channelUtilPct!),
          ifAbsent: () => t.channelUtilPct!);
    }
  }
  List<StoryReading> readings(Map<int, num> m, bool Function(num) keep) => [
        for (final e in m.entries)
          if (keep(e.value))
            StoryReading(heardNodes[e.key]!.name, e.value.toDouble())
      ]..sort((a, b) => a.value.compareTo(b.value));

  return NetworkStoryFacts(
    miles: miles,
    drives: groups.isEmpty ? 1 : groups.length,
    routeM: routeM,
    duration: duration,
    meshes: meshes,
    nodes: storyNodes,
    relays: storyRelays,
    directCoveredPercent: knownM > 0 ? directM / knownM * 100 : null,
    heardCoveredPercent: knownM > 0 ? heardM / knownM * 100 : null,
    quietAtStart: quietAtStart,
    longestQuiet: longestQuiet,
    longestQuietAfter: longestQuietAfter,
    tracesSent: traces.length,
    tracesAnswered: traces.where((a) => a).length,
    stops: stops,
    linkGaps: gaps,
    linkDown: down,
    temperatures: readings(temps, (_) => true),
    lowBatteries: readings(batt, (v) => v <= storyLowBatteryPct),
    busyChannels: readings(busy, (v) => v >= storyBusyChannelPct),
    directPackets: directPackets,
    relayedPackets: relayedPackets,
    neighborReporters: [
      for (final r in {
        for (final l in neighborLinks)
          if (!own.contains(l.reporter)) l.reporter
      })
        nameOf(r, RadioProtocol.meshtastic)
    ],
    neighborsNamed: {
      for (final l in neighborLinks)
        if (!own.contains(l.reporter)) l.neighbor
    }.length,
  );
}

/// Direct first, then by best margin (strongest first), then by packets
/// and name; per mesh, Meshtastic first.
int _nodeOrder(StoryNode a, StoryNode b) {
  if (a.direct != b.direct) return a.direct ? -1 : 1;
  final m = (b.bestMarginDb ?? -999).compareTo(a.bestMarginDb ?? -999);
  if (a.direct && m != 0) return m;
  final p = b.packets.compareTo(a.packets);
  if (p != 0) return p;
  if (m != 0) return m;
  final n = a.name.toLowerCase().compareTo(b.name.toLowerCase());
  return n != 0 ? n : a.nodeNum.compareTo(b.nodeNum);
}

NetReception _asDirect(NetReception r) => NetReception(
    sessionId: r.sessionId,
    time: r.time,
    fromNodeNum: r.fromNodeNum,
    lat: r.lat,
    lon: r.lon,
    accuracyM: r.accuracyM);

String _shortId(int node, RadioProtocol mesh) => mesh == RadioProtocol.meshcore
    ? '${((node >> 16) & 0xffff).toRadixString(16).padLeft(4, '0')}…'
    : '!${(node & 0xffff).toRadixString(16).padLeft(4, '0')}';

// ─── Sentences ─────────────────────────────────────────

/// The written summary: [headline], [paragraph] (at most
/// [maxFindingSentences] sentences: how many were heard and how, then the
/// single most telling finding; then a next step when the data gives one,
/// which the card sets apart in its NEXT box), [more] (everything else,
/// never dropped: the card's ALSO lines), and the node groups for the list.
///
/// Findings, most telling first (owner, 2026-11-27: the paragraph was too
/// dense on a phone): the strongest node, a silent start of
/// [storyQuietAtStart] or more, trace routes that all went unanswered,
/// the covered route, weather, the longest quiet stretch, answered trace
/// routes, low batteries, a busy channel, Bluetooth link drops.
class NetworkStory {
  final NetworkStoryFacts facts;
  final String headline;
  final List<String> paragraph;
  final List<String> more;

  /// The paragraph's last sentence when it is a next step taken from the
  /// data (null when the data gives none).
  final String? nextStep;

  const NetworkStory._(
      this.facts, this.headline, this.paragraph, this.more, this.nextStep);

  /// The paragraph without its next step (the card sets that apart).
  List<String> get findings =>
      nextStep == null ? paragraph : paragraph.sublist(0, paragraph.length - 1);

  /// Sentences in the paragraph, the next step not included.
  static const maxFindingSentences = 3;

  String get paragraphText => paragraph.join(' ');

  NodesHeard get heard => facts.heard;

  List<StoryNode> get direct => [
        for (final n in facts.nodes)
          if (n.direct) n
      ]..sort(_nodeOrder);
  List<StoryNode> get viaRelay => [
        for (final n in facts.nodes)
          if (!n.direct) n
      ]..sort(_nodeOrder);
  List<StoryRelay> get relayOnly => facts.relays;

  /// The strongest node heard directly, null when none was.
  StoryNode? get strongest => _strongest(facts.nodes);

  factory NetworkStory.of(NetworkStoryFacts f) {
    final w = _Words(f);
    final core = <String>[];
    final optional = <String>[];
    String? next;
    final heard = f.heard;

    if (heard.isEmpty) {
      core.add(w.emptyCovered());
      core.add(w.emptyFinding());
      next = w.emptyNext();
      optional.addAll([
        if (w.linkGapSentence() case final s?) s,
        if (w.tracesUnansweredSentence() case final s?) s,
        if (w.tracesAnsweredSentence() case final s?) s,
      ]);
    } else {
      if (f.twoMeshes) {
        for (final m in f.meshes) {
          core.add(w.meshSentence(m));
        }
      } else {
        core.add(w.splitSentence(heard));
      }
      next = w.nextStep();
      optional.addAll([
        if (!f.twoMeshes)
          if (w.strongestSentence() case final s?) s,
        if (w.quietStartSentence() case final s?) s,
        if (w.tracesUnansweredSentence() case final s?) s,
        if (w.coverageSentence() case final s?) s,
        if (w.weatherSentence() case final s?) s,
        if (w.quietMiddleSentence() case final s?) s,
        if (w.tracesAnsweredSentence() case final s?) s,
        if (w.batterySentence() case final s?) s,
        if (w.busySentence() case final s?) s,
        if (w.linkGapSentence() case final s?) s,
        if (w.neighborInfoSentence() case final s?) s,
      ]);
    }
    final tail = [
      ...optional,
      if (w.stopsSentence() case final s?) s,
      if (w.packetsSentence() case final s?) s,
    ];
    // The single most telling finding, when it fits.
    final room = maxFindingSentences - storySentenceCount(core.join(' '));
    // Nothing heard: "That is a finding too" is the finding.
    final take = !heard.isEmpty &&
        tail.isNotEmpty &&
        room >= storySentenceCount(tail.first);
    final paragraph = [
      ...core,
      if (take) tail.first,
      if (next != null) next,
    ];
    final more = take ? tail.sublist(1) : tail;
    return NetworkStory._(f, w.headline(), paragraph, more, next);
  }
}

StoryNode? _strongest(Iterable<StoryNode> nodes) {
  StoryNode? best;
  for (final n in nodes) {
    if (!n.direct || n.bestMarginDb == null) continue;
    if (best == null || n.bestMarginDb! > best.bestMarginDb!) best = n;
  }
  return best;
}

/// Sentences in [text] (a full stop, question or exclamation mark followed
/// by a space or the end; "4.5" and "…3f" are not ends).
int storySentenceCount(String text) =>
    RegExp(r'[.!?](\s|$)').allMatches(text).length;

/// "1 node" / "17 nodes".
String storyCount(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// A distance in a sentence, in the Units setting's unit with one decimal
/// under 100 (as the route tile): "19.9 miles", "530 feet", "48.2 km",
/// "650 m".
String storyDistance(double metres, {required bool miles}) {
  if (miles) {
    final mi = metres / metresPerMile;
    if (mi < 0.1) {
      return '${formatDistance(metres, miles: true).split(' ').first} feet';
    }
    final v = mi < 100 ? mi.toStringAsFixed(1) : '${mi.round()}';
    return '$v ${v == '1.0' ? 'mile' : 'miles'}';
  }
  if (metres < 1000) return formatDistance(metres, miles: false);
  final km = metres / 1000;
  return '${km < 100 ? km.toStringAsFixed(1) : km.round()} km';
}

/// A duration in a sentence: "45 seconds", "43 minutes", "1 hour 12
/// minutes".
String storyDuration(Duration d) {
  if (d.inSeconds < 60) return storyCount(d.inSeconds, 'second');
  final mins = (d.inSeconds / 60).round();
  final h = mins ~/ 60, m = mins % 60;
  if (h == 0) return storyCount(m, 'minute');
  if (m == 0) return storyCount(h, 'hour');
  return '${storyCount(h, 'hour')} ${storyCount(m, 'minute')}';
}

/// "35.4 °C", with °F after it in a miles region: "35.4 °C (95.7 °F)".
String storyTemperature(double c, {required bool miles}) {
  final t = '${c.toStringAsFixed(1)}\u00a0°C';
  return miles ? '$t (${(c * 9 / 5 + 32).toStringAsFixed(1)}\u00a0°F)' : t;
}

String _meshName(RadioProtocol m) =>
    m == RadioProtocol.meshcore ? 'MeshCore' : 'Meshtastic';

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// A count at the start of a sentence: "One", else the digits.
String _lead(int n) => n == 1 ? 'One' : '$n';

/// A count inside a sentence: "one", else the digits.
String _num(int n) => n == 1 ? 'one' : '$n';

/// "Both" for two, else "All 8".
String _all(int n) => n == 2 ? 'Both' : 'All $n';

String _signal(MarginBand b) => switch (b) {
      MarginBand.strong => 'a strong signal',
      MarginBand.good => 'a good signal',
      MarginBand.weak => 'a weak signal',
      MarginBand.below => 'a signal at the edge of what it can decode',
    };

String _times(int n) => switch (n) {
      1 => 'once',
      2 => 'twice',
      _ => '$n times',
    };

/// "A, B and C".
String _list(List<String> items) => items.length <= 1
    ? items.join()
    : '${items.take(items.length - 1).join(', ')} and ${items.last}';

class _Words {
  _Words(this.f);
  final NetworkStoryFacts f;

  bool get miles => f.miles;
  bool get hasRoute => f.routeM >= minRouteForStoryM;

  String headline() {
    final n = f.heard.total;
    if (n == 0) {
      return f.drives == 1
          ? 'Nothing was heard on this drive.'
          : 'Nothing was heard on these ${f.drives} drives.';
    }
    final nodes = storyCount(n, 'node');
    if (f.drives > 1) {
      return hasRoute
          ? 'You heard $nodes on ${f.drives} drives, '
              '${storyDistance(f.routeM, miles: miles)} in all.'
          : 'You heard $nodes on ${f.drives} drives.';
    }
    final where = [
      if (hasRoute) storyDistance(f.routeM, miles: miles),
      if (f.duration.inMinutes >= 1) storyDuration(f.duration),
    ];
    return where.isEmpty
        ? 'You heard $nodes.'
        : 'You heard $nodes in ${where.join(' and ')}.';
  }

  // Nothing heard.

  String emptyCovered() {
    final where = [
      if (hasRoute) storyDistance(f.routeM, miles: miles),
      if (f.duration.inMinutes >= 1) storyDuration(f.duration),
    ];
    final listened = f.linkDown.inSeconds >= 30
        ? 'your node listened for all but ${storyDuration(f.linkDown)} of it'
        : 'your node listened the whole time';
    if (where.isEmpty) return '${_cap(listened)}.';
    return 'You covered ${where.join(' in ')} and $listened.';
  }

  String emptyFinding() => f.twoMeshes
      ? 'That is a finding too: no node of either mesh was in reach of '
          '${f.drives == 1 ? 'this route' : 'these routes'} at the time.'
      : 'That is a finding too: no node of this mesh was in reach of '
          '${f.drives == 1 ? 'this route' : 'these routes'} at the time.';

  String emptyNext() => 'Another pass at a different time, or a stop on '
      'higher ground, would show whether the mesh reaches here at all.';

  // One mesh.

  /// ", and 12 more nodes passed packets on without ever sending their own
  /// name" (empty with none).
  String _relayOnlyClause(int n) => n == 0
      ? ''
      : ', and ${_num(n)} more ${n == 1 ? 'node' : 'nodes'} passed packets '
          'on without ever sending ${n == 1 ? 'its' : 'their'} own name';

  String splitSentence(NodesHeard h) {
    final relayOnly = _relayOnlyClause(h.relayOnly);
    if (h.direct == 0) {
      if (h.total == 1) {
        final only = f.nodes.first.name;
        return '$only did not reach you directly: it was passed on by another '
            "node$relayOnly. You were inside the mesh's reach but out of "
            'direct range of any node.';
      }
      return 'None reached you directly: all ${h.viaRelay} were passed on by '
          "other nodes$relayOnly. You were inside the mesh's reach but out of "
          'direct range of any node.';
    }
    if (h.total == 1) {
      final n = f.nodes.first;
      final far = n.distanceM != null && n.distanceM! >= 500
          ? ', ${storyDistance(n.distanceM!, miles: miles)} away by the '
              'position it reports'
          : '';
      final signal = n.band == null ? '' : ' and ${_signal(n.band!)}';
      return '${n.name} reached you directly with full details$signal'
              '$far${relayOnly.isEmpty ? '' : relayOnly.replaceFirst(', and', '; ')}.'
          .replaceAll(';  ', '; ');
    }
    if (h.viaRelay == 0) {
      return '${_all(h.direct)} reached you directly, with full details'
          '$relayOnly.';
    }
    final far = h.viaRelay == 1
        ? 'one came from farther away, passed on by another node'
        : '${h.viaRelay} came from farther away, passed on by other nodes';
    final sep = relayOnly.isEmpty ? ', and ' : ', ';
    return '${_lead(h.direct)} reached you directly with full details'
        '$sep$far$relayOnly.';
  }

  // Two meshes.

  String meshSentence(RadioProtocol m) {
    final h = f.heardOn(m);
    final name = _meshName(m);
    if (h.total == 0) return 'Nothing was heard on $name along the same route.';
    final best = _strongest(f.nodes.where((n) => n.mesh == m));
    final relayOnly = _relayOnlyClause(h.relayOnly);
    if (h.direct == 0) {
      final via = h.total == 1
          ? 'The one $name node came through another node'
          : '${_all(h.total)} $name nodes came through other nodes';
      return "$via$relayOnly: you were inside that mesh's reach but out of "
          'direct range of any of its nodes.';
    }
    final bestPart = best == null
        ? ''
        : (h.direct == 1 ? ', ${best.name}' : ', the strongest ${best.name}');
    if (h.viaRelay == 0) {
      return h.direct == 1
          ? 'One $name node reached you directly$bestPart$relayOnly.'
          : '${_all(h.direct)} $name nodes reached you directly$bestPart'
              '$relayOnly.';
    }
    final nodes = h.direct == 1 ? 'node' : 'nodes';
    final more = relayOnly.isEmpty ? ', and ' : ', ';
    return '${_lead(h.direct)} $name $nodes reached you directly$bestPart'
        '$more${_num(h.viaRelay)} more came through other nodes$relayOnly.';
  }

  // Optional lines.

  String? strongestSentence() {
    if (f.heard.total == 1) return null; // said in the first sentence
    final best = _strongest(f.nodes);
    final far = _farthest();
    if (best == null) return null;
    final band = best.band!;
    if (far != null && far.nodeNum == best.nodeNum) {
      return 'The strongest, ${best.name}, was also the farthest: '
          '${storyDistance(far.distanceM!, miles: miles)} away by the '
          'position it reports.';
    }
    final first = f.heard.direct == 1
        ? '${best.name} came in with ${_signal(band)}'
        : 'The strongest was ${best.name}, with ${_signal(band)}';
    if (far == null) return '$first.';
    return '$first; the farthest that reached you directly was ${far.name}, '
        '${storyDistance(far.distanceM!, miles: miles)} away by the position '
        'it reports.';
  }

  StoryNode? _farthest() {
    StoryNode? far;
    for (final n in f.nodes) {
      final d = n.distanceM;
      if (!n.direct || d == null || d < 500) continue;
      if (far == null || d > far.distanceM!) far = n;
    }
    return far;
  }

  String? coverageSentence() {
    if (!hasRoute) return null;
    final direct = f.directCoveredPercent, heard = f.heardCoveredPercent;
    if (direct == null || heard == null) return null;
    final d = direct.round(), a = heard.round();
    if (d >= 1) {
      return a > d + 2
          ? 'Something reached you directly on $d\u00a0% of the route, and '
              'something was heard on $a\u00a0% of it.'
          : 'Something reached you directly on $d\u00a0% of the route.';
    }
    if (a >= 1) {
      return 'Nothing reached you directly anywhere on the route, but '
          'packets passed on by other nodes reached you on $a\u00a0% of it.';
    }
    return null;
  }

  String? weatherSentence() {
    final t = f.temperatures;
    if (t.isEmpty) return null;
    if (t.length == 1) {
      return 'One node sent its weather: ${t.single.name}, '
          '${storyTemperature(t.single.value, miles: miles)}.';
    }
    final lo = t.first, hi = t.last;
    return '${t.length} nodes sent temperatures, from '
        '${storyTemperature(lo.value, miles: miles)} at ${lo.name} to '
        '${storyTemperature(hi.value, miles: miles)} at ${hi.name}.';
  }

  /// "The first 10 minutes were silent." (from [storyQuietAtStart]).
  String? quietStartSentence() {
    final start = f.quietAtStart;
    if (start == null) return null;
    final mins = (start.inSeconds / 60).round();
    return 'The first ${storyCount(mins, 'minute')} '
        '${mins == 1 ? 'was' : 'were'} silent.';
  }

  /// The longest quiet stretch after the first packet (only when the start
  /// wasn't silent: one quiet line is enough).
  String? quietMiddleSentence() {
    if (f.quietAtStart != null) return null;
    final q = f.longestQuiet;
    if (q != null && f.longestQuietAfter != null) {
      return 'The longest quiet stretch was ${storyDuration(q)}, starting '
          '${storyDuration(f.longestQuietAfter!)} in.';
    }
    return null;
  }

  /// Trace routes sent and none answered.
  String? tracesUnansweredSentence() {
    final n = f.tracesSent, a = f.tracesAnswered;
    if (n == 0 || a > 0) return null;
    return n == 1
        ? 'One trace route asked a node whether it could hear you; it did '
            'not answer, so that link is proven one way only.'
        : '${storyCount(n, 'trace route')} asked nodes whether they could '
            'hear you; none answered, so these links are proven one way only.';
  }

  /// Trace routes of which at least one came back.
  String? tracesAnsweredSentence() {
    final n = f.tracesSent, a = f.tracesAnswered;
    if (n == 0 || a == 0) return null;
    if (a == n) {
      return n == 1
          ? 'One trace route came back: that node hears you too.'
          : '${_all(n)} trace routes came back: those nodes hear you too.';
    }
    return '$a of $n trace routes came back: '
        '${a == 1 ? 'that node hears' : 'those nodes hear'} you too.';
  }

  String? batterySentence() {
    final b = f.lowBatteries;
    if (b.isEmpty) return null;
    if (b.length == 1) {
      return "${b.single.name}'s battery was down to ${b.single.value.round()}\u00a0%.";
    }
    return '${b.length} nodes reported a low battery: '
        '${_list([
          for (final r in b) '${r.name} (${r.value.round()}\u00a0%)'
        ])}.';
  }

  String? busySentence() {
    final b = f.busyChannels;
    if (b.isEmpty) return null;
    final top = b.last;
    return '${top.name} reported the channel busy ${top.value.round()}\u00a0% of '
        'the time, above the 25\u00a0% a mesh should stay under.';
  }

  /// Nodes that said which nodes they hear (Meshtastic Neighbor Info).
  String? neighborInfoSentence() {
    final r = f.neighborReporters;
    if (r.isEmpty || f.neighborsNamed == 0) return null;
    final named = storyCount(f.neighborsNamed, 'node');
    return r.length == 1
        ? '${r.single} reported which nodes it hears ($named); its node card '
            'lists them.'
        : '${storyCount(r.length, 'node')} reported which nodes they hear '
            '($named in all); their node cards list them.';
  }

  String? linkGapSentence() {
    final n = f.linkGaps;
    if (n == 0) return null;
    final long = f.linkDown.inSeconds >= 30
        ? (n == 1
            ? ', for ${storyDuration(f.linkDown)}'
            : ', ${storyDuration(f.linkDown)} in all')
        : '';
    return 'The Bluetooth link to your node dropped ${_times(n)}$long: '
        '${n == 1 ? 'that stretch is' : 'those stretches are'} unknown, '
        'not empty.';
  }

  String? stopsSentence() {
    final s = f.stops;
    if (s.isEmpty) return null;
    final mins = [for (final d in s) (d.inSeconds / 60).round()];
    if (s.length == 1) {
      return 'You stopped once, for ${storyCount(mins.single, 'minute')}.';
    }
    return 'You stopped ${_times(s.length)}: '
        '${_list([for (final m in mins) '$m'])} minutes.';
  }

  String? packetsSentence() {
    final d = f.directPackets, r = f.relayedPackets;
    final n = d + r;
    if (n == 0) return null;
    if (r == 0) {
      return n == 1
          ? 'The one packet came straight to you.'
          : '${_all(n)} packets came straight to you.';
    }
    if (d == 0) {
      return n == 1
          ? 'The one packet came through another node.'
          : '${_all(n)} packets came through other nodes.';
    }
    return 'Of ${storyCount(n, 'packet')}, $d came straight to you and $r '
        'through other nodes.';
  }

  // Next step, from the data.

  String? nextStep() {
    final h = f.heard;
    if (h.direct == 0) {
      return 'A direct signal would start on higher ground or nearer one of '
          'the nodes that passed these on.';
    }
    if (f.twoMeshes) {
      final none = [
        for (final m in f.meshes)
          if (f.heardOn(m).total > 0 && f.heardOn(m).direct == 0) m
      ];
      if (none.isNotEmpty) {
        return 'For ${_meshName(none.first)}, a direct signal would start on '
            'higher ground or nearer one of the nodes that passed its packets '
            'on.';
      }
    }
    final best = _strongest(f.nodes);
    if (f.tracesSent > 0 && f.tracesAnswered == 0 && best != null) {
      return 'Nothing yet shows that these nodes hear you: a trace route '
          'from a stop near ${best.name} would test it.';
    }
    if (h.viaRelay > 0) {
      final via = _busiestRelay();
      if (via != null) {
        return '${via.$1} passed on ${_num(via.$2)} ${via.$2 == 1 ? 'node' : 'nodes'} you never '
            'heard directly: it is your best link into the rest of the mesh '
            'here.';
      }
    }
    return null;
  }

  /// The named relay that brought the most nodes, and how many.
  (String, int)? _busiestRelay() {
    final by = <String, int>{};
    for (final n in f.nodes) {
      if (n.direct || n.viaName == null) continue;
      by[n.viaName!] = (by[n.viaName!] ?? 0) + 1;
    }
    (String, int)? best;
    for (final e in by.entries) {
      if (best == null ||
          e.value > best.$2 ||
          (e.value == best.$2 && e.key.compareTo(best.$1) < 0)) {
        best = (e.key, e.value);
      }
    }
    return best;
  }
}

/// Below this route (m) distances and covered shares are left out (a few
/// hundred metres make no route), as nodes per mile.
const minRouteForStoryM = 200.0;
