// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// A base log as the logger device records it, for the base log tests.

import 'package:drift/drift.dart' show Value;
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/base_log_queries.dart';

/// A base log as the logger device records it.
Future<int> seedLog(AppDatabase db,
    {String uuid = 'log-1',
    String installId = 'logger-ipad',
    DateTime? start,
    DateTime? end,
    int runId = 0xbeef,
    int walker = 0xA1B2C311,
    List<int> seqs = const [1, 2, 3],
    List<int> packetIds = const []}) async {
  final s = start ?? DateTime.utc(2026, 11, 20, 10);
  final id = await db.createBaseLog(BaseLogsCompanion.insert(
    uuid: uuid,
    startedAt: s,
    endedAt: Value(end ?? s.add(const Duration(hours: 1))),
    installId: installId,
    nodeNum: const Value(0x20),
    nodeName: const Value('MeshTest Base'),
    protocol: const Value('meshtastic'),
    loraPreset: const Value('MEDIUM_FAST'),
    region: const Value('US'),
    txPowerDbm: const Value(1),
    deviceRole: const Value('CLIENT'),
    hopLimit: const Value(3),
    firmware: const Value('2.8.1.abc'),
    hwModel: const Value('WIO_TRACKER_L1'),
    baseLat: const Value(33.68),
    baseLon: const Value(-116.23),
    basePosSource: const Value('device'),
    baseAccuracyM: const Value(6.0),
  ));
  await db.insertBaseLogRows(
    probes: [
      for (final q in seqs)
        BaseLogProbesCompanion.insert(
          logId: id,
          timestamp: s.add(Duration(minutes: q)),
          runId: runId,
          seq: q,
          fromNodeNum: walker,
          hopCount: const Value(1),
          relayNode: const Value(0x3f),
          rxSnr: Value(-3.25 - q),
          rxRssi: const Value(-104),
          processingMs: const Value(4),
          answered: true,
          pongPacketId: Value(500 + q),
        ),
    ],
    packets: [
      for (final p in packetIds)
        BaseLogPacketsCompanion.insert(
          logId: id,
          timestamp: s.add(const Duration(minutes: 5)),
          fromNodeNum: walker,
          toNodeNum: const Value(0x20),
          packetType: 'other',
          channelIndex: const Value(0),
          hopCount: const Value(0),
          hopStart: const Value(1),
          hopLimit: const Value(1),
          rxSnr: const Value(-7.5),
          rxRssi: const Value(-110),
          payloadBytes: const Value(4),
          meshPacketId: Value(p),
          wantAck: const Value(true),
          viaMqtt: const Value(false),
          stranger: const Value(false),
        ),
      BaseLogPacketsCompanion.insert(
        logId: id,
        timestamp: s.add(const Duration(minutes: 6)),
        fromNodeNum: 0x0BADF00D,
        packetType: 'encrypted',
        hopStart: const Value(0),
        stranger: const Value(true),
      ),
    ],
    counters: [
      BaseLogCountersCompanion.insert(
          logId: id,
          timestamp: s,
          uptimeS: const Value(100),
          channelUtilPct: const Value(8.5),
          packetsRx: const Value(1000),
          rxDupe: const Value(10),
          noiseFloorDbm: const Value(-112)),
      BaseLogCountersCompanion.insert(
          logId: id,
          timestamp: s.add(const Duration(minutes: 30)),
          uptimeS: const Value(1900),
          channelUtilPct: const Value(31.25),
          packetsRx: const Value(1100),
          rxDupe: const Value(20),
          noiseFloorDbm: const Value(-108)),
    ],
    minutes: [
      BaseLogMinutesCompanion.insert(
        logId: id,
        minuteStart: s.add(const Duration(minutes: 1)),
        packets: 3,
        typesJson: const Value('{"position":2,"encrypted":1}'),
        distinctSenders: 2,
        strangers: 1,
        hops0: 2,
        hops1: 0,
        hops2: 0,
        hops3: 0,
        hops4Plus: 0,
        hopsUnknown: 1,
        relayedPct: const Value(0.0),
        rxSnrMedian: const Value(4.75),
        channelUtilPct: const Value(12.0),
      ),
    ],
  );
  return id;
}
