// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Node Setup's second node, as a newcomer meets it (assessment
// 2026-11-15, A7 to A10, B8, C1): an empty scan, the pairing PIN, a failed
// connect, which role the second node gets, and the end of the setup.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_node.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/secret_store.dart';
import 'package:mesh_analyzer/services/stale_node_key.dart';
import 'package:mesh_analyzer/services/test_channel_key.dart';
import 'package:mesh_analyzer/ui/screens/radio_setup_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_location_backend.dart';
import 'fakes/fake_mesh_radio.dart';
import 'fakes/fake_radio_scanner.dart';

/// A radio whose connect waits for [gate] and then fails with [error]
/// (a node that is off, or a wrong PIN).
class _FailingConnectRadio extends FakeMeshRadio {
  _FailingConnectRadio(this.gate, this.error)
      : super(state: RadioConnectionState.disconnected);

  final Completer<void> gate;
  final Object error;

  @override
  Future<void> connect(RadioDescriptor radio) async {
    await gate.future;
    throw error;
  }
}

/// A connected radio whose next connect (the phone switching to the
/// mobile in the base flow) fails.
class _SwitchFailsRadio extends FakeMeshRadio {
  _SwitchFailsRadio() : super(myNodeId: 10);

  bool failNext = false;

  @override
  Future<void> connect(RadioDescriptor radio) async {
    if (failNext) throw Exception('Peer removed pairing information');
    return super.connect(radio);
  }
}

/// Secure storage that answers only once [gate] is done.
class _SlowStore extends MemorySecretStore {
  _SlowStore(this.gate);

  final Completer<void> gate;

  @override
  Future<String?> read(String name) async {
    await gate.future;
    return super.read(name);
  }
}

void main() {
  const t1000 = RadioDescriptor(id: 'B', name: 'T1000-E');

  late ProviderContainer container;

  Future<FakeMeshRadio> pump(
    WidgetTester tester, {
    RadioRole? initialRole,
    Map<String, Object> prefsValues = const {},
    List<RadioDescriptor> found = const [],
    MeshRadio Function(RadioProtocol)? factory,
    FakeMeshRadio? connected,
    SecretStore? secrets,
  }) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(prefsValues);
    final prefs = await SharedPreferences.getInstance();
    final radio = connected ?? FakeMeshRadio(myNodeId: 10);
    await radio.connect(const RadioDescriptor(id: 'A', name: 'a'));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        if (secrets != null)
          testChannelKeyProvider
              .overrideWithValue(TestChannelKey(secrets, prefs)),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        radioScannerProvider.overrideWithValue(FakeRadioScanner(found)),
        if (factory != null) radioFactoryProvider.overrideWithValue(factory),
        gpsServiceProvider.overrideWithValue(GpsService(
            backend: FakeLocationBackend(
                permission: LocationPermission.whileInUse))),
      ],
      child: MaterialApp(home: RadioSetupScreen(initialRole: initialRole)),
    ));
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(
        tester.element(find.byType(RadioSetupScreen)));
    return radio;
  }

  group('A7: an empty scan', () {
    testWidgets('says nothing was found, what to try, and scans again',
        (tester) async {
      // Only the connected node answers: it is left out of the list.
      await pump(tester,
          prefsValues: {baseNodePrefKey: 20},
          found: const [RadioDescriptor(id: 'A', name: 'a')]);
      expect(find.byKey(const ValueKey('setup-scan-empty')), findsNothing);
      await tester.tap(find.text('Find base node'));
      await tester.pumpAndSettle();
      final text = tester
          .widget<Text>(find.byKey(const ValueKey('setup-scan-empty')))
          .data!;
      expect(text, contains('No other node found'));
      expect(text, contains('switched on'));
      expect(text, contains('not connected to another phone or app'));
      expect(find.byKey(const ValueKey('setup-scan-again')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('setup-scan-again')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('setup-scan-empty')), findsOneWidget);
    });

    testWidgets('the mobile flow says the same', (tester) async {
      await pump(tester, initialRole: RadioRole.base);
      await tester.tap(find.text('Find mobile node'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('setup-scan-empty')), findsOneWidget);
    });

    testWidgets('a found node lists, no empty message', (tester) async {
      await pump(tester, found: const [t1000]);
      await tester.tap(find.text('Find base node'));
      await tester.pumpAndSettle();
      expect(find.text('T1000-E'), findsOneWidget);
      expect(find.byKey(const ValueKey('setup-scan-empty')), findsNothing);
    });
  });

  group('A8 and A10: connecting the second node', () {
    testWidgets(
        'shows the PIN hint while connecting; a failed connect changed '
        'nothing and offers Try again', (tester) async {
      final gate = Completer<void>();
      var connects = 0;
      await pump(tester, found: const [t1000], factory: (_) {
        connects++;
        return _FailingConnectRadio(gate, Exception('Peer removed pairing'));
      });
      await tester.tap(find.text('Find base node'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('T1000-E'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pump();
      await tester.pump();
      final pin = tester
          .widget<Text>(find.byKey(const ValueKey('setup-pin-hint')))
          .data!;
      expect(pin, contains('PIN'));
      expect(pin, contains('123456'));
      expect(pin, contains('without a screen'));

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('setup-pin-hint')), findsNothing);
      expect(
          find.textContaining('Couldn\'t connect to T1000-E'), findsOneWidget);
      expect(find.byKey(const ValueKey('setup-half-configured')), findsNothing);
      expect(find.textContaining('half-configured'), findsNothing);
      expect(find.textContaining('Nothing was changed on T1000-E'),
          findsOneWidget);
      // The PIN sentence again, with the failure.
      expect(find.textContaining('123456'), findsOneWidget);
      expect(connects, 1);
      await tester.tap(find.byKey(const ValueKey('setup-try-again')));
      await tester.pumpAndSettle();
      expect(connects, 2, reason: 'Try again connects again');
    });

    testWidgets('a failure after writing began keeps the warning, named',
        (tester) async {
      final radio = await pump(tester);
      radio.displayName = 'MeshTest Mobile';
      radio.applyError = StateError('lost the link');
      await tester.tap(find.text('Apply to this node'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(
          find.text('MeshTest Mobile may be half-configured. Power-cycle it, '
              'then use Backups → Restore or run Node Setup again.'),
          findsOneWidget);
      expect(find.byKey(const ValueKey('setup-try-again')), findsNothing);
    });
  });

  group('A9: the role the second node gets', () {
    testWidgets('a base recorded elsewhere: Mobile is preselected',
        (tester) async {
      await pump(tester, prefsValues: {baseNodePrefKey: 20});
      expect(find.text('Apply to this node'), findsOneWidget);
      expect(find.text('Set up this node as base'), findsNothing);
    });

    testWidgets('a mobile recorded elsewhere and no base: Base is preselected',
        (tester) async {
      await pump(tester, prefsValues: {RadioRoles.mobileNodeKey: 20});
      expect(find.text('Set up this node as base'), findsOneWidget);
    });

    testWidgets('a choice made for the first node does not carry over',
        (tester) async {
      // Base flow on node 10, which became the base; step 2 then failed and
      // the second node was connected by hand.
      final radio = await pump(tester,
          initialRole: RadioRole.base, prefsValues: {baseNodePrefKey: 10});
      expect(find.text('Find mobile node'), findsOneWidget);
      radio.setState(RadioConnectionState.disconnected);
      await tester.pump();
      radio.myNodeId = 30;
      await radio.connect(const RadioDescriptor(id: 'C', name: 'c'));
      await tester.pumpAndSettle();
      expect(find.text('Find base node'), findsOneWidget);
      expect(find.text('Apply to this node'), findsOneWidget);
      expect(find.text('Set up this node as base'), findsNothing);
    });

    testWidgets('making a second node the base names the base it replaces',
        (tester) async {
      await pump(tester, prefsValues: {baseNodePrefKey: 20});
      await tester.tap(find.text('Base'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set up this node as base'));
      await tester.pumpAndSettle();
      final warning = tester
          .widget<Text>(find.byKey(const ValueKey('setup-swap-warning')))
          .data!;
      expect(warning, contains('Your base node is'));
      expect(warning, contains('replaces it'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });
  });

  group('B8: remote changes', () {
    testWidgets('base first: the confirm does not promise the grant',
        (tester) async {
      await pump(tester, initialRole: RadioRole.base);
      await tester.tap(find.text('Set up this node as base'));
      await tester.pumpAndSettle();
      expect(find.textContaining('goes into the base\'s admin list'),
          findsNothing);
      expect(find.textContaining('can\'t be allowed yet'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('connected to the mobile, the greyed row offers Allow',
        (tester) async {
      await pump(tester, prefsValues: {
        baseNodePrefKey: 20,
        RadioRoles.baseDeviceKey: 'BASE',
        RadioRoles.mobileNodeKey: 10,
      });
      expect(find.byKey(const ValueKey('remote-change-unavailable')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('allow-remote-now')), findsOneWidget);
      expect(find.textContaining('tap Allow'), findsOneWidget);
      // The button works although the row is greyed out (the fake mobile's
      // key is unknown, so the service refuses before connecting).
      await tester.tap(find.byKey(const ValueKey('allow-remote-now')));
      await tester.pumpAndSettle();
      expect(
          find.textContaining('public key isn\'t known yet'), findsOneWidget);
      expect(find.textContaining('half-configured'), findsNothing);
    });
  });

  // Field test 2026-11-24.
  group('an old key at the other node', () {
    testWidgets(
        'both roles recorded but the base holds an old key: a '
        'warning, and no Done', (tester) async {
      await pump(tester, prefsValues: {
        baseNodePrefKey: 20,
        RadioRoles.mobileNodeKey: 10,
        StaleNodeKey.prefKey: '10:20',
      });
      // The banner is a WARNING note now: its caption and this sentence.
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('stale-key-banner')),
              matching: find.text(
                  'The base node has an old key for the mobile node, so pings '
                  'between them will be refused. Connect to the base node and '
                  'run Node Setup on it again.')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('setup-finished')), findsNothing);
      expect(find.byKey(const ValueKey('setup-done')), findsNothing);

      // Node Setup wrote the fresh key to the base: done after all.
      await tester.runAsync(
          () => StaleNodeKey.clear(container.read(sharedPreferencesProvider)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stale-key-banner')), findsNothing);
      expect(find.byKey(const ValueKey('setup-done')), findsOneWidget);
    });

    testWidgets('no note: no warning', (tester) async {
      await pump(tester, prefsValues: {
        baseNodePrefKey: 20,
        RadioRoles.mobileNodeKey: 10,
      });
      expect(find.byKey(const ValueKey('stale-key-banner')), findsNothing);
    });
  });

  group('base flow, step 2 fails', () {
    testWidgets('says the mobile is not set up yet and offers Try again',
        (tester) async {
      final radio = _SwitchFailsRadio();
      await pump(tester,
          initialRole: RadioRole.base,
          prefsValues: {baseNodePrefKey: 10},
          found: const [t1000],
          connected: radio);
      radio.failNext = true;
      await tester.tap(find.text('Find mobile node'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('T1000-E'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(
          find.textContaining('Couldn\'t connect to T1000-E'), findsOneWidget);
      final note = tester
          .widget<Text>(find.byKey(const ValueKey('setup-failure-note')))
          .data!;
      expect(note, RadioSetupScreen.mobileNotSetUpNote);
      expect(note, contains('mobile node is NOT set up yet'));
      expect(find.byKey(const ValueKey('setup-try-again')), findsOneWidget);
      expect(find.textContaining('Both nodes are set up'), findsNothing);
    });
  });

  group('busy from the tap', () {
    testWidgets('a first status line and a spinner before the first step',
        (tester) async {
      final gate = Completer<void>();
      await pump(tester, secrets: _SlowStore(gate));
      await tester.tap(find.text('Apply to this node'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // Nothing reported yet: the screen still says it is working.
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('setup-starting')))
              .data,
          'Starting…');
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('setup-busy')),
              matching: find.text('Starting…')),
          findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('setup-busy')), findsNothing);
      expect(find.byKey(const ValueKey('setup-starting')), findsNothing);
    });
  });

  group('C1: the end of Node Setup', () {
    testWidgets('both nodes set up: "Next: make a map" and a filled Done',
        (tester) async {
      await pump(tester, prefsValues: {
        baseNodePrefKey: 20,
        RadioRoles.mobileNodeKey: 10,
      });
      expect(
          find.text(
              'Both nodes are set up. Next: make a map and start a session.'),
          findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Done'), findsOneWidget);
      // The steps are outlined: Done is the thing to do now.
      expect(find.widgetWithText(OutlinedButton, 'Apply to this node'),
          findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Find base node'),
          findsOneWidget);
      container.read(mainTabProvider.notifier).state = 0;
      await tester.tap(find.byKey(const ValueKey('setup-done')));
      await tester.pumpAndSettle();
      expect(container.read(mainTabProvider), 1);
    });

    testWidgets('one node set up: no Done yet', (tester) async {
      await pump(tester, prefsValues: {baseNodePrefKey: 20});
      expect(find.byKey(const ValueKey('setup-done')), findsNothing);
    });
  });
}
