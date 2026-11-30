// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Schema v16 (the 1.0 merge): sessions.base_tx_power_dbm. Builds from the
// release candidate branch had that column as their own v12, so a database
// can say "12" and hold either the test mesh columns (this branch's v12)
// or only the base TX power (the release candidate's): both must end up
// with everything, and keep their rows.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';

import 'schema_helpers.dart';

final _sessionsBaseTx =
    RegExp(r',\s*"base_tx_power_dbm" INTEGER NULL(?=[^)]*"test_step_id")');

Future<List<String>> _currentDdl() async {
  final fresh = AppDatabase.forTesting(NativeDatabase.memory());
  final rows = await fresh
      .customSelect("SELECT name, sql FROM sqlite_master WHERE type = 'table' "
          "AND sql IS NOT NULL AND name NOT LIKE 'sqlite_%'")
      .get();
  await fresh.close();
  return [for (final r in rows) r.read<String>('sql')];
}

Future<Set<String>> _columns(AppDatabase db, String table) async => {
      for (final r in await db
          .customSelect("SELECT name FROM pragma_table_info('$table')")
          .get())
        r.read<String>('name'),
    };

void _seed(dynamic raw) {
  raw.execute("INSERT INTO nodes (node_id, first_seen_at, last_heard_at) "
      "VALUES (2, 1, 1)");
  raw.execute("INSERT INTO coverage_maps (name, created_at) "
      "VALUES ('Park', 1700000000)");
}

void main() {
  test('a v15 database gains the base TX power column', () async {
    final all = await _currentDdl();
    final ddl = [
      for (final d in all)
        d.contains('CREATE TABLE "sessions"')
            ? d.replaceFirst(_sessionsBaseTx, '')
            : d,
    ];
    expect(
        ddl
            .firstWhere((d) => d.contains('CREATE TABLE "sessions"'))
            .contains('base_tx_power_dbm'),
        isFalse);
    final db = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
      for (final d in ddl) {
        raw.execute(d);
      }
      _seed(raw);
      raw.execute("INSERT INTO sessions (coverage_map_id, started_at, "
          "run_id, probe_kind) VALUES (1, 1700000000, 42, 'hop')");
      raw.execute('PRAGMA user_version = 15');
    }));
    addTearDown(db.close);

    final old = (await db.getSessionById(1))!;
    expect(old.baseTxPowerDbm, isNull);
    expect((old.runId, old.probeKind), (42, 'hop'));
    final id = await db.createSession(coverageMapId: 1, baseTxPowerDbm: 20);
    expect((await db.getSessionById(id))!.baseTxPowerDbm, 20);
  });

  test(
      'a release candidate v12 database (base TX power, no test mesh '
      'columns) gains v12 to v15 and keeps its base TX power', () async {
    final all = await _currentDdl();
    // v11 tables, plus the release candidate's one column on sessions.
    // (Tables newer than v11 are left out: the migration creates them.)
    const newer = {
      'session_relays',
      'base_logs',
      'base_log_packets',
      'base_log_probes',
      'base_log_counters',
      'base_log_minutes',
      'track_points',
      'session_link_gaps',
    };
    final ddl = <String>[];
    for (final d in all) {
      if (newer.any((t) => d.contains('CREATE TABLE "$t"'))) continue;
      var out = withoutV12Columns(d);
      if (d.contains('CREATE TABLE "sessions"')) {
        // withoutV12Columns also took sessions.base_tx_power_dbm: put it
        // back, as the release candidate had it.
        expect(out.contains('base_tx_power_dbm'), isFalse);
        out = out.replaceFirst(
            RegExp(r'\)\s*;?\s*$'), ', "base_tx_power_dbm" INTEGER NULL)');
      }
      ddl.add(out);
    }
    final db = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
      for (final d in ddl) {
        raw.execute(d);
      }
      _seed(raw);
      raw.execute("INSERT INTO sessions (coverage_map_id, started_at, "
          "base_tx_power_dbm) VALUES (1, 1700000000, 17)");
      raw.execute("INSERT INTO packet_events (session_id, timestamp, "
          "direction, source_node_id, packet_type, rx_snr, hop_count) "
          "VALUES (1, 1700000001, 'rx', 1, 'position', 3.5, 0)");
      raw.execute('PRAGMA user_version = 12');
    }));
    addTearDown(db.close);

    final s = (await db.getSessionById(1))!;
    expect(s.baseTxPowerDbm, 17, reason: 'kept');
    expect(s.mode, 'base');
    expect(s.uuid, isNotNull, reason: 'v15 gave old sessions a UUID');
    final e = (await db.getEventsForSession(1)).single;
    expect(e.rxSnr, 3.5);
    expect(e.fromNodeNum, 2, reason: 'v12 back-fill ran');
    expect(
        await _columns(db, 'packet_events'),
        containsAll(
            ['hop_start', 'relay_node', 'relay_rx_snr', 'radio_rx_time']));
    expect(await _columns(db, 'sessions'),
        containsAll(['run_id', 'probe_kind', 'mode', 'uuid']));
    // The newer tables are there and usable.
    expect(await db.getSessionRelays(1), isEmpty);
    expect(await _columns(db, 'track_points'), isNotEmpty);
    expect(await _columns(db, 'base_logs'), isNotEmpty);
  });

  test('a v12 database of this branch (test mesh columns) is not re-run',
      () async {
    final all = await _currentDdl();
    final ddl = [
      for (final d in all)
        d.contains('CREATE TABLE "sessions"')
            ? withoutV13Columns(d).replaceFirst(_sessionsBaseTx, '')
            : withoutV13Columns(d),
    ];
    final db = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
      for (final d in ddl) {
        raw.execute(d);
      }
      _seed(raw);
      raw.execute("INSERT INTO sessions (coverage_map_id, started_at, "
          "run_id) VALUES (1, 1700000000, 7)");
      raw.execute('PRAGMA user_version = 12');
    }));
    addTearDown(db.close);

    final s = (await db.getSessionById(1))!;
    expect(s.runId, 7);
    expect(s.baseTxPowerDbm, isNull);
    expect(await _columns(db, 'packet_events'), contains('relay_rx_snr'));
  });
}
