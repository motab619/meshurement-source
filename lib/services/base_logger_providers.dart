// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../data/radio/hop_probe.dart';
import '../demo/demo_mode.dart';
import '../providers.dart';
import '../utils/app_channel.dart';
import 'base_log/base_log_recorder.dart';
import 'base_logger.dart';
import 'gps_service.dart';
import 'radio_roles.dart';

/// This install's random id (written into every base log it records, so an
/// imported log says where it came from). Never sent anywhere.
const installIdPref = 'install_id_v1';

String installIdOf(SharedPreferences prefs) {
  final have = prefs.getString(installIdPref);
  if (have != null && have.isNotEmpty) return have;
  final id = const Uuid().v4();
  prefs.setString(installIdPref, id);
  return id;
}

/// Size limit of one base log, MB (250, 500 default, 1000, 2000).
const baseLogLimitPref = 'base_log_size_limit_mb';
const baseLogLimitChoicesMb = [250, 500, 1000, 2000];

int baseLogLimitMb(SharedPreferences prefs) {
  final v = prefs.getInt(baseLogLimitPref);
  return baseLogLimitChoicesMb.contains(v) ? v! : 500;
}

String? _appVersion;

/// The base logger of this device (requirements §4). Started (resumed
/// after a restart) by `app.dart`; free, no Pro gate.
final ChangeNotifierProvider<BaseLogger> baseLoggerProvider =
    ChangeNotifierProvider<BaseLogger>((ref) {
  final gps = ref.watch(gpsServiceProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  final roles = ref.watch(radioRolesProvider.notifier);
  if (_appVersion == null) {
    PackageInfo.fromPlatform()
        .then((i) => _appVersion = '${i.version}+${i.buildNumber}')
        .catchError((Object _) => '');
  }
  return BaseLogger(
    radio: ref.watch(meshRadioProvider),
    prefs: prefs,
    store: DemoMode.enabled ? MemoryBaseLoggerStore() : null,
    recorder: BaseLogRecorder(
      db: ref.watch(databaseProvider),
      installId: installIdOf(prefs),
      appVersion: () => _appVersion,
      freeBytes: AppChannel.freeDiskBytes,
      sizeLimitBytes: () => baseLogLimitMb(prefs) * 1000 * 1000,
    ),
    testMeshNodes: () => {
      for (final r in [RadioRole.base, RadioRole.mobile])
        if (roles.nodeOf(r) case final n?) n,
      for (final r in roles.relays) r.nodeNum,
    },
    devicePosition: () {
      final p = gps.lastPosition;
      if (p == null) return null;
      return BasePosition(
        latitude: p.latitude,
        longitude: p.longitude,
        // A Wi-Fi iPad's position may be the node's own fix (GpsService).
        source: gps.source == GpsSource.node
            ? HopPositionSource.radio
            : HopPositionSource.device,
        accuracyM: p.accuracy > 0 ? p.accuracy : null,
      );
    },
    startLocation: () => gps.ensureStarted(),
    sessionActive: () => ref.read(sessionManagerProvider).activeSession != null,
  );
});

ValueListenable<T> _listen<T>(Ref ref, ValueListenable<T> v) {
  void changed() => ref.invalidateSelf();
  v.addListener(changed);
  ref.onDispose(() => v.removeListener(changed));
  return v;
}

/// Whether a base logger answers the recording session's probes (null:
/// no two-way probe this session).
final probeModeProvider = Provider<ProbeMode?>((ref) =>
    _listen(ref, ref.watch(activeProbeServiceProvider).probeMode).value);

/// When the base logger stopped answering mid-session (Live map banner).
final loggerStoppedProvider = Provider<DateTime?>((ref) =>
    _listen(ref, ref.watch(activeProbeServiceProvider).loggerStoppedAt).value);

/// Whether the probe of the recording session runs "Direct only".
final probeDirectOnlyProvider = Provider<bool>((ref) {
  _listen(ref, ref.watch(activeProbeServiceProvider).probeMode);
  return ref.read(activeProbeServiceProvider).directOnly;
});
