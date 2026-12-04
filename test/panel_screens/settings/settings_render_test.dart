// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Settings and the screens under it as front panels, in Night and Bright,
// at phone, 320 px / text 1.3 and iPad sizes: no exceptions or overflow.
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel_screens/settings/

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/ui/screens/settings_screen.dart';

import '../../fakes/fake_mesh_radio.dart';
import 'render_harness.dart';

void main() {
  setUpAll(loadPanelFonts);

  late SharedPreferences prefs;
  late AppDatabase db;

  Future<void> seed() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final roles = RadioRoles(prefs);
    await roles.assign(RadioRole.base, nodeNum: 0xabcd1234, deviceId: 'B');
    await roles.assign(RadioRole.mobile, nodeNum: 10, deviceId: 'M');
    await roles.putRelay(
        const RelayNode(nodeNum: 0x5eed0031, name: 'Solar', index: 1));
    db = AppDatabase.forTesting(NativeDatabase.memory());
  }

  List<Override> overrides() => [
        sharedPreferencesProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        meshRadioProvider.overrideWithValue(
            FakeMeshRadio(myNodeId: 10)..displayName = 'MeshTest Mobile'),
      ];

  for (final rc in standardCases('settings')) {
    testWidgets('Settings ${rc.file}', (tester) async {
      await seed();
      addTearDown(() => db.close());
      await renderScreen(tester, rc,
          home: () => const SettingsScreen(),
          overrides: overrides,
          tallHeight: 4200);
    });
  }
}
