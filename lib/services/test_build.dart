// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/foundation.dart';

/// Build-time Pro switches, all Android-only.
///
/// iOS has none: since 2026-11-18 (before the first App Store submission)
/// TestFlight builds run the real paywall against Apple's sandbox, exactly
/// as the App Store build will, and both `ios/fastlane` lanes refuse a
/// build that carries an unlock define. Debug runs can still force Pro with
/// `PRO_OVERRIDE` (honoured only when `kDebugMode`, see pro_entitlement.dart).
class TestBuild {
  TestBuild._();

  /// Android ships free, with every Pro feature unlocked and Play Billing
  /// never touched, until Pro goes on sale on Google Play (Andy, 2026-11-09:
  /// planned for January 2027 with the LLC, whose address the store page
  /// will show; Android testers need the Pro features now). Set to false
  /// when the Play products are live.
  static const androidProFree = true;

  /// `android/fastlane` `beta` passes `--dart-define=TESTER_PRO=true` for
  /// Play testing tracks; `release` refuses it. Honoured on Android only, so
  /// the define can never unlock an iOS build.
  static const androidTesterPro = bool.fromEnvironment('TESTER_PRO');

  /// Whether Pro is free on [platform]: Android while [androidProFree] (or
  /// in a tester build); never on iOS.
  static bool proFreeOn(TargetPlatform platform) =>
      !kIsWeb &&
      platform == TargetPlatform.android &&
      (androidProFree || androidTesterPro);
}
