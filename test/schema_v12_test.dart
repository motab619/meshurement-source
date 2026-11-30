// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Schema v12 (test mesh groundwork): packet_events gains node numbers, raw
// hop fields, the relay byte and the ping reply's out-leg/base columns;
// sessions gain run id, probe kind and lost window. Old rows stay null
// except the sender's number, which the nodes table already knows.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/services/active_probe_service.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/out_of_range_monitor.dart';
import 'package:mesh_analyzer/services/packet_processor.dart';
import 'package:mesh_analyzer/services/range_test_detector.dart';
import 'package:mesh_analyzer/services/session_manager.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_location_backend.dart';
import 'fakes/fake_mesh_radio.dart';
import 'schema_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a v11 database gains the v12 columns; old rows keep their data',
      () async {
    final fresh = AppDatabase.forTesting(NativeDatabase.memory());
    final rows = await fresh
        .customSelect("SELECT sql FROM sqlite_master WHERE type = 'table' "
            "AND sql IS NOT NULL AND name NOT LIKE 'sqlite_%'")
        .get();
    final ddl = [
      for (final r in rows) withoutV12Columns(r.read<String>('sql'))
    ];
    await fresh.close();
    expect(ddl.any((d) => d.contains('relay_node')), isFalse);
    expect(ddl.any((d) => d.contains('probe_kind')), isFalse);
    expect(ddl.any((d) => d.contains('"hop_limit"')), isTrue,
        reason: 'sessions.hop_limit (v9) stays');

    final db = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
      for (final d in ddl) {
        raw.execute(d);
      }
      raw.execute("INSERT INTO nodes (node_id, first_seen_at, last_heard_at) "
          "VALUES (2, 1, 1)");
      raw.execute("INSERT INTO coverage_maps (name, created_at) "
          "VALUES ('Park', 1700000000)");
      raw.execute("INSERT INTO sessions (coverage_map_id, started_at) "
          "VALUES (1, 1700000000)");
      raw.execute("INSERT INTO packet_events (session_id, timestamp, "
          "direction, source_node_id, packet_type, rx_snr, hop_count) "
          "VALUES (1, 1700000001, 'rx', 1, 'position', 3.5, 0)");
      raw.execute('PRAGMA user_version = 11');
    }));
    addTearDown(db.close);

    expect(db.schemaVersion, 17);
    final old = (await db.getEventsForSession(1)).single;
    expect(old.rxSnr, 3.5);
    expect(old.fromNodeNum, 2, reason: 'back-filled from the nodes table');
    expect(old.toNodeNum, isNull);
    expect(old.hopStart, isNull);
    expect(old.relayNode, isNull);
    expect(old.uplinkRssi, isNull);
    final session = (await db.getSessionById(1))!;
    expect(session.runId, isNull);
    expect(session.probeKind, isNull);
    expect(session.lostWindowSec, isNull);

    // Every new column takes a value.
    final id = await db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: 1,
      timestamp: DateTime(2026, 11, 20),
      direction: PacketDirection.ack,
      sourceNodeId: 1,
      packetType: PacketType.ack,
      fromNodeNum: const Value(2),
      toNodeNum: const Value(1),
      hopStart: const Value(3),
      hopLimit: const Value(2),
      relayNode: const Value(0x30),
      uplinkRssi: const Value(-100),
      uplinkHopCount: const Value(1),
      uplinkRelay: const Value(0x29),
      baseRxAt: Value(DateTime(2026, 11, 20, 0, 0, 1)),
      outLegMs: const Value(800),
      backLegMs: const Value(900),
      baseProcessingMs: const Value(30),
      baseTxPowerDbm: const Value(22),
      baseDeviceRole: const Value('CLIENT'),
    ));
    final e = (await db.getEventsForSession(1)).singleWhere((e) => e.id == id);
    expect(e.relayNode, 0x30);
    expect(e.uplinkRelay, 0x29);
    expect(e.baseRxAt, DateTime(2026, 11, 20, 0, 0, 1));
    expect(e.baseDeviceRole, 'CLIENT');
    final sid = await db.createSession(
        coverageMapId: 1, runId: 42, probeKind: 'hop', lostWindowSec: 20);
    final s = (await db.getSessionById(sid))!;
    expect((s.runId, s.probeKind, s.lostWindowSec), (42, 'hop', 20));
  });

  group('a Meshtastic session records its probe', () {
    late AppDatabase db;
    late FakeMeshRadio radio;
    late OutOfRangeMonitor monitor;
    late PacketProcessor processor;
    late ActiveProbeService probe;
    late SessionManager manager;
    late int mapId;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      radio =
          FakeMeshRadio(myNodeId: 1, currentPreset: MeshtasticPresets.longFast);
      final gps = GpsService(backend: FakeLocationBackend());
      monitor = OutOfRangeMonitor(
          notifications: FlutterLocalNotificationsPlugin(), radio: radio);
      processor = PacketProcessor(
        db: db,
        radio: radio,
        gps: gps,
        rangeTestDetector: RangeTestDetector(),
        outOfRangeMonitor: monitor,
      )..start();
      probe = ActiveProbeService(db: db, radio: radio, gps: gps);
      manager = SessionManager(
        db: db,
        radio: radio,
        gps: gps,
        packetProcessor: processor,
        rangeTestDetector: RangeTestDetector(),
        activeProbeService: probe,
        outOfRangeMonitor: monitor,
        prefs: prefs,
      );
      await db.upsertNode(nodeId: 2, longName: 'MeshTest Base');
      mapId = await db.createCoverageMap(name: 'Polo');
    });

    tearDown(() async {
      await manager.endSession();
      manager.dispose();
      probe.dispose();
      processor.dispose();
      monitor.dispose();
      await radio.dispose();
      await db.close();
    });

    test('pings on: classic, lost after the reply timeout', () async {
      final s = await manager.startSession(
          coverageMapId: mapId, baseMeshNodeId: 2, pingIntervalSec: 60);
      expect(s.probeKind, 'classic');
      expect(s.lostWindowSec, AppConstants.defaultAckTimeoutSec);
      // The two-way probe's run id (T3): random, a u16 that is never 0.
      expect(s.runId, isNotNull);
      expect(s.runId, inInclusiveRange(1, 0xFFFE));
    });

    test('pings off: no probe', () async {
      final s = await manager.startSession(
          coverageMapId: mapId, baseMeshNodeId: 2, pingIntervalSec: 0);
      expect(s.probeKind, isNull);
      expect(s.lostWindowSec, isNull);
    });
  });
}
