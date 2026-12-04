// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Results tab folds each kind of map to the newest three (Andy
// 2026-11-30); "Show all N" opens the section and "Show fewer" folds it.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/ui/screens/coverage_map_list_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('newest three first, then Show all and Show fewer',
      (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'onboarding_checklist_hidden_v1': true});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    for (var i = 1; i <= 5; i++) {
      await db.createCoverageMap(name: 'Map $i');
    }
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        meshLinkStateProvider.overrideWith(
            (ref) => Stream.value(RadioConnectionState.disconnected)),
      ],
      child: const MaterialApp(home: CoverageMapListScreen()),
    ));
    await tester.pumpAndSettle();

    for (final n in ['Map 5', 'Map 4', 'Map 3']) {
      expect(find.text(n), findsOneWidget);
    }
    expect(find.text('Map 2'), findsNothing);
    expect(find.text('Map 1'), findsNothing);
    expect(tester.getTopLeft(find.text('Map 5')).dy,
        lessThan(tester.getTopLeft(find.text('Map 3')).dy));

    final toggle = find.byKey(const ValueKey('map-section-toggle-link'));
    expect(find.descendant(of: toggle, matching: find.text('Show all 5')),
        findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Map 1'), findsOneWidget);
    expect(find.descendant(of: toggle, matching: find.text('Show fewer')),
        findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Map 1'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
