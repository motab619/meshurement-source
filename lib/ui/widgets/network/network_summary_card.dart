// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/network_queries.dart';
import '../../../data/radio/radio_types.dart' show RadioProtocol;
import '../../../providers.dart';
import '../../../services/network/network_drive_loader.dart';
import '../../../services/network/network_story.dart';
import '../../../services/network/network_story_loader.dart';
import '../../../services/network/network_summary.dart';
import '../../../services/network/network_types.dart';
import '../../../services/pro_entitlement.dart';
import '../../../services/units.dart' show formatDistance;
import '../../../utils/link_margin.dart';
import '../../panel/panel.dart';
import '../../panel_screens/survey-map/survey_panel_parts.dart';
import '../../screens/pro_paywall_screen.dart';
import 'network_providers.dart';

/// Survey's summary card (free): since live view 1.1 a written summary
/// ([NetworkStory]) led by words, then the nodes grouped, then small
/// tiles. One per drive, and the whole map's in the map header. The
/// helpers below are shared with the share card and the live readouts.

/// "12.4 mi" / "20.0 km" of route.
String routeLengthText(NetworkSummary s) {
  final v = s.routeM / (s.miles ? metresPerMile : 1000);
  return '${v < 100 ? v.toStringAsFixed(1) : v.round()} ${s.unitLabel}';
}

/// "Direct 62 % · 1 hop 30 % · 2 hops 6 % · 3+ hops 2 %" (empty hop
/// counts left out); null when nothing was heard.
String? hopMixText(HopMix m) {
  if (m.total == 0) return null;
  String label(int h) => switch (h) {
        0 => 'Direct',
        1 => '1 hop',
        3 => '3+ hops',
        _ => '$h hops',
      };
  return [
    for (var h = 0; h <= 3; h++)
      if (m.countFor(h) > 0) '${label(h)} ${m.percentFor(h).round()} %',
  ].join(' · ');
}

/// "Solar · 9.5 dB SNR, direct"; null when nothing painted. [name] names
/// the node instead of the report's (short) name, so a card that tells
/// the story can name it the way its sentences do.
String? strongestText(NetworkSummary s, {String? name}) {
  final b = s.strongest;
  if (b == null) return null;
  name ??= s.strongestName ?? shortNodeLabel(b.node);
  return '$name · ${b.snr.toStringAsFixed(1)} dB SNR, '
      '${b.direct ? 'direct' : 'as a relay'}';
}

String shortNodeLabel(int n) =>
    '!${(n & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0')}';

/// Tap-to-filter on [node] for [mapId]. Free everywhere since 2026-11-30
/// (Andy; it was Pro under D3): "where did I hear this node" is what the
/// Survey maps are for.
Future<void> filterNetworkMapOn(BuildContext context, WidgetRef ref, int mapId,
    int node, NetworkMapReport? report) async {
  ref.read(networkFilterProvider(mapId).notifier).state = node;
}

/// Signal only / Signal + density for the network maps (Pro, D3).
Future<void> setNetworkDensity(BuildContext context, WidgetRef ref,
    NetworkMapReport? report, bool on) async {
  final state = ref.read(networkDensityOnProvider.notifier);
  if (!on || (report?.proAvailable ?? false)) {
    state.state = on;
    return;
  }
  final ok = await showProPaywall(context, feature: ProFeature.networkDensity);
  if (ok) state.state = true;
}

/// A map's (or one drive's) written summary, live as its drives record:
/// every mesh of the map (`docs/design/live-view-research/README.md`
/// section C). Read-only; [NetworkStoryQueries.networkStoryFacts].
typedef NetworkStoryScope = ({int mapId, int? sessionId});

final networkStoryFactsProvider = StreamProvider.autoDispose
    .family<NetworkStoryFacts, NetworkStoryScope>((ref, scope) {
  final db = ref.watch(databaseProvider);
  final own = ref.watch(ownNodeNumsProvider);
  final miles = ref.watch(useMilesProvider);
  return db.watchNetworkEventsForMap(scope.mapId).asyncMap((_) =>
      db.networkStoryFacts(scope.mapId,
          sessionId: scope.sessionId, own: own, miles: miles));
});

/// Groups of the node list longer than this show their first nodes and a
/// "Show all" key.
const storyGroupPreview = 5;

/// The written summary of one drive or of the whole map (live view 1.1):
/// a headline sentence and a short paragraph written from the drives,
/// then the nodes grouped Direct / Via a relay / Seen only as a relay,
/// then small tiles for what is left (route, time, stops, drives; zeros
/// are not tiles), the strongest node (tap = Pro tap-to-filter, as
/// before) and the hardware.
///
/// The story is [story] when given, else read for [mapId] (the whole map,
/// both meshes, or the drive [sessionId]; without it a drive's card
/// finds its drive by its [summary] in [report]). [summary] and
/// [nodeCounts] stand in while the story loads. [headline]: the map's
/// own summary (vs a drive's row). [framed]: inside its own
/// [PanelSurface] (headed [title]); off inside another panel.
class NetworkSummaryCard extends ConsumerWidget {
  final String title;
  final NetworkSummary summary;

  /// Nodes heard directly / only through a relay (shown while the story
  /// loads).
  final ({int direct, int viaRelay})? nodeCounts;

  /// Hardware profile names (the drive's, or every drive's).
  final List<String> hardware;

  /// The map, for the story and tap-to-filter on the strongest node (null
  /// = no tap, and the story only from [story]).
  final int? mapId;
  final NetworkMapReport? report;

  /// The map's own summary (every drive), with [drives] drives.
  final bool headline;
  final int drives;
  final bool framed;

  /// One silkscreen line under the panel ([framed] only).
  final String? footer;

  /// The drive this card is about (a drive's row); null = the whole map,
  /// or the drive whose summary [summary] is in [report].
  final int? sessionId;

  /// The facts, when the caller has them (tests, demo); else read.
  final NetworkStoryFacts? story;

  const NetworkSummaryCard({
    super.key,
    required this.title,
    required this.summary,
    this.nodeCounts,
    this.hardware = const [],
    this.mapId,
    this.report,
    this.headline = false,
    this.drives = 1,
    this.framed = true,
    this.footer,
    this.sessionId,
    this.story,
  });

  /// The drive this card is about: [sessionId], else (a drive's row) the
  /// drive of [report] whose summary is [summary].
  int? get _scopeSession {
    if (sessionId != null || headline) return sessionId;
    final r = report;
    if (r == null) return null;
    for (final d in r.drives) {
      if (identical(r.summaryFor(d.sessionId), summary)) return d.sessionId;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facts = story ??
        (mapId == null
            ? null
            : ref
                .watch(networkStoryFactsProvider(
                    (mapId: mapId!, sessionId: _scopeSession)))
                .valueOrNull);
    final content = facts == null
        ? _Loading(card: this)
        : _StoryBody(card: this, story: NetworkStory.of(facts));
    if (!framed) return content;
    return PanelSurface(
      headerLeft: 'Survey',
      headerRight: title,
      footer: footer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: panelGutter),
        child: content,
      ),
    );
  }
}

/// While the story loads: the count the caller had and the route.
class _Loading extends StatelessWidget {
  const _Loading({required this.card});
  final NetworkSummaryCard card;

  @override
  Widget build(BuildContext context) {
    final n = card.nodeCounts;
    final s = card.summary;
    final heard = n == null ? s.uniqueNodes : n.direct + n.viaRelay;
    final text = [
      if (heard > 0)
        'You heard $heard ${heard == 1 ? 'node' : 'nodes'}'
            '${n == null ? '' : ' (${n.direct} direct)'}'
      else
        'Listening',
      if (s.routeM >= minRouteForStoryM) 'in ${routeLengthText(s)}',
    ].join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Headline(text: '$text.'),
        const SizedBox(height: 8),
        Text('Writing the summary…', style: PanelText.body(context)),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.text, this.semantics});
  final String text;
  final String? semantics;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Semantics(
      key: const ValueKey('network-summary'),
      header: true,
      label: semantics ?? text,
      excludeSemantics: true,
      child: Text(
        text,
        style: PanelText.body(context, color: c.legend)
            .copyWith(fontSize: 22, height: 1.25, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _StoryBody extends ConsumerWidget {
  const _StoryBody({required this.card, required this.story});
  final NetworkSummaryCard card;
  final NetworkStory story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final f = story.facts;
    final s = card.summary;
    final heard = story.heard;
    final body = PanelText.body(context, color: c.legend)
        .copyWith(fontSize: 16, height: 1.45);
    final strongestNode = s.strongest?.node;
    // One name per node: the story's (its long name), as in the paragraph
    // and the node groups, not the report's short name.
    final strongest = strongestText(s,
        name: strongestNode == null ? null : _storyName(story, strongestNode));
    // Tiles hold only what the sentences don't: the headline already gives
    // the route and (one drive) the time, the ALSO lines the stops, so
    // those are not repeated (integration pass, 2026-11-27).
    final tiles = <Widget>[
      if (f.drives > 1 && f.duration.inMinutes >= 1)
        ReadoutTile(
            key: const ValueKey('network-summary-time'),
            label: 'Time',
            value: _timeValue(f.duration),
            unit: f.duration.inHours > 0 ? null : 'min'),
      if (heard.total > 0 && f.routeM >= _rateRouteM)
        ReadoutTile(
            key: const ValueKey('network-summary-rate'),
            label: 'Nodes per ${f.miles ? 'mi' : 'km'}',
            value: _rate(heard.total, f)),
    ];
    return Column(
      key: const ValueKey('network-summary-story'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Headline(
            text: story.headline,
            semantics: '${story.headline} ${heard.label}.'),
        const SizedBox(height: 10),
        Semantics(
          key: const ValueKey('network-summary-paragraph'),
          label: story.paragraphText,
          excludeSemantics: true,
          child: Text(story.findings.join(' '), style: body),
        ),
        if (story.nextStep case final next?) ...[
          const SizedBox(height: 12),
          _NextStep(text: next),
        ],
        if (!heard.isEmpty) ...[
          const SizedBox(height: 18),
          _NodeGroups(story: story),
        ],
        if (story.more.isNotEmpty) ...[
          const SizedBox(height: 14),
          _MoreLines(lines: story.more),
        ],
        if (tiles.isNotEmpty) ...[
          const SizedBox(height: 16),
          ReadoutGrid(tiles: tiles),
        ],
        if (strongest != null || card.hardware.isNotEmpty)
          const SizedBox(height: 10),
        if (strongest != null)
          ReadoutRow(
              key: const ValueKey('network-summary-strongest'),
              label: 'Strongest',
              value: strongest,
              trailing: card.mapId == null || strongestNode == null
                  ? null
                  : Icon(Icons.filter_alt_outlined,
                      size: 20,
                      color: c.silkscreen,
                      semanticLabel: 'Show only this node'),
              onTap: card.mapId == null || strongestNode == null
                  ? null
                  : () => filterNetworkMapOn(
                      context, ref, card.mapId!, strongestNode, card.report)),
        if (card.hardware.isNotEmpty)
          ReadoutRow(label: 'Hardware', value: card.hardware.join(', ')),
      ],
    );
  }
}

/// How [story] names [node] (null when the story doesn't list it).
String? _storyName(NetworkStory story, int node) =>
    story.facts.nodes.where((n) => n.nodeNum == node).firstOrNull?.name;

/// Nodes per mile/km is shown from this much route (m).
const _rateRouteM = 1000.0;

String _timeValue(Duration d) {
  final mins = (d.inSeconds / 60).round();
  return mins >= 60 ? '${mins ~/ 60} h ${mins % 60} min' : '$mins';
}

String _rate(int nodes, NetworkStoryFacts f) {
  final r = nodes / (f.routeM / (f.miles ? metresPerMile : 1000));
  return r < 10 ? r.toStringAsFixed(1) : '${r.round()}';
}

/// The three groups of the node list.
class _NodeGroups extends StatelessWidget {
  const _NodeGroups({required this.story});
  final NetworkStory story;

  @override
  Widget build(BuildContext context) {
    final two = story.facts.twoMeshes;
    final miles = story.facts.miles;
    final groups = [
      if (story.direct.isNotEmpty)
        _NodeGroup(
          id: 'direct',
          title: 'Direct',
          note: 'Heard straight from the node, with its name',
          rows: [for (final n in story.direct) _rowOf(n, two, miles)],
        ),
      if (story.viaRelay.isNotEmpty)
        _NodeGroup(
          id: 'via-relay',
          title: 'Via a relay',
          note: 'Passed on to you by another node',
          rows: [for (final n in story.viaRelay) _rowOf(n, two, miles)],
        ),
      if (story.relayOnly.isNotEmpty)
        _NodeGroup(
          id: 'relay-only',
          title: 'Seen only as a relay',
          note: story.relayOnly.length == 1
              ? "Passed others' packets on but never sent its own name: "
                  'not in the count'
              : "Passed others' packets on but never sent their own name: "
                  'not in the count',
          rows: [
            for (final r in story.relayOnly)
              _NodeRow(
                  label: r.label,
                  detail: 'passed on ${r.brought} '
                      '${r.brought == 1 ? 'node' : 'nodes'}',
                  mesh: r.mesh,
                  showMesh: two,
                  hollow: true),
          ],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, g) in groups.indexed) ...[
          if (i > 0) const SizedBox(height: 14),
          g,
        ],
      ],
    );
  }

  static _NodeRow _rowOf(StoryNode n, bool two, bool miles) {
    final band = n.band;
    final String detail;
    if (n.direct) {
      detail = [
        if (band != null) band.label,
        if (n.distanceM != null && n.distanceM! >= 500)
          formatDistance(n.distanceM!, miles: miles),
      ].join(' · ');
    } else if (n.viaName != null) {
      detail = 'via ${n.viaName}';
    } else {
      detail = n.minHops >= 2 ? '${n.minHops} hops' : 'via a relay';
    }
    return _NodeRow(
        label: n.name,
        detail: detail,
        mesh: n.mesh,
        showMesh: two,
        band: n.direct ? band : null);
  }
}

class _NodeGroup extends StatefulWidget {
  const _NodeGroup(
      {required this.id,
      required this.title,
      required this.note,
      required this.rows});
  final String id;
  final String title;
  final String note;
  final List<_NodeRow> rows;

  @override
  State<_NodeGroup> createState() => _NodeGroupState();
}

class _NodeGroupState extends State<_NodeGroup> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final rows = widget.rows;
    final shown = _all || rows.length <= storyGroupPreview + 1
        ? rows
        : rows.take(storyGroupPreview);
    return Column(
      key: ValueKey('network-summary-group-${widget.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text('${widget.title.toUpperCase()} (${rows.length})',
              style: PanelText.legend(context, size: 13)),
        ),
        const SizedBox(height: 2),
        Text(widget.note, style: PanelText.body(context, color: c.silkscreen)),
        const SizedBox(height: 4),
        ...shown,
        if (shown.length < rows.length)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: ValueKey('network-summary-show-all-${widget.id}'),
              style: TextButton.styleFrom(
                  foregroundColor: c.accentInk,
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 4)),
              onPressed: () => setState(() => _all = true),
              child: Text('Show all ${rows.length}',
                  style:
                      PanelText.legend(context, size: 13, color: c.accentInk)),
            ),
          ),
      ],
    );
  }
}

/// One node of a group: its mark (round = Meshtastic, diamond = MeshCore
/// when the map has both; coloured by its best margin when heard
/// directly), its name and one detail (band word and distance, or the
/// relay that brought it).
class _NodeRow extends StatelessWidget {
  const _NodeRow(
      {required this.label,
      required this.detail,
      required this.mesh,
      required this.showMesh,
      this.band,
      this.hollow = false});
  final String label;
  final String detail;
  final RadioProtocol mesh;
  final bool showMesh;
  final MarginBand? band;
  final bool hollow;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final colour = band?.colour ?? c.silkscreen;
    final meshWord = showMesh
        ? (mesh == RadioProtocol.meshcore ? 'MeshCore' : 'Meshtastic')
        : null;
    return Semantics(
      label: [
        label,
        if (meshWord != null) meshWord,
        if (detail.isNotEmpty) detail
      ].join(', '),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CustomPaint(
                painter: _MarkPainter(
                    diamond: showMesh && mesh == RadioProtocol.meshcore,
                    colour: colour,
                    rim: c.edge,
                    hollow: hollow || band == null),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: label,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (detail.isNotEmpty)
                    TextSpan(
                        text: '  $detail',
                        style: TextStyle(color: c.silkscreen)),
                ]),
                style: PanelText.body(context, color: c.legend)
                    .copyWith(fontSize: 15, height: 1.3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small round or diamond mark, the shapes the Survey map draws its two
/// meshes with.
class _MarkPainter extends CustomPainter {
  const _MarkPainter(
      {required this.diamond,
      required this.colour,
      required this.rim,
      required this.hollow});
  final bool diamond;
  final Color colour, rim;
  final bool hollow;

  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;
    final path = diamond
        ? (Path()
          ..moveTo(ctr.dx, ctr.dy - r * 1.12)
          ..lineTo(ctr.dx + r * 1.12, ctr.dy)
          ..lineTo(ctr.dx, ctr.dy + r * 1.12)
          ..lineTo(ctr.dx - r * 1.12, ctr.dy)
          ..close())
        : (Path()..addOval(Rect.fromCircle(center: ctr, radius: r)));
    if (hollow) {
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = colour);
      return;
    }
    canvas.drawPath(path, Paint()..color = colour);
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = rim);
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.diamond != diamond ||
      old.colour != colour ||
      old.rim != rim ||
      old.hollow != hollow;
}

/// The next step, set apart under the paragraph.
class _NextStep extends StatelessWidget {
  const _NextStep({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Container(
      key: const ValueKey('network-summary-next'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border(left: BorderSide(color: c.accent, width: 3)),
        color: c.keyFace,
      ),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
              text: 'NEXT  ',
              style: PanelText.legend(context, size: 12, color: c.accentInk)),
          TextSpan(text: text),
        ]),
        style: PanelText.body(context, color: c.legend)
            .copyWith(fontSize: 15, height: 1.4),
      ),
    );
  }
}

/// What didn't fit in the paragraph: short sentences, never dropped.
class _MoreLines extends StatelessWidget {
  const _MoreLines({required this.lines});
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final style = PanelText.body(context, color: c.body)
        .copyWith(fontSize: 14, height: 1.4);
    return Column(
      key: const ValueKey('network-summary-more'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('ALSO', style: PanelText.legend(context, size: 13)),
        const SizedBox(height: 4),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 8),
                  child: SizedBox(
                      width: 5,
                      height: 5,
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              color: c.silkscreen, shape: BoxShape.circle))),
                ),
                Expanded(child: Text(l, style: style)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Hardware profile names of [sessions], distinct, in order.
List<String> hardwareNames(
        Iterable<Session> sessions, String? Function(Session) nameOf) =>
    {
      for (final s in sessions)
        if (nameOf(s) case final n? when n.isNotEmpty) n
    }.toList();
