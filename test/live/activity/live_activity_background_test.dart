// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// A backgrounded app draws no frames, and the live providers only refresh
// with one: the Live Activity's poll has to bring the feed up to date
// itself (device, 2026-12-03: the lock screen kept its last foreground
// reading while replies came in).

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/live/live_reading.dart';
import 'package:mesh_analyzer/services/live/nodes_heard.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_location_backend.dart';
import '../../fakes/fake_mesh_radio.dart';

class _Readings extends LiveReadingsNotifier {
  @override
  List<LiveReading> build() => const [];

  void set(List<LiveReading> v) => state = v;
}

LiveReading _reply(double margin) => LiveReading(
      time: DateTime(2026, 12, 3, 16, 36),
      protocol: RadioProtocol.meshtastic,
      nodeNum: 0x202a,
      nodeLabel: 'Base',
      fromBase: true,
      snr: 9,
      rssi: -40,
      marginDb: margin,
      kind: LiveReadingKind.pingReply,
    );

void main() {
  testWidgets('with no frame drawn, the poll still brings in a new reading',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final radio = FakeMeshRadio();
    final readings = _Readings();
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      sharedPreferencesProvider.overrideWithValue(prefs),
      meshRadioProvider.overrideWithValue(radio),
      gpsServiceProvider
          .overrideWithValue(GpsService(backend: FakeLocationBackend())),
      nodesHeardProvider.overrideWith((ref) => Stream.value(null)),
      liveReadingsNotifierProvider.overrideWith(() => readings),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const SizedBox()));
    final service = container.read(liveActivityServiceProvider);
    await tester.pump();
    expect(service.currentFeed.readings, isEmpty);

    // A reply arrives; no frame follows (the app is in the background).
    readings.set([_reply(57)]);
    await tester.idle();
    expect(service.currentFeed.readings, isEmpty,
        reason: 'the provider waits for a frame');

    service.refreshFeed!();
    expect(service.currentFeed.readings.single.marginDb, 57);
  });
}
