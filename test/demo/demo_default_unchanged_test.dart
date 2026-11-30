// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The default demo (the website screenshots) is seeded as it always was:
// the test mesh and Network Mode data only come with their own screens.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/demo/cove_data.dart';
import 'package:mesh_analyzer/demo/demo_mesh_screens.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/demo/demo_seeder.dart';
import 'package:mesh_analyzer/demo/demo_walk.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(AppDatabase, ProviderContainer)> seed(String screen) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  DemoMode.screen = screen;
  DemoMeshScreens.ids = null;
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final c = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    sharedPreferencesProvider.overrideWithValue(prefs),
  ]);
  final radio = c.read(meshRadioProvider);
  await DemoSeeder.run(
    db: db,
    radio: radio,
    sessions: c.read(sessionManagerProvider),
    monitor: c.read(outOfRangeMonitorProvider),
    gps: c.read(gpsServiceProvider),
    airtime: c.read(airtimeMeterProvider),
    channelKey: await RadioProfileService(radio, prefs).obtainChannelKey(),
  );
  return (db, c);
}

int rowsOf(List<DemoRow> rows) => rows.length;

void main() {
  tearDown(() {
    DemoMode.screen = 'map';
    DemoMeshScreens.ids = null;
  });

  for (final screen in const ['map', 'coverage', 'pings', 'compare', 'radio']) {
    test('$screen: one map, the three cove sessions, nothing else',
        () async {
      final (db, c) = await seed(screen);
      addTearDown(() async {
        c.dispose();
        await db.close();
      });
      expect(DemoMeshScreens.ids, isNull);
      final maps = await db.getAllCoverageMaps();
      expect(maps.map((m) => m.name), ['La Quinta Cove']);
      final sessions = await db.getSessionsForMap(maps.single.id);
      expect(sessions, hasLength(3));
      final byName = {for (final s in sessions) s.name: s};
      for (final (name, rows) in [
        ('Cove drive, stock stubby', coveDriveStubby),
        ('Cove drive, 5.8 dBi whip', coveDriveWhip),
        ('Canyon walk', coveCanyonWalk),
      ]) {
        final s = byName[name]!;
        final events = await db.getEventsForSession(s.id,
            includeMisses: true, includeRelayed: true);
        expect(events, hasLength(rowsOf(rows)), reason: name);
        expect(await db.getSessionRelays(s.id), isEmpty);
        expect(s.probeKind, isNull);
      }
      // The live drive records, as before.
      expect(c.read(sessionManagerProvider).activeSession?.name,
          'Cove drive, stock stubby');
    });
  }

  test('a mesh screen adds its two maps', () async {
    final (db, c) = await seed('relays');
    addTearDown(() async {
      c.dispose();
      await db.close();
    });
    expect((await db.getAllCoverageMaps()).map((m) => m.name), [
      'La Quinta Cove',
      'La Quinta Cove – test mesh',
      'Cove drive',
    ]);
    expect(DemoMeshScreens.ids, isNotNull);
  });
}
