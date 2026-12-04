// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/network_queries.dart';
import '../../../providers.dart';
import '../../../demo/demo_mode.dart';
import '../../../services/network/network_drive_loader.dart';
import '../../../services/network/neighbor_links.dart';
import '../../../services/network/network_links.dart';
import '../../../services/network_map_data.dart';
import '../../../services/radio_roles.dart';
import '../../../utils/user_errors.dart';

/// A network map's cells, tracks and counts, live as its drives record:
/// every mesh of the map together (a two-node Survey's Meshtastic and
/// MeshCore cells on one map, each cell tagged with its mesh).
final networkMapDataProvider = StreamProvider.autoDispose
    .family<NetworkMapData, int>((ref, mapId) => _mapData(ref, mapId, null));

/// One mesh of a map: a map, a report or a share card of that mesh only.
typedef NetworkMesh = ({int mapId, String protocol});

/// [networkReportProvider] for one mesh of the map.
final networkMeshReportProvider = StreamProvider.autoDispose
    .family<NetworkMapReport, NetworkMesh>(
        (ref, mesh) => _report(ref, mesh.mapId, mesh.protocol));

/// The sessions of [only]'s mesh (none when the map has no session of
/// it), or every session when null.
List<Session> _viewSessions(List<Session> all, String? only) => [
      for (final s in all)
        if (only == null || s.protocol == only) s
    ];

Stream<NetworkMapData> _mapData(Ref ref, int mapId, String? only) {
  final db = ref.watch(databaseProvider);
  final active = ref.watch(activeSessionProvider).valueOrNull;
  final own = ref.watch(ownNodeNumsProvider);
  final second = ref.watch(secondNodeProvider).session?.id;
  return db.watchNetworkEventsForMap(mapId).asyncMap((events) async {
    final all = await db.getSessionsForMap(mapId);
    final sessions = _viewSessions(all, only);
    final ids = {for (final s in sessions) s.id};
    final track = await db.watchTrackPointsForMap(mapId).first;
    // The recording drive drawn bright: the main node's, else the second
    // node's (a one-mesh view of the second node's mesh). The drives
    // recorded with it (the other mesh) are bright with it
    // ([NetworkMapData.currentSessionIds]).
    final current = [active?.id, second].whereType<int>().where(ids.contains);
    return buildNetworkMapData(
        [
          for (final e in events)
            if (ids.contains(e.sessionId)) e
        ],
        sessions,
        activeSessionId: current.firstOrNull,
        own: own,
        trackPoints: [
          for (final p in track)
            if (ids.contains(p.sessionId)) p
        ]);
  });
}

/// The protocols a map's sessions were recorded on, Meshtastic first.
List<String> networkProtocolsOf(Iterable<Session> sessions) =>
    ({for (final s in sessions) s.protocol}.toList()..sort()).reversed.toList();

/// The mesh a map's one-mesh outputs (the share card) are about: on a map
/// recorded with two nodes the main node's ([mainProtocol]) when the map
/// has it, else the first; null when the map has one protocol or none.
/// (Until 1.1 the map itself showed one mesh at a time, picked by a
/// switch; it now shows both together.)
String? networkShownProtocol(
    Iterable<Session> sessions, String? chosen, String mainProtocol) {
  final all = networkProtocolsOf(sessions);
  if (all.length < 2) return null;
  if (chosen != null && all.contains(chosen)) return chosen;
  return all.contains(mainProtocol) ? mainProtocol : all.first;
}

/// The report the share card of a map is made from: the whole map on a
/// one-mesh map; on a map recorded with two nodes, the main node's mesh
/// (what the card showed before both meshes shared the map; the card
/// is about one mesh).
final networkShareReportProvider = Provider.autoDispose
    .family<AsyncValue<NetworkMapReport>, int>((ref, mapId) {
  final data = ref.watch(networkMapDataProvider(mapId)).valueOrNull;
  final main = ref.watch(meshRadioProvider).protocol.name;
  final shown =
      data == null ? null : networkShownProtocol(data.sessions, null, main);
  return shown == null
      ? ref.watch(networkReportProvider(mapId))
      : ref.watch(networkMeshReportProvider((mapId: mapId, protocol: shown)));
});

/// Drives of a map whose density and tap-to-filter may show (D3): every
/// drive while Pro is on (demo mode behaves as Pro), else the drives
/// recorded with Pro (`sessions.recorded_with_pro`; never locked after Pro
/// lapses). Drives recorded free never had them.
Set<int> networkProSessions(Iterable<Session> sessions,
        {required bool isPro}) =>
    {
      for (final s in sessions)
        if (isPro || DemoMode.enabled || s.recordedWithPro) s.id
    };

/// Pro is on now (cached entitlement until the stream answers).
final networkIsProProvider = Provider<bool>((ref) =>
    ref.watch(isProProvider).valueOrNull ??
    ref.read(proEntitlementProvider).isPro);

/// A network map's drives analysed (summary, covered route, stops,
/// density, tap-to-filter), every mesh together, live as a drive records: recomputed when rows
/// or track points are added, the newest state only (a burst of packets
/// doesn't queue analyses), off the UI isolate for long drives.
final networkReportProvider = StreamProvider.autoDispose
    .family<NetworkMapReport, int>((ref, mapId) => _report(ref, mapId, null));

Stream<NetworkMapReport> _report(Ref ref, int mapId, String? only) {
  final db = ref.watch(databaseProvider);
  final own = ref.watch(ownNodeNumsProvider);
  final miles = ref.watch(useMilesProvider);
  final isPro = ref.watch(networkIsProProvider);
  final nodes = ref.watch(nodesProvider).valueOrNull ?? const <Node>[];
  final names = {
    for (final n in nodes) n.nodeId: networkNodeLabel(n.nodeId, n)
  };

  final out = StreamController<NetworkMapReport>();
  var busy = false, pending = false;
  Future<void> run() async {
    if (busy) {
      pending = true;
      return;
    }
    busy = true;
    try {
      do {
        pending = false;
        final sessions =
            _viewSessions(await db.sessionsOfMapOldestFirst(mapId), only);
        final ids = {for (final s in sessions) s.id};
        final drives = [
          for (final d in await db.loadNetworkDrives(mapId, own: own))
            if (ids.contains(d.sessionId)) d
        ];
        final report = await analyzeNetworkMap(drives,
            exclude: own,
            miles: miles,
            names: names,
            proSessions: networkProSessions(sessions, isPro: isPro));
        // The report first, as soon as it is ready; the trace routes'
        // verdicts follow when there are any.
        if (!out.isClosed) out.add(report.withTraces(const []));
        final traces = [
          for (final e in await db.networkTraceRowsForMap(mapId))
            if (ids.contains(e.sessionId)) e
        ];
        if (traces.isNotEmpty && !out.isClosed) {
          out.add(report.withTraces([
            for (final e in traces)
              if (e.fromNodeNum != null)
                LinkTrace(
                  node: e.fromNodeNum!,
                  time: e.timestamp,
                  answered: e.traceError == null,
                  // Only a trace that went straight there says how the
                  // node itself heard us.
                  outSnr: (e.snrOutHops ?? '').split(',').length == 1
                      ? e.uplinkSnr
                      : null,
                ),
          ]));
        }
      } while (pending && !out.isClosed);
    } catch (e, st) {
      if (!out.isClosed) out.addError(e, st);
    } finally {
      busy = false;
    }
  }

  final subs = [
    db.watchNetworkEventsForMap(mapId).listen((_) => run()),
    db.watchTrackPointsForMap(mapId).listen((_) => run()),
  ];
  ref.onDispose(() {
    for (final s in subs) {
      s.cancel();
    }
    out.close();
  });
  return out.stream;
}

/// A network map's links into the mesh: the nodes heard directly, what
/// each one relayed to us and what the trace routes to it said.
final networkLinksProvider = Provider.autoDispose.family<List<MeshLink>, int>(
    (ref, mapId) =>
        ref.watch(networkReportProvider(mapId)).valueOrNull?.links ?? const []);

/// Which nodes hear which on a Survey map, from the Meshtastic Neighbor
/// Info reports heard on its drives (empty on most maps: nodes send them
/// over the air only off the default channel, every few hours).
final neighborLinksProvider = StreamProvider.autoDispose
    .family<NeighborLinks, int>((ref, mapId) => ref
        .watch(databaseProvider)
        .watchNeighborReportsForMap(mapId)
        .map(NeighborLinks.fromRows));

/// Signal only / Signal + density (the legend toggle).
final networkDensityOnProvider = StateProvider<bool>((ref) => false);

/// Density drawn as a blue shift instead of saturation (the alternate
/// rendering).
final networkDensityBlueProvider = StateProvider<bool>((ref) => false);

/// The node a network map is filtered on (tap-to-filter), per map.
final networkFilterProvider = StateProvider.family<int?, int>((ref, _) => null);

/// Our own node, which never paints a network map: the connected node and
/// Node Setup's mobile. (The base and relays are nodes of the mesh like any
/// other on a drive: they paint when heard.)
final ownNodeNumsProvider = Provider<Set<int>>((ref) {
  final mobile = ref.watch(radioRolesProvider).nodeOf(RadioRole.mobile);
  final myNum = ref.watch(meshRadioProvider).myNodeId;
  return {
    if (mobile != null) mobile,
    if (myNum != null) myNum,
  };
});

/// Network maps (Network Mode drives), oldest first.
final networkMapsProvider = Provider<List<CoverageMap>>((ref) => [
      for (final m in ref.watch(coverageMapsProvider).valueOrNull ??
          const <CoverageMap>[])
        if (m.isNetwork) m
    ]);

/// Base maps (places with a base node), oldest first.
final baseMapsProvider = Provider<List<CoverageMap>>((ref) => [
      for (final m in ref.watch(coverageMapsProvider).valueOrNull ??
          const <CoverageMap>[])
        if (!m.isNetwork) m
    ]);

/// Local node ids (`nodes.id`) heard only on Network Mode drives, minus
/// our own nodes (Node Setup's base, mobile and relays, every map's base,
/// the connected node): the Nodes list's "Heard on drives".
final driveOnlyNodeIdsProvider = StreamProvider.autoDispose<Set<int>>((ref) {
  final db = ref.watch(databaseProvider);
  final roles = ref.watch(radioRolesProvider);
  final myNum = ref.watch(meshRadioProvider).myNodeId;
  final nodes = ref.watch(nodesProvider).valueOrNull ?? const <Node>[];
  return db.watchDriveOnlyNodeIds().asyncMap((ids) async {
    final mine = <int>{
      ...await db.mapBaseNodeNums(),
      for (final r in RadioRole.values)
        if (roles.nodeOf(r) case final n?) n,
      for (final r in roles.relays) r.nodeNum,
      if (myNum != null) myNum,
    };
    return {
      for (final n in nodes)
        if (ids.contains(n.id) && !mine.contains(n.nodeId)) n.id
    };
  });
});

/// How a node is named in Network Mode rows: the user's label, the short
/// name, the long name, else `!abcd`.
String networkNodeLabel(int nodeNum, Node? node) {
  // The full name first (Andy 2026-11-30: "AYBS" and "!9e8a" say less
  // than "All Your Base Are Belong to San Miguel"); rows ellipsize it.
  for (final n in [node?.userLabel, node?.longName, node?.shortName]) {
    if (n != null && n.isNotEmpty) return n;
  }
  return shortNodeId(nodeNum);
}

/// "just now", "4 min ago", "2 h ago", "3 d ago".
String agoLabel(DateTime at, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(at);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  return '${d.inDays} d ago';
}
