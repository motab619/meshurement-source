// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'utils/signal_color_mapper.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'app.dart';
import 'bench/bench_location.dart';
import 'bench/bench_mode.dart';
import 'demo/demo_mesh_screens.dart';
import 'demo/demo_mode.dart';
import 'providers.dart';
import 'services/diag_log.dart';
import 'services/gps_service.dart';
import 'services/live_activity_service.dart';
import 'services/retired_prefs.dart';
import 'services/secret_store.dart';
import 'services/test_channel_key.dart';
import 'utils/constants.dart';
import 'ui/screens/about_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _logUncaughtErrors();
  await DemoMode.detect();
  await BenchMode.detect();
  registerAppLicenses();

  // The test mesh / Network Mode demo screens write node roles and other
  // settings: those launches keep their preferences in memory, so a real
  // install's roles are never touched (the demo has its own database too).
  if (DemoMode.enabled && DemoMeshScreens.isMeshScreen(DemoMode.screen)) {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
  }
  final prefs = await SharedPreferences.getInstance();
  // Signal colours (default or colour-blind safe) before the first frame.
  SignalColorMapper.load(prefs);
  // "Faster than recommended" is gone (Meshtastic LLC, 2026-11-25): drop
  // the old switch so nothing can bring it back.
  unawaited(prefs.remove(AppConstants.prefFasterThanRecommended));
  // Saved AI answers, the old Pro cache and their ids (gone since 1.2.0).
  unawaited(removeRetiredPrefs(prefs));
  // Pings default to 30 s (2026-11-29): drop an interval picked before, once
  // (old choices went down to 12 s).
  if (!(prefs.getBool(AppConstants.prefPingInterval30Done) ?? false)) {
    unawaited(prefs.remove(AppConstants.prefPingIntervalSec));
    unawaited(prefs.setBool(AppConstants.prefPingInterval30Done, true));
  }

  // The MeshTest channel key lives in the Keychain / Keystore. Loaded (and
  // moved out of a pre-1.0 pref) before anything reads it. Demo mode keeps
  // its own key in memory and never touches the real store or pref.
  final channelKey = DemoMode.enabled
      ? TestChannelKey.demo()
      : TestChannelKey(FlutterSecretStore(), prefs);
  await channelKey.load();

  final notifications = FlutterLocalNotificationsPlugin();
  // No permission prompt at launch: it's asked when the first session
  // starts (OutOfRangeMonitor.requestNotificationPermission), never in demo.
  // A failure here (Android: the drawable missing, e.g. stripped by
  // resource shrinking -> "invalid_icon") must not stop the app: only the
  // alerts are lost, and diag.log says so.
  try {
    await notifications.initialize(
      const InitializationSettings(
        // Android: the monochrome status-bar icon
        // (res/drawable-*/ic_stat_notify.png, also the recording notice's).
        android: AndroidInitializationSettings('ic_stat_notify'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
  } catch (e) {
    DiagLog.instance.log('notify', 'initialize failed: $e');
  }

  final keepScreenOn = prefs.getBool('keep_screen_on') ?? false;
  // Bench rig: the screen stays on so the OS never puts the app in the
  // background (Android freezes cached apps, and with them the bench
  // server; iOS would need Auto-Lock → Never on the bench phone).
  if (keepScreenOn || BenchMode.enabled) {
    await WakelockPlus.enable();
  }

  // iPhone or not: decides whether Live Activity is mentioned anywhere.
  await LiveActivityService.checkDeviceSupport();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        testChannelKeyProvider.overrideWithValue(channelKey),
        notificationsProvider.overrideWithValue(notifications),
        // Bench rig: GPS comes from the Mac, never from the phone.
        if (BenchMode.enabled)
          gpsServiceProvider.overrideWith(
              (ref) => GpsService(backend: const BenchLocationBackend())),
      ],
      child: MeshAnalyzerApp(showSplash: !DemoMode.enabled),
    ),
  );
}

/// Uncaught errors also go to diag.log (the log testers share), so a grey
/// box or a failed async call leaves a trace. Flutter's own handling is
/// kept: framework errors are still presented, and the platform handler
/// returns false so the engine reports the error as before.
void _logUncaughtErrors() {
  String brief(StackTrace? stack) =>
      (stack?.toString() ?? '').split('\n').take(8).join(' / ');

  final previous = FlutterError.onError;
  // Map tiles that fail to load (offline on a drive) come one error per
  // tile: 95 lines in one second pushed the drive out of the log
  // (2026-11-28). One line a minute, with the count.
  var tileFailures = 0;
  DateTime? tileLogged;
  FlutterError.onError = (details) {
    if (details.library == 'image resource service') {
      tileFailures++;
      final now = DateTime.now();
      if (tileLogged == null ||
          now.difference(tileLogged!) >= const Duration(minutes: 1)) {
        final n = tileFailures;
        tileFailures = 0;
        tileLogged = now;
        final what = details.exceptionAsString();
        scheduleMicrotask(() => DiagLog.instance.log(
            'tiles',
            '$n image(s) failed to load: '
                '${what.length > 120 ? what.substring(0, 120) : what}'));
      }
      (previous ?? FlutterError.presentError)(details);
      return;
    }
    // Logged after the current frame: DiagLog updates a notifier, which
    // must not happen in the middle of a build.
    final line = '${details.exceptionAsString()} | ${brief(details.stack)}';
    scheduleMicrotask(() => DiagLog.instance.log('error', line));
    (previous ?? FlutterError.presentError)(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    DiagLog.instance.log('error', 'uncaught: $error | ${brief(stack)}');
    return false;
  };
}
