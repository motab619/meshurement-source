// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/drift.dart';

import '../../utils/constants.dart';
import '../radio/radio_types.dart';
import 'app_database.dart';

/// `sessions.mode` (schema v15): how a session was recorded.
class SessionMode {
  SessionMode._();

  /// Our own base node on the private test channel: beacons, pings,
  /// out-of-range alerts. Every session before schema v15.
  static const String base = 'base';

  /// Network Mode: listening to the mesh the mobile is on (any channel, the
  /// public one included), no base (`docs/design/network-mode.md`).
  static const String network = 'network';
}

/// `coverage_maps.kind` (schema v15).
class MapKind {
  MapKind._();

  /// A place with a base node.
  static const String base = 'base';

  /// Network Mode drives: no base, no base location.
  static const String network = 'network';
}

extension SessionModeOf on Session {
  /// A Network Mode session (no base; see [SessionMode.network]).
  bool get isNetwork => mode == SessionMode.network;
}

extension MapKindOf on CoverageMap {
  /// A Network Mode map (no base; see [MapKind.network]).
  bool get isNetwork => kind == MapKind.network;
}

/// Network Mode's reads (schema v15). Base Mode's queries in
/// `app_database.dart` stay as they are; Network Mode reads relayed rows
/// too (`includeRelayed: true`) and decides what paints with
/// `classifyReceptions` (`lib/services/network_paint.dart`).
extension NetworkQueries on AppDatabase {
  /// Keep what a heard node said about itself in a packet of [sessionId].
  Future<void> insertNodeReading(
      int sessionId, int nodeNum, DateTime at, NodeReading r) {
    return into(nodeReadings).insert(NodeReadingsCompanion.insert(
      sessionId: sessionId,
      nodeNum: nodeNum,
      timestamp: at,
      batteryPct: Value(r.batteryPct),
      voltage: Value(r.voltage),
      channelUtilPct: Value(r.channelUtilPct),
      airUtilTxPct: Value(r.airUtilTxPct),
      uptimeSec: Value(r.uptimeSec),
      temperatureC: Value(r.temperatureC),
      humidityPct: Value(r.humidityPct),
      pressureHpa: Value(r.pressureHpa),
      altitudeM: Value(r.altitudeM),
      satellites: Value(r.satellites),
      role: Value(r.role),
    ));
  }

  /// Everything [nodeNum] said about itself on the sessions of
  /// [coverageMapId], oldest first.
  Future<List<NodeReadingRow>> nodeReadingsForMap(
          int coverageMapId, int nodeNum) =>
      _nodeReadingsWhere(sessions.coverageMapId.equals(coverageMapId), nodeNum);

  /// Everything [nodeNum] said about itself on any Survey drive, oldest
  /// first (the all-drives view).
  Future<List<NodeReadingRow>> nodeReadingsForSurveys(int nodeNum) =>
      _nodeReadingsWhere(sessions.mode.equals(SessionMode.network), nodeNum);

  Future<List<NodeReadingRow>> _nodeReadingsWhere(
      Expression<bool> sessionFilter, int nodeNum) {
    final q = select(nodeReadings).join([
      innerJoin(sessions, sessions.id.equalsExp(nodeReadings.sessionId)),
    ])
      ..where(sessionFilter & nodeReadings.nodeNum.equals(nodeNum))
      ..orderBy([OrderingTerm.asc(nodeReadings.timestamp)]);
    return q.map((row) => row.readTable(nodeReadings)).get();
  }

  /// Keep the links in a Neighbor Info [report] heard during [sessionId]
  /// (schema v18), one row per reported neighbour.
  Future<void> insertNeighborReport(
      int sessionId, DateTime at, NeighborReport report) {
    return batch((b) => b.insertAll(neighborReports, [
          for (final n in report.neighbors)
            NeighborReportsCompanion.insert(
              sessionId: sessionId,
              timestamp: at,
              reporterNum: report.reporter,
              neighborNum: n.nodeNum,
              snr: Value(n.snr),
            ),
        ]));
  }

  /// Every Neighbor Info link reported on the sessions of [coverageMapId],
  /// oldest first.
  Stream<List<NeighborReportRow>> watchNeighborReportsForMap(
          int coverageMapId) =>
      _watchNeighborReportsWhere(sessions.coverageMapId.equals(coverageMapId));

  /// Every Neighbor Info link reported on any Survey drive, oldest first.
  Stream<List<NeighborReportRow>> watchSurveyNeighborReports() =>
      _watchNeighborReportsWhere(sessions.mode.equals(SessionMode.network));

  Stream<List<NeighborReportRow>> _watchNeighborReportsWhere(
      Expression<bool> sessionFilter) {
    final q = select(neighborReports).join([
      innerJoin(sessions, sessions.id.equalsExp(neighborReports.sessionId)),
    ])
      ..where(sessionFilter)
      ..orderBy([OrderingTerm.asc(neighborReports.timestamp)]);
    return q.map((row) => row.readTable(neighborReports)).watch();
  }

  /// Every row a network map's sessions recorded that can be a reception
  /// (relayed ones included; misses, log-only rows and trace routes left
  /// out), oldest first.
  Stream<List<PacketEvent>> watchNetworkEventsForMap(int coverageMapId) =>
      watchEventsForMap(coverageMapId, includeRelayed: true);

  /// The same, once.
  Future<List<PacketEvent>> networkEventsForMap(int coverageMapId) =>
      watchNetworkEventsForMap(coverageMapId).first;

  /// `sessions.id` of every Survey drive (Network Mode session), on any
  /// map: the all-drives view's set.
  JoinedSelectStatement<HasResultSet, dynamic> _surveySessionIds() =>
      selectOnly(sessions)
        ..addColumns([sessions.id])
        ..where(sessions.mode.equals(SessionMode.network));

  /// Every Survey drive on every map, oldest first, live.
  Stream<List<Session>> watchSurveySessions() => (select(sessions)
        ..where((s) => s.mode.equals(SessionMode.network))
        ..orderBy([(s) => OrderingTerm.asc(s.startedAt)]))
      .watch();

  /// [watchNetworkEventsForMap] over every Survey drive on every map.
  Stream<List<PacketEvent>> watchSurveyEvents() =>
      watchEventsInSessions(_surveySessionIds(), includeRelayed: true);

  /// Every track point of every Survey drive, oldest first, live.
  Stream<List<TrackPoint>> watchSurveyTrackPoints() =>
      _watchTrackPointsIn(_surveySessionIds());

  /// Local node ids (`nodes.id`) heard only on Network Mode drives: a
  /// stranger's packet in a network session, never a row of a Base Mode
  /// session. Our own radios are never in it (they are never stored as a
  /// packet's sender in a network session, or they also show up in Base
  /// Mode sessions); callers drop known roles on top.
  Stream<Set<int>> watchDriveOnlyNodeIds() {
    final query = customSelect(
      'SELECT DISTINCT e.source_node_id AS id FROM packet_events e '
      'JOIN sessions s ON s.id = e.session_id '
      "WHERE s.mode = '${SessionMode.network}' "
      'AND e.source_node_id NOT IN (SELECT e2.source_node_id '
      'FROM packet_events e2 JOIN sessions s2 ON s2.id = e2.session_id '
      "WHERE s2.mode != '${SessionMode.network}')",
      readsFrom: {packetEvents, sessions},
    );
    return query
        .watch()
        .map((rows) => {for (final r in rows) r.read<int>('id')});
  }

  /// Sessions of a map, oldest first.
  Future<List<Session>> sessionsOfMapOldestFirst(int coverageMapId) =>
      (select(sessions)
            ..where((s) => s.coverageMapId.equals(coverageMapId))
            ..orderBy([(s) => OrderingTerm.asc(s.startedAt)]))
          .get();

  /// A session's trace route rows (automatic or "Trace route now"),
  /// oldest first, live.
  Stream<List<PacketEvent>> watchNetworkTraceRows(int sessionId) =>
      (select(packetEvents)
            ..where((e) =>
                e.sessionId.equals(sessionId) &
                e.sourceKind.equals(SourceKind.traceroute))
            ..orderBy([(e) => OrderingTerm.asc(e.timestamp)]))
          .watch();

  /// Every trace route row of a network map's sessions, oldest first.
  Future<List<PacketEvent>> networkTraceRowsForMap(int coverageMapId) {
    final sessionIds = selectOnly(sessions)
      ..addColumns([sessions.id])
      ..where(sessions.coverageMapId.equals(coverageMapId));
    return (select(packetEvents)
          ..where((e) =>
              e.sessionId.isInQuery(sessionIds) &
              e.sourceKind.equals(SourceKind.traceroute))
          ..orderBy([(e) => OrderingTerm.asc(e.timestamp)]))
        .get();
  }

  /// The same, once.
  Future<List<PacketEvent>> networkTraceRows(int sessionId) =>
      watchNetworkTraceRows(sessionId).first;

  /// Rename a map.
  Future<void> renameCoverageMap(int id, String name) =>
      (update(coverageMaps)..where((m) => m.id.equals(id)))
          .write(CoverageMapsCompanion(name: Value(name)));

  // ── GPS track and link gaps (schema v15) ──

  Future<int> insertTrackPoint({
    required int sessionId,
    required DateTime at,
    required double lat,
    required double lon,
    double? accuracyM,
  }) =>
      into(trackPoints).insert(TrackPointsCompanion.insert(
        sessionId: sessionId,
        timestamp: at,
        lat: lat,
        lon: lon,
        accuracyM: Value(accuracyM),
      ));

  /// A session's GPS track, oldest first.
  Future<List<TrackPoint>> getTrackPoints(int sessionId) => (select(trackPoints)
        ..where((t) => t.sessionId.equals(sessionId))
        ..orderBy([(t) => OrderingTerm.asc(t.timestamp)]))
      .get();

  /// Every track point of a map's sessions, oldest first, live.
  Stream<List<TrackPoint>> watchTrackPointsForMap(int coverageMapId) =>
      _watchTrackPointsIn(selectOnly(sessions)
        ..addColumns([sessions.id])
        ..where(sessions.coverageMapId.equals(coverageMapId)));

  Stream<List<TrackPoint>> _watchTrackPointsIn(BaseSelectStatement ids) {
    return (select(trackPoints)
          ..where((t) => t.sessionId.isInQuery(ids))
          ..orderBy([(t) => OrderingTerm.asc(t.timestamp)]))
        .watch();
  }

  /// Open a link gap for [sessionId] at [at], unless one is open already.
  Future<void> openLinkGap(int sessionId, DateTime at) => transaction(() async {
        final open = await (select(sessionLinkGaps)
              ..where((g) => g.sessionId.equals(sessionId) & g.end.isNull()))
            .get();
        if (open.isNotEmpty) return;
        await into(sessionLinkGaps).insert(
            SessionLinkGapsCompanion.insert(sessionId: sessionId, start: at));
      });

  /// Close every open link gap of [sessionId] at [at].
  Future<void> closeLinkGaps(int sessionId, DateTime at) =>
      (update(sessionLinkGaps)
            ..where((g) => g.sessionId.equals(sessionId) & g.end.isNull()))
          .write(SessionLinkGapsCompanion(end: Value(at)));

  /// A session's link gaps, oldest first.
  Future<List<SessionLinkGap>> getLinkGaps(int sessionId) =>
      (select(sessionLinkGaps)
            ..where((g) => g.sessionId.equals(sessionId))
            ..orderBy([(g) => OrderingTerm.asc(g.start)]))
          .get();
}
