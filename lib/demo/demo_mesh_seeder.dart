// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:latlong2/latlong.dart';

import '../data/database/app_database.dart';
import '../data/database/base_log_queries.dart';
import '../data/database/network_queries.dart';
import '../data/radio/meshtastic/meshtastic_presets.dart';
import '../services/active_probe_service.dart';
import '../data/radio/mesh_radio.dart';
import '../services/airtime_model.dart';
import '../services/rig_math.dart';
import 'demo_link_model.dart' show gauss;
import '../utils/constants.dart';
import 'cove_data.dart';
import 'demo_network_drive.dart';
import 'demo_relay_story.dart';
import 'demo_walk.dart';

/// What [DemoMeshSeeder.run] made (database ids).
class DemoMeshIds {
  final int relayMapId;

  /// Sessions (a) no relay, (b) Solar on the ridge, (c) Solar moved.
  final int noRelay, relayRidge, relayMoved;
  final int? baseLogId;
  final int networkMapId;
  final int drive1, drive2;

  const DemoMeshIds({
    required this.relayMapId,
    required this.noRelay,
    required this.relayRidge,
    required this.relayMoved,
    required this.baseLogId,
    required this.networkMapId,
    required this.drive1,
    required this.drive2,
  });
}

/// The demo's test mesh and Network Mode data (demo mode only), seeded
/// only for the screens that show them so the default demo stays as it
/// was (`demo_mesh_screens.dart`). The data come from the models in
/// `demo_relay_story.dart` and `demo_network_drive.dart`.
class DemoMeshSeeder {
  DemoMeshSeeder._();

  static const relayMapName = 'La Quinta Cove – test mesh';
  static const networkMapName = 'Cove drive';

  /// Hop probe run ids of sessions (a), (b), (c).
  static const runIds = [0x5eed0a01, 0x5eed0b02, 0x5eed0c03];

  /// Our node (the phone's) and the base, as `DemoSeeder` numbers them.
  static Future<DemoMeshIds> run({
    required AppDatabase db,
    required int mobileNodeNum,
    required int baseNodeNum,
    DateTime? now,
    bool importedBaseLog = true,
    bool networkLive = false,
    bool bothMeshes = false,
  }) async {
    final t = now ?? DateTime.now();
    final self = (await db.getNodeByMeshId(mobileNodeNum))!.id;
    final baseRow = (await db.getNodeByMeshId(baseNodeNum))!.id;
    final solarRow = await db.upsertNode(
        nodeId: demoSolarNodeNum,
        longName: 'Solar',
        shortName: 'SOLR',
        hwModel: 'RAK4631');
    await db.updateNodePosition(
        demoSolarNodeNum, demoSolarMoved.latitude, demoSolarMoved.longitude);

    // ── Relay story: three hop sessions on one map ──
    const base = LatLng(coveBaseLat, coveBaseLon);
    final mapId = await db.createCoverageMap(
      name: relayMapName,
      baseNodeId: baseRow,
      baseLat: base.latitude,
      baseLon: base.longitude,
      description: 'Base logger at the trailhead, relay node "Solar" on the '
          'east ridge',
    );
    const rows = coveDriveStubby;
    final startA = t.subtract(const Duration(days: 1, hours: 4));
    final startB = startA.add(const Duration(hours: 1));
    final startC = t.subtract(const Duration(hours: 5));
    final stories = [
      buildRelayStory(rows: rows, base: base, seed: 101),
      buildRelayStory(
          rows: rows, base: base, relay: demoSolarRidge, seed: 202, fresh: true),
      buildRelayStory(
          rows: rows, base: base, relay: demoSolarMoved, seed: 303, fresh: true),
    ];
    const names = [
      'Cove drive, no relay',
      'Cove drive, Solar on the ridge',
      'Cove drive, Solar moved north',
    ];
    final starts = [startA, startB, startC];
    const relays = [null, demoSolarRidge, demoSolarMoved];
    // The demo's hardware profiles (DemoSeeder made them), when there.
    final rigs = await db.select(db.rigProfiles).get();
    final mobileRig = rigs.where((r) => r.name == 'Stock stubby').firstOrNull;
    final baseRig = rigs.where((r) => r.role == rigRoleBase).firstOrNull;
    final ids = <int>[];
    for (var i = 0; i < 3; i++) {
      final sid = await db.createSession(
        coverageMapId: mapId,
        name: names[i],
        baseNodeId: baseRow,
        mobileRigId: mobileRig?.id,
        baseRigId: baseRig?.id,
        mobileRigJson:
            mobileRig == null ? null : RigSpec.fromProfile(mobileRig).encode(),
        baseRigJson:
            baseRig == null ? null : RigSpec.fromProfile(baseRig).encode(),
        hwAntenna: 'Stock stubby',
        hwNodeModel: 'T-Echo',
        pingIntervalSec: 15,
        loraPreset: 'MEDIUM_FAST',
        packetAirtimeMs:
            AirtimeModel.pingAirtimeMs(MeshtasticPresets.mediumFast),
        beaconKind: BeaconKind.telemetry.dbValue,
        beaconIntervalSec: 60,
        runId: runIds[i],
        probeKind: 'hop',
        lostWindowSec:
            ActiveProbeService.pingTimeoutSecFor(RadioProtocol.meshtastic, 15),
      );
      await db.transaction(() async {
        await _insertBeacons(db, sid, rows, starts[i], self, baseRow,
            math.Random(17 + i),
            fading: i > 0);
        await _insertProbes(db, sid, stories[i], starts[i],
            self: self,
            baseRow: baseRow,
            solarRow: solarRow,
            mobileNodeNum: mobileNodeNum,
            baseNodeNum: baseNodeNum);
      });
      final relay = relays[i];
      if (relay != null) {
        await db.recordSessionRelays([
          SessionRelaysCompanion.insert(
            sessionId: sid,
            nodeNum: demoSolarNodeNum,
            name: const Value('Solar'),
            lat: Value(relay.latitude),
            lon: Value(relay.longitude),
            positionSource: const Value('node_gps'),
            positionAt: Value(starts[i].add(const Duration(minutes: 2))),
            firstHeardAt: Value(starts[i].add(const Duration(seconds: 25))),
          ),
        ]);
      }
      await _finish(db, sid, starts[i], rows.last.t);
      ids.add(sid);
    }

    int? logId;
    if (importedBaseLog) {
      logId = await _seedBaseLog(
        db,
        from: startA.subtract(const Duration(minutes: 12)),
        to: startB.add(Duration(seconds: rows.last.t + 8 * 60)),
        sessions: [
          (start: startA, probes: stories[0], runId: runIds[0], relay: false),
          (start: startB, probes: stories[1], runId: runIds[1], relay: true),
        ],
        mobileNodeNum: mobileNodeNum,
        baseNodeNum: baseNodeNum,
        importedAt: startB.add(const Duration(hours: 2)),
      );
    }

    // ── Network Mode: two drives on the same streets ──
    final netMap =
        await db.createCoverageMap(name: networkMapName, kind: MapKind.network);
    final nodeRows = <int, int>{};
    for (final n in demoMeshNodes) {
      nodeRows[n.num] = await db.upsertNode(
          nodeId: n.num,
          longName: n.longName,
          shortName: n.shortName,
          hwModel: n.hw);
    }
    final d1 = buildNetworkDrive(
      rows: coveDriveStubby,
      seed: 5,
      carGainDbi: 2.0,
      carLossDb: 13.0,
      stops: const [(atRouteSec: 640, sec: 240), (atRouteSec: 1500, sec: 210)],
      gap: (from: 900, to: 1080),
    );
    final d2 = buildNetworkDrive(
      rows: coveDriveWhip,
      seed: 6,
      carGainDbi: 5.8,
      carLossDb: 6.0,
      stops: const [(atRouteSec: 700, sec: 200)],
    );
    final start1 = t.subtract(const Duration(days: 3, hours: 2));
    final start2 = networkLive
        ? t.subtract(Duration(seconds: d2.durationSec + 20))
        : t.subtract(const Duration(days: 1, hours: 6));
    final drive1 = await _insertDrive(db, netMap, d1, start1,
        name: 'Evening loop',
        withPro: false,
        nodeRows: nodeRows,
        mobileNodeNum: mobileNodeNum,
        uuid: 'demo-drive-1');
    final drive2 = await _insertDrive(db, netMap, d2, start2,
        name: 'Loop with the roof whip',
        withPro: true,
        nodeRows: nodeRows,
        mobileNodeNum: mobileNodeNum,
        uuid: 'demo-drive-2',
        active: networkLive);
    // `network-both`: a second node in the car listened to a MeshCore
    // mesh on that drive (its own session on the same map, as SecondNode
    // records it).
    if (bothMeshes) {
      for (final n in demoMeshCoreNodes) {
        nodeRows[n.num] = await db.upsertNode(
            nodeId: n.num,
            longName: n.longName,
            shortName: n.shortName,
            hwModel: n.hw);
      }
      await _insertDrive(
          db,
          netMap,
          buildMeshCoreDrive(
              main: d2, seed: 8, carGainDbi: 3.0, carLossDb: 6.0),
          start2,
          name: 'Loop with the roof whip',
          withPro: true,
          nodeRows: nodeRows,
          mobileNodeNum: mobileNodeNum,
          uuid: 'demo-drive-2-meshcore',
          meshCore: true);
    }

    return DemoMeshIds(
      relayMapId: mapId,
      noRelay: ids[0],
      relayRidge: ids[1],
      relayMoved: ids[2],
      baseLogId: logId,
      networkMapId: netMap,
      drive1: drive1,
      drive2: drive2,
    );
  }

  static Future<void> _finish(
      AppDatabase db, int sessionId, DateTime start, int lengthSec) async {
    final count = await (db.selectOnly(db.packetEvents)
          ..addColumns([db.packetEvents.id.count()])
          ..where(db.packetEvents.sessionId.equals(sessionId)))
        .map((r) => r.read(db.packetEvents.id.count()) ?? 0)
        .getSingle();
    await (db.update(db.sessions)..where((s) => s.id.equals(sessionId)))
        .write(SessionsCompanion(
      startedAt: Value(start),
      endedAt: Value(start.add(Duration(seconds: lengthSec))),
      isActive: const Value(false),
      packetCount: Value(count),
    ));
  }

  /// The drive's base beacons (device telemetry, the misses, the first
  /// nodeinfo) as `DemoSeeder` writes them.
  static Future<void> _insertBeacons(AppDatabase db, int sid,
      List<DemoRow> rows, DateTime start, int self, int base, math.Random rng,
      {bool fading = false}) async {
    for (final r in rows) {
      if (r.direction != PacketDirection.rx) continue;
      // Another drive on the same streets: the same beacons with fresh
      // fading (2 dB) and a few metres of GPS wobble.
      final fade = fading ? gauss(rng, 2.0) : 0.0;
      final wobble = fading ? (rng.nextDouble() - 0.5) * 8e-5 : 0.0;
      final miss = r.type == 'miss';
      final type = r.type == PacketType.rangeTest || miss
          ? PacketType.telemetry
          : r.type;
      final kind = miss
          ? SourceKind.telemetryMiss
          : type == PacketType.telemetry
              ? SourceKind.telemetry
              : SourceKind.passive;
      await db.insertPacketEvent(PacketEventsCompanion.insert(
        sessionId: sid,
        timestamp: start.add(Duration(seconds: r.t)),
        direction: r.direction,
        sourceNodeId: r.fromBase ? base : self,
        rxSnr: Value(r.snr == null
            ? null
            : (math.min(r.snr! + fade, 13.0) * 4).round() / 4),
        rxRssi: Value(r.rssi == null ? null : (r.rssi! + fade).round()),
        hopCount: Value(r.hops),
        rxLat: Value(r.lat + wobble),
        rxLon: Value(r.lon - wobble),
        rxAlt: Value(miss ? null : r.alt),
        gpsAccuracy: Value(miss ? null : r.accuracy),
        packetType: type,
        sourceKind: Value(kind),
        baseChannelUtil: Value(
            kind == SourceKind.telemetry ? 2 + rng.nextDouble() * 4 : null),
        meshPacketId: Value(miss ? null : rng.nextInt(0x7fffffff)),
      ));
    }
  }

  /// Every ping of [probes] with its reply row, as ActiveProbeService
  /// records hop probes (reply `rx_*` = back leg, `uplink_*` = out leg)
  /// and classic pings (an implicit receipt from Solar).
  static Future<void> _insertProbes(
    AppDatabase db,
    int sid,
    List<DemoProbe> probes,
    DateTime start, {
    required int self,
    required int baseRow,
    required int solarRow,
    required int mobileNodeNum,
    required int baseNodeNum,
  }) async {
    const hopLimit = 1; // one relay (or none): relays capped at 3, 1 minimum
    for (final p in probes) {
      final sent = start.add(Duration(seconds: p.t));
      final tx = await db.insertPacketEvent(PacketEventsCompanion.insert(
        sessionId: sid,
        timestamp: sent,
        direction: PacketDirection.tx,
        sourceNodeId: self,
        packetType: PacketType.ping,
        meshPacketId: Value(p.packetId),
        fromNodeNum: Value(mobileNodeNum),
        toNodeNum: Value(baseNodeNum),
        seq: Value(p.seq),
        hopStart: const Value(hopLimit),
        hopLimit: const Value(hopLimit),
        rxLat: Value(p.at.latitude),
        rxLon: Value(p.at.longitude),
        rxAlt: Value(p.alt),
        gpsAccuracy: Value(p.accuracy),
      ));
      if (p.status == AckStatus.timeout) {
        await db.insertPingCorrelation(PingCorrelationsCompanion.insert(
            txEventId: tx, ackStatus: const Value(AckStatus.timeout)));
        continue;
      }
      final at = sent.add(Duration(milliseconds: p.rttMs ?? 1000));
      final int ack;
      if (p.status == AckStatus.implicit) {
        // Solar's rebroadcast of the classic ping, heard as its receipt.
        ack = await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: sid,
          timestamp: at,
          direction: PacketDirection.ack,
          sourceNodeId: solarRow,
          packetType: PacketType.ack,
          sourceKind: const Value(SourceKind.ack),
          hopCount: const Value(1),
          relayNode: const Value(demoSolarByte),
          relayRxSnr: Value(p.relayRxSnr),
          relayRxRssi: Value(p.relayRxRssi),
          fromNodeNum: const Value(demoSolarNodeNum),
          toNodeNum: Value(mobileNodeNum),
          rxLat: Value(p.at.latitude),
          rxLon: Value(p.at.longitude),
        ));
      } else {
        final baseRx = sent.add(Duration(milliseconds: p.outLegMs ?? 400));
        final relayedBack = p.backHops > 0;
        ack = await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: sid,
          timestamp: at,
          direction: PacketDirection.ack,
          sourceNodeId: baseRow,
          packetType: PacketType.ack,
          sourceKind: const Value(SourceKind.ack),
          rxSnr: Value(p.backSnr),
          rxRssi: Value(p.backRssi),
          relayRxSnr: Value(p.relayRxSnr),
          relayRxRssi: Value(p.relayRxRssi),
          hopCount: Value(p.backHops),
          hopStart: const Value(hopLimit),
          hopLimit: Value(hopLimit - p.backHops),
          relayNode: Value(relayedBack ? demoSolarByte : baseNodeNum & 0xff),
          uplinkSnr: Value(p.outSnr),
          uplinkRssi: Value(p.outRssi),
          uplinkHopCount: Value(p.outHops),
          uplinkRelay: Value((p.outHops ?? 0) > 0 ? demoSolarByte : null),
          baseRxAt: Value(baseRx),
          outLegMs: Value(p.outLegMs),
          backLegMs: Value(at.difference(baseRx).inMilliseconds),
          baseProcessingMs: Value(p.procMs),
          baseTxPowerDbm: const Value(22),
          baseDeviceRole: const Value('CLIENT'),
          seq: Value(p.seq),
          fromNodeNum: Value(baseNodeNum),
          toNodeNum: Value(mobileNodeNum),
          meshPacketId: Value(p.packetId ^ 0x5a5a5a),
          rxLat: Value(p.at.latitude),
          rxLon: Value(p.at.longitude),
          rxAlt: Value(p.alt),
          gpsAccuracy: Value(p.accuracy),
        ));
      }
      await db.insertPingCorrelation(PingCorrelationsCompanion.insert(
        txEventId: tx,
        ackEventId: Value(ack),
        roundTripMs: Value(p.rttMs),
        ackStatus: Value(p.status),
      ));
    }
  }

  /// Made-up nodes of other people's meshes the base hears (encrypted to
  /// it): strangers in the base report.
  static const _strangers = [0x7e110001, 0x7e110102, 0x7e110203, 0x7e110304];

  /// The base log of the logger iPad over sessions (a) and (b), imported on
  /// the phone: every probe the base heard, its own packets, strangers,
  /// counters every 15 minutes and per-minute summaries.
  static Future<int> _seedBaseLog(
    AppDatabase db, {
    required DateTime from,
    required DateTime to,
    required List<
            ({
              DateTime start,
              List<DemoProbe> probes,
              int runId,
              bool relay
            })>
        sessions,
    required int mobileNodeNum,
    required int baseNodeNum,
    required DateTime importedAt,
  }) async {
    final rng = math.Random(404);
    final id = await db.createBaseLog(BaseLogsCompanion.insert(
      uuid: 'demo-base-log-cove',
      startedAt: from,
      endedAt: Value(to),
      installId: 'demo-logger-ipad',
      appVersion: const Value('1.0.0+20'),
      nodeNum: Value(baseNodeNum),
      nodeName: const Value('Cove Trailhead Base'),
      protocol: const Value('meshtastic'),
      loraPreset: const Value('MEDIUM_FAST'),
      region: const Value('US'),
      txPowerDbm: const Value(22),
      deviceRole: const Value('CLIENT'),
      hopLimit: const Value(3),
      firmware: const Value('2.8.1.demo'),
      hwModel: const Value('RAK4631'),
      baseLat: const Value(coveBaseLat),
      baseLon: const Value(coveBaseLon),
      basePosSource: const Value('device'),
      baseAccuracyM: const Value(5.0),
      imported: const Value(true),
      importedAt: Value(importedAt),
    ));

    final probes = <BaseLogProbesCompanion>[];
    final packets = <BaseLogPacketsCompanion>[];
    // (time, from, type, hops, snr, stranger) for the minute rows.
    final heard = <(DateTime, int, String, int?, double?, bool)>[];
    void packet(DateTime at, int fromNode, String type,
        {int? to,
        int? hops,
        int? hopStart,
        int? relay,
        double? snr,
        int? rssi,
        int? packetId,
        int? bytes,
        bool? wantAck,
        bool stranger = false}) {
      packets.add(BaseLogPacketsCompanion.insert(
        logId: id,
        timestamp: at,
        fromNodeNum: fromNode,
        toNodeNum: Value(to),
        packetType: type,
        channelIndex: const Value(0),
        hopCount: Value(hops),
        hopStart: Value(hopStart),
        hopLimit: Value(hopStart == null ? null : hopStart - (hops ?? 0)),
        relayNode: Value((hops ?? 0) > 0 ? relay : null),
        rxSnr: Value(snr),
        rxRssi: Value(rssi),
        payloadBytes: Value(bytes),
        meshPacketId: Value(packetId),
        wantAck: Value(wantAck),
        viaMqtt: const Value(false),
        stranger: Value(stranger),
      ));
      heard.add((at, fromNode, type, hops, snr, stranger));
    }

    for (final s in sessions) {
      for (final p in s.probes) {
        final b = p.base;
        if (b == null) continue;
        final at = s.start.add(Duration(seconds: p.t)).add(
            Duration(milliseconds: p.outLegMs ?? (400 + rng.nextInt(900))));
        final relayByte = b.hops > 0 ? demoSolarByte : null;
        if (p.seq != null) {
          probes.add(BaseLogProbesCompanion.insert(
            logId: id,
            timestamp: at,
            runId: s.runId,
            seq: p.seq!,
            fromNodeNum: mobileNodeNum,
            hopCount: Value(b.hops),
            relayNode: Value(relayByte),
            rxSnr: Value(b.snr),
            rxRssi: Value(b.rssi),
            fromTxPowerDbm: const Value(22),
            fromRole: const Value(1), // CLIENT_MUTE
            processingMs: Value(b.procMs),
            answered: true,
            pongPacketId: Value(0x30000000 + rng.nextInt(0x0fffffff)),
          ));
          packet(at, mobileNodeNum, PacketType.hopPing,
              to: baseNodeNum,
              hops: b.hops,
              hopStart: 1,
              relay: relayByte,
              snr: b.snr,
              rssi: b.rssi,
              packetId: p.packetId,
              bytes: 12,
              wantAck: false);
        } else {
          // A classic ping (matched by packet id).
          packet(at, mobileNodeNum, PacketType.other,
              to: baseNodeNum,
              hops: b.hops,
              hopStart: 1,
              relay: relayByte,
              snr: b.snr,
              rssi: b.rssi,
              packetId: p.packetId,
              bytes: 4,
              wantAck: true);
        }
      }
      if (s.relay) {
        // Solar's own position and telemetry, from the ridge.
        for (var m = 0; m < 34; m += 8) {
          packet(s.start.add(Duration(minutes: m, seconds: 40)),
              demoSolarNodeNum,
              m % 16 == 0 ? PacketType.position : PacketType.telemetry,
              hops: 0,
              hopStart: 3,
              snr: 6.5 + rng.nextInt(8) / 4,
              rssi: -101 - rng.nextInt(4),
              packetId: 0x40000000 + rng.nextInt(0x0fffffff),
              bytes: 30);
        }
      }
    }
    // Strangers: other meshes on the same frequency, encrypted to us.
    final span = to.difference(from).inSeconds;
    for (var i = 0; i < _strangers.length; i++) {
      final every = 420 + i * 260;
      for (var s = 60 * (i + 1); s < span; s += every + rng.nextInt(180)) {
        final hops = i == 3 ? 2 : (i == 2 ? 1 : 0);
        packet(from.add(Duration(seconds: s)), _strangers[i], 'encrypted',
            hops: hops,
            hopStart: 3,
            relay: hops > 0 ? 0x5d : null,
            snr: -6.0 + i * 3 + rng.nextInt(12) / 4,
            rssi: -112 + i * 3,
            stranger: true);
      }
    }
    packets.sort((a, b) => a.timestamp.value.compareTo(b.timestamp.value));
    heard.sort((a, b) => a.$1.compareTo(b.$1));

    // Busy share of the frequency: a quiet trailhead with a busier spell
    // while the drives run (their own pings, a neighbour's mesh).
    double busyAt(DateTime at) {
      final m = at.difference(from).inMinutes;
      final drive = sessions.any((s) =>
          !at.isBefore(s.start) &&
          at.isBefore(s.start.add(const Duration(minutes: 40))));
      return ((drive ? 9.0 : 4.5) +
                  3.5 * math.sin(m / 7.0) +
                  (m % 23 == 0 ? 6 : 0) +
                  rng.nextDouble() * 2)
          .clamp(1.0, 40.0)
          .toDouble();
    }

    final counters = <BaseLogCountersCompanion>[];
    // The node's own counters move with what it heard: everything the
    // log has, its duplicates, and about one in eight packets it couldn't
    // read (other meshes, collisions).
    var rx = 4200, bad = 520, dupe = 130;
    DateTime? prev;
    for (var at = from; !at.isAfter(to); at = at.add(const Duration(minutes: 15))) {
      final i = counters.length;
      final p0 = prev;
      final n = p0 == null
          ? 0
          : heard.where((h) => h.$1.isAfter(p0) && !h.$1.isAfter(at)).length;
      prev = at;
      final dupes = n ~/ 8 + rng.nextInt(3);
      final got = ((n + dupes) / 0.87).round();
      rx += got;
      bad += got - n - dupes;
      dupe += dupes;
      counters.add(BaseLogCountersCompanion.insert(
        logId: id,
        timestamp: at,
        uptimeS: Value(52000 + i * 900),
        channelUtilPct: Value((busyAt(at) * 4).round() / 4),
        airUtilTxPct: Value(1.2 + rng.nextDouble()),
        packetsTx: Value(610 + i * 70),
        packetsRx: Value(rx),
        packetsRxBad: Value(bad),
        rxDupe: Value(dupe),
        txRelay: Value(40 + i * 3),
        txRelayCanceled: Value(12 + i),
        txDropped: const Value(0),
        onlineNodes: const Value(7),
        totalNodes: const Value(12),
        noiseFloorDbm: Value(-109 + (i % 3)),
      ));
    }

    final minutes = <BaseLogMinutesCompanion>[];
    var k = 0;
    for (var m = DateTime.fromMillisecondsSinceEpoch(
            from.millisecondsSinceEpoch ~/ 60000 * 60000);
        m.isBefore(to);
        m = m.add(const Duration(minutes: 1))) {
      final end = m.add(const Duration(minutes: 1));
      final inMin = <(DateTime, int, String, int?, double?, bool)>[];
      while (k < heard.length && heard[k].$1.isBefore(end)) {
        if (!heard[k].$1.isBefore(m)) inMin.add(heard[k]);
        k++;
      }
      final types = <String, int>{};
      for (final h in inMin) {
        types[h.$3] = (types[h.$3] ?? 0) + 1;
      }
      int hopsN(int n) => inMin.where((h) => h.$4 == n).length;
      final snrs = [for (final h in inMin) if (h.$5 != null) h.$5!]..sort();
      final relayed = inMin.where((h) => (h.$4 ?? 0) > 0).length;
      minutes.add(BaseLogMinutesCompanion.insert(
        logId: id,
        minuteStart: m,
        packets: inMin.length,
        typesJson: Value(jsonEncode(types)),
        distinctSenders: {for (final h in inMin) h.$2}.length,
        strangers: {for (final h in inMin) if (h.$6) h.$2}.length,
        hops0: hopsN(0),
        hops1: hopsN(1),
        hops2: hopsN(2),
        hops3: hopsN(3),
        hops4Plus: inMin.where((h) => (h.$4 ?? 0) >= 4).length,
        hopsUnknown: inMin.where((h) => h.$4 == null).length,
        relayedPct:
            Value(inMin.isEmpty ? null : relayed * 100 / inMin.length),
        rxSnrMedian: Value(snrs.isEmpty ? null : snrs[snrs.length ~/ 2]),
        channelUtilPct: Value((busyAt(m) * 4).round() / 4),
      ));
    }

    await db.insertBaseLogRows(
        probes: probes, packets: packets, counters: counters, minutes: minutes);
    return id;
  }

  /// One Network Mode drive: its session, GPS track, link gap and every
  /// packet heard, plus the automatic trace routes.
  static Future<int> _insertDrive(
    AppDatabase db,
    int mapId,
    DemoNetDrive d,
    DateTime start, {
    required String name,
    required bool withPro,
    required Map<int, int> nodeRows,
    required int mobileNodeNum,
    required String uuid,
    bool active = false,
    bool meshCore = false,
  }) async {
    final sid = await db.createSession(
      coverageMapId: mapId,
      name: name,
      mode: SessionMode.network,
      hwAntenna:
          meshCore ? 'Mag-mount 3 dBi' : (withPro ? 'Whip 5.8 dBi' : 'Stock stubby'),
      hwNodeModel: meshCore ? 'RAK4631' : 'T-Echo',
      loraPreset: meshCore ? demoMeshCorePresetId : 'LONG_FAST',
      protocol: meshCore ? 'meshcore' : 'meshtastic',
      channelName: meshCore ? 'Public' : '',
      recordedWithPro: withPro,
      uuid: uuid,
    );
    await db.transaction(() async {
      for (final f in d.track) {
        await db.insertTrackPoint(
            sessionId: sid,
            at: start.add(Duration(seconds: f.t)),
            lat: f.at.latitude,
            lon: f.at.longitude,
            accuracyM: f.accuracy);
      }
      final gap = d.linkGap;
      if (gap != null) {
        await db.into(db.sessionLinkGaps).insert(SessionLinkGapsCompanion.insert(
              sessionId: sid,
              start: start.add(Duration(seconds: gap.from)),
              end: Value(start.add(Duration(seconds: gap.to))),
            ));
      }
      for (final h in d.heard) {
        final at = start.add(Duration(seconds: h.t));
        await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: sid,
          timestamp: at,
          direction: PacketDirection.rx,
          sourceNodeId: nodeRows[h.from.num]!,
          packetType: h.type,
          rxSnr: Value(h.snr),
          rxRssi: Value(h.rssi),
          hopCount: Value(h.hops),
          // MeshCore has no hop limit; only a relayed flood names a relay.
          hopStart: Value(meshCore ? null : 3),
          hopLimit: Value(meshCore ? null : 3 - h.hops),
          relayNode: Value(meshCore && h.hops == 0 ? null : h.relayByte),
          uplinkSnr: Value(h.uplinkSnr),
          fromNodeNum: Value(h.from.num),
          toNodeNum: const Value(0xffffffff),
          meshPacketId: Value(h.packetId),
          rxLat: Value(h.at.latitude),
          rxLon: Value(h.at.longitude),
          gpsAccuracy: const Value(4.5),
          radioRxTime: Value(at),
        ));
      }
      for (final tr in d.traces) {
        final name = tr.target.longName;
        String db1(double v) {
          final r = (v * 4).round() / 4;
          return r == r.roundToDouble() ? '${r.toInt()}' : '$r';
        }

        String dbText(double v) {
          final r = v.round();
          return r < 0 ? '−${-r} dB' : '$r dB';
        }

        await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: sid,
          timestamp: start.add(Duration(seconds: tr.t)),
          direction: PacketDirection.rx,
          sourceNodeId: nodeRows[tr.target.num]!,
          packetType: PacketType.traceroute,
          sourceKind: const Value(SourceKind.traceroute),
          fromNodeNum: Value(tr.target.num),
          toNodeNum: Value(mobileNodeNum),
          hopCount: const Value(0),
          uplinkHopCount: Value(tr.ok ? 0 : null),
          uplinkSnr: Value(tr.outSnr),
          routeOut: Value(tr.ok ? 'You → $name (${dbText(tr.outSnr!)})' : null),
          routeBack:
              Value(tr.ok ? '$name → You (${dbText(tr.backSnr!)})' : null),
          snrOutHops: Value(tr.ok ? db1(tr.outSnr!) : null),
          snrBackHops: Value(tr.ok ? db1(tr.backSnr!) : null),
          traceError: Value(tr.ok ? null : 'TIMEOUT'),
          rxLat: Value(tr.at.latitude),
          rxLon: Value(tr.at.longitude),
        ));
      }
    });
    if (active) {
      await (db.update(db.sessions)..where((s) => s.id.equals(sid)))
          .write(SessionsCompanion(startedAt: Value(start)));
    } else {
      await _finish(db, sid, start, d.durationSec);
    }
    return sid;
  }
}
