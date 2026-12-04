// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/airtime_model.dart';
import 'package:mesh_analyzer/services/pro_entitlement.dart';
import 'package:mesh_analyzer/ui/screens/pro_paywall_screen.dart'
    show proIncludedFeatures;
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_mesh_radio.dart';
import 'pro_entitlement_test.dart' show FakeStore;

void main() {
  Future<int> effective(bool faster, int requested, {bool pro = true}) async {
    SharedPreferences.setMockInitialValues(
        {AppConstants.prefFasterThanRecommended: faster});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final radio = FakeMeshRadio()..currentPreset = MeshtasticPresets.longFast;
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      sharedPreferencesProvider.overrideWithValue(prefs),
      meshRadioProvider.overrideWithValue(radio),
      proEntitlementProvider.overrideWithValue(ProEntitlement(
          prefs: prefs, store: FakeStore(), proOverride: pro)),
    ]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    return container
        .read(sessionManagerProvider)
        .effectivePingIntervalSec(requested);
  }

  // Never faster than recommended (Andy 2026-11-30): 30 s on Long Fast,
  // although the airtime floor alone would allow 15 s.
  test('pings are raised to the recommendation (30 s on Long Fast)', () async {
    expect(AirtimeModel.lowestIntervalSecFor(MeshtasticPresets.longFast), 15);
    expect(await effective(false, 3), AppConstants.defaultPingIntervalSec);
    expect(await effective(false, 15), AppConstants.defaultPingIntervalSec);
    expect(await effective(false, 45), 45);
  });

  // "Faster than recommended" was removed at Meshtastic LLC's request
  // (2026-11-25): an old stored switch is ignored, with or without Pro.
  test('an old "Faster than recommended" pref changes nothing', () async {
    const budget = AppConstants.defaultPingIntervalSec;
    expect(await effective(true, 4), budget);
    expect(await effective(true, 1), budget);
    expect(await effective(true, 3, pro: false), budget);
    expect(await effective(true, 60), 60);
  });

  test('the paywall no longer lists it', () {
    expect(proIncludedFeatures, isNot(contains(ProFeature.fasterIntervals)));
  });
}
