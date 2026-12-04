// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Node Setup as a front-panel procedure in its main states: a fresh
// mobile, applying (step under way), a failure, and both set up (DONE).
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel_screens/settings/

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshcore/meshcore_presets.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_node.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/secret_store.dart';
import 'package:mesh_analyzer/services/test_channel_key.dart';
import 'package:mesh_analyzer/ui/screens/radio_setup_screen.dart';

import '../../fakes/fake_location_backend.dart';
import '../../fakes/fake_mesh_radio.dart';
import '../../fakes/fake_radio_scanner.dart';
import 'render_harness.dart';

/// Secure storage that never answers: the apply stays on its first step.
class _StuckStore extends MemorySecretStore {
  @override
  Future<String?> read(String name) => Completer<String?>().future;
}

/// A radio that reports two steps and then fails while writing.
class _FailingRadio extends FakeMeshRadio {
  _FailingRadio() : super(myNodeId: 10);

  @override
  Future<BeaconConfig?> applyTestProfile(TestProfile profile,
      {void Function(String step)? onStep}) async {
    onStep?.call('Saving a backup of MeshTest Mobile');
    onStep?.call('Writing the MeshTest channel');
    throw StateError('The node stopped answering');
  }
}

void main() {
  setUpAll(loadPanelFonts);

  late SharedPreferences prefs;
  late FakeMeshRadio radio;

  Future<void> seed(Map<String, Object> values, {FakeMeshRadio? r}) async {
    SharedPreferences.setMockInitialValues(values);
    prefs = await SharedPreferences.getInstance();
    radio = r ?? FakeMeshRadio(myNodeId: 10);
    radio.displayName = 'MeshTest Mobile';
    await radio.connect(const RadioDescriptor(id: 'A', name: 'a'));
  }

  List<Override> overrides({SecretStore? secrets}) => [
        if (secrets != null)
          testChannelKeyProvider
              .overrideWithValue(TestChannelKey(secrets, prefs)),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        radioScannerProvider.overrideWithValue(FakeRadioScanner(const [])),
        gpsServiceProvider.overrideWithValue(GpsService(
            backend: FakeLocationBackend(
                permission: LocationPermission.whileInUse))),
      ];

  Future<void> tapApply(WidgetTester tester) async {
    await tester.scrollUntilVisible(find.text('Apply to this node'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Apply to this node'));
    await tester.pump();
    await tester.ensureVisible(find.text('Apply to this node'));
    await tester.tap(find.text('Apply to this node'));
    for (var i = 0; i < 10 && find.text('Apply').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Apply'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // MeshCore (Andy 2026-11-30: settings line, role keys and the test
  // frequency wrapped mid-phrase on a phone).
  for (final rc in standardCases('node-setup-meshcore')) {
    testWidgets('Node Setup ${rc.file}', (tester) async {
      await seed({},
          r: FakeMeshRadio(
              myNodeId: 10,
              protocol: RadioProtocol.meshcore,
              currentPreset: MeshCoreModulations.fast.radioPreset));
      await renderScreen(tester, rc,
          home: () => const RadioSetupScreen(),
          overrides: overrides,
          tallHeight: 3000);
    });
  }

  for (final rc in standardCases('node-setup-fresh')) {
    testWidgets('Node Setup ${rc.file}', (tester) async {
      await seed({});
      await renderScreen(tester, rc,
          home: () => const RadioSetupScreen(),
          overrides: overrides,
          tallHeight: 3000);
    });
  }

  for (final rc in [
    const RenderCase('node-setup-applying', phoneSize),
    const RenderCase('node-setup-applying', phoneSize, dark: false),
  ]) {
    testWidgets('Node Setup ${rc.file}', (tester) async {
      await seed({});
      await renderScreen(tester, rc,
          home: () => const RadioSetupScreen(),
          overrides: () => overrides(secrets: _StuckStore()),
          afterPump: tapApply,
          check: () =>
              expect(find.byKey(const ValueKey('setup-busy')), findsOneWidget),
          tallHeight: 3200);
    });
  }

  for (final rc in [
    const RenderCase('node-setup-failed', phoneSize),
    const RenderCase('node-setup-failed', narrowSize, dark: false, scale: 1.3),
  ]) {
    testWidgets('Node Setup ${rc.file}', (tester) async {
      await seed({baseNodePrefKey: 20}, r: _FailingRadio());
      await renderScreen(tester, rc,
          home: () => const RadioSetupScreen(),
          overrides: overrides,
          afterPump: tapApply,
          check: () =>
              expect(find.textContaining('half-configured'), findsOneWidget),
          tallHeight: 4200);
    });
  }

  for (final rc in [
    const RenderCase('node-setup-done', phoneSize),
    const RenderCase('node-setup-done', phoneSize, dark: false),
    const RenderCase('node-setup-done', ipadSize),
  ]) {
    testWidgets('Node Setup ${rc.file}', (tester) async {
      await seed({baseNodePrefKey: 20, RadioRoles.mobileNodeKey: 10});
      await renderScreen(tester, rc,
          home: () => const RadioSetupScreen(),
          overrides: overrides,
          afterPump: (t) => t.scrollUntilVisible(
              find.byKey(const ValueKey('setup-done')), 400,
              scrollable: find.byType(Scrollable).first),
          check: () =>
              expect(find.byKey(const ValueKey('setup-done')), findsOneWidget),
          tallHeight: 3800);
    });
  }
}
