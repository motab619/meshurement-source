// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Field test 2026-11-24: the mobile had been factory-reset (new key), the
// phone still had its old key saved and Node Setup gave that to the base.
// The base then refused every ping with a NO_CHANNEL NAK and the app said
// nothing. Now the phone notes it when a role node's key changes or the
// base refuses, repairs its own side, and says which node needs Node Setup.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_contacts.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/admin.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/portnums.pbenum.dart' as pn;
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/stale_node_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'meshtastic/fake_meshtastic_transport.dart';

const mobileNum = 0x10;
const baseNum = 0x20;
final oldMobileKey = keyOf([0xA0]);
final newMobileKey = keyOf([0xA1]);
final baseKey = keyOf([0xB1]);

pb.User user(String name, List<int> key) =>
    pb.User(longName: name, publicKey: key);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late RadioRoles roles;
  late MeshtasticContacts contacts;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    roles = RadioRoles(prefs);
    contacts = MeshtasticContacts(prefs);
    await roles.assign(RadioRole.base, nodeNum: baseNum, deviceId: 'base-ble');
    await roles.assign(RadioRole.mobile,
        nodeNum: mobileNum, deviceId: 'mobile-ble');
    await contacts.save(mobileNum, user('Andy', oldMobileKey));
    await contacts.save(baseNum, user('Base', baseKey));
  });

  group('noting a changed key', () {
    test('the mobile\'s new key: the base holds the old one', () async {
      expect(StaleNodeKey.read(prefs), isNull);
      var notified = 0;
      void bump() => notified++;
      StaleNodeKey.changes.addListener(bump);
      addTearDown(() => StaleNodeKey.changes.removeListener(bump));
      await contacts.save(mobileNum, user('Andy', newMobileKey),
          replaceKey: true);
      final stale = StaleNodeKey.read(prefs)!;
      expect(stale.changed, mobileNum);
      expect(stale.holder, baseNum);
      expect(stale.holderRole, RadioRole.base);
      expect(stale.refused, isFalse);
      expect(notified, 1);
      expect(
          stale.message,
          'The base node has an old key for the mobile node, so pings '
          'between them will be refused. Connect to the base node and run '
          'Node Setup on it again.');
    });

    test('the base\'s new key: the mobile holds the old one', () async {
      await contacts.save(baseNum, user('Base', keyOf([0xB2])),
          replaceKey: true);
      final stale = StaleNodeKey.read(prefs)!;
      expect(stale.holderRole, RadioRole.mobile);
      expect(stale.message, contains('Connect to the mobile node'));
    });

    test('same key, a first key, another node, or one role: nothing',
        () async {
      await contacts.save(mobileNum, user('Renamed', oldMobileKey),
          replaceKey: true);
      await contacts.save(0x77, user('Relay', keyOf([1])), replaceKey: true);
      await contacts.save(0x77, user('Relay', keyOf([2])), replaceKey: true);
      expect(StaleNodeKey.read(prefs), isNull);
      await roles.clearNode(baseNum);
      await contacts.save(mobileNum, user('Andy', newMobileKey),
          replaceKey: true);
      expect(StaleNodeKey.read(prefs), isNull);
    });

    test('forgotten when the roles change', () async {
      await contacts.save(mobileNum, user('Andy', newMobileKey),
          replaceKey: true);
      expect(StaleNodeKey.read(prefs), isNotNull);
      await roles.assign(RadioRole.base, nodeNum: 0x30);
      expect(StaleNodeKey.read(prefs), isNull);
    });

    test('cleared when the fresh key is written to the holder', () async {
      await contacts.save(mobileNum, user('Andy', newMobileKey),
          replaceKey: true);
      // The old key again, or the key to another node: still stale.
      await contacts.delivered(mobileNum, user('Andy', oldMobileKey),
          to: baseNum);
      await contacts.delivered(mobileNum, user('Andy', newMobileKey),
          to: 0x77);
      expect(StaleNodeKey.read(prefs), isNotNull);
      await contacts.delivered(mobileNum, user('Andy', newMobileKey),
          to: baseNum);
      expect(StaleNodeKey.read(prefs), isNull);
    });
  });

  group('pings refused by the base', () {
    FakeMeshtasticTransport mobile(
            {required int nakFrom,
            pb.Routing_Error error = pb.Routing_Error.NO_CHANNEL}) =>
        FakeMeshtasticTransport(
          myNodeNum: mobileNum,
          nodes: [
            pb.NodeInfo(num: mobileNum, user: user('Andy', oldMobileKey)),
            pb.NodeInfo(num: baseNum, user: user('Base', baseKey)),
          ],
        )..onPacket = (p) =>
            p.to == baseNum && p.decoded.portnum == pn.PortNum.PRIVATE_APP
                ? [routingFrame(p, from: nakFrom, error: error)]
                : null;

    Future<(PingOutcome, FakeMeshtasticTransport)> ping(
        FakeMeshtasticTransport t) async {
      final radio = MeshtasticRadio(transport: t)..contacts = contacts;
      await radio.connect(const RadioDescriptor(id: 'mob', name: 'Andy'));
      final out = await radio
          .ping(baseNum, timeout: const Duration(seconds: 30))
          .timeout(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await radio.dispose();
      return (out, t);
    }

    List<pb.SharedContact> added(FakeMeshtasticTransport t) => [
          for (final m in t.localAdmin)
            if (m.hasAddContact()) m.addContact
        ];

    test('NO_CHANNEL from the base: noted, our side repaired', () async {
      final (out, t) = await ping(mobile(nakFrom: baseNum));
      expect(out.status, PingStatus.error);
      expect(out.errorReason, 'NO_CHANNEL');
      final stale = StaleNodeKey.read(prefs)!;
      expect(stale.holderRole, RadioRole.base);
      expect(stale.refused, isTrue);
      expect(
          stale.message,
          'The base node refuses this mobile node\'s pings: it has an old '
          'key for it. Connect to the base node and run Node Setup on it '
          'again.');
      // The cheap repair: the base's saved key written to our node (though
      // the phone's node list shows one) and our NodeInfo sent again.
      expect(added(t).single.nodeNum, baseNum);
      expect(added(t).single.user.publicKey, baseKey);
      expect(
          t.packets.where((p) =>
              p.to == baseNum &&
              p.decoded.portnum == pn.PortNum.NODEINFO_APP),
          hasLength(1));
    });

    test('NO_CHANNEL from our own node: not a key problem', () async {
      final (out, t) = await ping(mobile(nakFrom: mobileNum));
      expect(out.errorReason, 'NO_CHANNEL');
      expect(StaleNodeKey.read(prefs), isNull);
      expect(added(t), isEmpty);
    });

    test('an answered ping clears the note', () async {
      await contacts.save(mobileNum, user('Andy', newMobileKey),
          replaceKey: true);
      expect(StaleNodeKey.read(prefs), isNotNull);
      final (out, _) = await ping(
          mobile(nakFrom: baseNum, error: pb.Routing_Error.NONE));
      expect(out.status, PingStatus.received);
      expect(StaleNodeKey.read(prefs), isNull);
    });

    test('our node holds the old key: starting pings rewrites it', () async {
      final fresh = keyOf([0xB2]);
      await contacts.save(baseNum, user('Base', fresh), replaceKey: true);
      expect(StaleNodeKey.read(prefs)!.holderRole, RadioRole.mobile);
      final t = mobile(nakFrom: baseNum);
      final radio = MeshtasticRadio(transport: t)..contacts = contacts;
      await radio.connect(const RadioDescriptor(id: 'mob', name: 'Andy'));
      await radio.prepareToPing(baseNum);
      expect(added(t).single.user.publicKey, fresh);
      expect(StaleNodeKey.read(prefs), isNull);
      await radio.dispose();
    });
  });

  group('Node Setup', () {
    late Directory dir;
    late FakeMeshtasticTransport mobileT;
    late FakeMeshtasticTransport baseT;
    late MeshtasticRadio phone;

    FakeMeshtasticTransport node(int num, List<int> key, String name) =>
        FakeMeshtasticTransport(
          myNodeNum: num,
          nodes: [pb.NodeInfo(num: num, user: user(name, key))],
        );

    setUp(() {
      dir = Directory.systemTemp.createTempSync('stale_node_key');
      // The mobile was reset: its own key is the new one.
      mobileT = node(mobileNum, newMobileKey, 'Andy');
      baseT = node(baseNum, baseKey, 'MeshTest Base');
      phone = MeshtasticRadio(transport: mobileT)..contacts = contacts;
    });
    tearDown(() async {
      await phone.dispose();
      dir.deleteSync(recursive: true);
    });

    RadioProfileService service() => RadioProfileService(
        phone,
        prefs,
        RadioBackupService(directory: dir),
        (_) => MeshtasticRadio(transport: baseT),
        roles);

    test(
        'base flow: the mobile turns out to have a new key, so the last '
        'step sends the user back to the base', () async {
      final steps = <String>[];
      final s = service();
      await s.switchToAndApplyMobile(
          const RadioDescriptor(id: 'mobile-ble', name: 'Andy'),
          preset: MeshtasticPresets.longFast,
          allowRemoteChanges: false,
          onStep: steps.add);
      expect(steps, contains(RadioProfileService.baseHasOldKeyStep));
      expect(s.staleKey?.holderRole, RadioRole.base);
      expect(contacts.get(mobileNum)!.publicKey, newMobileKey);
    });

    test('a mobile whose key did not change: no such step', () async {
      await contacts.save(mobileNum, user('Andy', newMobileKey),
          replaceKey: true);
      await StaleNodeKey.clear(prefs);
      final steps = <String>[];
      await service().switchToAndApplyMobile(
          const RadioDescriptor(id: 'mobile-ble', name: 'Andy'),
          preset: MeshtasticPresets.longFast,
          allowRemoteChanges: false,
          onStep: steps.add);
      expect(steps, isNot(contains(RadioProfileService.baseHasOldKeyStep)));
      expect(StaleNodeKey.read(prefs), isNull);
    });

    test('setting up the base again gives it the new key and clears it',
        () async {
      await phone
          .connect(const RadioDescriptor(id: 'mobile-ble', name: 'Andy'));
      // The record is saved in the background on connect.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(StaleNodeKey.read(prefs)?.holderRole, RadioRole.base,
          reason: 'noted on connect, from the node\'s own record');
      await service().applyToBase(
          const RadioDescriptor(id: 'base-ble', name: 'Base'),
          preset: MeshtasticPresets.longFast,
          beaconSecs: 60,
          allowRemoteChanges: false,
          onStep: (_) {});
      final given = [
        for (final m in baseT.localAdmin)
          if (m.hasAddContact() && m.addContact.nodeNum == mobileNum)
            m.addContact.user.publicKey
      ];
      expect(given, [newMobileKey]);
      expect(StaleNodeKey.read(prefs), isNull);
    });
  });
}
