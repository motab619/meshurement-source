// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/drift.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/utils/constants.dart';

/// Rows for the live foundation tests.
class Rows {
  Rows(this.db);
  final AppDatabase db;
  final Map<int, int> _local = {};
  var _t = DateTime(2026, 11, 27, 10);

  /// Local id of mesh node [num] (created once, named [name]).
  Future<int> node(int num, {String name = ''}) async =>
      _local[num] ??= await db.upsertNode(nodeId: num, longName: name);

  /// A packet heard in [sessionId] from [from]; [hops] > 0 with [relay]
  /// for a relayed one. Each call is one second after the last.
  Future<int> rx(int sessionId, int from,
      {int hops = 0,
      int? relay,
      double? snr = 5,
      int? rssi = -90,
      String name = '',
      String kind = SourceKind.passive,
      bool mqtt = false,
      DateTime? at}) async {
    _t = at ?? _t.add(const Duration(seconds: 1));
    return db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: sessionId,
      timestamp: _t,
      direction: PacketDirection.rx,
      sourceNodeId: await node(from, name: name),
      rxSnr: Value(snr),
      rxRssi: Value(rssi),
      hopCount: Value(hops),
      relayNode: Value(relay),
      packetType: 'telemetry',
      fromNodeNum: Value(from),
      viaMqtt: Value(mqtt),
      sourceKind: Value(kind),
    ));
  }

  /// A ping reply row from [from] with outcome [status].
  Future<int> ack(int sessionId, int from,
      {String status = AckStatus.received,
      double? snr = 3,
      int? rssi = -100,
      double? uplinkSnr}) async {
    _t = _t.add(const Duration(seconds: 1));
    final tx = await db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: sessionId,
      timestamp: _t,
      direction: PacketDirection.tx,
      sourceNodeId: await node(1),
      packetType: 'ping',
    ));
    final id = await db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: sessionId,
      timestamp: _t,
      direction: PacketDirection.ack,
      sourceNodeId: await node(from),
      rxSnr: Value(snr),
      rxRssi: Value(rssi),
      uplinkSnr: Value(uplinkSnr),
      packetType: 'ack',
      sourceKind: const Value(SourceKind.ack),
    ));
    await db.insertPingCorrelation(PingCorrelationsCompanion.insert(
      txEventId: tx,
      ackEventId: Value(id),
      ackStatus: Value(status),
    ));
    return id;
  }
}
