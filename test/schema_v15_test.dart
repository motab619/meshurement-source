// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Schema v15 (Network Mode phases 1–2): sessions gain mode, recorded with
// Pro, a back-filled UUID and the channel name; coverage maps a kind;
// packet_events the radio's receive time. Old rows read as Base Mode.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import 'schema_helpers.dart';

void main() {
  test('a v13 database gains the v15 columns; old rows are Base Mode',
      () async {
    final fresh = AppDatabase.forTesting(NativeDatabase.memory());
    final rows = await fresh
        .customSelect("SELECT sql FROM sqlite_master WHERE type = 'table' "
            "AND sql IS NOT NULL AND name NOT LIKE 'sqlite_%'")
        .get();
    final ddl = [for (final r in rows) r.read<String>('sql').withoutV15];
    await fresh.close();
    expect(ddl.any((d) => d.contains('"radio_rx_time"')), isFalse);
    expect(ddl.any((d) => d.contains('"recorded_with_pro"')), isFalse);
    // (base_logs has a uuid of its own since v14.)
    expect(
        ddl.any((d) =>
            d.contains('CREATE TABLE "sessions"') && d.contains('"uuid"')),
        isFalse);
    expect(ddl.any((d) => d.contains('"kind" TEXT NOT NULL,')), isTrue,
        reason: "test_steps.kind stays");
    expect(ddl.any((d) => d.contains('relay_rx_snr')), isTrue,
        reason: 'v13 columns stay');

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
      raw.execute("INSERT INTO sessions (coverage_map_id, started_at) "
          "VALUES (1, 1700000100)");
      raw.execute("INSERT INTO packet_events (session_id, timestamp, "
          "direction, source_node_id, packet_type, rx_snr, hop_count) "
          "VALUES (1, 1700000001, 'rx', 1, 'text', 4.5, 0)");
      raw.execute('PRAGMA user_version = 13');
    }));
    addTearDown(db.close);

    expect(db.schemaVersion, 17);
    final map = (await db.getCoverageMap(1))!;
    expect(map.kind, MapKind.base);
    expect(map.isNetwork, isFalse);
    final s1 = (await db.getSessionById(1))!;
    final s2 = (await db.getSessionById(2))!;
    expect(s1.mode, SessionMode.base);
    expect(s1.isNetwork, isFalse);
    expect(s1.recordedWithPro, isFalse);
    expect(s1.channelName, isNull);
    final uuid = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
    expect(s1.uuid, matches(uuid), reason: 'back-filled');
    expect(s2.uuid, matches(uuid));
    expect(s1.uuid, isNot(s2.uuid));
    final old = (await db.getEventsForSession(1)).single;
    expect(old.rxSnr, 4.5);
    expect(old.radioRxTime, isNull);

    // New rows take the columns.
    final netMap =
        await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
    expect((await db.getCoverageMap(netMap))!.isNetwork, isTrue);
    expect((await db.getCoverageMap(netMap))!.baseNodeId, isNull,
        reason: 'a network map has no base');
    final id = await db.createSession(
      coverageMapId: netMap,
      mode: SessionMode.network,
      recordedWithPro: true,
      channelName: '',
    );
    final s = (await db.getSessionById(id))!;
    expect(s.isNetwork, isTrue);
    expect(s.recordedWithPro, isTrue);
    expect(s.channelName, '');
    expect(s.uuid, matches(uuid), reason: 'new sessions get one too');
    final at = DateTime(2026, 11, 20, 10, 0, 5);
    await db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: id,
      timestamp: DateTime(2026, 11, 20, 10, 0, 6),
      direction: PacketDirection.rx,
      sourceNodeId: 1,
      packetType: 'text',
      radioRxTime: Value(at),
    ));
    expect((await db.getEventsForSession(id)).single.radioRxTime, at);

    // The track and link-gap tables came with the step, with the index.
    await db.insertTrackPoint(
        sessionId: id, at: at, lat: 33.7, lon: -116.2, accuracyM: 5);
    await db.openLinkGap(id, at);
    expect(await db.getTrackPoints(id), hasLength(1));
    expect((await db.getLinkGaps(id)).single.end, isNull);
    final idx = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name = 'idx_track_points_session_time'")
        .get();
    expect(idx, hasLength(1));
  });

  test('deleting a session, a map or everything removes track and gaps',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final at = DateTime(2026, 11, 20, 10);
    final map = await db.createCoverageMap(name: 'D', kind: MapKind.network);
    Future<int> drive() async {
      final s =
          await db.createSession(coverageMapId: map, mode: SessionMode.network);
      await db.insertTrackPoint(sessionId: s, at: at, lat: 1, lon: 2);
      await db.openLinkGap(s, at);
      return s;
    }

    final a = await drive(), b = await drive();
    await db.deleteSessions([a]);
    expect(await db.getTrackPoints(a), isEmpty);
    expect(await db.getLinkGaps(a), isEmpty);
    expect(await db.getTrackPoints(b), hasLength(1));
    await db.deleteCoverageMap(map);
    expect(await db.getTrackPoints(b), isEmpty);
    expect(await db.getLinkGaps(b), isEmpty);

    final map2 = await db.createCoverageMap(name: 'E', kind: MapKind.network);
    final c =
        await db.createSession(coverageMapId: map2, mode: SessionMode.network);
    await db.insertTrackPoint(sessionId: c, at: at, lat: 1, lon: 2);
    await db.insertTrackPoint(
        sessionId: c, at: at.add(const Duration(minutes: 5)), lat: 1, lon: 2);
    await db.trimSessionAfter(c, at.add(const Duration(minutes: 1)));
    expect(await db.getTrackPoints(c), hasLength(1));
    await db.deleteAllMeasurements();
    expect(await db.getTrackPoints(c), isEmpty);
  });

  test('a fresh database is v15 with the same columns', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final cols = await db
        .customSelect("SELECT name FROM pragma_table_info('sessions')")
        .get();
    expect([for (final c in cols) c.read<String>('name')],
        containsAll(['mode', 'recorded_with_pro', 'uuid', 'channel_name']));
  });
}
