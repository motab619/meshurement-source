// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/test_build.dart';

void main() {
  test('iOS has no build-time Pro unlock; Android is free until Play sells it',
      () {
    expect(TestBuild.proFreeOn(TargetPlatform.iOS), isFalse);
    expect(TestBuild.proFreeOn(TargetPlatform.macOS), isFalse);
    expect(TestBuild.proFreeOn(TargetPlatform.android), isTrue);
    // `flutter test` (like every iOS lane) passes no tester define.
    expect(TestBuild.androidTesterPro, isFalse);
  });

  test('both iOS lanes build the real paywall and refuse unlock defines', () {
    final fastfile = File('ios/fastlane/Fastfile').readAsStringSync();
    expect(fastfile,
        contains('lane :beta do\n    bench_gate\n    upload_build\n'));
    expect(fastfile, contains('lane :release do\n    upload_build\n'));
    expect(fastfile, isNot(contains('--dart-define=TESTFLIGHT_PRO')));
    expect(fastfile, isNot(contains('--dart-define=TESTER_PRO')));
    expect(
        fastfile,
        contains('PRO_UNLOCK_DEFINES = '
            '%w[TESTFLIGHT_PRO TESTER_PRO PRO_OVERRIDE BENCH].freeze'));
    // Checked against the compiled defines, not just the command line.
    expect(fastfile,
        contains('Pro unlock or bench define in Generated.xcconfig'));
    // A store build starts from a clean tree (stale objective_c.framework).
    expect(fastfile, contains('sh("flutter", "clean")'));
  });

  test('PRO_OVERRIDE is honoured only in debug builds', () {
    final src = File('lib/services/pro_entitlement.dart').readAsStringSync();
    expect(src, contains('proOverride ?? (kDebugMode && _proOverrideDefine)'));
  });
}
