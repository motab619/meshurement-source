// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/live/live_mode.dart';
import 'package:mesh_analyzer/services/live/second_node_status.dart';
import 'package:mesh_analyzer/ui/panel_screens/start/start_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_mesh_radio.dart';

void main() {
  group('nodeIdentityLabel', () {
    test('a name, else the short id', () {
      expect(nodeIdentityLabel(name: 'Cedar Roof Node', nodeNum: 0xa385),
          'Cedar Roof Node');
      expect(nodeIdentityLabel(name: '', nodeNum: 0x1234a385), '!a385');
      expect(
          nodeIdentityLabel(
              name: ' ', nodeNum: 0xa3f2c1d0, protocol: RadioProtocol.meshcore),
          'a3f2…');
    });

    test('never raw hex as a name when a better label exists', () {
      expect(
          nodeIdentityLabel(
              name: 'a3f2c1d0e5f6',
              nodeNum: 0xa3f2c1d0,
              protocol: RadioProtocol.meshcore),
          'a3f2…');
      expect(
          nodeIdentityLabel(name: '!1234a385', nodeNum: 0x1234a385), '!a385');
      expect(
          nodeIdentityLabel(
              name: 'a3f2c1d0e5f6', fallbackName: 'Base', nodeNum: 1),
          'Base');
      // Nothing better: the hex it is.
      expect(nodeIdentityLabel(name: 'a3f2c1d0e5f6'), 'a3f2c1d0e5f6');
      expect(nodeIdentityLabel(), '');
      // A short word that happens to be hex is a name.
      expect(nodeIdentityLabel(name: 'cafe', nodeNum: 1), 'cafe');
    });
  });

  test('rangeSettingLabel', () {
    expect(
        rangeSettingLabel(RadioProtocol.meshtastic,
            preset: MeshtasticPresets.longFast),
        'Long Fast');
    expect(rangeSettingLabel(RadioProtocol.meshtastic, presetId: 'MEDIUM_FAST'),
        'Medium Fast');
    expect(
        rangeSettingLabel(RadioProtocol.meshcore,
            presetId: 'MC_SF7_BW62.5_CR5', regionName: 'USA'),
        'USA');
    expect(
        rangeSettingLabel(RadioProtocol.meshcore,
            presetId: 'MC_SF7_BW62.5_CR5'),
        'Fast');
    expect(rangeSettingLabel(RadioProtocol.meshtastic), isNull);
  });

  group('LiveModeLineData', () {
    const mt = LiveNodeLine(
        slot: LiveNodeSlot.main,
        protocol: RadioProtocol.meshtastic,
        rangeSetting: 'Long Fast',
        channelName: 'LongFast',
        frequencyMHz: 906.875);
    const mc = LiveNodeLine(
        slot: LiveNodeSlot.second,
        protocol: RadioProtocol.meshcore,
        rangeSetting: 'SoCal');

    test('one and two nodes', () {
      const one = LiveModeLineData(
          recording: true, mode: StartMode.survey, nodes: [mt]);
      expect(one.text, 'SURVEY · MESHTASTIC Long Fast');
      expect(one.compactText, one.text);
      expect(mt.detail, '906.875 · LongFast');
      const two = LiveModeLineData(
          recording: true, mode: StartMode.survey, nodes: [mt, mc]);
      expect(two.text, 'SURVEY · MESHTASTIC Long Fast + MESHCORE SoCal');
      expect(two.compactText, 'SURVEY · MT Long Fast + MC SoCal');
      expect(two.second, mc);
      expect(
          const LiveModeLineData(recording: false, mode: StartMode.linkTest)
              .text,
          'LINK TEST');
    });

    test('elapsed', () {
      final start = DateTime(2026, 11, 27, 10);
      final d = LiveModeLineData(
          recording: true, startedAt: start, mode: StartMode.linkTest);
      expect(
          d.elapsedLabel(start.add(const Duration(minutes: 12, seconds: 40))),
          '12:40');
      expect(
          d.elapsedLabel(
              start.add(const Duration(hours: 1, minutes: 2, seconds: 3))),
          '1:02:03');
      expect(
          const LiveModeLineData(recording: false, mode: StartMode.survey)
              .elapsedLabel(start),
          isNull);
    });
  });

  group('providers', () {
    late SharedPreferences prefs;

    ProviderContainer container(FakeMeshRadio radio,
        {SecondNodeStatus second = SecondNodeStatus.none}) {
      final c = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        activeSessionProvider.overrideWith((ref) => Stream.value(null)),
        secondNodeStatusProvider.overrideWithValue(second),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    test('chosen mode: suggested until chosen, then remembered', () async {
      final radio = FakeMeshRadio()..onPublicChannel = true;
      final c = container(radio);
      expect(c.read(chosenStartModeProvider), StartMode.survey);
      await c.read(chosenStartModeProvider.notifier).choose(StartMode.linkTest);
      expect(c.read(chosenStartModeProvider), StartMode.linkTest);
      expect(readStartMode(prefs), StartMode.linkTest);
      // The panel's own reader agrees.
      expect(
          initialStartMode(prefs, StartSuggestion.survey), StartMode.linkTest);
    });

    test('the idle line follows the chosen mode, both nodes', () {
      final radio = FakeMeshRadio(currentPreset: MeshtasticPresets.longFast)
        ..onPublicChannel = true;
      final core =
          FakeMeshRadio(myNodeId: 0xa3f2c1d0, protocol: RadioProtocol.meshcore);
      final c = container(radio,
          second:
              SecondNodeStatus(radio: core, state: RadioConnectionState.ready));
      final line = c.read(liveModeLineProvider);
      expect(line.recording, isFalse);
      expect(line.mode, StartMode.survey);
      expect(line.main!.rangeSetting, 'Long Fast');
      expect(line.main!.onPublicChannel, isTrue);
      expect(line.second!.protocol, RadioProtocol.meshcore);
      expect(line.text, startsWith('SURVEY · MESHTASTIC Long Fast + MESHCORE'));
    });
  });
}
