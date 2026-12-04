// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/last_radio.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/ui/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_mesh_radio.dart';

void main() {
  testWidgets('sections: Radios first, Privacy just above About',
      (tester) async {
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 10)),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await tester.pumpAndSettle();

    // Radios starts with the connected radio and the switch, above Setup.
    final connectRow = find.textContaining('Connected: ');
    expect(connectRow, findsOneWidget);
    expect(find.text('Tap to switch to your other node'), findsOneWidget);
    expect(tester.getTopLeft(connectRow).dy,
        lessThan(tester.getTopLeft(find.text('Node Setup')).dy));

    // Backups have their own row under Radios.
    expect(find.text('Node backups'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Node Setup')).dy,
        lessThan(tester.getTopLeft(find.text('Node backups')).dy));
    // Keep screen on is automatic while recording; the switch is for always.
    expect(
        find.text('On while a session records; this keeps it on all the '
            'time.'),
        findsOneWidget);
    // "Count relayed packets" is gone (schema v12 stores every packet;
    // Base Mode reads keep direct ones only).
    expect(find.byKey(const ValueKey('settings-count-relayed')), findsNothing);
    expect(find.text('Count relayed packets'), findsNothing);

    double y(String header) => tester.getTopLeft(find.text(header).first).dy;
    // Section names are the panels' silkscreen header strips (caps).
    const order = [
      'MY NODES',
      'HARDWARE',
      'DISPLAY',
      'TERRAIN',
      'ACTIVE PROBING',
      'NOTIFICATIONS',
      'DATA',
      'PRIVACY',
      'ABOUT',
    ];
    for (var i = 1; i < order.length; i++) {
      expect(y(order[i - 1]), lessThan(y(order[i])),
          reason: '${order[i - 1]} should come before ${order[i]}');
    }
  });

  testWidgets('demo: Erase all app data is off (it would erase real files)',
      (tester) async {
    DemoMode.enabled = true;
    addTearDown(() => DemoMode.enabled = false);
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 10)),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await tester.pumpAndSettle();
    final tile = tester.widget<ListTile>(find.descendant(
        of: find.byKey(const ValueKey('erase-all-data')),
        matching: find.byType(ListTile)));
    expect(tile.enabled, isFalse);
    expect(find.textContaining('Not available in the demo'), findsOneWidget);
  });

  testWidgets('My nodes: Forget clears the role and the reconnect target',
      (tester) async {
    // Tester 2026-11-14: no way to remove a node the app remembers.
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      LastRadio.prefKey:
          '{"id":"BLE-BASE","name":"BASE","protocol":"meshtastic"}',
    });
    final prefs = await SharedPreferences.getInstance();
    final roles = RadioRoles(prefs);
    await roles.assign(RadioRole.base,
        nodeNum: 0xabcd1234, deviceId: 'BLE-BASE');
    await roles.assign(RadioRole.mobile, nodeNum: 10, deviceId: 'BLE-MOBILE');
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final radio = FakeMeshRadio(myNodeId: 10);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        meshRadioProvider.overrideWithValue(radio),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('my-node-base')), findsOneWidget);
    expect(find.byKey(const ValueKey('my-node-mobile')), findsOneWidget);
    expect(find.textContaining('!1234'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('forget-node-base')));
    await tester.pumpAndSettle();
    expect(find.textContaining('backups stay'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forget-node-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('my-node-base')), findsNothing);
    expect(find.byKey(const ValueKey('my-node-mobile')), findsOneWidget);
    final after = RadioRoles(prefs);
    expect(after.nodeOf(RadioRole.base), isNull);
    expect(after.deviceOf(RadioRole.base), isNull);
    expect(after.nodeOf(RadioRole.mobile), 10);
    expect(prefs.getString(LastRadio.prefKey), isNull);
    expect(radio.isReady, isTrue, reason: 'the mobile stays connected');
  });

  testWidgets('My nodes lists relay nodes; Forget drops one from the app',
      (tester) async {
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final roles = RadioRoles(prefs);
    await roles.assign(RadioRole.base, nodeNum: 20, deviceId: 'BLE-BASE');
    await roles.assign(RadioRole.mobile, nodeNum: 10, deviceId: 'BLE-MOBILE');
    await roles.putRelay(
        const RelayNode(nodeNum: 0x5eed0031, name: 'Solar', index: 1));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 10)),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await tester.pumpAndSettle();
    const key = ValueKey('my-node-relay-${0x5eed0031}');
    expect(find.byKey(key), findsOneWidget);
    expect(find.text('Relay node 1'), findsOneWidget);
    // Clear nodes list says the relays are kept too.
    expect(
        find.textContaining('base and relay nodes are kept'), findsOneWidget);

    await tester
        .tap(find.byKey(const ValueKey('forget-node-relay-${0x5eed0031}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Put the test mesh back'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forget-relay-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(key), findsNothing);
    expect(RadioRoles(prefs).relays, isEmpty);
    expect(RadioRoles(prefs).nodeOf(RadioRole.base), 20);
  });
}
