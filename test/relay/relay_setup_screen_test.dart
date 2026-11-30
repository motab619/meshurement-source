// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Node Setup's relay card (test mesh, T2): shown once the mobile and the
// base are set up, one relay free and the 2nd to 6th behind Pro, remove,
// the MeshCore sentence; and the "Put the test mesh back" checklist.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_node.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/pro_entitlement.dart';
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/test_mesh_put_back.dart';
import 'package:mesh_analyzer/ui/screens/pro_paywall_screen.dart';
import 'package:mesh_analyzer/ui/screens/radio_setup_screen.dart';
import 'package:mesh_analyzer/ui/screens/test_mesh_put_back_screen.dart';
import 'package:mesh_analyzer/ui/widgets/pro_tag.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_location_backend.dart';
import '../fakes/fake_mesh_radio.dart';
import '../fakes/fake_radio_scanner.dart';
import '../pro_entitlement_test.dart' show FakeStore;
import '../radio_backup_test.dart' show sampleMeshtastic;

const relayDevice = RadioDescriptor(id: 'R', name: 'Solar Node');

String relaysJson(int n) => '[${[
      for (var i = 1; i <= n; i++)
        '{"node":${100 + i},"name":"MeshTest Relay $i","index":$i,"ble":"ble-$i"}'
    ].join(',')}]';

void main() {
  late SharedPreferences prefs;
  late FakeRadioScanner scanner;

  Future<FakeMeshRadio> pump(
    WidgetTester tester, {
    int relays = 0,
    bool pro = false,
    RadioProtocol protocol = RadioProtocol.meshtastic,
    bool mobileConnected = true,
    bool base = true,
    Widget? home,
  }) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      RadioRoles.mobileNodeKey: 10,
      RadioRoles.mobileDeviceKey: 'A',
      if (base) baseNodePrefKey: 20,
      if (base) RadioRoles.baseDeviceKey: 'B',
      if (relays > 0) RadioRoles.relaysKey: relaysJson(relays),
    });
    prefs = await SharedPreferences.getInstance();
    scanner = FakeRadioScanner(const [relayDevice]);
    final radio =
        FakeMeshRadio(myNodeId: mobileConnected ? 10 : 99, protocol: protocol);
    await radio.connect(RadioDescriptor(
        id: mobileConnected ? 'A' : 'Z', name: 'a', protocol: protocol));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        radioScannerProvider.overrideWithValue(scanner),
        // Not a Meshtastic radio: the relay setup refuses after connecting.
        radioFactoryProvider
            .overrideWithValue((_) => FakeMeshRadio(myNodeId: 30)),
        proEntitlementProvider.overrideWithValue(
            ProEntitlement(prefs: prefs, store: FakeStore(), proOverride: pro)),
        gpsServiceProvider.overrideWithValue(GpsService(
            backend: FakeLocationBackend(
                permission: LocationPermission.whileInUse))),
      ],
      child: MaterialApp(home: home ?? const RadioSetupScreen()),
    ));
    if (home == null) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
    return radio;
  }

  Finder key(String k) => find.byKey(ValueKey(k));

  testWidgets('no relay card until the mobile and the base are set up',
      (tester) async {
    await pump(tester, base: false);
    expect(key('setup-card-relays'), findsNothing);
    expect(key('relay-add'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    expect(key('setup-card-relays'), findsOneWidget);
    expect(key('relay-add'), findsOneWidget);
  });

  testWidgets('the first relay is free: Add a relay scans and lists nodes',
      (tester) async {
    await pump(tester);
    expect(key('relay-add'), findsOneWidget);
    expect(find.descendant(of: key('relay-add'), matching: find.byType(ProTag)),
        findsNothing);
    await tester.tap(key('relay-add'));
    await tester.pumpAndSettle();
    expect(scanner.scans, hasLength(1));
    // The result is listed in the relay card, not under the base step.
    expect(
        find.descendant(
            of: key('setup-card-relays'), matching: key('setup-result-R')),
        findsOneWidget);
    expect(find.byType(ProPaywallScreen), findsNothing);

    // Tap it: the confirm names Relay 1 and what is written.
    await tester.tap(key('setup-result-R'));
    await tester.pumpAndSettle();
    expect(find.text('Set up Solar Node as Relay 1?'), findsOneWidget);
    expect(find.textContaining('relay that passes every packet on'),
        findsOneWidget);
    await tester.tap(key('relay-confirm'));
    await tester.pumpAndSettle();
    // The fake factory's node isn't Meshtastic: the service's sentence.
    expect(
        find.textContaining('MeshCore repeaters are set up'), findsOneWidget);
  });

  testWidgets('a second relay without Pro opens the paywall, not a scan',
      (tester) async {
    await pump(tester, relays: 1);
    expect(key('relay-row-101'), findsOneWidget);
    expect(find.descendant(of: key('relay-add'), matching: find.byType(ProTag)),
        findsOneWidget);
    await tester.tap(key('relay-add'));
    await tester.pumpAndSettle();
    expect(find.byType(ProPaywallScreen), findsOneWidget);
    expect(
        tester.widget<ProPaywallScreen>(find.byType(ProPaywallScreen)).feature,
        ProFeature.multipleRelays);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(scanner.scans, isEmpty);
  });

  testWidgets('with Pro a second relay scans; six is the most', (tester) async {
    await pump(tester, relays: 1, pro: true);
    expect(find.descendant(of: key('relay-add'), matching: find.byType(ProTag)),
        findsNothing);
    await tester.tap(key('relay-add'));
    await tester.pumpAndSettle();
    expect(scanner.scans, hasLength(1));
    expect(find.byType(ProPaywallScreen), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, relays: 6, pro: true);
    expect(key('relay-add'), findsNothing);
    expect(key('relay-max'), findsOneWidget);
  });

  testWidgets(
      'existing relays are never locked: rows and remove work '
      'without Pro', (tester) async {
    await pump(tester, relays: 3);
    for (final n in [101, 102, 103]) {
      expect(key('relay-row-$n'), findsOneWidget);
    }
    await tester.tap(key('relay-remove-102'));
    await tester.pumpAndSettle();
    await tester.tap(key('relay-remove-confirm'));
    await tester.pumpAndSettle();
    expect(key('relay-row-102'), findsNothing);
    expect(RadioRoles(prefs).relays.map((r) => r.nodeNum), [101, 103]);
    // Still on the put-back list.
    final list = await TestMeshPutBack(prefs).sync(RadioRoles(prefs));
    expect(list.any((e) => e.nodeNum == 102), isTrue);
  });

  testWidgets('adding needs the phone on the mobile', (tester) async {
    await pump(tester, mobileConnected: false);
    expect(key('relay-needs-mobile'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(key('relay-add')).onPressed, isNull);
  });

  testWidgets('MeshCore: one sentence, no Add', (tester) async {
    await pump(tester, protocol: RadioProtocol.meshcore);
    expect(key('relay-meshcore-note'), findsOneWidget);
    expect(find.text(RadioProfileService.relayMeshCoreMessage), findsOneWidget);
    expect(key('relay-add'), findsNothing);
  });

  testWidgets('Put the test mesh back lists every node with its state',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('putback');
    addTearDown(() => dir.deleteSync(recursive: true));
    final service = RadioBackupService(directory: dir);
    await tester.runAsync(() async {
      // Originals for the connected mobile (10) and the relay (101).
      await service.store(sampleMeshtastic(node: 10));
      await service.store(sampleMeshtastic(node: 101));
    });
    await pump(tester,
        relays: 1, home: TestMeshPutBackScreen(service: service));
    for (var i = 0; i < 20 && key('put-back-row-10').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    for (final n in [10, 20, 101]) {
      expect(key('put-back-row-$n'), findsOneWidget);
    }
    // Connected to the mobile, which has an original: Put back.
    expect(key('put-back-node-10'), findsOneWidget);
    // The relay: connect to it first. The base: no original on this
    // phone, so no button.
    expect(key('put-back-connect-101'), findsOneWidget);
    expect(key('put-back-connect-20'), findsNothing);
    expect(find.textContaining('no original backup on this phone'),
        findsOneWidget);
    expect(find.textContaining('Still on MeshTest'), findsNWidgets(3));
  });

  test('Pro feature: last in the enum and on the paywall', () {
    // Appended after reportStyles; never reordered.
    expect(ProFeature.values.indexOf(ProFeature.multipleRelays),
        ProFeature.values.indexOf(ProFeature.reportStyles) + 1);
    expect(proIncludedFeatures, contains(ProFeature.multipleRelays));
  });
}
