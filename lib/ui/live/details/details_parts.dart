// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/network_queries.dart';
import '../../../data/radio/mesh_radio.dart';
import '../../../providers.dart';
import '../../../services/live/live_alert.dart';
import '../../../services/live/live_mode.dart';
import '../../../services/live/live_reading.dart';
import '../../../services/live/second_node_status.dart';
import '../../panel/panel.dart';
import '../../panel_screens/start/start_kit.dart';
import '../../widgets/session_radios.dart' show radioIdentityLabel;

// Parts of the live details sheet (live view 1.1, package F) shared by the
// Link test and Survey bodies: the section frame, a disclosure that
// remembers whether it was open, the nodes, every alert, and the "Trace
// route now" results.

/// One section of the details sheet: a screwless front-panel surface
/// with a silkscreen header ("THIS SESSION", "AIRTIME AND CHANNEL").
class DetailsSection extends StatelessWidget {
  const DetailsSection({
    super.key,
    this.title,
    this.headerRight,
    this.footer,
    required this.children,
  });

  /// Null = no header strip (a section that is one disclosure).
  final String? title;
  final String? headerRight;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: PanelSurface(
          headerLeft: title,
          headerRight: headerRight,
          footer: footer,
          screws: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final c in children) gutter(c)],
          ),
        ),
      );
}

/// A folded section like [PanelDisclosure] whose open state is kept in
/// [prefKey] (so "Signal" stays open, or shut, from one look to the next).
/// [defaultOpen] applies until the user taps it once.
class RememberedDisclosure extends ConsumerStatefulWidget {
  const RememberedDisclosure({
    super.key,
    required this.prefKey,
    required this.title,
    this.summary,
    this.defaultOpen = false,
    this.openNow = false,
    required this.children,
  });

  final String prefKey;
  final String title;
  final String? summary;
  final bool defaultOpen;

  /// Open now whatever was remembered, without remembering it (the
  /// details opened at this section).
  final bool openNow;
  final List<Widget> children;

  @override
  ConsumerState<RememberedDisclosure> createState() =>
      _RememberedDisclosureState();
}

class _RememberedDisclosureState extends ConsumerState<RememberedDisclosure> {
  late bool _open = widget.openNow ||
      (ref.read(sharedPreferencesProvider).getBool(widget.prefKey) ??
          widget.defaultOpen);

  void _toggle() {
    setState(() => _open = !_open);
    ref.read(sharedPreferencesProvider).setBool(widget.prefKey, _open);
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: _toggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.title.toUpperCase(),
                            style: PanelText.silkscreen(context)
                                .copyWith(color: c.body)),
                        if (widget.summary case final s?
                            when s.isNotEmpty && !_open)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(s,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: PanelText.body(context, color: c.muted)
                                    .copyWith(fontSize: 12)),
                          ),
                      ],
                    ),
                  ),
                  Icon(_open ? Icons.expand_less : Icons.expand_more,
                      color: c.silkscreen, size: 22),
                ],
              ),
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: widget.children,
            ),
          ),
      ],
    );
  }
}

/// One "LABEL  value" fact row (setup facts, node facts).
class DetailsFact extends StatelessWidget {
  const DetailsFact(this.label, this.value,
      {super.key, this.color, this.labelWidth = 84});

  final String label;
  final String value;
  final Color? color;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(labelWidth),
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(label.toUpperCase(),
                    style: PanelText.silkscreen(context, color: c.silkscreen)
                        .copyWith(fontSize: 10.5, letterSpacing: 1.4)),
              ),
            ),
            Expanded(
              child: Text(value,
                  style: PanelText.forNumber(
                      PanelText.body(context, color: color), value)),
            ),
          ],
        ),
      ),
    );
  }
}

/// "0:12 ago", "3 min ago", "1 h 4 min ago".
String agoLabel(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  if (s < 60) return '${s}s ago';
  if (s < 3600) return '${s ~/ 60} min ago';
  return '${s ~/ 3600} h ${(s ~/ 60) % 60} min ago';
}

/// The Bluetooth link of one of our nodes, in words.
String linkWords(RadioConnectionState s) => switch (s) {
      RadioConnectionState.ready => 'Connected',
      RadioConnectionState.connecting => 'Connecting…',
      RadioConnectionState.pairing => 'Waiting for the Bluetooth PIN',
      RadioConnectionState.configuring => 'Downloading its settings…',
      RadioConnectionState.reconnecting => 'Link lost, reconnecting…',
      RadioConnectionState.disconnected => 'Not connected',
    };

// ─── Nodes ─────────────────────────────────────────────

/// Section 5: each of the phone's nodes (main, second) with its mesh,
/// name and id, Bluetooth link, range setting, channel, frequency,
/// battery and when it last delivered a packet; in a Link test also the
/// base node and the two TX powers ([session]'s stored settings).
class LiveNodesSection extends ConsumerStatefulWidget {
  const LiveNodesSection({super.key, this.session, this.baseNodeNum});

  /// The recording session (Link test: its base TX / mobile TX).
  final Session? session;

  /// Link test: the session's base node.
  final int? baseNodeNum;

  @override
  ConsumerState<LiveNodesSection> createState() => _LiveNodesSectionState();
}

class _LiveNodesSectionState extends ConsumerState<LiveNodesSection> {
  // Its own ticker for "last heard … ago" (cancelled with the widget;
  // the shared tick provider's periodic stream outlived the widget tree
  // in widget tests).
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final line = ref.watch(liveModeLineProvider);
    final radio = ref.watch(meshRadioProvider);
    final second = ref.watch(secondNodeStatusProvider);
    final readings = ref.watch(recentReadingsProvider);
    final now = ref.watch(liveClockProvider)();
    final c = PanelColors.of(context);
    final linkTest = line.mode == StartMode.linkTest;

    List<Widget> nodeRows(LiveNodeLine n) {
      final r = n.slot == LiveNodeSlot.main ? radio : second.radio;
      final battery = r?.lastBattery?.label;
      final last = readings.where((x) => x.heardBy == n.slot).firstOrNull;
      final role = n.slot == LiveNodeSlot.main
          ? (linkTest ? 'Mobile node' : 'Main node')
          : 'Second node';
      return [
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Lamp(
                label: role,
                on: true,
                // Quiet when normal: green connected, amber otherwise.
                color: n.ready ? c.ok : c.fix,
                semanticValue: linkWords(n.link),
              ),
              PanelTag(n.meshTag),
            ],
          ),
        ),
        DetailsFact(
            'Name',
            [
              if (n.identity.isNotEmpty) n.identity,
              if (n.nodeNum != null &&
                  shortIdFor(n.nodeNum!, n.protocol) != n.identity)
                shortIdFor(n.nodeNum!, n.protocol),
            ].join(' · ')),
        DetailsFact('Bluetooth', linkWords(n.link),
            color: n.ready ? null : c.fix),
        if (n.rangeSetting != null) DetailsFact('Range', n.rangeSetting!),
        if (n.channelName.isNotEmpty || n.channelKind != null)
          DetailsFact(
              'Channel',
              [
                if (n.channelName.isNotEmpty)
                  n.channelName
                else if (n.onPublicChannel == true)
                  'Default channel',
                if (n.onPublicChannel != null)
                  n.onPublicChannel! ? 'public' : 'private',
              ].join(' · ')),
        if (n.frequencyLabel != null)
          DetailsFact('Frequency', '${n.frequencyLabel} MHz'),
        if (battery != null) DetailsFact('Battery', battery),
        // With one node the living element already says this; with two
        // it is per node, which the Live screen doesn't show.
        if (line.second != null)
          DetailsFact(
              'Last heard',
              last == null
                  ? 'Nothing yet this session'
                  : '${agoLabel(now.difference(last.time))} · '
                      '${last.nodeLabel.isEmpty ? 'a node' : last.nodeLabel}'),
        // The second node can be let go here too, also after the main node
        // was disconnected first (Andy 2026-11-30: no way to do it then).
        if (n.slot != LiveNodeSlot.main && widget.session == null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: PanelButton(
              key: const ValueKey('details-second-disconnect'),
              label: 'Disconnect second node',
              color: c.body,
              onPressed: () => ref.read(secondNodeProvider).disconnect(),
            ),
          ),
      ];
    }

    final s = widget.session;
    final base = widget.baseNodeNum;
    final nodes = ref.watch(nodesProvider).valueOrNull ?? const <Node>[];
    final txLine = s == null || !linkTest
        ? ''
        : [
            if (txPowerLabel(s.baseTxPowerDbm) case final b?) 'Base TX $b',
            if (txPowerLabel(s.txPowerDbm) case final m?) 'Mobile TX $m',
          ].join(' · ');

    return DetailsSection(
      key: const ValueKey('details-nodes'),
      title: 'Nodes',
      children: [
        if (line.nodes.isEmpty)
          PanelLine('No node connected.', color: c.fix)
        else
          for (final n in line.nodes)
            KeyedSubtree(
              key: ValueKey('details-node-${n.slot.name}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: nodeRows(n),
              ),
            ),
        if (linkTest && base != null) ...[
          const SizedBox(height: 8),
          KeyedSubtree(
            key: const ValueKey('details-node-base'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 6, bottom: 2),
                  child: Silkscreen('Base node', hairline: false),
                ),
                DetailsFact(
                    'Name',
                    radioIdentityLabel(base,
                        dbNode:
                            nodes.where((n) => n.nodeId == base).firstOrNull,
                        live: radio.nodes[base])),
              ],
            ),
          ),
        ],
        if (txLine.isNotEmpty)
          DetailsFact('TX power', txLine, key: const ValueKey('details-tx')),
      ],
    );
  }
}

// ─── Trace route now (Link test) ───────────────────────

/// "Trace route now" results of a Link test, newest first; nothing when
/// none was sent.
class TraceRouteNowList extends ConsumerWidget {
  const TraceRouteNowList({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(sessionTraceRowsProvider(session.id)).valueOrNull ??
        const <PacketEvent>[];
    if (rows.isEmpty) return const SizedBox.shrink();
    final c = PanelColors.of(context);
    String hm(DateTime t) {
      final l = t.toLocal();
      return '${l.hour.toString().padLeft(2, '0')}:'
          '${l.minute.toString().padLeft(2, '0')}';
    }

    final answered = rows.where((r) => r.traceError == null).length;
    return DetailsSection(
      key: const ValueKey('details-trace-now'),
      title: 'Trace routes',
      headerRight: '${rows.length} sent · $answered answered',
      children: [
        for (final r in rows.reversed.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              [
                hm(r.timestamp),
                if (r.traceError != null)
                  'no answer (${r.traceError})'
                else ...[
                  if (r.routeOut case final o? when o.isNotEmpty) 'Out: $o',
                  if (r.routeBack case final b? when b.isNotEmpty) 'Back: $b',
                ],
              ].join('\n'),
              style: PanelText.body(context,
                  color: r.traceError == null ? null : c.muted),
            ),
          ),
      ],
    );
  }
}

/// A session's trace route rows, live, oldest first. Not autoDispose,
/// like `sessionPingsProvider` (a drift watch cancelled from the
/// widget-test zone hangs `db.close`).
final sessionTraceRowsProvider = StreamProvider.family<List<PacketEvent>, int>(
    (ref, sessionId) =>
        ref.watch(databaseProvider).watchNetworkTraceRows(sessionId));

// ─── Link gaps (Survey) ────────────────────────────────

/// A session's Bluetooth link gaps, live (oldest first). Not autoDispose
/// (see [sessionTraceRowsProvider]).
final sessionLinkGapsProvider =
    StreamProvider.family<List<SessionLinkGap>, int>((ref, sessionId) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.sessionLinkGaps)
        ..where((g) => g.sessionId.equals(sessionId))
        ..orderBy([(g) => OrderingTerm.asc(g.start)]))
      .watch();
});

/// Gaps' total length at [now] (an open gap counts up to now).
Duration linkGapsTotal(Iterable<SessionLinkGap> gaps, DateTime now) {
  var total = Duration.zero;
  for (final g in gaps) {
    final d = (g.end ?? now).difference(g.start);
    if (!d.isNegative) total += d;
  }
  return total;
}
