// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/rig_math.dart';
import 'package:mesh_analyzer/services/rig_presets.dart';
import 'package:mesh_analyzer/ui/screens/rig_profiles_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_mesh_radio.dart';
import 'layout/window_sizes.dart';

RigPreset _preset(String id) => rigPresets.firstWhere((p) => p.id == id);

void main() {
  group('micro-coax cable', () {
    test('sits right after None / direct', () {
      expect(cableTypes[0].key, 'none');
      expect(cableTypes[1].key, 'micro113');
      expect(cableTypeFor('micro113').lossDbPerM, 1.8);
    });
  });

  group('stock presets', () {
    test('every row of the research table is there, ids and names unique', () {
      expect(rigPresets, hasLength(16));
      expect(rigPresets.map((p) => p.id).toSet(), hasLength(16));
      expect(rigPresets.map((p) => p.name).toSet(), hasLength(16));
    });

    test('cable keys, models and figures are sane', () {
      final keys = cableTypes.map((c) => c.key).toSet();
      for (final p in rigPresets) {
        expect(keys, contains(p.cableType), reason: p.id);
        expect(supportedRadioModels, contains(p.nodeModel), reason: p.id);
        expect(p.gainDbi, inInclusiveRange(-3, 6), reason: p.id);
        if (p.gainDbi868 != null) {
          expect(p.gainDbi868, inInclusiveRange(-3, 6), reason: p.id);
        }
        expect(p.cableLengthM, inInclusiveRange(0, 1), reason: p.id);
        if (p.cableType == 'none') expect(p.cableLengthM, 0, reason: p.id);
        expect(p.connectorCount, inInclusiveRange(0, 4), reason: p.id);
        expect(p.sourceNote, isNotEmpty, reason: p.id);
        expect(p.maker, isNotEmpty, reason: p.id);
      }
    });

    test('net gains match the research table within 0.1 dB', () {
      // "Net (approx.)" column of stock-configs.md, 915 MHz.
      const expected = {
        't1000e': 0.4,
        'solar-p1': 1.7,
        'solar-p1-kit-cable': 1.3,
        'wio-l1': 1.7,
        'wio-l1-pro': 2.7,
        'heltec-v3': 1.9,
        'heltec-t114': 1.9,
        'heltec-t114-shell': -0.4,
        'muzi-h1-stubby': -0.4,
        'muzi-h1-whip': 1.8,
        'rak-rubber': 1.6,
        'rak-pcb': -0.3,
        't-echo': -1.3,
        't-beam-sma': -1.1,
        't-beam-ufl': -1.4,
        't-beam-supreme': -0.1,
      };
      expect(expected.keys.toSet(), rigPresets.map((p) => p.id).toSet());
      for (final e in expected.entries) {
        expect(
            rigNetGainDb(_preset(e.key).specFor(null)), closeTo(e.value, 0.1),
            reason: e.key);
      }
    });

    test('868 MHz gain is used only in the 863-870 band', () {
      final v3 = _preset('heltec-v3');
      expect(v3.gainFor(null), 2.0);
      expect(v3.gainFor(906.875), 2.0);
      expect(v3.gainFor(869.525), 1.9);
      expect(_preset('t-echo').gainFor(868), 0);
      expect(_preset('heltec-t114-shell').gainFor(868), -1.5);
      // No 868 figure: the 915 one everywhere.
      expect(_preset('t1000e').gainFor(868), 0.4);
    });

    test('grouped by maker in list order', () {
      expect(rigPresetsByMaker.keys,
          ['Seeed', 'Heltec', 'Muzi Works', 'RAK', 'LILYGO']);
      expect(
          rigPresetsByMaker.values.expand((l) => l).length, rigPresets.length);
    });
  });

  testWidgets('picking a preset fills the form and Save creates the profile',
      (tester) async {
    await setWindow(tester, phone);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    final radio = FakeMeshRadio(myNodeId: 10);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        databaseProvider.overrideWithValue(db),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RigEditScreen()),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('rig-preset-info')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('rig-preset-picker')));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('rig-preset-heltec-v3'));
    await tester.scrollUntilVisible(row, 200,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey('rig-preset-list')),
            matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    // Form filled, net gain shown, source and the honest line under it.
    expect(find.widgetWithText(TextField, 'Heltec V3, boxed spring antenna'),
        findsOneWidget);
    expect(find.widgetWithText(TextField, 'Heltec V3'), findsOneWidget);
    expect(find.widgetWithText(TextField, '2'), findsOneWidget);
    expect(find.widgetWithText(TextField, '0.03'), findsOneWidget);
    expect(find.text(formatGainDb(1.846)), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('rig-preset-info')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Confidence: Low'), findsOneWidget);
    expect(find.textContaining('At 868 MHz this antenna is 1.9 dBi'),
        findsOneWidget);
    expect(find.textContaining('not measured'), findsOneWidget);

    // Nothing saved until Save.
    expect(
        await tester.runAsync(() => db.select(db.rigProfiles).get()), isEmpty);
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final rows =
        (await tester.runAsync(() => db.select(db.rigProfiles).get()))!;
    expect(rows, hasLength(1));
    final r = rows.single;
    expect(r.name, 'Heltec V3, boxed spring antenna');
    expect(r.radioModel, 'Heltec V3');
    expect(r.antennaGainDbi, 2.0);
    expect(r.cableType, 'micro113');
    expect(r.cableLengthM, 0.03);
    expect(r.connectorCount, 1);
    expect(r.connectorLossDb, 0.1);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('an EU 868 node gets the 868 MHz gain', (tester) async {
    await setWindow(tester, phone);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final radio = FakeMeshRadio(myNodeId: 10)
      ..regionName = 'EU_868'
      ..regionFrequencyMHz = 869.525;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
      ],
      child: const MaterialApp(home: RigEditScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rig-preset-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rig-preset-t1000e')));
    await tester.pumpAndSettle();
    // T1000-E has no 868 figure: 0.4 stays.
    expect(find.widgetWithText(TextField, '0.4'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('rig-preset-picker')));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('rig-preset-t-echo'));
    await tester.scrollUntilVisible(row, 200,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey('rig-preset-list')),
            matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'T-Echo'), findsOneWidget);
    expect(find.widgetWithText(TextField, '0'), findsWidgets);
    await tester.ensureVisible(find.byKey(const ValueKey('rig-preset-info')));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('868 MHz figure (0 dBi) is used'), findsOneWidget);
  });

  testWidgets('picking a hardware model fills in its stock setup',
      (tester) async {
    await setWindow(tester, phone);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 10)),
      ],
      child: const MaterialApp(home: RigEditScreen()),
    ));
    await tester.pumpAndSettle();
    final model = find.widgetWithText(TextField, 'Hardware model');

    // One stock setup: filled straight away.
    await tester.enterText(model, 'T1000');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seeed T1000-E').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'T1000-E, built-in antenna'),
        findsOneWidget);
    expect(
        find.widgetWithText(TextField, 'Internal PCB antenna'), findsOneWidget);
    expect(find.widgetWithText(TextField, '0.4'), findsOneWidget);

    // A full model name in the field still lists every model.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(model);
    await tester.pumpAndSettle();
    expect(find.text('Heltec V3'), findsOneWidget);

    // Two stock setups: asked which, and the name follows the pick.
    await tester.enterText(model, 'Solar');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seeed Solar Node P1').last);
    await tester.pumpAndSettle();
    expect(find.text('Fill in the stock antenna and cable'), findsOneWidget);
    expect(find.byKey(const ValueKey('rig-preset-t1000e')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('rig-preset-solar-p1')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Solar Node P1, stock antenna'),
        findsOneWidget);
    expect(find.widgetWithText(TextField, 'Stock rubber rod (2 dBi)'),
        findsOneWidget);
    expect(find.widgetWithText(TextField, '0.06'), findsOneWidget);
  });

  testWidgets('a name the user typed is kept when a model is picked',
      (tester) async {
    await setWindow(tester, phone);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 10)),
      ],
      child: const MaterialApp(home: RigEditScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Roof node');
    await tester.enterText(
        find.widgetWithText(TextField, 'Hardware model'), 'T1000');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seeed T1000-E').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Roof node'), findsOneWidget);
    expect(
        find.widgetWithText(TextField, 'Internal PCB antenna'), findsOneWidget);
  });

  testWidgets('editing an existing profile offers no preset picker',
      (tester) async {
    await setWindow(tester, phone);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final rig = RigProfile(
      id: 1,
      name: 'Mine',
      role: rigRoleEither,
      radioModel: 'Heltec V3',
      antennaName: '',
      antennaGainDbi: 5,
      cableType: 'none',
      cableLengthM: 0,
      connectorCount: 0,
      connectorLossDb: 0.1,
      notes: '',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      archived: false,
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 10)),
      ],
      child: MaterialApp(home: RigEditScreen(rig: rig)),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rig-preset-picker')), findsNothing);
  });
}
