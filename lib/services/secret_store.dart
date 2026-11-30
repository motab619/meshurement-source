// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small named secrets kept out of SharedPreferences (which iCloud /
/// Finder backups and Android Auto Backup copy off the phone).
///
/// Every call may throw (Keychain locked, Keystore unusable); callers
/// decide what a failure means. A read that returns null means "nothing
/// stored".
abstract class SecretStore {
  Future<String?> read(String name);
  Future<void> write(String name, String value);
  Future<void> delete(String name);
}

/// iOS Keychain / Android Keystore-wrapped storage via
/// `flutter_secure_storage`.
///
/// iOS: `first_unlock_this_device`, not synchronizable. Readable with the
/// phone locked once it has been unlocked after a restart (a recording
/// session runs in the background with the screen locked); "this device
/// only" keeps the item out of iCloud / Finder backups, iCloud Keychain and
/// other devices. Keychain is not a required-reason API (no
/// PrivacyInfo.xcprivacy entry); the plugin ships its own manifest.
///
/// Android: the plugin's default ciphers (AES-GCM data key wrapped by an
/// RSA key in the Android Keystore), stored in the plugin's own
/// SharedPreferences files, which `android/app/src/main/res/xml/
/// backup_rules.xml` and `data_extraction_rules.xml` exclude from Auto
/// Backup and device-to-device transfer: a restored copy would be
/// ciphertext the new phone's Keystore can't unwrap. `resetOnError` stays
/// on (the plugin default): a value that can't be decrypted is wiped
/// rather than failing every read forever. The plugin then answers the read
/// with the text "Data has been reset", so callers must validate what they
/// read (`TestChannelKey` only accepts a base64 32-byte key and treats
/// anything else as no key).
class FlutterSecretStore implements SecretStore {
  final FlutterSecureStorage _storage;

  FlutterSecretStore()
      : _storage = const FlutterSecureStorage(
          iOptions: IOSOptions(
            accessibility: KeychainAccessibility.first_unlock_this_device,
            synchronizable: false,
          ),
          aOptions: AndroidOptions(resetOnError: true),
        );

  @override
  Future<String?> read(String name) => _storage.read(key: name);

  @override
  Future<void> write(String name, String value) =>
      _storage.write(key: name, value: value);

  @override
  Future<void> delete(String name) => _storage.delete(key: name);
}

/// In memory: tests, and demo mode (which must never touch the real
/// Keychain). [failReads] / [failWrites] simulate a locked or broken store.
class MemorySecretStore implements SecretStore {
  final Map<String, String> values;
  bool failReads;
  bool failWrites;

  MemorySecretStore({
    Map<String, String>? values,
    this.failReads = false,
    this.failWrites = false,
  }) : values = values ?? {};

  @override
  Future<String?> read(String name) async {
    if (failReads) throw StateError('secret store unavailable');
    return values[name];
  }

  @override
  Future<void> write(String name, String value) async {
    if (failWrites) throw StateError('secret store unavailable');
    values[name] = value;
  }

  @override
  Future<void> delete(String name) async {
    if (failWrites) throw StateError('secret store unavailable');
    values.remove(name);
  }
}
