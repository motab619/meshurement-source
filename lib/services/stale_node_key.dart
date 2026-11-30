// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'base_node.dart';
import 'diag_log.dart';
import 'radio_roles.dart';

/// One of our two test nodes (base, mobile) may hold an old public key for
/// the other (field test 2026-11-24: the mobile had been factory-reset, the
/// base was set up with the key the phone still had saved, and every ping
/// came back as a NO_CHANNEL NAK from the base). Meshtastic firmware does
/// not replace a known node's key from a NodeInfo heard over the air, so
/// only a write over Bluetooth (Node Setup, `add_contact`) repairs it.
///
/// Remembered in a pref from the moment the phone sees it (a role node's
/// own key differs from the saved one, or the base refuses our pings) until
/// the fresh key is written to [holder], or a ping is answered. Only valid
/// while [changed] and [holder] are still the base and the mobile.
@immutable
class StaleNodeKey {
  static const prefKey = 'stale_node_key_v1';

  /// The node whose key is new.
  final int changed;

  /// The node that may still hold [changed]'s old key.
  final int holder;

  /// [holder]'s role (the other node has the other one).
  final RadioRole holderRole;

  /// Pings were refused for it (seen on air), not only expected to be.
  final bool refused;

  const StaleNodeKey({
    required this.changed,
    required this.holder,
    required this.holderRole,
    this.refused = false,
  });

  /// Bumped on every change, from any writer (the radio layer writes the
  /// pref directly): what the UI listens to.
  static final ValueNotifier<int> changes = ValueNotifier(0);

  /// What Node Setup and the Live map say, in full.
  String get message {
    final h = holderRole.label.toLowerCase();
    final c = holderRole.other.label.toLowerCase();
    return refused
        ? 'The $h node refuses this $c node\'s pings: it has an old key '
            'for it. Connect to the $h node and run Node Setup on it again.'
        : 'The $h node has an old key for the $c node, so pings between '
            'them will be refused. Connect to the $h node and run Node '
            'Setup on it again.';
  }

  /// The remembered problem, or null: none, or the two nodes are no longer
  /// the base and the mobile.
  static StaleNodeKey? read(SharedPreferences prefs) {
    final raw = prefs.getString(prefKey);
    if (raw == null) return null;
    final parts = raw.split(':');
    if (parts.length < 2) return null;
    final changed = int.tryParse(parts[0]), holder = int.tryParse(parts[1]);
    if (changed == null || holder == null) return null;
    final base = prefs.getInt(baseNodePrefKey);
    final mobile = prefs.getInt(RadioRoles.mobileNodeKey);
    final RadioRole holderRole;
    if (holder == base && changed == mobile) {
      holderRole = RadioRole.base;
    } else if (holder == mobile && changed == base) {
      holderRole = RadioRole.mobile;
    } else {
      return null;
    }
    return StaleNodeKey(
      changed: changed,
      holder: holder,
      holderRole: holderRole,
      refused: parts.length > 2 && parts[2] == 'refused',
    );
  }

  /// [holder] is remembered as holding an old key for [changed].
  static bool pending(SharedPreferences prefs,
      {required int? holder, required int changed}) {
    final s = read(prefs);
    return s != null && s.holder == holder && s.changed == changed;
  }

  static Future<void> _write(SharedPreferences prefs, int changed, int holder,
      {required bool refused, required String why}) async {
    final value = '$changed:$holder${refused ? ':refused' : ''}';
    if (prefs.getString(prefKey) == value) return;
    await prefs.setString(prefKey, value);
    DiagLog.instance.log('contacts',
        'node $holder may hold an old key for node $changed ($why)');
    changes.value++;
  }

  /// The phone just read a new public key from [node] itself (over
  /// Bluetooth) in place of a saved one. When [node] is the base or the
  /// mobile and the other is set up, that other node still has the old key.
  static Future<void> noteKeyChanged(SharedPreferences prefs, int node) async {
    final base = prefs.getInt(baseNodePrefKey);
    final mobile = prefs.getInt(RadioRoles.mobileNodeKey);
    if (base == null || mobile == null || base == mobile) return;
    final holder = node == mobile ? base : (node == base ? mobile : null);
    if (holder == null) return;
    await _write(prefs, node, holder, refused: false, why: 'its key changed');
  }

  /// [target] answered a ping from [sender] with a NO_CHANNEL NAK: it could
  /// not decode it although it has a key for the sender (firmware
  /// `ReliableRouter::sniffReceived`), so that key is wrong.
  static Future<void> noteRefused(SharedPreferences prefs,
      {required int? sender, required int target}) async {
    if (sender == null) return;
    final base = prefs.getInt(baseNodePrefKey);
    final mobile = prefs.getInt(RadioRoles.mobileNodeKey);
    final pair = {sender, target};
    if (base == null || mobile == null || base == mobile) return;
    if (!pair.contains(base) || !pair.contains(mobile)) return;
    // Our own node is the one with the old key: the radio repairs that
    // itself (it writes the saved key and the note is cleared).
    if (pending(prefs, holder: sender, changed: target)) return;
    await _write(prefs, sender, target, refused: true, why: 'NO_CHANNEL NAK');
  }

  /// [changed]'s current key was just written to [to] over Bluetooth.
  static Future<void> noteDelivered(SharedPreferences prefs,
      {required int changed, required int? to}) async {
    final raw = prefs.getString(prefKey);
    if (raw == null || !raw.startsWith('$changed:$to')) return;
    final rest = raw.substring('$changed:$to'.length);
    if (rest.isNotEmpty && !rest.startsWith(':')) return;
    await clear(prefs);
  }

  /// A ping between [a] and [b] was answered: both keys are right.
  static Future<void> noteAnswered(SharedPreferences prefs,
      {required int? a, required int b}) async {
    final raw = prefs.getString(prefKey);
    if (raw == null) return;
    final parts = raw.split(':');
    if (parts.length < 2) return;
    final pair = {parts[0], parts[1]};
    if (pair.contains('$a') && pair.contains('$b')) await clear(prefs);
  }

  static Future<void> clear(SharedPreferences prefs) async {
    if (!prefs.containsKey(prefKey)) return;
    await prefs.remove(prefKey);
    changes.value++;
  }
}
