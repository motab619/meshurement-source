// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// OWNER: package C (living elements).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/database/app_database.dart' show Node;
import '../../providers.dart' show nodesProvider, useMilesProvider;
import '../../services/live/live_alert.dart';
import '../../services/live/live_mode.dart';
import '../../services/live/live_reading.dart';
import '../../services/live/nodes_heard.dart';
import '../../services/units.dart';
import '../panel/panel.dart';
import 'elements/element_providers.dart';
import 'elements/live_words.dart';
import 'elements/logbook_rows.dart';
import 'elements/margin_meter.dart' show meterRampColour;
import 'elements/meter_logic.dart';

/// Last known positions of the nodes in the database, by mesh node number
/// (for the logbook's distance column). Empty while it loads.
final logbookNodePositionsProvider =
    Provider.autoDispose<Map<int, LatLng>>((ref) {
  final nodes = ref.watch(nodesProvider).valueOrNull ?? const <Node>[];
  return {
    for (final n in nodes)
      if (n.lastLat != null && n.lastLon != null)
        n.nodeId: LatLng(n.lastLat!, n.lastLon!),
  };
});

/// The logbook: the recent readings, newest first
/// ([recentReadingsProvider]), like a radio log: time, node, 1st / again,
/// mesh, direct or via relay, margin, distance, telemetry. The newest row
/// is lit for a few seconds. Works for a Link test too (replies and base
/// packets).
class LiveLogbookSheet extends ConsumerWidget {
  const LiveLogbookSheet({super.key});

  /// Open the logbook as a bottom sheet.
  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: PanelColors.of(context).face,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
        builder: (_) => const LiveLogbookSheet(),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readings = ref.watch(recentReadingsProvider);
    final line = ref.watch(liveModeLineProvider);
    final recording = line.recording;
    final nodes = recording ? ref.watch(nodesHeardProvider).valueOrNull : null;
    final quiet = recording ? ref.watch(quietSpellProvider) : null;
    final miles = ref.watch(useMilesProvider);
    final positions = ref.watch(logbookNodePositionsProvider);
    final c = PanelColors.of(context);
    final newest = readings.firstOrNull;
    return DraggableScrollableSheet(
      key: const ValueKey('live-logbook'),
      expand: false,
      initialChildSize: 0.62,
      minChildSize: 0.3,
      maxChildSize: 0.95,
      builder: (context, scroll) => ColoredBox(
        color: c.face,
        child: LiveTicker(
          active: newest != null,
          stopAt: newest?.time.add(logbookHighlightFor),
          builder: (context, now) => CustomScrollView(
            controller: scroll,
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  recording: recording,
                  nodes: nodes,
                  shown: readings.length,
                ),
              ),
              if (readings.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: Text(
                      _emptyLine(recording, quiet, line.startedAt, now, miles),
                      key: const ValueKey('logbook-empty'),
                      style: PanelText.body(context),
                    ),
                  ),
                )
              else
                SliverList.builder(
                  itemCount: readings.length,
                  itemBuilder: (context, i) {
                    final r = readings[i];
                    final row = logbookRowOf(r,
                        distanceM: distanceToNode(r, positions[r.nodeNum]),
                        miles: miles);
                    return _Row(
                      key: ValueKey('logbook-row-${r.key}'),
                      row: row,
                      highlight: i == 0 &&
                          isHighlighted(r, now, window: logbookHighlightFor),
                    );
                  },
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
      ),
    );
  }
}

String _emptyLine(bool recording, QuietSpell? quiet, DateTime? startedAt,
    DateTime now, bool miles) {
  if (!recording) return 'Nothing heard yet.';
  final listening =
      quiet?.at(now) ?? (startedAt == null ? null : now.difference(startedAt));
  if (listening == null) return 'Nothing heard yet.';
  final moved = quiet == null
      ? ''
      : ' · ${formatDistance(quiet.distanceM, miles: miles)}';
  return 'Nothing yet · listening ${clockText(listening)}$moved';
}

class _Header extends StatelessWidget {
  const _Header(
      {required this.recording, required this.nodes, required this.shown});
  final bool recording;
  final NodesHeard? nodes;
  final int shown;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final n = nodes;
    final relayOnly = n?.relayOnly ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: c.hairline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Silkscreen('Logbook'),
          const SizedBox(height: 8),
          if (n != null && !n.isEmpty)
            Text(n.label.toUpperCase(),
                key: const ValueKey('logbook-count'),
                style: PanelText.value(context, size: 18))
          else if (!recording)
            Text('Not recording: the last packets your node heard.',
                key: const ValueKey('logbook-count'),
                style: PanelText.body(context)),
          if (relayOnly > 0) ...[
            const SizedBox(height: 6),
            Text('SEEN ONLY AS A RELAY: $relayOnly',
                key: const ValueKey('logbook-relay-only'),
                style: PanelText.legend(context, size: 13)),
            const SizedBox(height: 2),
            Text(relayOnlyExplainer(relayOnly),
                style: PanelText.body(context, color: c.muted)),
          ],
          if (shown >= liveReadingsKept) ...[
            const SizedBox(height: 6),
            Text('The last $shown readings, newest first.',
                style: PanelText.body(context, color: c.muted)),
          ],
          const SizedBox(height: 8),
          Container(height: 1, color: c.hairline),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.row, required this.highlight});
  final LogbookRow row;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final small = PanelText.silkscreen(context, color: c.silkscreen)
        .copyWith(fontSize: 11, letterSpacing: 1.2);
    final detail = [
      if (row.margin.isNotEmpty) row.margin,
      if (row.path.isNotEmpty) row.path,
      if (row.distance.isNotEmpty) row.distance,
    ].join(' · ');
    return Semantics(
      label: row.spoken,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: still ? Duration.zero : const Duration(milliseconds: 400),
        decoration: BoxDecoration(
          color: highlight
              ? Color.lerp(c.face, c.accent, 0.14)
              : Colors.transparent,
          border: Border(
            left: BorderSide(
                color: highlight ? c.accent : Colors.transparent, width: 3),
            bottom: BorderSide(color: c.hairline.withValues(alpha: 0.5)),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(13, 9, 16, 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(46) + 8,
              child: Text(row.time,
                  style: PanelText.value(context, size: 13, color: c.muted)
                      .copyWith(fontFamily: PanelText.decimalFamily)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(row.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PanelText.legend(context, size: 15)),
                      ),
                      if (row.seen.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(row.seen.toUpperCase(),
                            style: row.seen == '1st'
                                ? small.copyWith(
                                    color: c.accentInk,
                                    fontWeight: FontWeight.w700)
                                : small),
                      ],
                      const SizedBox(width: 8),
                      PanelTag(row.mesh),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (row.marginDb != null) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: meterRampColour(context, row.marginDb!),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(detail,
                            // B612, not Mono: "0.9 mi" not "0. 9 mi".
                            style: PanelText.value(context,
                                    size: 13, color: c.body)
                                .copyWith(
                                    fontWeight: FontWeight.w400,
                                    letterSpacing: 0.3,
                                    fontFamily: PanelText.decimalFamily)),
                      ),
                    ],
                  ),
                  if (row.telemetry.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                        // Keep "80 %" and "35 °C" on one line.
                        row.telemetry
                            .replaceAll(' %', '\u00a0%')
                            .replaceAll(' °', '\u00a0°'),
                        style: PanelText.body(context, color: c.muted)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
