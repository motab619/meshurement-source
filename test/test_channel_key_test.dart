// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/secret_store.dart';
import 'package:mesh_analyzer/services/test_channel_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const pref = TestChannelKey.legacyPrefKey;
  const name = TestChannelKey.secretName;
  final oldKey = List<int>.generate(32, (i) => i);
  final oldB64 = base64Encode(oldKey);
  final otherKey = List<int>.generate(32, (i) => 100 + i);
  final otherB64 = base64Encode(otherKey);

  Future<SharedPreferences> prefsWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  group('migration at startup', () {
    test('pref only: moved to the secret store, then the pref removed',
        () async {
      final prefs = await prefsWith({pref: oldB64});
      final store = MemorySecretStore();
      final keys = TestChannelKey(store, prefs);
      await keys.load();
      expect(store.values[name], oldB64);
      expect(prefs.containsKey(pref), isFalse);
      expect(keys.current, oldKey);
      // Node Setup gets the same key, nothing new is made.
      expect(await keys.obtain(), oldKey);
      expect(store.values[name], oldB64);
    });

    test('both present: the secret store wins, the pref is removed',
        () async {
      final prefs = await prefsWith({pref: otherB64});
      final store = MemorySecretStore(values: {name: oldB64});
      final keys = TestChannelKey(store, prefs);
      await keys.load();
      expect(keys.current, oldKey);
      expect(store.values[name], oldB64);
      expect(prefs.containsKey(pref), isFalse);
    });

    test('secure write fails: pref kept and still used, retried next launch',
        () async {
      final prefs = await prefsWith({pref: oldB64});
      final store = MemorySecretStore(failWrites: true);
      final keys = TestChannelKey(store, prefs);
      await keys.load();
      expect(prefs.getString(pref), oldB64);
      expect(store.values, isEmpty);
      expect(keys.current, oldKey);
      expect(await keys.obtain(), oldKey, reason: 'never a new key');

      // Next launch the store works: the key moves.
      store.failWrites = false;
      final next = TestChannelKey(store, prefs);
      await next.load();
      expect(store.values[name], oldB64);
      expect(prefs.containsKey(pref), isFalse);
      expect(next.current, oldKey);
    });

    test('secure read fails: pref kept and used', () async {
      final prefs = await prefsWith({pref: oldB64});
      final store = MemorySecretStore(failReads: true);
      final keys = TestChannelKey(store, prefs);
      await keys.load();
      expect(prefs.getString(pref), oldB64);
      expect(keys.current, oldKey);
    });

    test('read-back mismatch: pref kept, the bad copy discarded', () async {
      final prefs = await prefsWith({pref: oldB64});
      final store = _CorruptingStore();
      final keys = TestChannelKey(store, prefs);
      await keys.load();
      expect(prefs.getString(pref), oldB64);
      expect(keys.current, oldKey);
      expect(store.values, isEmpty, reason: 'must not win next launch');
    });

    test('a reset Android store (plain text answer) counts as no key',
        () async {
      final prefs = await prefsWith({pref: oldB64});
      final store = MemorySecretStore(values: {name: 'Data has been reset'});
      final keys = TestChannelKey(store, prefs);
      await keys.load();
      expect(store.values[name], oldB64);
      expect(prefs.containsKey(pref), isFalse);
      expect(keys.current, oldKey);
    });
  });

  group('no key anywhere', () {
    test('nothing until Node Setup; then made only in the secret store',
        () async {
      final prefs = await prefsWith({});
      final store = MemorySecretStore();
      final keys = TestChannelKey(store, prefs);
      await keys.load();
      expect(keys.current, isNull);
      expect(store.values, isEmpty);

      final key = await keys.obtain();
      expect(key, hasLength(32));
      expect(base64Decode(store.values[name]!), key);
      expect(prefs.getKeys(), isEmpty);
      expect(keys.current, key);
      expect(await keys.obtain(), key);

      // A second launch reads the same key back.
      final next = TestChannelKey(store, prefs);
      await next.load();
      expect(next.current, key);
    });

    test('concurrent first uses make one key', () async {
      final prefs = await prefsWith({});
      final store = MemorySecretStore();
      final keys = TestChannelKey(store, prefs);
      await keys.load();
      final both = await Future.wait([keys.obtain(), keys.obtain()]);
      expect(both[0], both[1]);
    });

    test('store unreadable: no key is made (it may hold one)', () async {
      final prefs = await prefsWith({});
      final store = MemorySecretStore(
          values: {name: oldB64}, failReads: true);
      final keys = TestChannelKey(store, prefs);
      await keys.load();
      expect(keys.current, isNull);
      await expectLater(keys.obtain(), throwsStateError);
      expect(store.values[name], oldB64, reason: 'old key not replaced');

      // Unlocked later: the existing key is found, not replaced.
      store.failReads = false;
      expect(await keys.obtain(), oldKey);
    });

    test('store unwritable: no key is handed out', () async {
      final prefs = await prefsWith({});
      final keys = TestChannelKey(MemorySecretStore(failWrites: true), prefs);
      await keys.load();
      await expectLater(keys.obtain(), throwsStateError);
      expect(keys.current, isNull);
      expect(prefs.getKeys(), isEmpty);
    });
  });

  test('demo never reads or writes the real pref', () async {
    final prefs = await prefsWith({pref: oldB64});
    final keys = TestChannelKey.demo();
    await keys.load();
    expect(keys.current, isNull);
    final key = await keys.obtain();
    expect(key, hasLength(32));
    expect(key, isNot(oldKey));
    expect(prefs.getString(pref), oldB64);
  });
}

/// Stores something other than what was written.
class _CorruptingStore extends MemorySecretStore {
  @override
  Future<void> write(String name, String value) async {
    values[name] = base64Encode(List.filled(32, 9));
  }
}
