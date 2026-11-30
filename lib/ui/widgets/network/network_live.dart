// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/network_queries.dart';
import '../../../providers.dart';
import '../../../services/network/network_types.dart';
import '../../theme/app_theme.dart';
import 'network_links_card.dart';
import 'network_map_layers.dart';
import 'network_providers.dart';
import 'network_summary_card.dart';

/// The network session recording now, or null (Base session or none).
final activeNetworkSessionProvider = Provider<Session?>((ref) {
  final s = ref.watch(activeSessionProvider).valueOrNull;
  return s != null && s.isNetwork ? s : null;
});

/// The Live map's layers during a network drive: the map's cells growing
/// as the drive records (earlier drives faint under it) and the tracks.
/// Goes in `FlutterMap.children`.
class NetworkLiveLayers extends ConsumerWidget {
  final int mapId;
  const NetworkLiveLayers({super.key, required this.mapId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(networkMapDataProvider(mapId)).valueOrNull;
    if (data == null) return const SizedBox.shrink();
    final report = ref.watch(networkReportProvider(mapId)).valueOrNull;
    final nodes = {
      for (final n in ref.watch(nodesProvider).valueOrNull ?? const <Node>[])
        n.nodeId: n
    };
    final heard = <int>{
      for (final d in report?.drives ?? const <NetworkDrive>[])
        for (final r in d.receptions) r.fromNodeNum,
    };
    return Stack(children: [
      ...networkMapLayers(data,
          options: NetworkLayerOptions(
            report: report,
            density: ref.watch(networkDensityOnProvider) &&
                (report?.proAvailable ?? false),
            blue: ref.watch(networkDensityBlueProvider),
            filterNode: ref.watch(networkFilterProvider(mapId)),
          )),
      // Where the heard nodes say they are, so you can drive toward one.
      if (heard.isNotEmpty)
        NetworkNodeMarkers(
          heard: heard,
          direct: report?.analysis.paintable.directNodes ?? const {},
          nodes: nodes,
        ),
    ]);
  }
}

/// A tap on the Live map during a network drive: the cell's popover (its
/// node rows filter the map, Pro).
void showNetworkLiveCellAt(
    BuildContext context, WidgetRef ref, int mapId, LatLng at) {
  final data = ref.read(networkMapDataProvider(mapId)).valueOrNull;
  if (data == null) return;
  showNetworkCellAt(context, data, at,
      onNode: (n) => filterNetworkMapOn(context, ref, mapId, n,
          ref.read(networkReportProvider(mapId)).valueOrNull));
}

/// The Live map's Network controls under the "N nodes heard" readout:
/// Signal only / Signal + density (Pro) and the filter chip.
class NetworkLiveControls extends ConsumerWidget {
  final int mapId;
  const NetworkLiveControls({super.key, required this.mapId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(networkReportProvider(mapId)).valueOrNull;
    final density =
        ref.watch(networkDensityOnProvider) && (report?.proAvailable ?? false);
    final filter = ref.watch(networkFilterProvider(mapId));
    final nodes = {
      for (final n in ref.watch(nodesProvider).valueOrNull ?? const <Node>[])
        n.nodeId: n
    };
    final chrome = Theme.of(context).mapChrome;
    return Column(
      key: const ValueKey('network-live-controls'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: chrome.panel,
          child: NetworkDensityToggle(
            density: density,
            locked: !(report?.proAvailable ?? false),
            onChanged: (on) => setNetworkDensity(context, ref, report, on),
          ),
        ),
        if (filter != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: NetworkFilterChip(
              label: networkNodeLabel(filter, nodes[filter]),
              onClear: () =>
                  ref.read(networkFilterProvider(mapId).notifier).state = null,
            ),
          ),
      ],
    );
  }
}

/// "12 nodes heard": the Live map's readout during a network drive, in
/// place of the base status and signal readout.
class NetworkNodesHeardReadout extends ConsumerWidget {
  final Session session;
  const NetworkNodesHeardReadout({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(networkNodesHeardProvider(session.id)).valueOrNull ?? 0;
    final theme = Theme.of(context);
    final chrome = theme.mapChrome;
    return Container(
      key: const ValueKey('network-nodes-heard'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: chrome.panel,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hub, size: 16, color: chrome.onOverlay),
          const SizedBox(width: 6),
          Text(
            '$n node${n == 1 ? '' : 's'} heard',
            style:
                theme.textTheme.titleSmall?.copyWith(color: chrome.onOverlay),
          ),
        ],
      ),
    );
  }
}
