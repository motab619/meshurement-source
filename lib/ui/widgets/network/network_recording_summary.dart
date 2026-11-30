// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/radio/mesh_radio.dart';
import '../../../providers.dart';
import '../../../services/rig_math.dart';
import '../../protocol_text.dart';
import '../../theme/app_theme.dart';
import 'network_providers.dart';
import 'network_trace_panel.dart';

/// The session panel while a network drive records: what it listens on,
/// how many nodes it has heard, and the link and GPS problems that matter.
/// No base, beacon or ping lines.
class NetworkRecordingSummary extends ConsumerWidget {
  final Session session;
  const NetworkRecordingSummary({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status = theme.status;
    final dim = theme.colorScheme.onSurfaceVariant;
    final maps = ref.watch(coverageMapsProvider).valueOrNull ?? const [];
    final mapName = maps
            .where((m) => m.id == session.coverageMapId)
            .map((m) => m.name)
            .firstOrNull ??
        '';
    final heard =
        ref.watch(networkNodesHeardProvider(session.id)).valueOrNull ?? 0;
    final linkReady = ref.watch(meshLinkStateProvider).valueOrNull ==
        RadioConnectionState.ready;
    final started = session.startedAt.toLocal();
    final channel = session.channelName == null
        ? null
        : (session.channelName!.isEmpty
            ? 'Default channel'
            : session.channelName!);
    final rig = RigSpec.decode(session.mobileRigJson);

    return Column(
      key: const ValueKey('network-recording'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.fiber_manual_record, color: status.danger, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                session.name.isNotEmpty ? session.name : 'Network drive',
                style: theme.textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '$heard node${heard == 1 ? '' : 's'} heard directly',
          key: const ValueKey('network-recording-heard'),
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        NetworkTraceStatus(session: session),
        if (!linkReady)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Node not connected over Bluetooth: nothing is heard until it '
              'reconnects. The gap is recorded with the drive.',
              style: TextStyle(color: status.warning),
            ),
          ),
        const SizedBox(height: 8),
        Text('Map: $mapName'),
        if (channel != null) Text('Channel: $channel'),
        if (session.loraPreset.isNotEmpty)
          Text('Range setting: ${anyPresetDisplayName(session.loraPreset)}'),
        if (rig != null)
          Text('Mobile hardware: ${rig.name} (${formatGainDb(rig.netGainDb)})'),
        Text('Started: ${started.hour.toString().padLeft(2, '0')}:'
            '${started.minute.toString().padLeft(2, '0')}'),
        // Collapsed like the panel's other sections.
        Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: const ValueKey('network-stats-expander'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            expandedAlignment: Alignment.centerLeft,
            title: Text('Stats', style: theme.textTheme.titleSmall),
            subtitle: Text('Nodes, packets, strongest, trace routes, route',
                style: theme.textTheme.bodySmall?.copyWith(color: dim)),
            children: [NetworkStatsPanel(session: session)],
          ),
        ),
      ],
    );
  }
}
