// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Schema v14 (test mesh T4, base log): base_logs and its four child tables.
// Sessions, maps and packet events are untouched.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/base_log_queries.dart';

void main() {
  test('a v13 database gains the base log tables; old rows stay', () async {
    final fresh = AppDatabase.forTesting(NativeDatabase.memory());
    final rows = await fresh
        .customSelect("SELECT sql FROM sqlite_master WHERE type = 'table' "
            "AND sql IS NOT NULL AND name NOT LIKE 'sqlite_%' "
            "AND name NOT LIKE 'base_log%'")
        .get();
    final ddl = [for (final r in rows) r.read<String>('sql')];
    await fresh.close();
    expect(ddl.any((d) => d.contains('base_log')), isFalse);

    final db = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
      for (final d in ddl) {
        raw.execute(d);
      }
      raw.execute("INSERT INTO coverage_maps (name, created_at) "
          "VALUES ('Park', 1700000000)");
      raw.execute("INSERT INTO sessions (coverage_map_id, started_at, run_id) "
          "VALUES (1, 1700000000, 48879)");
      raw.execute('PRAGMA user_version = 13');
    }));
    addTearDown(db.close);

    expect(db.schemaVersion, 17);
    expect((await db.getSessionById(1))!.runId, 48879);
    final tables = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name LIKE 'base_log%' ORDER BY name")
        .get();
    expect([for (final t in tables) t.read<String>('name')], [
      'base_log_counters',
      'base_log_minutes',
      'base_log_packets',
      'base_log_probes',
      'base_logs',
    ]);
    final indexes = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name LIKE 'idx_base_log%'")
        .get();
    expect(indexes, hasLength(3));

    // The tables take rows; unknowns stay null, never 0.
    final id = await db.createBaseLog(BaseLogsCompanion.insert(
      uuid: 'u-1',
      startedAt: DateTime.utc(2026, 11, 20, 10),
      installId: 'install-a',
      nodeNum: const Value(0x20),
      protocol: const Value('meshtastic'),
    ));
    await db.insertBaseLogRows(
      packets: [
        BaseLogPacketsCompanion.insert(
          logId: id,
          timestamp: DateTime.utc(2026, 11, 20, 10, 1),
          fromNodeNum: 0xA1B2C311,
          packetType: 'position',
          meshPacketId: const Value(77),
        ),
      ],
      probes: [
        BaseLogProbesCompanion.insert(
          logId: id,
          timestamp: DateTime.utc(2026, 11, 20, 10, 2),
          runId: 48879,
          seq: 3,
          fromNodeNum: 0xA1B2C311,
          answered: true,
        ),
      ],
      counters: [
        BaseLogCountersCompanion.insert(
          logId: id,
          timestamp: DateTime.utc(2026, 11, 20, 10, 3),
          packetsRx: const Value(120),
        ),
      ],
      minutes: [
        BaseLogMinutesCompanion.insert(
          logId: id,
          minuteStart: DateTime.utc(2026, 11, 20, 10, 1),
          packets: 1,
          distinctSenders: 1,
          strangers: 0,
          hops0: 1,
          hops1: 0,
          hops2: 0,
          hops3: 0,
          hops4Plus: 0,
          hopsUnknown: 0,
        ),
      ],
    );
    final data = await db.getBaseLogData(id);
    expect(data.log.imported, isFalse);
    expect(data.log.endedAt, isNull);
    expect(data.packets.single.rxSnr, isNull);
    expect(data.packets.single.hopCount, isNull);
    expect(data.probes.single.seq, 3);
    expect(data.counters.single.rxDupe, isNull);
    expect(data.minutes.single.relayedPct, isNull);

    await db.deleteBaseLog(id);
    final left = await db
        .customSelect('SELECT (SELECT COUNT(*) FROM base_logs) + '
            '(SELECT COUNT(*) FROM base_log_packets) + '
            '(SELECT COUNT(*) FROM base_log_probes) + '
            '(SELECT COUNT(*) FROM base_log_counters) + '
            '(SELECT COUNT(*) FROM base_log_minutes) AS n')
        .getSingle();
    expect(left.read<int>('n'), 0);
  });

  test('a fresh database has the tables and indexes', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final indexes = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name LIKE 'idx_base_log%'")
        .get();
    expect(indexes, hasLength(3));
  });
}
