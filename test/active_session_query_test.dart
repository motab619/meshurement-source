// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// A two-node Survey has two active sessions on purpose; "the active
// session" queries must never throw on two rows and must return the main
// node's (field log 2026-11-27: "Expected exactly one element, but got 2").

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';

void main() {
  late AppDatabase db;
  late int mapId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    mapId = await db.createCoverageMap(name: 'Drive');
  });

  tearDown(() => db.close());

  test('no active session: null', () async {
    expect(await db.getActiveSession(), isNull);
    expect(await db.watchActiveSession().first, isNull);
  });

  test('one active session: that one', () async {
    final id = await db.createSession(coverageMapId: mapId);
    expect((await db.getActiveSession())!.id, id);
    expect((await db.watchActiveSession().first)!.id, id);
  });

  test('two active: no throw, the main one (oldest) without prefs', () async {
    final main = await db.createSession(coverageMapId: mapId);
    await db.createSession(coverageMapId: mapId, mode: 'network');
    expect((await db.getActiveSession())!.id, main);
    expect((await db.watchActiveSession().first)!.id, main);
  });

  test('two active: the main id wins when given, wherever it sorts', () async {
    final older = await db.createSession(coverageMapId: mapId);
    final main = await db.createSession(coverageMapId: mapId);
    expect((await db.getActiveSession(mainId: () => main))!.id, main);
    expect((await db.watchActiveSession(mainId: () => main).first)!.id, main);
    expect((await db.getActiveSession(mainId: () => 999))!.id, older);
  });

  test('the second node\'s session alone is never "the" active one', () async {
    final main = await db.createSession(coverageMapId: mapId);
    final second = await db.createSession(coverageMapId: mapId);
    await db.endSession(main);
    expect(await db.getActiveSession(secondId: () => second), isNull);
    expect(await db.getActiveSession(), isNotNull,
        reason: 'without the hint it is the only active row');
  });

  test('the watch stream keeps going through two, one and none', () async {
    final seen = <int?>[];
    final errors = <Object>[];
    final sub = db
        .watchActiveSession()
        .listen((s) => seen.add(s?.id), onError: errors.add);
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 20));
    await settle();
    final main = await db.createSession(coverageMapId: mapId);
    await settle();
    final second = await db.createSession(coverageMapId: mapId);
    await settle();
    await db.endSession(second);
    await settle();
    await db.endSession(main);
    await settle();
    await sub.cancel();
    expect(errors, isEmpty);
    expect(seen, [null, main, null]);
  });
}
