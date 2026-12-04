// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Live map's test mesh buttons: "I'm at this relay" (with a picker when
// there are several) and "Trace route now" (Meshtastic sessions, never on
// the public channel).

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/trace_route_now.dart';
import 'package:mesh_analyzer/ui/widgets/test_mesh_live_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_location_backend.dart';
import 'fakes/fake_mesh_radio.dart';
import 'layout/window_sizes.dart';

const solar = 0xA1B2C329, roof = 0x0D0E0F44, baseNum = 0xBA5E;

class _FixedGps extends GpsService {
  Position? fix;
  @override
  Position? get lastPosition => fix;
}

void main() {
  late AppDatabase db;
  late FakeMeshRadio radio;
  late SharedPreferences prefs;
  late _FixedGps gps;
  late List<int?> hopLimits;

  Future<Session?> setUpWorld(WidgetTester tester,
      {List<RelayNode> relays = const [],
      String? protocol,
      String mode = 'base'}) async {
    await setWindow(tester, phone);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final roles = RadioRoles(prefs);
    for (final r in relays) {
      await roles.putRelay(r);
    }
    radio = FakeMeshRadio();
    gps = _FixedGps();
    hopLimits = [];
    return (await tester.runAsync<Session?>(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      if (protocol == null) return null;
      final base = await db.upsertNode(nodeId: baseNum, longName: 'Base');
      final mapId = await db.createCoverageMap(name: 'Park');
      final sid = await db.createSession(
          coverageMapId: mapId,
          baseNodeId: base,
          protocol: protocol,
          mode: mode);
      return db.getSessionById(sid);
    }));
  }

  Future<void> pump(WidgetTester tester, Session? session) async {
    addTearDown(() => tester.runAsync(db.close));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        gpsServiceProvider.overrideWithValue(gps),
        activeSessionProvider.overrideWith((ref) => Stream.value(session)),
        traceRouteNowProvider.overrideWith((ref) => TraceRouteNow(
              db: db,
              radio: radio,
              roles: ref.watch(radioRolesProvider.notifier),
              trace: (target, {hopLimit}) async {
                hopLimits.add(hopLimit);
                return const TracerouteResult(
                  target: baseNum,
                  route: [solar],
                  snrTowards: [6, -2],
                  snrBack: [-1],
                  roundTrip: Duration(seconds: 3),
                );
              },
            )),
      ],
      child: const MaterialApp(
        home: Scaffold(
          floatingActionButton: TestMeshFabs(),
        ),
      ),
    ));
    await settle(tester);
  }

  testWidgets('no relays, no session: nothing', (tester) async {
    await pump(tester, await setUpWorld(tester));
    expect(find.byKey(const ValueKey('im-at-relay')), findsNothing);
    expect(find.byKey(const ValueKey('trace-route-now')), findsNothing);
  });

  testWidgets('relays before the walk: "I\'m at this relay" picks one',
      (tester) async {
    await pump(
        tester,
        await setUpWorld(tester, relays: const [
          RelayNode(nodeNum: solar, name: 'Solar', index: 1),
          RelayNode(nodeNum: roof, name: 'Roof', index: 2),
        ]));
    expect(find.byKey(const ValueKey('trace-route-now')), findsNothing);
    final pin = find.byKey(const ValueKey('im-at-relay'));
    expect(pin, findsOneWidget);

    // No fix yet: says so.
    await tester.tap(pin);
    await settle(tester);
    expect(find.textContaining('No GPS fix yet'), findsOneWidget);

    gps.fix = FakeLocationBackend.at(33.71, -116.21);
    await tester.tap(pin);
    await settle(tester);
    expect(find.text('Which relay are you standing at?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pick-relay-$roof')));
    await settle(tester);
    expect(find.text('Pinned Roof here.'), findsOneWidget);
    final placed = RadioRoles(prefs).relayOfNode(roof)!;
    expect((placed.lat, placed.lon, placed.positionSource),
        (33.71, -116.21, RelayPositionSource.pin));
  });

  testWidgets('Meshtastic session: trace route to the base, shown as text',
      (tester) async {
    final s = await setUpWorld(tester,
        relays: const [RelayNode(nodeNum: solar, name: 'Solar', index: 1)],
        protocol: 'meshtastic');
    await pump(tester, s);
    await tester.tap(find.byKey(const ValueKey('trace-route-now')));
    await settle(tester);
    expect(hopLimits, [1]);
    expect(find.byKey(const ValueKey('trace-route-result')), findsOneWidget);
    expect(find.text('You → Solar (6 dB) → Base (−2 dB)\nBase → You (−1 dB)'),
        findsOneWidget);
  });

  testWidgets('on the public channel: refused, nothing sent', (tester) async {
    final s = await setUpWorld(tester, protocol: 'meshtastic');
    radio.onPublicChannel = true;
    await pump(tester, s);
    await tester.tap(find.byKey(const ValueKey('trace-route-now')));
    await settle(tester);
    expect(find.textContaining('public channel'), findsOneWidget);
    expect(hopLimits, isEmpty);
  });

  testWidgets('Survey session: neither key (no base node to trace to)',
      (tester) async {
    final s = await setUpWorld(tester,
        relays: const [RelayNode(nodeNum: solar, name: 'Solar', index: 1)],
        protocol: 'meshtastic',
        mode: 'network');
    await pump(tester, s);
    expect(find.byKey(const ValueKey('trace-route-now')), findsNothing);
    expect(find.byKey(const ValueKey('im-at-relay')), findsNothing);
    expect(find.textContaining('no base node'), findsNothing);
  });

  testWidgets('Link test keys are panel hard keys with labels',
      (tester) async {
    final s = await setUpWorld(tester,
        relays: const [RelayNode(nodeNum: solar, name: 'Solar', index: 1)],
        protocol: 'meshtastic');
    await pump(tester, s);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('trace-route-now')),
            matching: find.text('TRACE')),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('im-at-relay')),
            matching: find.text('AT RELAY')),
        findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.bySemanticsLabel('Trace route now'), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('trace-route-now'))).height,
        greaterThanOrEqualTo(56));
  });

  testWidgets('MeshCore session: neither button', (tester) async {
    final s = await setUpWorld(tester,
        relays: const [RelayNode(nodeNum: solar, name: 'Solar', index: 1)],
        protocol: 'meshcore');
    await pump(tester, s);
    expect(find.byKey(const ValueKey('trace-route-now')), findsNothing);
    expect(find.byKey(const ValueKey('im-at-relay')), findsNothing);
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}
