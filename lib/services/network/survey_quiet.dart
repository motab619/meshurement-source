// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/radio/buzzer_control.dart';
import '../../data/radio/mesh_radio.dart';
import '../../data/radio/switchable_radio.dart';
import '../diag_log.dart';

/// A Survey listens to a busy mesh, and a node with a buzzer beeps at
/// every message it hears (Andy, 2026-11-27). While a drive records, the
/// node's buzzer is off; when the drive ends it gets its own setting
/// back. The setting to put back is kept per node in [restorePrefKey], so
/// a drive that ended with the Bluetooth link down is put right at the
/// end of the next one. Never fails a start or an end.
class SurveyQuiet {
  /// Settings switch, on unless the user turned it off.
  static const enabledPrefKey = 'survey_silence_node';

  /// JSON map: node number → the buzzer setting to put back.
  static const restorePrefKey = 'survey_buzzer_restore_v1';

  static bool enabled(SharedPreferences prefs) =>
      prefs.getBool(enabledPrefKey) ?? true;

  static Map<String, String> _pending(SharedPreferences prefs) {
    try {
      final raw = prefs.getString(restorePrefKey);
      if (raw == null) return {};
      return (jsonDecode(raw) as Map).map((k, v) => MapEntry('$k', '$v'));
    } catch (_) {
      return {};
    }
  }

  static Future<void> _save(SharedPreferences prefs, Map<String, String> m) =>
      m.isEmpty
          ? prefs.remove(restorePrefKey)
          : prefs.setString(restorePrefKey, jsonEncode(m));

  /// At the start of a drive on [radio].
  static Future<void> silence(SharedPreferences prefs, MeshRadio radio) async {
    final node = radio.myNodeId;
    final buzzer = radioAs<BuzzerControl>(radio);
    if (!enabled(prefs) || buzzer == null || node == null) return;
    try {
      final token = await buzzer.silenceBuzzer();
      if (token == null) return;
      final pending = _pending(prefs);
      // An earlier drive's setting is the node's own: keep that one.
      pending.putIfAbsent('$node', () => token);
      await _save(prefs, pending);
      DiagLog.instance.log('survey', 'buzzer off for the drive (was $token)');
    } catch (e) {
      DiagLog.instance.log('survey', 'buzzer not switched off: $e');
    }
  }

  /// At the end of a drive on [radio]: its own setting back, when this is
  /// a node a drive silenced and it is still linked.
  static Future<void> restore(SharedPreferences prefs, MeshRadio radio) async {
    final node = radio.myNodeId;
    final buzzer = radioAs<BuzzerControl>(radio);
    if (buzzer == null || node == null || !radio.isReady) return;
    final pending = _pending(prefs);
    final token = pending['$node'];
    if (token == null) return;
    try {
      await buzzer.restoreBuzzer(token);
      pending.remove('$node');
      await _save(prefs, pending);
      DiagLog.instance.log('survey', 'buzzer setting put back ($token)');
    } catch (e) {
      DiagLog.instance.log('survey', 'buzzer setting not put back: $e');
    }
  }
}
