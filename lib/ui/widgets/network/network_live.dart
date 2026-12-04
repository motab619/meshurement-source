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
import 'network_links_card.dart';
import 'network_map_layers.dart';
import 'network_providers.dart';
import 'network_summary_card.dart';

/// The network session recording now, or null (Base session or none).
final activeNetworkSessionProvider = Provider<Session?>((ref) {
  final s = ref.watch(activeSessionProvider).valueOrNull;
  return s != null && s.isNetwork ? s : null;
});

/// The Live map's layers during a Survey: the map's cells growing as the
/// drive records (earlier drives faint under it), the route, and the
/// heard nodes, every mesh together on the one map: a Meshtastic cell or
/// node is a round mark, a MeshCore one a diamond, coloured by link
/// margin; a square heard on both meshes has both marks side by side.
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
    final meshOf = {
      for (final e
          in (report?.nodeMeshes ?? const <int, Set<String>>{}).entries)
        e.key: e.value.first,
    };
    final heard = meshOf.keys.toSet();
    return Stack(children: [
      ...networkMapLayers(data,
          options: NetworkLayerOptions(
            report: report,
            density: ref.watch(networkDensityOnProvider) &&
                (report?.densityAvailable ?? false),
            blue: ref.watch(networkDensityBlueProvider),
            filterNode: ref.watch(networkFilterProvider(mapId)),
          )),
      // Where the heard nodes say they are, so you can drive toward one.
      if (heard.isNotEmpty)
        NetworkNodeMarkers(
          heard: heard,
          direct: report?.analysis.paintable.directNodes ?? const {},
          nodes: nodes,
          meshOf: meshOf,
        ),
    ]);
  }
}

/// A tap on the Live map during a Survey: the popover of the square under
/// [at], each mesh heard there under its own heading (its node rows filter
/// the map, Pro). With [zoom] (the camera's) a tap beside a square within
/// a fingertip opens it.
void showNetworkLiveCellAt(
    BuildContext context, WidgetRef ref, int mapId, LatLng at,
    {double? zoom}) {
  final data = ref.read(networkMapDataProvider(mapId)).valueOrNull;
  if (data == null) return;
  showNetworkCellAt(context, data, at,
      toleranceM: zoom == null
          ? 0
          : 22 * NetworkCellDots.metresPerPixel(at.latitude, zoom),
      onNode: (n) => filterNetworkMapOn(context, ref, mapId, n,
          ref.read(networkReportProvider(mapId)).valueOrNull));
}
