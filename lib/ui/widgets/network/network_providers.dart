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
import '../../../services/network/network_links.dart';
import '../../../services/network_map_data.dart';
import '../../../services/radio_roles.dart';
import '../../../utils/user_errors.dart';

/// A network map's cells, tracks and counts, live as its drives record.
final networkMapDataProvider =
    StreamProvider.autoDispose.family<NetworkMapData, int>((ref, mapId) {
  final db = ref.watch(databaseProvider);
  final active = ref.watch(activeSessionProvider).valueOrNull;
  final own = ref.watch(ownNodeNumsProvider);
  return db.watchNetworkEventsForMap(mapId).asyncMap((events) async {
    final sessions = await db.getSessionsForMap(mapId);
    final track = await db.watchTrackPointsForMap(mapId).first;
    return buildNetworkMapData(events, sessions,
        activeSessionId: active?.id, own: own, trackPoints: track);
  });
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
/// density, tap-to-filter), live as a drive records: recomputed when rows
/// or track points are added, the newest state only (a burst of packets
/// doesn't queue analyses), off the UI isolate for long drives.
final networkReportProvider =
    StreamProvider.autoDispose.family<NetworkMapReport, int>((ref, mapId) {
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
        final sessions = await db.sessionsOfMapOldestFirst(mapId);
        final drives = await db.loadNetworkDrives(mapId, own: own);
        final report = await analyzeNetworkMap(drives,
            exclude: own,
            miles: miles,
            names: names,
            proSessions: networkProSessions(sessions, isPro: isPro));
        // The report first, as soon as it is ready; the trace routes'
        // verdicts follow when there are any.
        if (!out.isClosed) out.add(report.withTraces(const []));
        final traces = await db.networkTraceRowsForMap(mapId);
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
});

/// A network map's links into the mesh: the nodes heard directly, what
/// each one relayed to us and what the trace routes to it said.
final networkLinksProvider =
    Provider.autoDispose.family<List<MeshLink>, int>((ref, mapId) =>
        ref.watch(networkReportProvider(mapId)).valueOrNull?.links ??
        const []);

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

/// Distinct nodes heard directly in [sessionId], live: "N nodes heard".
final networkNodesHeardProvider =
    StreamProvider.autoDispose.family<int, int>((ref, sessionId) {
  return ref.watch(databaseProvider).watchDirectNodeCount(sessionId);
});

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
  for (final n in [node?.userLabel, node?.shortName, node?.longName]) {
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
