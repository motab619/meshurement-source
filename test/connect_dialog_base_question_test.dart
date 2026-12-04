// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The connect list asks before connecting the phone to the base node,
// except from Node Setup and the backups, where that is the point
// (assessment 2026-11-15, B9).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/ble/radio_scanner.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/ui/widgets/connection_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_mesh_radio.dart';
import 'fakes/fake_radio_scanner.dart';

const _permissions = MethodChannel('flutter.baseflow.com/permissions/methods');

void main() {
  const base = RadioDescriptor(id: 'BASE', name: 'MeshTest Base');

  Future<void> openList(WidgetTester tester,
      {required bool askAboutBase}) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Bluetooth permission granted.
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(_permissions, (call) async => 1);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(_permissions, null));
    SharedPreferences.setMockInitialValues({RadioRoles.baseDeviceKey: 'BASE'});
    final prefs = await SharedPreferences.getInstance();
    final radio =
        FakeMeshRadio(myNodeId: 10, state: RadioConnectionState.disconnected);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        radioScannerProvider.overrideWithValue(FakeRadioScanner(const [base])),
        bleAdapterStateProvider
            .overrideWith((ref) => Stream.value(RadioAdapterState.on)),
        activeSessionProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showConnectDialog(context, askAboutBase: askAboutBase),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('MeshTest Base').first);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('from the map: asks, and the way out is "Back to the list"',
      (tester) async {
    await openList(tester, askAboutBase: true);
    expect(find.text('That\'s your base node'), findsOneWidget);
    expect(find.text('Back to the list'), findsOneWidget);
    expect(find.text('Pick the mobile'), findsNothing);
    await tester.tap(find.text('Back to the list'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('CONNECT TO A NODE'), findsOneWidget,
        reason: 'the list is still open');
  });

  testWidgets('from Node Setup or the backups: no question', (tester) async {
    await openList(tester, askAboutBase: false);
    expect(find.text('That\'s your base node'), findsNothing);
  });
}
