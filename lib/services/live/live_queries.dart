// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/drift.dart';

import '../../data/database/app_database.dart';
import '../../utils/constants.dart';

// Read-only queries behind the live view's shared providers
// (`docs/design/live-view-research/build-plan.md`, Step 0). No schema
// change: they read `packet_events`, `nodes`, `node_readings`,
// `ping_correlations` and `sessions` as they are.

/// `source_kind NOT IN (...)` for rows that are not a signal at the phone.
String get _notSamples => SourceKind.notSamples.map((k) => "'$k'").join(', ');

String _ids(Iterable<int> ids) => ids.isEmpty ? '-1' : ids.join(', ');

/// One stored row the live view can turn into a reading: a packet heard
/// (`rx`) or a ping / link check reply (`ack`), with the sender's names,
/// the ping's outcome and what the sender said about itself in the same
/// packet, when it did.
class LiveReadingRow {
  final int id;
  final int sessionId;
  final DateTime timestamp;

  /// `rx` or `ack` ([PacketDirection]).
  final String direction;

  /// Mesh node number of the sender (`from_node_num`, else the `nodes`
  /// row's number).
  final int nodeNum;
  final String longName, shortName;
  final String? userLabel;
  final double? rxSnr, relayRxSnr, uplinkSnr;
  final int? rxRssi, relayRxRssi, uplinkRssi;
  final int hopCount;
  final int? relayNode;
  final String packetType;
  final String sourceKind;
  final double? lat, lon;

  /// `ping_correlations.ack_status` of an `ack` row, null otherwise.
  final String? ackStatus;

  /// From `node_readings` stored with this packet; all null when none.
  final double? temperatureC, humidityPct, pressureHpa, voltage;
  final int? batteryPct;

  const LiveReadingRow({
    required this.id,
    required this.sessionId,
    required this.timestamp,
    required this.direction,
    required this.nodeNum,
    this.longName = '',
    this.shortName = '',
    this.userLabel,
    this.rxSnr,
    this.relayRxSnr,
    this.uplinkSnr,
    this.rxRssi,
    this.relayRxRssi,
    this.uplinkRssi,
    this.hopCount = 0,
    this.relayNode,
    this.packetType = '',
    this.sourceKind = SourceKind.passive,
    this.lat,
    this.lon,
    this.ackStatus,
    this.temperatureC,
    this.humidityPct,
    this.pressureHpa,
    this.voltage,
    this.batteryPct,
  });
}

/// One sender of a recording: the first row it was heard in and whether
/// it was ever heard with 0 hops.
typedef LiveSender = ({
  int sessionId,
  int nodeNum,
  int firstRowId,
  bool direct
});

/// One line of a "nodes heard" summary: a sender (with whether it was ever
/// heard directly) or a relay byte seen on relayed packets, per mesh.
typedef HeardRow = ({String protocol, int? node, bool direct, int? relayByte});

extension LiveQueries on AppDatabase {
  /// The newest [limit] readable rows of [sessionIds], newest first, live.
  /// Relayed rows (hops > 0) only for [relayedIn] (Survey sessions; a Link
  /// test reads direct rows like every Base Mode view). MQTT rows, rows
  /// that are not a signal ([SourceKind.notSamples]) and transmissions
  /// are left out.
  Stream<List<LiveReadingRow>> watchLiveReadingRows(List<int> sessionIds,
      {Set<int> relayedIn = const {}, int limit = 50}) {
    final query = customSelect(
      'SELECT e.id, e.session_id, e.timestamp, e.direction, '
      'COALESCE(e.from_node_num, n.node_id) AS node_num, '
      'n.long_name, n.short_name, n.user_label, '
      'e.rx_snr, e.rx_rssi, e.relay_rx_snr, e.relay_rx_rssi, '
      'e.uplink_snr, e.uplink_rssi, e.hop_count, e.relay_node, '
      'e.packet_type, e.source_kind, e.rx_lat, e.rx_lon, '
      'c.ack_status, r.temperature_c, r.humidity_pct, r.pressure_hpa, '
      'r.voltage, r.battery_pct '
      'FROM (SELECT * FROM packet_events '
      'WHERE session_id IN (${_ids(sessionIds)}) '
      "AND direction IN ('${PacketDirection.rx}', '${PacketDirection.ack}') "
      'AND via_mqtt = 0 '
      'AND source_kind NOT IN ($_notSamples) '
      'AND (hop_count = 0 OR session_id IN (${_ids(relayedIn)})) '
      'ORDER BY timestamp DESC, id DESC LIMIT ?) e '
      'JOIN nodes n ON n.id = e.source_node_id '
      'LEFT JOIN ping_correlations c ON c.ack_event_id = e.id '
      'LEFT JOIN node_readings r ON r.id = (SELECT r2.id FROM node_readings '
      'r2 WHERE r2.node_num = e.from_node_num AND r2.timestamp = e.timestamp '
      'AND r2.session_id = e.session_id LIMIT 1) '
      'ORDER BY e.timestamp DESC, e.id DESC',
      variables: [Variable<int>(limit)],
      readsFrom: {packetEvents, nodes, pingCorrelations, nodeReadings},
    );
    return query.watch().map((rows) => [
          for (final r in rows)
            LiveReadingRow(
              id: r.read<int>('id'),
              sessionId: r.read<int>('session_id'),
              timestamp: r.read<DateTime>('timestamp'),
              direction: r.read<String>('direction'),
              nodeNum: r.read<int>('node_num'),
              longName: r.read<String>('long_name'),
              shortName: r.read<String>('short_name'),
              userLabel: r.readNullable<String>('user_label'),
              rxSnr: r.readNullable<double>('rx_snr'),
              rxRssi: r.readNullable<int>('rx_rssi'),
              relayRxSnr: r.readNullable<double>('relay_rx_snr'),
              relayRxRssi: r.readNullable<int>('relay_rx_rssi'),
              uplinkSnr: r.readNullable<double>('uplink_snr'),
              uplinkRssi: r.readNullable<int>('uplink_rssi'),
              hopCount: r.read<int>('hop_count'),
              relayNode: r.readNullable<int>('relay_node'),
              packetType: r.read<String>('packet_type'),
              sourceKind: r.read<String>('source_kind'),
              lat: r.readNullable<double>('rx_lat'),
              lon: r.readNullable<double>('rx_lon'),
              ackStatus: r.readNullable<String>('ack_status'),
              temperatureC: r.readNullable<double>('temperature_c'),
              humidityPct: r.readNullable<double>('humidity_pct'),
              pressureHpa: r.readNullable<double>('pressure_hpa'),
              voltage: r.readNullable<double>('voltage'),
              batteryPct: r.readNullable<int>('battery_pct'),
            ),
        ]);
  }

  /// Every sender of [sessionIds] (packets received, not MQTT, signal
  /// rows only): the first row it was heard in and whether it was ever
  /// heard directly. Seeds "1st / again" and the relay names.
  Future<List<LiveSender>> liveSenders(List<int> sessionIds) async {
    final rows = await customSelect(
      'SELECT session_id, from_node_num, MIN(id) AS first_id, '
      'MIN(hop_count) AS min_hops FROM packet_events '
      'WHERE session_id IN (${_ids(sessionIds)}) '
      "AND direction = '${PacketDirection.rx}' AND via_mqtt = 0 "
      'AND from_node_num IS NOT NULL '
      'AND source_kind NOT IN ($_notSamples) '
      'GROUP BY session_id, from_node_num',
      readsFrom: {packetEvents},
    ).get();
    return [
      for (final r in rows)
        (
          sessionId: r.read<int>('session_id'),
          nodeNum: r.read<int>('from_node_num'),
          firstRowId: r.read<int>('first_id'),
          direct: r.read<int>('min_hops') == 0,
        ),
    ];
  }

  /// Names of the nodes with mesh numbers [nodeNums] (user label, short,
  /// long), for labelling relays.
  Future<Map<int, ({String longName, String shortName, String? userLabel})>>
      nodeNamesByNum(Iterable<int> nodeNums) async {
    if (nodeNums.isEmpty) return const {};
    final rows = await (select(nodes)
          ..where((n) => n.nodeId.isIn(nodeNums.toList())))
        .get();
    return {
      for (final n in rows)
        n.nodeId: (
          longName: n.longName,
          shortName: n.shortName,
          userLabel: n.userLabel,
        ),
    };
  }

  /// What "nodes heard" counts, live: each sender of the scope (packets
  /// received over the air, not MQTT, signal rows only), per session
  /// protocol, with whether it was ever heard directly; then every relay
  /// byte seen on relayed packets. Scope: [sessionIds], or every session
  /// of [mapId].
  Stream<List<HeardRow>> watchHeardRows({List<int>? sessionIds, int? mapId}) {
    assert((sessionIds == null) != (mapId == null));
    final scope = sessionIds != null
        ? 'e.session_id IN (${_ids(sessionIds)})'
        : 's.coverage_map_id = ?';
    final where = '$scope '
        "AND e.direction = '${PacketDirection.rx}' AND e.via_mqtt = 0 "
        'AND e.from_node_num IS NOT NULL '
        'AND e.source_kind NOT IN ($_notSamples)';
    final query = customSelect(
      'SELECT s.protocol AS protocol, e.from_node_num AS node, '
      'MIN(e.hop_count) AS min_hops, NULL AS relay '
      'FROM packet_events e JOIN sessions s ON s.id = e.session_id '
      'WHERE $where GROUP BY s.protocol, e.from_node_num '
      'UNION ALL '
      'SELECT s.protocol AS protocol, NULL AS node, NULL AS min_hops, '
      'e.relay_node AS relay '
      'FROM packet_events e JOIN sessions s ON s.id = e.session_id '
      'WHERE $where AND e.hop_count > 0 AND e.relay_node IS NOT NULL '
      'GROUP BY s.protocol, e.relay_node',
      variables: [
        if (mapId != null) ...[Variable<int>(mapId), Variable<int>(mapId)],
      ],
      readsFrom: {packetEvents, sessions},
    );
    return query.watch().map((rows) => [
          for (final r in rows)
            (
              protocol: r.read<String>('protocol'),
              node: r.readNullable<int>('node'),
              direct: r.readNullable<int>('min_hops') == 0,
              relayByte: r.readNullable<int>('relay'),
            ),
        ]);
  }
}
