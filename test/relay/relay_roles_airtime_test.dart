// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Test mesh, phase T2: the relay list in RadioRoles, the put-back
// checklist's bookkeeping, and the airtime floors with relays.

import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshcore/meshcore_presets.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/airtime_model.dart';
import 'package:mesh_analyzer/services/data_erase_service.dart';
import 'package:mesh_analyzer/services/pro_entitlement.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/test_mesh_put_back.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_mesh_radio.dart';
import '../pro_entitlement_test.dart' show FakeStore;

RelayNode relay(int n, {int? index, String? ble}) => RelayNode(
    nodeNum: n, name: 'Relay node $n', index: index ?? n, deviceId: ble);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late RadioRoles roles;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    roles = RadioRoles(prefs);
  });

  group('RadioRoles relays', () {
    test('none by default; existing two-node prefs untouched', () async {
      await roles.assign(RadioRole.base, nodeNum: 10, deviceId: 'A');
      await roles.assign(RadioRole.mobile, nodeNum: 20, deviceId: 'B');
      expect(roles.relays, isEmpty);
      expect(prefs.containsKey(RadioRoles.relaysKey), isFalse);
      expect(roles.nextRelayIndex, 1);
      expect(roles.nextRelayNeedsPro(), isFalse);
      expect(RadioRoles.relayHopsIn(prefs), 0);
      expect(roles.testHopLimit, 1, reason: 'never 0: one hop without relays');
    });

    test('test hop limit: one per relay, at most 3', () async {
      await roles.putRelay(relay(30, index: 1));
      expect(roles.testHopLimit, 1);
      await roles.putRelay(relay(31, index: 2));
      expect(roles.testHopLimit, 2);
      for (var i = 3; i <= RadioRoles.maxRelays; i++) {
        await roles.putRelay(relay(30 + i, index: i));
      }
      expect(RadioRoles.testHopLimitIn(prefs), RadioRoles.maxRelayHops);
    });

    test('put, read back from prefs, notify, remove', () async {
      var notified = 0;
      roles.addListener(() => notified++);
      await roles.putRelay(relay(30, index: 1, ble: 'R1'));
      expect(notified, 1);
      final again = RadioRoles(prefs);
      expect(again.relays.single.nodeNum, 30);
      expect(again.relayOfDevice('R1')?.label, 'Relay 1');
      expect(again.relayOfNode(30)?.name, 'Relay node 30');
      expect(again.nextRelayIndex, 2);
      expect(roles.nextRelayNeedsPro(), isTrue, reason: 'one is free');
      await roles.removeRelay(30);
      expect(notified, 2);
      expect(roles.relays, isEmpty);
      expect(prefs.containsKey(RadioRoles.relaysKey), isFalse);
    });

    test('at most six; numbers are reused after a removal', () async {
      for (var i = 1; i <= RadioRoles.maxRelays; i++) {
        await roles.putRelay(relay(100 + i, index: i));
      }
      expect(roles.canAddRelay, isFalse);
      expect(() => roles.putRelay(relay(200, index: 7)), throwsStateError);
      // Setting up one that is already a relay replaces it.
      await roles.putRelay(relay(103, index: 3).copyWith(name: 'new'));
      expect(roles.relays, hasLength(6));
      expect(roles.relayOfNode(103)?.name, 'new');
      await roles.removeRelay(102);
      expect(roles.nextRelayIndex, 2);
      expect(RadioRoles.relayHopsIn(prefs), RadioRoles.maxRelayHops);
    });

    test('one node, one role', () async {
      await roles.assign(RadioRole.base, nodeNum: 10, deviceId: 'A');
      // The base becoming a relay stops being the base.
      await roles.putRelay(relay(10, index: 1, ble: 'A'));
      expect(roles.nodeOf(RadioRole.base), isNull);
      expect(roles.deviceOf(RadioRole.base), isNull);
      // A relay becoming the mobile leaves the relays.
      await roles.assign(RadioRole.mobile, nodeNum: 10, deviceId: 'A');
      expect(roles.relays, isEmpty);
      expect(roles.roleOfNode(10), RadioRole.mobile);
    });

    test('clearNode and learn cover relays', () async {
      await roles.putRelay(relay(30, index: 1));
      final radio = FakeMeshRadio(myNodeId: 30);
      await radio.connect(const RadioDescriptor(id: 'NEW', name: 'r'));
      await roles.learn(radio);
      expect(roles.relayOfDevice('NEW')?.nodeNum, 30);
      expect(roles.relayOf(radio)?.index, 1);
      expect(roles.roleOf(radio), isNull, reason: 'not base or mobile');
      await roles.clearNode(30);
      expect(roles.relays, isEmpty);
    });

    test('position: pin or the node\'s GPS, JSON round trip', () async {
      await roles.putRelay(relay(30, index: 1));
      await roles.setRelayPosition(30,
          lat: 33.5, lon: -116.3, source: RelayPositionSource.pin,
          at: DateTime.utc(2026, 11, 20));
      final r = RadioRoles(prefs).relayOfNode(30)!;
      expect(r.hasPosition, isTrue);
      expect(r.lat, 33.5);
      expect(r.positionSource, RelayPositionSource.pin);
      expect(r.positionAt?.isAtSameMomentAs(DateTime.utc(2026, 11, 20)), isTrue);
      expect(RelayNode.fromJson(r.toJson())!.lon, -116.3);
      expect(RelayPositionSource.fromDb('node_gps'),
          RelayPositionSource.nodeGps);
    });

    test('a broken pref reads as no relays', () async {
      await prefs.setString(RadioRoles.relaysKey, 'not json');
      expect(roles.relays, isEmpty);
    });

    test('kept by Erase all, with the put-back checklist', () {
      expect(RadioRoles.prefKeys, contains(RadioRoles.relaysKey));
      expect(DataEraseService.keptPrefs, contains(RadioRoles.relaysKey));
      expect(DataEraseService.keptPrefs, contains(TestMeshPutBack.prefKey));
    });
  });

  group('TestMeshPutBack', () {
    test('lists mobile, base, relays; a restored node stays ticked', () async {
      await roles.assign(RadioRole.base, nodeNum: 10);
      await roles.assign(RadioRole.mobile, nodeNum: 20);
      await roles.putRelay(relay(30, index: 1));
      final store = TestMeshPutBack(prefs);
      var list = await store.sync(roles, nameOf: (n) => 'n$n');
      expect([for (final e in list) e.role], [
        TestMeshRole.mobile,
        TestMeshRole.base,
        TestMeshRole.relay,
      ]);
      expect(list.last.name, 'Relay 1 · Relay node 30');

      await store.markRestored(30);
      await roles.clearNode(30); // what the put-back does
      list = await store.sync(roles);
      expect(list.firstWhere((e) => e.nodeNum == 30).restored, isTrue);
      expect(list.firstWhere((e) => e.nodeNum == 10).restored, isFalse);

      // Set up again after a put-back: unticked.
      await roles.putRelay(relay(30, index: 1));
      list = await store.sync(roles);
      expect(list.firstWhere((e) => e.nodeNum == 30).restored, isFalse);

      // A forgotten relay stays on the list.
      await roles.removeRelay(30);
      list = await store.sync(roles);
      expect(list.any((e) => e.nodeNum == 30), isTrue);

      await store.clear();
      expect((await store.sync(roles)).map((e) => e.nodeNum), [20, 10]);
    });
  });

  group('AirtimeModel floors with relays', () {
    final presets = [
      ...MeshtasticPresets.testPresets,
      null,
    ];

    test('0 relays: exactly the two-node numbers', () {
      for (final p in presets) {
        final ping = AirtimeModel.pingAirtimeMsFor(p);
        expect(AirtimeModel.minIntervalSecFor(p, relaysAllowed: 0),
            max(5, (ping / 1000 / 0.05).ceil()));
        expect(AirtimeModel.minIntervalSecFor(p),
            AirtimeModel.minIntervalSecFor(p, relaysAllowed: 0));
        expect(AirtimeModel.fastestIntervalSecFor(p, relaysAllowed: 0),
            max(2, (2 * ping / 1000).ceil() + 1));
      }
      final mc = MeshCoreModulations.fast.radioPreset;
      expect(
          AirtimeModel.minIntervalSecFor(mc,
              protocol: RadioProtocol.meshcore, relaysAllowed: 0),
          AirtimeModel.minIntervalForAirtime(AirtimeModel.traceAirtimeMs(mc)));
    });

    test('n relays: the whole exchange × (n + 1) against 5 %, min 5 s', () {
      for (final p in presets) {
        final exchange = 2 * AirtimeModel.pingAirtimeMsFor(p);
        for (final n in [1, 2, 3]) {
          expect(AirtimeModel.minIntervalSecFor(p, relaysAllowed: n),
              max(5, (exchange * (n + 1) / 1000 / 0.05).ceil()),
              reason: '${p?.id} with $n relays');
          expect(AirtimeModel.fastestIntervalSecFor(p, relaysAllowed: n),
              max(2, (exchange * (n + 1) / 1000).ceil() + 1));
        }
        // More relays never lowers the floor.
        expect(AirtimeModel.minIntervalSecFor(p, relaysAllowed: 2),
            greaterThanOrEqualTo(AirtimeModel.minIntervalSecFor(p, relaysAllowed: 1)));
      }
      // Long Fast, 1 relay: about 4 ping airtimes, so ~4× the old floor.
      expect(
          AirtimeModel.minIntervalSecFor(MeshtasticPresets.longFast,
              relaysAllowed: 1),
          greaterThan(
              3 * AirtimeModel.minIntervalSecFor(MeshtasticPresets.longFast)));
    });

    Future<int> effective(int relays, int requested) async {
      final values = <String, Object>{};
      if (relays > 0) {
        values[RadioRoles.relaysKey] = '[${[
          for (var i = 1; i <= relays; i++)
            '{"node":${100 + i},"name":"r","index":$i}'
        ].join(',')}]';
      }
      SharedPreferences.setMockInitialValues(values);
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final radio = FakeMeshRadio()..currentPreset = MeshtasticPresets.longFast;
      final container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        proEntitlementProvider.overrideWithValue(
            ProEntitlement(prefs: prefs, store: FakeStore(), proOverride: true)),
      ]);
      addTearDown(() async {
        container.dispose();
        await db.close();
      });
      return container
          .read(sessionManagerProvider)
          .effectivePingIntervalSec(requested);
    }

    test('SessionManager passes the relays in RadioRoles, at most 3',
        () async {
      const lf = MeshtasticPresets.longFast;
      // Never faster than recommended: the 30 s default, or the relays'
      // longer airtime floor.
      int floor(int relays) => max(AppConstants.defaultPingIntervalSec,
          AirtimeModel.lowestIntervalSecFor(lf, relaysAllowed: relays));
      expect(await effective(0, 1), floor(0));
      expect(await effective(1, 1), floor(1));
      expect(await effective(3, 1), floor(3));
      expect(await effective(5, 1), floor(3));
      expect(floor(3), greaterThan(AppConstants.defaultPingIntervalSec));
      // A longer request is kept.
      expect(await effective(1, 600), 600);
    });
  });
}
