// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Since 1.2.0 every feature is free and there is no AI: nothing in the
// app may bring a lock, a paywall or the AI backend back unnoticed.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Iterable<File> _dart(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart') && !f.path.contains('lib/proto/'));

void main() {
  test('no AI backend, App Attest or app token in the app', () {
    final banned = RegExp(
        r'lambda-url|anthropic|AI_APP_TOKEN|X-App-Token|appattest|mesh_analyzer/attest',
        caseSensitive: false);
    for (final f in _dart('lib')) {
      expect(banned.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
    expect(File('ios/Runner/AppAttestBridge.swift').existsSync(), isFalse);
    expect(File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync(),
        isNot(contains('CODE_SIGN_ENTITLEMENTS = Runner/')));
    for (final p in ['ios/fastlane/Fastfile', 'android/fastlane/Fastfile']) {
      expect(File(p).readAsStringSync(), isNot(contains('AI_APP_TOKEN')));
    }
  });

  test('no paywall, Pro gate or store code', () {
    final gate = RegExp(
        r'ProFeature|ProEntitlement|ProGate|ProPaywall|isProProvider|canCreate\(');
    for (final f in _dart('lib')) {
      final s = f.readAsStringSync();
      expect(gate.hasMatch(s), isFalse, reason: f.path);
      expect(s, isNot(contains('package:in_app_purchase')), reason: f.path);
    }
  });

  test('no in-app purchase plugin at all (no StoreKit, no Play Billing)', () {
    final lock = File('pubspec.lock').readAsStringSync();
    expect(lock, isNot(contains('in_app_purchase')));
    expect(File('ios/Runner/Products.storekit').existsSync(), isFalse);
  });

  test('the iOS lanes build one app, from a clean tree, without BENCH', () {
    final fastfile = File('ios/fastlane/Fastfile').readAsStringSync();
    expect(fastfile,
        contains('lane :beta do\n    bench_gate\n    upload_build\n'));
    expect(fastfile, contains('lane :release do\n    upload_build\n'));
    expect(fastfile, contains('FORBIDDEN_DEFINES = %w[BENCH].freeze'));
    // Checked against the compiled defines, not just the command line.
    expect(fastfile, contains('Forbidden define in Generated.xcconfig'));
    // Stale objective_c.framework.
    expect(fastfile, contains('sh("flutter", "clean")'));
  });
}
