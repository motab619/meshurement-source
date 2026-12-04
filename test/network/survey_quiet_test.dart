// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/data/radio/buzzer_control.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/network/survey_quiet.dart';

import '../fakes/fake_mesh_radio.dart';

class _BuzzerRadio extends FakeMeshRadio implements BuzzerControl {
  _BuzzerRadio({super.myNodeId, this.mode = 'ALL_ENABLED'});

  String mode;
  int writes = 0;
  bool fail = false;

  @override
  Future<String?> silenceBuzzer() async {
    if (fail) throw StateError('no link');
    if (mode == 'DISABLED') return null;
    final was = mode;
    mode = 'DISABLED';
    writes++;
    return was;
  }

  @override
  Future<void> restoreBuzzer(String token) async {
    if (fail) throw StateError('no link');
    mode = token;
    writes++;
  }
}

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('a drive switches the buzzer off and puts the setting back', () async {
    final radio = _BuzzerRadio(myNodeId: 7);
    await SurveyQuiet.silence(prefs, radio);
    expect(radio.mode, 'DISABLED');
    expect(prefs.getString(SurveyQuiet.restorePrefKey), contains('"7"'));
    await SurveyQuiet.restore(prefs, radio);
    expect(radio.mode, 'ALL_ENABLED');
    expect(prefs.getString(SurveyQuiet.restorePrefKey), isNull);
  });

  test('a buzzer that was already off is left alone, start and end', () async {
    final radio = _BuzzerRadio(mode: 'DISABLED');
    await SurveyQuiet.silence(prefs, radio);
    await SurveyQuiet.restore(prefs, radio);
    expect(radio.writes, 0);
    expect(radio.mode, 'DISABLED');
  });

  test('switched off in the options: nothing is written', () async {
    await prefs.setBool(SurveyQuiet.enabledPrefKey, false);
    final radio = _BuzzerRadio();
    await SurveyQuiet.silence(prefs, radio);
    expect(radio.writes, 0);
  });

  test('link down at the end: the setting is put back after the next drive',
      () async {
    final radio = _BuzzerRadio(myNodeId: 7, mode: 'NOTIFICATIONS_ONLY');
    await SurveyQuiet.silence(prefs, radio);
    radio.fail = true;
    await SurveyQuiet.restore(prefs, radio); // never throws
    expect(radio.mode, 'DISABLED');
    radio.fail = false;
    // Next drive: already off, and the first setting stays remembered.
    await SurveyQuiet.silence(prefs, radio);
    await SurveyQuiet.restore(prefs, radio);
    expect(radio.mode, 'NOTIFICATIONS_ONLY');
    expect(prefs.getString(SurveyQuiet.restorePrefKey), isNull);
  });

  test('another node is not given this node\'s setting', () async {
    final a = _BuzzerRadio(myNodeId: 7);
    await SurveyQuiet.silence(prefs, a);
    final b = _BuzzerRadio(myNodeId: 8, mode: 'DISABLED');
    await SurveyQuiet.restore(prefs, b);
    expect(b.writes, 0);
  });

  test('a radio without a buzzer setting (MeshCore) is ignored', () async {
    final radio = FakeMeshRadio(protocol: RadioProtocol.meshcore);
    await SurveyQuiet.silence(prefs, radio);
    await SurveyQuiet.restore(prefs, radio);
    expect(prefs.getString(SurveyQuiet.restorePrefKey), isNull);
  });
}
