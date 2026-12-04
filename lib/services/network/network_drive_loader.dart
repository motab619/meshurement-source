// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:isolate';

import '../../data/database/app_database.dart';
import '../../data/database/network_queries.dart';
import 'network_density.dart';
import 'network_grid.dart';
import 'network_links.dart';
import 'network_meshes.dart';
import 'network_stops.dart';
import 'network_summary.dart';
import 'network_types.dart';

/// Turns a network map's rows into [NetworkDrive]s and runs
/// [NetworkMapAnalysis.analyze] on them (`docs/design/network-mode.md`
/// phase 4: summary card, density, tap-to-filter, covered route).

/// A network map's sessions as drives: receptions from [events] (relayed
/// ones included; rows that are not receptions are dropped by
/// [NetReception.fromEvent], and so are our own nodes' packets, [own]),
/// the GPS track from [trackPoints], link-down spans from [linkGaps] (an
/// open gap ends at [now]). Oldest drive first.
List<NetworkDrive> networkDrivesFrom({
  required List<Session> sessions,
  required List<PacketEvent> events,
  List<TrackPoint> trackPoints = const [],
  List<SessionLinkGap> linkGaps = const [],
  Set<int> own = const {},
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final meshOf = {for (final s in sessions) s.id: s.protocol};
  final recs = <int, List<NetReception>>{};
  for (final e in events) {
    final r = NetReception.fromEvent(e, mesh: meshOf[e.sessionId] ?? '');
    if (r == null || own.contains(r.fromNodeNum)) continue;
    (recs[e.sessionId] ??= []).add(r);
  }
  final track = <int, List<TrackFix>>{};
  for (final p in trackPoints) {
    (track[p.sessionId] ??= []).add(TrackFix(
        sessionId: p.sessionId,
        time: p.timestamp,
        lat: p.lat,
        lon: p.lon,
        accuracyM: p.accuracyM));
  }
  final gaps = <int, List<TimeSpan>>{};
  for (final g in linkGaps) {
    final end = g.end ?? at;
    if (!end.isAfter(g.start)) continue;
    (gaps[g.sessionId] ??= []).add(TimeSpan(g.start, end));
  }
  final ordered = [...sessions]
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  return [
    for (final s in ordered)
      NetworkDrive(
        sessionId: s.id,
        protocol: s.protocol,
        start: s.startedAt,
        end: s.isActive ? null : s.endedAt,
        track: track[s.id] ?? const [],
        receptions: recs[s.id] ?? const [],
        linkDown: gaps[s.id] ?? const [],
      ),
  ];
}

/// The map's density grid, anchored at its first usable fix (the earliest
/// over every drive), so cells stay put as drives are added. Null when no
/// drive has a usable fix.
NetworkGrid? networkMapGrid(List<NetworkDrive> drives) {
  TrackFix? first;
  for (final d in drives) {
    for (final f in d.track) {
      if (!usableFix(f)) continue;
      if (first == null || f.time.isBefore(first.time)) first = f;
    }
  }
  return first == null ? null : NetworkGrid(first.lat, first.lon);
}

/// What a network map shows from its drives: the analysis of every drive,
/// and the density and filter limited to the drives that may show them
/// (D3: recorded with Pro, or every drive while Pro is on).
class NetworkMapReport {
  final List<NetworkDrive> drives;
  final NetworkMapAnalysis analysis;

  /// Drives whose density and filter may show.
  final Set<int> proSessions;

  /// Density of [proSessions] only (the whole map's when that is every
  /// drive).
  final NetworkDensity density;

  /// Per drive: distinct nodes heard directly, and nodes heard only
  /// through a relay (never directly on that drive).
  final Map<int, ({int direct, int viaRelay})> nodeCounts;

  /// The same over the whole map.
  final ({int direct, int viaRelay}) mapNodeCounts;

  /// The map's links into the mesh (the nodes heard directly), with what
  /// the trace routes said when the caller added them ([withTraces]).
  final List<MeshLink> links;

  /// Relays heard passing packets on but never by name ([unnamedRelays]).
  final List<UnnamedRelay> unnamed;

  /// The node that reached us through the most relays ([bestConnectedNode]).
  final ({int node, int relays})? bestConnected;

  /// Nodes sending with the maximum hop limit, of those known
  /// ([hopLimitUse]).
  final ({int atMax, int known}) hopLimits;

  const NetworkMapReport({
    required this.drives,
    required this.analysis,
    required this.proSessions,
    required this.density,
    required this.nodeCounts,
    required this.mapNodeCounts,
    this.links = const [],
    this.unnamed = const [],
    this.bestConnected,
    this.hopLimits = (atMax: 0, known: 0),
  });

  /// This report with its [links] worked out, [traces] included.
  NetworkMapReport withTraces(Iterable<LinkTrace> traces) => NetworkMapReport(
        drives: drives,
        analysis: analysis,
        proSessions: proSessions,
        density: density,
        nodeCounts: nodeCounts,
        mapNodeCounts: mapNodeCounts,
        links: meshLinks(drives, analysis.paintable, traces: traces),
        unnamed: unnamedRelays(drives, analysis.paintable),
        bestConnected:
            bestConnectedNode(drives, exclude: analysis.paintable.exclude),
        hopLimits: hopLimitUse(drives, exclude: analysis.paintable.exclude),
      );

  NetworkSummary get combined => analysis.combined;
  NetworkSummary? summaryFor(int sessionId) => analysis.perDrive[sessionId];

  /// The map's stops, once per route (a two-node Survey's two drives
  /// share one track: their stops are drawn once).
  List<NetworkStop> get stops => analysis.combined.stops;

  /// The meshes of the map's drives, Meshtastic first.
  List<String> get meshes =>
      orderedMeshes([for (final d in drives) d.protocol]);

  /// The map has drives of more than one mesh (a two-node Survey).
  bool get twoMeshes => meshes.length > 1;

  /// Node → the meshes it was heard on (normally one).
  Map<int, Set<String>> get nodeMeshes => networkNodeMeshes(drives);

  /// Density and filter may show for at least one drive.
  bool get proAvailable => proSessions.isNotEmpty;

  /// The density layer says something on this map: some square holds
  /// [networkDensityMinNodes] nodes or more.
  /// Judged over every drive, so a free user is only offered the Pro
  /// layer where it would show something.
  bool get densityUseful =>
      analysis.density.maxCount >= networkDensityMinNodes;

  /// Density may be drawn: allowed (D3) and worth showing.
  bool get densityAvailable => proAvailable && densityUseful;

  /// Tap-to-filter on [node], limited to [proSessions].
  NetworkNodeFilter filterFor(int node) {
    final f = analysis.filterFor(node);
    if (proSessions.length == drives.length) return f;
    return NetworkNodeFilter(
      node,
      [
        for (final p in f.receptions)
          if (proSessions.contains(p.reception.sessionId)) p
      ],
      density.cellsWith(node),
    );
  }
}

/// Distinct senders heard directly / only through a relay, counted per
/// mesh and added up (two meshes' numbers are never merged).
({int direct, int viaRelay}) _nodeCounts(Iterable<NetReception> recs) {
  final direct = <String, Set<int>>{}, relayed = <String, Set<int>>{};
  for (final r in recs) {
    ((r.direct ? direct : relayed)[r.mesh] ??= {}).add(r.fromNodeNum);
  }
  var d = 0, v = 0;
  for (final m in {...direct.keys, ...relayed.keys}) {
    final dm = direct[m] ?? const <int>{};
    d += dm.length;
    v += (relayed[m] ?? const <int>{}).difference(dm).length;
  }
  return (direct: d, viaRelay: v);
}

/// Node → the meshes it sent on, over [drives].
Map<int, Set<String>> networkNodeMeshes(Iterable<NetworkDrive> drives) {
  final out = <int, Set<String>>{};
  for (final d in drives) {
    for (final r in d.receptions) {
      (out[r.fromNodeNum] ??= {}).add(d.protocol);
    }
  }
  return out;
}

/// The analysis of [drives] (see [NetworkMapReport]). Pure; may run on
/// another isolate ([analyzeNetworkMap]).
NetworkMapReport buildNetworkMapReport(
  List<NetworkDrive> drives, {
  Set<int> exclude = const {},
  bool miles = false,
  Map<int, String> names = const {},
  required Set<int> proSessions,
}) {
  final grid = networkMapGrid(drives);
  final analysis = NetworkMapAnalysis.analyze(drives,
      exclude: exclude, miles: miles, names: names, grid: grid);
  final pro = {
    for (final d in drives)
      if (proSessions.contains(d.sessionId)) d.sessionId
  };
  final density = pro.length == drives.length
      ? analysis.density
      : networkDensity([
          for (final d in drives)
            if (pro.contains(d.sessionId)) d
        ],
          paintable: analysis.paintable,
          stopsBySession: analysis.stopsBySession,
          grid: analysis.density.grid);
  return NetworkMapReport(
    drives: drives,
    analysis: analysis,
    proSessions: pro,
    density: density,
    nodeCounts: {
      for (final d in drives) d.sessionId: _nodeCounts(d.receptions)
    },
    mapNodeCounts: _nodeCounts([for (final d in drives) ...d.receptions]),
  );
}

/// Above this many fixes plus receptions the analysis runs on another
/// isolate. Measured 2026-11-20 (test/network/network_drive_loader_test.dart,
/// M-series Mac, JIT): 4 h of driving at 1 fix/s with a busy mesh (14,400
/// fixes, ~2,000 receptions) takes about 50 ms, so several frames on a
/// phone; under 5,000 items it stays around a frame.
const networkAnalysisIsolateAbove = 5000;

/// [buildNetworkMapReport], on another isolate when the drives are big
/// ([networkAnalysisIsolateAbove]) so the map keeps scrolling.
Future<NetworkMapReport> analyzeNetworkMap(
  List<NetworkDrive> drives, {
  Set<int> exclude = const {},
  bool miles = false,
  Map<int, String> names = const {},
  required Set<int> proSessions,
  bool? offThread,
}) {
  final size =
      drives.fold<int>(0, (n, d) => n + d.track.length + d.receptions.length);
  NetworkMapReport run() => buildNetworkMapReport(drives,
      exclude: exclude, miles: miles, names: names, proSessions: proSessions);
  if (offThread ?? size > networkAnalysisIsolateAbove) {
    return Isolate.run(run);
  }
  return Future.value(run());
}

/// Every link gap of a map's sessions.
extension NetworkDriveQueries on AppDatabase {
  Future<List<SessionLinkGap>> linkGapsForMap(int coverageMapId) async {
    final ids = [
      for (final s in await sessionsOfMapOldestFirst(coverageMapId)) s.id
    ];
    if (ids.isEmpty) return const [];
    return (select(sessionLinkGaps)..where((g) => g.sessionId.isIn(ids))).get();
  }

  /// A network map's drives, read from the database.
  Future<List<NetworkDrive>> loadNetworkDrives(int coverageMapId,
      {Set<int> own = const {}, DateTime? now}) async {
    final sessions = await sessionsOfMapOldestFirst(coverageMapId);
    final events = await networkEventsForMap(coverageMapId);
    final track = await watchTrackPointsForMap(coverageMapId).first;
    final gaps = await linkGapsForMap(coverageMapId);
    return networkDrivesFrom(
        sessions: sessions,
        events: events,
        trackPoints: track,
        linkGaps: gaps,
        own: own,
        now: now);
  }
}
