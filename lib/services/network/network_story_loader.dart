// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../../data/database/app_database.dart';
import '../../data/database/network_queries.dart';
import '../live/live_mode.dart' show nodeIdentityLabel, protocolOfName;
import 'network_drive_loader.dart';
import 'network_story.dart';

/// Reads what the written summary needs from a Survey map (read-only; no
/// schema change): its sessions (every mesh), receptions, track, link
/// gaps, the heard nodes' names and reported positions, their
/// `node_readings` and the trace routes sent.
extension NetworkStoryQueries on AppDatabase {
  /// The facts of map [mapId], or of its session [sessionId] alone.
  /// [own]: our own nodes (never counted). [miles]: the Units setting.
  Future<NetworkStoryFacts> networkStoryFacts(int mapId,
      {int? sessionId,
      Set<int> own = const {},
      required bool miles,
      DateTime? now}) async {
    final sessions = [
      for (final s in await sessionsOfMapOldestFirst(mapId))
        if (sessionId == null || s.id == sessionId) s
    ];
    final ids = {for (final s in sessions) s.id};
    final events = [
      for (final e in await networkEventsForMap(mapId))
        if (ids.contains(e.sessionId)) e
    ];
    final track = [
      for (final p in await watchTrackPointsForMap(mapId).first)
        if (ids.contains(p.sessionId)) p
    ];
    final gaps = [
      for (final g in await linkGapsForMap(mapId))
        if (ids.contains(g.sessionId)) g
    ];
    final drives = networkDrivesFrom(
        sessions: sessions,
        events: events,
        trackPoints: track,
        linkGaps: gaps,
        own: own,
        now: now);

    // Names and reported positions of the senders, named in the mesh
    // they were heard on.
    final meshOf = {for (final s in sessions) s.id: protocolOfName(s.protocol)};
    final heardIn = <int, int>{};
    for (final e in events) {
      final n = e.fromNodeNum;
      if (n != null) heardIn.putIfAbsent(n, () => e.sessionId);
    }
    final rows = heardIn.isEmpty
        ? const <Node>[]
        : await (select(nodes)..where((n) => n.nodeId.isIn(heardIn.keys)))
            .get();
    String? text(String? s) => s == null || s.trim().isEmpty ? null : s;
    final info = {
      for (final n in rows)
        n.nodeId: StoryNodeInfo(
          nodeIdentityLabel(
              name: text(n.userLabel) ?? text(n.longName) ?? text(n.shortName),
              nodeNum: n.nodeId,
              protocol: meshOf[heardIn[n.nodeId]]!),
          lat: n.lastLat,
          lon: n.lastLon,
        ),
    };

    final readings = ids.isEmpty
        ? const <NodeReadingRow>[]
        : await (select(nodeReadings)
              ..where((r) => r.sessionId.isIn(ids.toList())))
            .get();
    final neighborLinks = ids.isEmpty
        ? const <NeighborReportRow>[]
        : await (select(neighborReports)
              ..where((r) => r.sessionId.isIn(ids.toList())))
            .get();
    final traces = [
      for (final t in await networkTraceRowsForMap(mapId))
        if (ids.contains(t.sessionId)) t.traceError == null
    ];

    return buildNetworkStoryFacts(
      sessions: [
        for (final s in sessions)
          StorySession(
              id: s.id,
              mesh: protocolOfName(s.protocol),
              presetId: s.loraPreset),
      ],
      drives: drives,
      nodes: info,
      telemetry: [
        for (final r in readings)
          StoryTelemetry(
              nodeNum: r.nodeNum,
              time: r.timestamp,
              temperatureC: r.temperatureC,
              batteryPct: r.batteryPct,
              channelUtilPct: r.channelUtilPct),
      ],
      traces: traces,
      own: own,
      neighborLinks: [
        for (final l in neighborLinks)
          (reporter: l.reporterNum, neighbor: l.neighborNum)
      ],
      miles: miles,
    );
  }
}
