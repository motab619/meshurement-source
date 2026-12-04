// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The screens under Settings as front panels (Privacy, About, Nodes,
// hardware profiles, node backups, put the test mesh back, base logs), in
// Night and Bright, phone, 320 px / text 1.3 and iPad: no exceptions or
// overflow.
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel_screens/settings/

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/ui/screens/about_screen.dart';
import 'package:mesh_analyzer/ui/screens/base_logs_screen.dart';
import 'package:mesh_analyzer/ui/screens/node_list_screen.dart';
import 'package:mesh_analyzer/ui/screens/privacy_screen.dart';
import 'package:mesh_analyzer/ui/screens/radio_backups_screen.dart';
import 'package:mesh_analyzer/ui/screens/rig_profiles_screen.dart';
import 'package:mesh_analyzer/ui/screens/test_mesh_put_back_screen.dart';

import '../../fakes/fake_mesh_radio.dart';
import '../../radio_backups_ui_test.dart' show backup, meshCoreBackup;
import 'render_harness.dart';

void main() {
  setUpAll(loadPanelFonts);

  late SharedPreferences prefs;
  late AppDatabase db;
  late FakeMeshRadio radio;
  late Directory dir;
  late RadioBackupService backups;

  setUp(() async {
    PackageInfo.setMockInitialValues(
      appName: 'Meshurement',
      packageName: 'com.example.meshAnalyzer',
      version: '1.4.0',
      buildNumber: '52',
      buildSignature: '',
    );
    SharedPreferences.setMockInitialValues({RadioRoles.mobileNodeKey: 10});
    prefs = await SharedPreferences.getInstance();
    final roles = RadioRoles(prefs);
    await roles.assign(RadioRole.base, nodeNum: 0x20, deviceId: 'B');
    await roles.putRelay(
        const RelayNode(nodeNum: 0x5eed0031, name: 'Solar', index: 1));
    db = AppDatabase.forTesting(NativeDatabase.memory());
    radio = FakeMeshRadio(myNodeId: 10)..displayName = 'MeshTest Mobile';
    await radio.connect(const RadioDescriptor(id: 'A', name: 'a'));
    dir = Directory.systemTemp.createTempSync('panel_backups');
    backups = RadioBackupService(directory: dir);
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  List<Override> overrides() => [
        sharedPreferencesProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        meshRadioProvider.overrideWithValue(radio),
      ];

  Future<void> seedDb(WidgetTester tester) => tester.runAsync(() async {
        await db.upsertNode(
            nodeId: 10,
            longName: 'MeshTest Mobile',
            shortName: 'MOBL',
            hwModel: 'TRACKER_T1000_E');
        await db.upsertNode(
            nodeId: 0x20,
            longName: 'MeshTest Base',
            shortName: 'BASE',
            hwModel: 'HELTEC_V3');
        await db.upsertNode(
            nodeId: 0x5eed0031, longName: 'Solar', shortName: 'SOLR');
        final now = DateTime.now();
        await db.insertRigProfile(RigProfilesCompanion.insert(
          name: 'Roof whip',
          radioModel: const Value('Heltec V3'),
          antennaGainDbi: const Value(5.8),
          cableType: const Value('rg58'),
          cableLengthM: const Value(3),
          connectorCount: const Value(2),
          createdAt: now,
          updatedAt: now,
        ));
        await db.insertRigProfile(RigProfilesCompanion.insert(
          name: 'Stock stubby',
          radioModel: const Value('T1000-E'),
          antennaGainDbi: const Value(0.4),
          createdAt: now,
          updatedAt: now,
        ));
        await backups
            .store(backup(10, 'Andy T1000', DateTime.utc(2026, 10, 12, 15)));
        await backups.store(backup(
            10, 'MeshTest Mobile', DateTime.utc(2026, 10, 13),
            hop: 5, reason: 'Saved by hand'));
        await backups
            .store(backup(0x20, 'Base Orig', DateTime.utc(2026, 10, 14, 15)));
        await backups.store(meshCoreBackup(DateTime.utc(2026, 10, 11, 15)));
      });

  final screens = <String, Widget Function()>{
    'privacy': () => const PrivacyScreen(),
    'about': () => const AboutScreen(),
    'nodes': () => const NodeListScreen(),
    'rigs': () => const RigProfilesScreen(),
    'rig-edit': () => const RigEditScreen(),
    'backups': () => RadioBackupsScreen(service: backups),
    'put-back': () => TestMeshPutBackScreen(service: backups),
    'base-logs': () => const BaseLogsScreen(),
  };

  for (final MapEntry(key: name, value: home) in screens.entries) {
    for (final rc in standardCases(name)) {
      testWidgets('$name ${rc.file}', (tester) async {
        await seedDb(tester);
        await renderScreen(tester, rc, home: home, overrides: overrides,
            afterPump: (t) async {
          // Real async (drift, files) between frames.
          for (var i = 0; i < 12; i++) {
            await t.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 40)));
            await t.pump();
          }
        },
            realAsync: name == 'backups' || name == 'put-back',
            tallHeight: 2600);
      });
    }
  }
}
