// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Test mesh, phase T2 (setup half): the relay profile's write order (the
// ROUTER rebroadcast trap), the mobile as CLIENT_MUTE, and Node Setup's
// "Add a relay" through RadioProfileService, against the scripted
// Meshtastic transport.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_contacts.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/admin.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/config.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_mesh_radio.dart';
import '../meshtastic/fake_meshtastic_transport.dart';

const mobileNum = 0x10;
const baseNum = 0x20;
const relayNum = 0x30;
final mobileKey = keyOf([0xA1]);
final baseKey = keyOf([0xB1]);
final relayKey = keyOf([0xC1]);

typedef Kind = pb.AdminMessage_PayloadVariant;

FakeMeshtasticTransport fakeNode(int num, List<int> key, String name,
        {List<pb.NodeInfo> others = const []}) =>
    FakeMeshtasticTransport(
      myNodeNum: num,
      nodes: [
        pb.NodeInfo(num: num, user: pb.User(longName: name, publicKey: key)),
        ...others,
      ],
      security: pb.Config_SecurityConfig(
          publicKey: key, privateKey: keyOf([num, 0xEE])),
    );

Future<MeshtasticRadio> connectTo(FakeMeshtasticTransport t, String id) async {
  final radio = MeshtasticRadio(transport: t);
  await radio.connect(RadioDescriptor(id: id, name: id));
  expect(radio.isReady, isTrue);
  return radio;
}

TestProfile profile({bool base = false, bool relay = false}) => TestProfile(
      channelName: 'MeshTest',
      channelKey: Uint8List.fromList(List.filled(32, 7)),
      preset: MeshtasticPresets.longFast,
      isBase: base,
      isRelay: relay,
      radioLongName: relay ? 'MeshTest Relay 1' : null,
      radioShortName: relay ? 'RLY1' : null,
    );

List<pb.Config_DeviceConfig> deviceWrites(FakeMeshtasticTransport t) => [
      for (final m in t.localAdmin)
        if (m.hasSetConfig() && m.setConfig.hasDevice()) m.setConfig.device
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('testDeviceConfig', () {
    test('mobile CLIENT_MUTE, base CLIENT, relay CLIENT relaying all', () {
      final current = pb.Config_DeviceConfig(
          role: pb.Config_DeviceConfig_Role.TRACKER,
          nodeInfoBroadcastSecs: 900);
      final mobile = MeshtasticRadio.testDeviceConfig(profile(), current);
      expect(mobile.role, pb.Config_DeviceConfig_Role.CLIENT_MUTE);
      expect(mobile.rebroadcastMode,
          pb.Config_DeviceConfig_RebroadcastMode.LOCAL_ONLY);
      final base = MeshtasticRadio.testDeviceConfig(profile(base: true), current);
      expect(base.role, pb.Config_DeviceConfig_Role.CLIENT);
      expect(
          base.rebroadcastMode, pb.Config_DeviceConfig_RebroadcastMode.LOCAL_ONLY);
      final relay =
          MeshtasticRadio.testDeviceConfig(profile(relay: true), current);
      // Not ROUTER: an ESP32 router turns Bluetooth off (bench 2026-11-23).
      expect(relay.role, pb.Config_DeviceConfig_Role.CLIENT);
      expect(relay.rebroadcastMode, pb.Config_DeviceConfig_RebroadcastMode.ALL);
      // Every test node is quiet.
      for (final d in [mobile, base, relay]) {
        expect(d.buzzerMode, pb.Config_DeviceConfig_BuzzerMode.DISABLED);
      }
      // The rest of the node's own device settings are kept.
      expect(relay.nodeInfoBroadcastSecs, 900);
      expect(current.role, pb.Config_DeviceConfig_Role.TRACKER,
          reason: 'the cached config is not changed');
    });
  });

  group('applyTestProfile write order', () {
    late MeshtasticRadio radio;
    tearDown(() => radio.dispose());

    test('relay: CLIENT + ALL written once in the one transaction', () async {
      final t = fakeNode(relayNum, relayKey, 'Solar');
      radio = await connectTo(t, 'relay');
      bool? granted;
      final steps = <String>[];
      final beacon = await radio.applyTestProfile(profile(relay: true),
          onStep: steps.add,
          remoteAdminKey: mobileKey,
          onRemoteAdmin: (ok) => granted = ok);
      expect(beacon, isNull, reason: 'a relay sends no beacon');

      final kinds = [for (final m in t.localAdmin) m.whichPayloadVariant()];
      final begin = kinds.indexOf(Kind.beginEditSettings);
      final commit = kinds.indexOf(Kind.commitEditSettings);
      expect(begin, greaterThanOrEqualTo(0));
      expect(commit, kinds.length - 1);
      expect(kinds.where((k) => k == Kind.commitEditSettings), hasLength(1),
          reason: 'one reboot');

      // One device write inside the transaction (CLIENT has no role
      // defaults that touch relaying).
      final deviceAt = [
        for (final (i, m) in t.localAdmin.indexed)
          if (m.hasSetConfig() && m.setConfig.hasDevice()) i
      ];
      expect(deviceAt, hasLength(1));
      expect(deviceAt.first, greaterThan(begin));
      expect(deviceAt.last, lessThan(commit));
      for (final d in deviceWrites(t)) {
        expect(d.role, pb.Config_DeviceConfig_Role.CLIENT);
        expect(d.rebroadcastMode, pb.Config_DeviceConfig_RebroadcastMode.ALL);
      }
      // Module settings come after the role, so the router defaults the
      // role change installs don't win over them.
      final telemetryAt = t.localAdmin.indexWhere(
          (m) => m.hasSetModuleConfig() && m.setModuleConfig.hasTelemetry());
      expect(telemetryAt, greaterThan(deviceAt.last));
      final rangeTest = t.localAdmin
          .firstWhere(
              (m) => m.hasSetModuleConfig() && m.setModuleConfig.hasRangeTest())
          .setModuleConfig
          .rangeTest;
      expect(rangeTest.enabled, isFalse);

      // No GPS write (only the mobile's GPS is turned on).
      expect(
          t.localAdmin.where((m) => m.hasSetConfig() && m.setConfig.hasPosition()),
          isEmpty);
      // The mobile's key as admin key, in the same transaction.
      expect(granted, isTrue);
      final security = t.localAdmin
          .where((m) => m.hasSetConfig() && m.setConfig.hasSecurity())
          .single
          .setConfig
          .security;
      expect(security.adminKey, [mobileKey]);
      final owner = t.localAdmin.where((m) => m.hasSetOwner()).single.setOwner;
      expect(owner.longName, 'MeshTest Relay 1');
      expect(owner.shortName, 'RLY1');
      expect(steps, contains(startsWith('Making it a relay')));
    });

    test('mobile: CLIENT_MUTE, written once, never an admin key', () async {
      final t = fakeNode(mobileNum, mobileKey, 'Mobile');
      radio = await connectTo(t, 'mobile');
      bool? granted;
      await radio.applyTestProfile(profile(),
          remoteAdminKey: baseKey, onRemoteAdmin: (ok) => granted = ok);
      final writes = deviceWrites(t);
      expect(writes, hasLength(1));
      expect(writes.single.role, pb.Config_DeviceConfig_Role.CLIENT_MUTE);
      expect(writes.single.rebroadcastMode,
          pb.Config_DeviceConfig_RebroadcastMode.LOCAL_ONLY);
      expect(granted, isNull);
      expect(
          t.localAdmin.where((m) => m.hasSetConfig() && m.setConfig.hasSecurity()),
          isEmpty);
    });

    test('base: CLIENT, written once', () async {
      final t = fakeNode(baseNum, baseKey, 'Base');
      radio = await connectTo(t, 'base');
      await radio.applyTestProfile(profile(base: true));
      final writes = deviceWrites(t);
      expect(writes, hasLength(1));
      expect(writes.single.role, pb.Config_DeviceConfig_Role.CLIENT);
    });
  });

  group('restore puts a role back so it sticks', () {
    test('a ROUTER original from another role: device twice, then modules',
        () async {
      final t = fakeNode(relayNum, relayKey, 'Solar');
      final radio = await connectTo(t, 'relay');
      addTearDown(radio.dispose);
      radio.configs[pb.Config_PayloadVariant.device] = pb.Config(
          device: pb.Config_DeviceConfig(
              role: pb.Config_DeviceConfig_Role.CLIENT_MUTE));
      final original = (await RadioBackupService().snapshot(radio))
          as MeshtasticBackup;
      final backup = MeshtasticBackup(
        path: '/x',
        nodeNum: relayNum,
        radioName: 'Solar',
        savedAt: DateTime.utc(2026, 11, 1),
        reason: 'test',
        channels: original.channels,
        lora: original.lora,
        rangeTest: original.rangeTest,
        telemetry: original.telemetry,
        device: pb.Config_DeviceConfig(
            role: pb.Config_DeviceConfig_Role.ROUTER,
            rebroadcastMode: pb.Config_DeviceConfig_RebroadcastMode.LOCAL_ONLY),
      );
      await RadioBackupService().restore(radio, backup, onStep: (_) {});
      final writes = deviceWrites(t);
      expect(writes, hasLength(2));
      expect(writes.every((d) => d.role == pb.Config_DeviceConfig_Role.ROUTER),
          isTrue);
      expect(
          writes.every((d) =>
              d.rebroadcastMode ==
              pb.Config_DeviceConfig_RebroadcastMode.LOCAL_ONLY),
          isTrue);
    });
  });

  group('RadioProfileService.applyToRelay', () {
    late SharedPreferences prefs;
    late RadioRoles roles;
    late Directory dir;
    late FakeMeshtasticTransport mobileT;
    late FakeMeshtasticTransport relayT;
    late MeshtasticRadio mobile;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      roles = RadioRoles(prefs);
      dir = Directory.systemTemp.createTempSync('relay_backups');
      mobileT = fakeNode(mobileNum, mobileKey, 'MeshTest Mobile', others: [
        pb.NodeInfo(
            num: baseNum,
            user: pb.User(longName: 'MeshTest Base', publicKey: baseKey)),
      ]);
      relayT = fakeNode(relayNum, relayKey, 'Solar Node');
      mobile = await connectTo(mobileT, 'mobile-ble');
      await roles.assign(RadioRole.mobile, nodeNum: mobileNum, deviceId: 'mobile-ble');
      await roles.assign(RadioRole.base, nodeNum: baseNum, deviceId: 'base-ble');
      await roles.recordSetup(RadioRole.base,
          presetId: 'MEDIUM_FAST', region: 'US');
      final contacts = MeshtasticContacts(prefs);
      await contacts.save(mobileNum, pb.User(longName: 'M', publicKey: mobileKey));
      await contacts.save(baseNum, pb.User(longName: 'B', publicKey: baseKey));
    });
    tearDown(() async {
      await mobile.dispose();
      dir.deleteSync(recursive: true);
    });

    RadioProfileService service({MeshRadio Function()? relay}) =>
        RadioProfileService(
            mobile,
            prefs,
            RadioBackupService(directory: dir),
            (_) => relay?.call() ?? MeshtasticRadio(transport: relayT),
            roles);

    test('backs up, keys, CLIENT relaying all, grant, remembered as Relay 1',
        () async {
      final steps = <String>[];
      final relay = await service().applyToRelay(
          const RadioDescriptor(id: 'relay-ble', name: 'Solar Node'),
          onStep: steps.add);
      expect(relay.nodeNum, relayNum);
      expect(relay.index, 1);
      expect(relay.name, 'MeshTest Relay 1');
      expect(relay.deviceId, 'relay-ble');
      expect(relay.remoteAdminNode, mobileNum);
      expect(roles.relays.single.nodeNum, relayNum);
      expect(roles.relayOfDevice('relay-ble')?.label, 'Relay 1');

      // Backed up first.
      final backups = await RadioBackupService(directory: dir).list();
      expect(backups.single.nodeNum, relayNum);
      expect(steps.indexWhere((s) => s.startsWith('Backing up')),
          lessThan(steps.indexWhere((s) => s.startsWith('Making it a relay'))));

      // The relay gets the mobile's and the base's keys...
      final contactsAdded = [
        for (final m in relayT.localAdmin)
          if (m.hasAddContact()) m.addContact.nodeNum
      ];
      expect(contactsAdded, containsAll([mobileNum, baseNum]));
      // ...and the mobile gets the relay's.
      final toMobile = [
        for (final m in mobileT.localAdmin)
          if (m.hasAddContact()) m.addContact
      ];
      expect(toMobile.single.nodeNum, relayNum);
      expect(toMobile.single.user.publicKey, relayKey);

      // The base's preset, CLIENT + ALL once.
      final lora = relayT.localAdmin
          .firstWhere((m) => m.hasSetConfig() && m.setConfig.hasLora())
          .setConfig
          .lora;
      expect(lora.modemPreset, pb.Config_LoRaConfig_ModemPreset.MEDIUM_FAST);
      final writes = deviceWrites(relayT);
      expect(writes, hasLength(1));
      expect(writes.last.role, pb.Config_DeviceConfig_Role.CLIENT);
      expect(writes.last.rebroadcastMode,
          pb.Config_DeviceConfig_RebroadcastMode.ALL);
      final security = relayT.localAdmin
          .where((m) => m.hasSetConfig() && m.setConfig.hasSecurity())
          .single
          .setConfig
          .security;
      expect(security.adminKey, [mobileKey]);
      // The temporary link is closed; the phone stays on the mobile.
      expect(relayT.connected, isFalse);
      expect(mobile.myNodeId, mobileNum);
    });

    test('remote changes off: no admin key, none recorded', () async {
      final relay = await service().applyToRelay(
          const RadioDescriptor(id: 'relay-ble', name: 'Solar Node'),
          onStep: (_) {},
          allowRemoteChanges: false,
          rename: false);
      expect(relay.remoteAdminNode, isNull);
      expect(relay.name, 'Solar Node');
      expect(
          relayT.localAdmin
              .where((m) => m.hasSetConfig() && m.setConfig.hasSecurity()),
          isEmpty);
      expect(relayT.localAdmin.where((m) => m.hasSetOwner()), isEmpty);
    });

    test('refuses the base or the mobile, and before both are set up',
        () async {
      final baseT = fakeNode(baseNum, baseKey, 'MeshTest Base');
      await expectLater(
          service(relay: () => MeshtasticRadio(transport: baseT)).applyToRelay(
              const RadioDescriptor(id: 'x', name: 'x'),
              onStep: (_) {}),
          throwsA(isA<StateError>().having(
              (e) => e.message, 'message', contains('your base node'))));
      expect(deviceWrites(baseT), isEmpty, reason: 'nothing written');
      expect(roles.relays, isEmpty);

      await roles.clearNode(baseNum);
      await expectLater(
          service().applyToRelay(const RadioDescriptor(id: 'x', name: 'x'),
              onStep: (_) {}),
          throwsStateError);
      expect(relayT.written, isEmpty, reason: 'never connected');
    });

    test('MeshCore: refused with the MeshCore app sentence', () async {
      await expectLater(
          service().applyToRelay(
              const RadioDescriptor(
                  id: 'x', name: 'x', protocol: RadioProtocol.meshcore),
              onStep: (_) {}),
          throwsA(isA<StateError>().having((e) => e.message, 'message',
              RadioProfileService.relayMeshCoreMessage)));
    });

    test('a seventh relay is refused; setting one up again is not', () async {
      for (var i = 1; i <= RadioRoles.maxRelays; i++) {
        await roles.putRelay(RelayNode(
            nodeNum: 0x100 + i, name: 'r$i', index: i, deviceId: 'ble-$i'));
      }
      await expectLater(
          service().applyToRelay(
              const RadioDescriptor(id: 'relay-ble', name: 'Solar Node'),
              onStep: (_) {}),
          throwsA(isA<StateError>()
              .having((e) => e.message, 'message', contains('at most 6'))));
      expect(deviceWrites(relayT), isEmpty);

      // Relay 3 again (another Bluetooth id is the same node number).
      await roles.removeRelay(0x103);
      await roles.putRelay(const RelayNode(
          nodeNum: relayNum, name: 'old', index: 3, deviceId: 'relay-ble'));
      final again = await service().applyToRelay(
          const RadioDescriptor(id: 'relay-ble', name: 'Solar Node'),
          onStep: (_) {});
      expect(again.index, 3, reason: 'keeps its number');
      expect(roles.relays, hasLength(RadioRoles.maxRelays));
    });

    test('FakeMeshRadio (no Meshtastic) as the relay: refused', () async {
      await expectLater(
          service(relay: () => FakeMeshRadio(myNodeId: relayNum)).applyToRelay(
              const RadioDescriptor(id: 'x', name: 'x'),
              onStep: (_) {}),
          throwsStateError);
    });
  });
}
