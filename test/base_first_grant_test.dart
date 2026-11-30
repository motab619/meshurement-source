// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Node Setup's base-first flow: the base is set up before the mobile is
// known, so it can only get the key of the mobile remembered then. When
// the phone then switches to a different mobile, the base's admin key
// moves to it (old key out, new key in, one write). Bench 2026-11-22: the
// base kept a previous mobile's key and the new mobile couldn't change it.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_contacts.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/config.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'meshtastic/fake_meshtastic_transport.dart';

const mobileNum = 0x10;
const baseNum = 0x20;
const oldMobileNum = 0x99;
final mobileKey = keyOf([0xA1]);
final baseKey = keyOf([0xB1]);
final oldMobileKey = keyOf([0xD1]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late RadioRoles roles;
  late Directory dir;
  late FakeMeshtasticTransport mobileT;
  late FakeMeshtasticTransport baseT;
  late MeshtasticRadio phone;

  FakeMeshtasticTransport node(int num, List<int> key, String name,
          {List<List<int>> adminKeys = const []}) =>
      FakeMeshtasticTransport(
        myNodeNum: num,
        nodes: [
          pb.NodeInfo(num: num, user: pb.User(longName: name, publicKey: key)),
        ],
        security: pb.Config_SecurityConfig(
            publicKey: key, privateKey: keyOf([num, 0xEE]), adminKey: adminKeys),
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    roles = RadioRoles(prefs);
    dir = Directory.systemTemp.createTempSync('base_first_grant');
    mobileT = node(mobileNum, mobileKey, 'Andy');
    // Set up as the base a moment ago, holding the OLD mobile's key.
    baseT = node(baseNum, baseKey, 'MeshTest Base', adminKeys: [oldMobileKey]);
    await roles.assign(RadioRole.base, nodeNum: baseNum, deviceId: 'base-ble');
    await roles.assign(RadioRole.mobile,
        nodeNum: oldMobileNum, deviceId: 'old-ble');
    await roles.recordRemoteAdmin(oldMobileNum);
    await MeshtasticContacts(prefs)
        .save(oldMobileNum, pb.User(longName: 'Old', publicKey: oldMobileKey));
    phone = MeshtasticRadio(transport: mobileT);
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

  List<pb.Config_SecurityConfig> securityWrites(FakeMeshtasticTransport t) => [
        for (final m in t.localAdmin)
          if (m.hasSetConfig() && m.setConfig.hasSecurity()) m.setConfig.security
      ];

  test('switching to a new mobile moves the base grant to it', () async {
    final steps = <String>[];
    await service().switchToAndApplyMobile(
        const RadioDescriptor(id: 'mobile-ble', name: 'Andy'),
        preset: MeshtasticPresets.longFast,
        onStep: steps.add);

    expect(roles.nodeOf(RadioRole.mobile), mobileNum);
    expect(roles.remoteAdminGrantedNode, mobileNum);
    final writes = securityWrites(baseT);
    expect(writes, hasLength(1));
    expect(writes.single.adminKey, [mobileKey],
        reason: 'the old mobile key is taken out in the same write');
    expect(baseT.connected, isFalse, reason: 'the second link is closed');
    expect(steps, contains(startsWith('Remote changes allowed')));
  });

  test('remote changes off: the base is left alone', () async {
    await service().switchToAndApplyMobile(
        const RadioDescriptor(id: 'mobile-ble', name: 'Andy'),
        preset: MeshtasticPresets.longFast,
        allowRemoteChanges: false,
        onStep: (_) {});
    expect(securityWrites(baseT), isEmpty);
    expect(roles.remoteAdminGrantedNode, oldMobileNum);
  });

  test('the same mobile again: nothing written to the base', () async {
    await roles.recordRemoteAdmin(mobileNum);
    await service().switchToAndApplyMobile(
        const RadioDescriptor(id: 'mobile-ble', name: 'Andy'),
        preset: MeshtasticPresets.longFast,
        onStep: (_) {});
    expect(baseT.localAdmin, isEmpty);
  });
}
