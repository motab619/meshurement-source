// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// A walker's session for the base log merge tests: a map, a session and
// its pings with their outcomes.

import 'package:drift/drift.dart' show Value;
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/utils/constants.dart';

const walkerNode = 0xA1B2C311;
const baseNode = 0x20;

/// One ping to seed: minutes after the session start, its seq or packet
/// id, and how it ended.
class SeedPing {
  final int minute;
  final int? seq;
  final int? packetId;
  final String status;
  const SeedPing(this.minute, this.status, {this.seq, this.packetId});
}

/// Returns (map id, session id, tx event ids by minute).
Future<(int, int, Map<int, int>)> seedWalker(
  AppDatabase db, {
  required DateTime start,
  required Duration length,
  required List<SeedPing> pings,
  int? runId = 0xbeef,
  String protocol = 'meshtastic',
}) async {
  final mapId = await db
      .into(db.coverageMaps)
      .insert(CoverageMapsCompanion.insert(name: 'Park', createdAt: start));
  final me = await db.upsertNode(nodeId: walkerNode, longName: 'Mobile');
  final sessionId = await db.into(db.sessions).insert(SessionsCompanion.insert(
        coverageMapId: mapId,
        startedAt: start,
        endedAt: Value(start.add(length)),
        runId: Value(runId),
        probeKind: Value(runId == null ? 'classic' : 'hop'),
        protocol: Value(protocol),
      ));
  final tx = <int, int>{};
  var i = 0;
  for (final p in pings) {
    final id = await db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: sessionId,
      timestamp: start.add(Duration(minutes: p.minute)),
      direction: PacketDirection.tx,
      sourceNodeId: me,
      packetType: PacketType.ping,
      meshPacketId: Value(p.packetId ?? (9000 + i++)),
      fromNodeNum: const Value(walkerNode),
      toNodeNum: const Value(baseNode),
      seq: Value(p.seq),
      rxLat: Value(33.6 + p.minute / 1000),
      rxLon: const Value(-116.2),
    ));
    await db.insertPingCorrelation(PingCorrelationsCompanion.insert(
        txEventId: id, ackStatus: Value(p.status)));
    tx[p.minute] = id;
  }
  return (mapId, sessionId, tx);
}
