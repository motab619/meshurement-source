// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../providers.dart';
import '../../../services/live/live_alert.dart' show liveClockProvider;
import '../../../services/live/nodes_heard.dart';
import '../../../services/live/second_node_status.dart';
import '../../../services/rig_math.dart';
import '../../live/details/details_parts.dart';
import '../../live/details/link_test_details.dart' show hhmm;
import '../../panel/panel.dart';
import '../../panel_screens/start/start_kit.dart';
import '../../protocol_text.dart';
import '../radio_stats_readout.dart';
import 'network_providers.dart' show networkReportProvider;
import 'network_summary_card.dart' show hopMixText, routeLengthText;
import 'network_trace_panel.dart';

/// The live details sheet's body while a Survey records, sections 2 to 8
/// (live view 1.1): this drive's totals (the one node count
/// "17 nodes (5 direct)", packets and hop mix, route, Bluetooth link
/// gaps), airtime and channel, the nodes (the second one too), automatic
/// trace routes, every alert, and the folded setup. No last-signal
/// readout and no lamps: those are the Live screen's.
class NetworkRecordingSummary extends ConsumerWidget {
  final Session session;
  const NetworkRecordingSummary({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final maps = ref.watch(coverageMapsProvider).valueOrNull ?? const [];
    final mapName = maps
            .where((m) => m.id == session.coverageMapId)
            .map((m) => m.name)
            .firstOrNull ??
        '';
    final heard = ref.watch(nodesHeardProvider).valueOrNull;
    final second = ref.watch(secondNodeStatusProvider);
    final secondId = second.session?.id;
    final packets =
        (ref.watch(sessionPacketCountProvider(session.id)).valueOrNull ?? 0) +
            (secondId == null
                ? 0
                : ref.watch(sessionPacketCountProvider(secondId)).valueOrNull ??
                    0);
    final report =
        ref.watch(networkReportProvider(session.coverageMapId)).valueOrNull;
    final summary = report?.summaryFor(session.id);
    final gaps =
        ref.watch(sessionLinkGapsProvider(session.id)).valueOrNull ?? const [];
    final now = ref.watch(liveClockProvider)();
    final gapTotal = linkGapsTotal(gaps, now);

    final channel = session.channelName == null
        ? null
        : (session.channelName!.isEmpty
            ? 'Default channel'
            : session.channelName!);
    final rig = RigSpec.decode(session.mobileRigJson);
    final preset = session.loraPreset.isEmpty
        ? null
        : anyPresetDisplayName(session.loraPreset);

    // ── 2. This drive ──
    final nodesTile = StatTile(
      key: const ValueKey('network-recording-heard'),
      tile: ReadoutTile(
        label: 'Nodes heard',
        // Silence is data: "listening", not a bare zero.
        value: heard == null || heard.isEmpty ? 'None yet' : '${heard.total}',
        unit: heard == null || heard.isEmpty
            ? null
            : heard.total == 1
                ? 'node'
                : 'nodes',
      ),
      caption: heard == null || heard.isEmpty
          ? 'listening'
          : '${heard.direct} direct'
              '${heard.relayOnly > 0 ? ' · ${heard.relayOnly} relay only' : ''}',
    );
    final hopMix = summary == null ? null : hopMixText(summary.hopMix);
    final packetsTile = StatTile(
      key: const ValueKey('network-recording-packets'),
      tile: ReadoutTile(
          label: 'Packets', value: packets == 0 ? 'None yet' : '$packets'),
      caption: hopMix ?? (packets == 0 ? 'listening' : 'heard'),
    );
    final routeTile = StatTile(
      key: const ValueKey('network-recording-route'),
      tile: ReadoutTile(
          label: 'Route',
          value: summary == null || summary.routeM <= 0
              ? '—'
              : routeLengthText(summary)),
      caption: summary?.coverage.label ?? 'no route yet',
    );
    final gapsTile = StatTile(
      key: const ValueKey('network-recording-gaps'),
      tile: ReadoutTile(
          label: 'Link gaps', value: gaps.isEmpty ? 'None' : '${gaps.length}'),
      caption: gaps.isEmpty
          ? 'Bluetooth link held'
          : '${gapTotal.inMinutes > 0 ? '${gapTotal.inMinutes} min' : '${gapTotal.inSeconds}s'} '
              'without the node',
    );

    final thisDrive = DetailsSection(
      key: const ValueKey('network-recording'),
      title: 'This drive',
      headerRight: 'Since ${hhmm(session.startedAt)}',
      children: [
        if (session.name.isNotEmpty) ...[
          Text(session.name, style: PanelText.legend(context, size: 15)),
          const SizedBox(height: 10),
        ],
        StatTileGrid(
            columns: 2, tiles: [nodesTile, packetsTile, routeTile, gapsTile]),
        const SizedBox(height: 6),
        PanelDisclosure(
          key: const ValueKey('network-stats-expander'),
          title: 'Stats',
          summary: 'Strongest node',
          children: [NetworkStatsPanel(session: session)],
        ),
      ],
    );

    // ── 6. What the nodes send: requests to nearby nodes (Meshtastic) and
    // nearby repeaters (MeshCore) ──
    final traces = DetailsSection(
      key: const ValueKey('network-trace-section'),
      children: [
        PanelDisclosure(
          key: const ValueKey('network-trace-expander'),
          title: surveySendingTitle(ref, session),
          summary: surveySendingSummary(ref, session),
          children: [NetworkTraceStatus(session: session)],
        ),
      ],
    );

    // ── 8. Setup ──
    final setup = DetailsSection(children: [
      PanelDisclosure(
        key: const ValueKey('network-recording-setup'),
        title: 'Setup',
        summary: [if (mapName.isNotEmpty) mapName, if (preset != null) preset]
            .join(' · '),
        children: [
          for (final line in [
            'Map: $mapName',
            if (channel != null) 'Channel: $channel',
            if (preset != null) 'Range setting: $preset',
            if (rig != null)
              'Mobile hardware: ${rig.name} (${formatGainDb(rig.netGainDb)})',
            'Started: ${hhmm(session.startedAt)}',
          ])
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(line, style: PanelText.body(context)),
            ),
        ],
      ),
    ]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        thisDrive,
        const DetailsSection(
          title: 'Airtime and channel',
          children: [AirtimeChannelTiles()],
        ),
        LiveNodesSection(session: session),
        traces,
        setup,
      ],
    );
  }
}
