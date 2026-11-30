// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'diag_log.dart';
import 'secret_store.dart';

/// The MeshTest channel key (32 random bytes, AES-256; MeshCore takes the
/// first 16), the one accessor for it.
///
/// Kept in a [SecretStore] (Keychain "this device only" / Android
/// Keystore), never in SharedPreferences, which backups copy off the
/// phone. Builds before 1.0 kept it in the pref [legacyPrefKey]; [load]
/// moves it once, at startup, before anything reads it.
///
/// The key is held in memory after [load], so the "is this node on our
/// channel?" checks stay synchronous ([current]); only creating it
/// ([obtain], Node Setup) is async.
///
/// A key is only ever generated when the secret store answered "nothing
/// stored" and no legacy pref exists: a new key silently cuts every node
/// set up with the old one off from the app's new setups.
class TestChannelKey {
  /// Pre-1.0 home of the key (base64), and its name in the secret store.
  static const legacyPrefKey = 'test_channel_psk';
  static const secretName = 'test_channel_psk';

  static const keyLength = 32;

  final SecretStore _store;

  /// Null in demo mode: nothing is read from or written to the real prefs.
  final SharedPreferences? _prefs;

  List<int>? _key;

  /// The last read of the secret store succeeded (it answered, with a key
  /// or with nothing). Until then a missing key may only mean the store
  /// was unavailable, so [obtain] must not create one.
  bool _storeAnswered = false;

  Future<List<int>>? _obtaining;

  TestChannelKey(this._store, [this._prefs]);

  /// Demo mode: an in-memory store and no prefs, so the real Keychain and
  /// the real pref are never touched.
  TestChannelKey.demo() : this(MemorySecretStore());

  static void _log(String msg) => DiagLog.instance.log('channel-key', msg);

  /// Decodes a stored value; null unless it is a base64 32-byte key (the
  /// Android plugin answers a read it had to reset with plain text).
  static List<int>? _decode(String? value) {
    if (value == null) return null;
    try {
      final bytes = base64Decode(value);
      return bytes.length == keyLength ? bytes : null;
    } on FormatException {
      return null;
    }
  }

  /// Read the key and move a legacy pref into the secret store. Run once
  /// at startup (main.dart), before anything reads the key:
  ///
  /// * secret store has a key: it wins; a legacy pref is removed.
  /// * only the pref: written to the secret store, read back and compared,
  ///   and only then is the pref removed. Any failure keeps the pref (the
  ///   app keeps working from it) and the move is retried next launch.
  /// * neither: nothing; [obtain] creates one when Node Setup needs it.
  ///
  /// Never throws; failures go to diag.log without key bytes.
  Future<void> load() async {
    String? stored;
    try {
      stored = await _store.read(secretName);
      _storeAnswered = true;
    } catch (e) {
      _log('read from secure storage failed: ${e.runtimeType}');
    }
    final secure = _decode(stored);
    if (stored != null && secure == null) {
      _log('secure storage held no usable key; ignored');
    }
    final legacyRaw = _prefs?.getString(legacyPrefKey);
    if (secure != null) {
      _key = secure;
      if (legacyRaw != null) {
        final legacy = _decode(legacyRaw);
        _log(legacy != null && _same(legacy, secure)
            ? 'legacy pref removed (already in secure storage)'
            : 'legacy pref differs from secure storage; secure storage '
                'kept, pref removed');
        await _removeLegacy();
      }
      return;
    }
    final legacy = _decode(legacyRaw);
    if (legacy == null) {
      if (legacyRaw != null) _log('legacy pref is not a key; left alone');
      return;
    }
    if (!_storeAnswered) {
      _log('secure storage unavailable; key kept in prefs, retry next '
          'launch');
      return;
    }
    try {
      await _store.write(secretName, legacyRaw!);
      final back = _decode(await _store.read(secretName));
      if (back == null || !_same(back, legacy)) {
        throw StateError('read-back mismatch');
      }
      _key = legacy;
      await _removeLegacy();
      _log('moved from prefs to secure storage');
    } catch (e) {
      _log('move to secure storage failed (${e.runtimeType}); key kept in '
          'prefs, retry next launch');
      // Whatever did land there must not win over the pref next launch.
      await _discardSecure();
    }
  }

  Future<void> _discardSecure() async {
    try {
      await _store.delete(secretName);
    } catch (e) {
      _log('clearing secure storage failed: ${e.runtimeType}');
    }
  }

  Future<void> _removeLegacy() async {
    try {
      await _prefs?.remove(legacyPrefKey);
    } catch (e) {
      _log('removing legacy pref failed: ${e.runtimeType}');
    }
  }

  /// The key if the app has one: the secret store's (loaded at startup),
  /// or a legacy pref not moved yet (secure storage failed). Null before
  /// Node Setup ever ran, which no node's channel key can equal.
  List<int>? get current => _key ?? _decode(_prefs?.getString(legacyPrefKey));

  /// The key for Node Setup, created and saved in the secret store on first
  /// use. Throws (and creates nothing) when the secret store can't confirm
  /// it holds no key or can't save a new one: setting up nodes with a key
  /// the app then loses would strand them.
  Future<List<int>> obtain() {
    final have = current;
    if (have != null) return Future.value(have);
    return _obtaining ??= _create().whenComplete(() => _obtaining = null);
  }

  Future<List<int>> _create() async {
    var wrote = false;
    try {
      final stored = await _store.read(secretName);
      _storeAnswered = true;
      final existing = _decode(stored);
      if (existing != null) return _key = existing;
      final rng = Random.secure();
      final key = List<int>.generate(keyLength, (_) => rng.nextInt(256));
      final encoded = base64Encode(key);
      wrote = true;
      await _store.write(secretName, encoded);
      final back = _decode(await _store.read(secretName));
      if (back == null || !_same(back, key)) {
        throw StateError('read-back mismatch');
      }
      _log('new key created in secure storage');
      return _key = key;
    } catch (e) {
      _log('creating key failed: ${e.runtimeType}');
      // The store held no key: whatever landed must not become one.
      if (wrote) await _discardSecure();
      throw StateError("Couldn't save the test channel key in this phone's "
          'secure storage. Unlock the phone and try again.');
    }
  }

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
