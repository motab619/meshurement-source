// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The live details during a network drive (Phase 3; live view 1.1): the
// automatic trace setting with its quiet window and airtime line, and the
// stats (nodes, packets and hop mix, strongest, trace routes, route so
// far).

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/live/live_alert.dart'
    show liveTickProvider;
import 'package:mesh_analyzer/services/network/network_trace_runner.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_recording_summary.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_mesh_radio.dart';
import '../layout/window_sizes.dart';
import 'net_fixtures.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
  }
}

void main() {
  testWidgets('trace setting and stats for a network drive', (tester) async {
    await setWindow(tester, phone);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final radio = FakeMeshRadio(
        myNodeId: 0x1234abcd, currentPreset: MeshtasticPresets.longFast);
    await radio.connect(const RadioDescriptor(id: 'A', name: 'Pocket'));
    final receptions = StreamController<NetReception>.broadcast();
    addTearDown(receptions.close);
    final runner = NetworkTraceRunner(
        radio: radio, prefs: prefs, receptions: receptions.stream);

    late Session session;
    await tester.runAsync(() async {
      final hill = await db.upsertNode(nodeId: 0x11110029, shortName: 'HILL');
      final map =
          await db.createCoverageMap(name: 'Valley', kind: MapKind.network);
      final id = await db.createSession(
          coverageMapId: map,
          mode: SessionMode.network,
          channelName: '',
          loraPreset: 'LONG_FAST');
      for (final f in straightDrive(fromS: 0, toS: 120, every: 5)) {
        await db.insertTrackPoint(
            sessionId: id, at: f.time, lat: f.lat, lon: f.lon);
      }
      final p = at(300);
      await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: id,
          timestamp: sec(20),
          direction: PacketDirection.rx,
          sourceNodeId: hill,
          packetType: PacketType.position,
          rxSnr: const Value(6),
          rxLat: Value(p.lat),
          rxLon: Value(p.lon),
          fromNodeNum: const Value(0x11110029)));
      await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: id,
          timestamp: sec(80),
          direction: PacketDirection.rx,
          sourceNodeId: hill,
          packetType: PacketType.traceroute,
          sourceKind: const Value(SourceKind.traceroute),
          fromNodeNum: const Value(0x11110029),
          routeOut: const Value('You → HILL (6 dB)'),
          uplinkSnr: const Value(6)));
      session = (await db.getSessionById(id))!;
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        networkTraceRunnerProvider.overrideWith((ref) => runner),
        activeSessionProvider.overrideWith((ref) => Stream.value(session)),
        meshLinkStateProvider
            .overrideWith((ref) => Stream.value(RadioConnectionState.ready)),
        isProProvider.overrideWith((ref) => Stream.value(false)),
        // The live tick's periodic timer would outlive the test.
        liveTickProvider
            .overrideWith((ref) => Stream.value(DateTime(2026, 11, 27))),
      ],
      child: MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: NetworkRecordingSummary(session: session)))),
    ));
    await settle(tester);

    // Trace settings are folded under their own section while driving.
    await tester
        .ensureVisible(find.byKey(const ValueKey('network-trace-expander')));
    await tester.tap(find.byKey(const ValueKey('network-trace-expander')));
    await settle(tester);
    expect(find.text('ASK NEARBY NODES WHEN IT GOES QUIET'), findsOneWidget);
    expect(find.byKey(const ValueKey('network-quiet-window')), findsOneWidget);
    expect(find.byKey(const ValueKey('network-trace-airtime')), findsOneWidget);
    expect(find.byKey(const ValueKey('network-trace-count')), findsOneWidget);
    // The runner was never started for this drive (as in demo mode): the
    // status line says the same as the section's summary, never "No drive
    // is recording." while one records.
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('network-trace-decision')))
            .data,
        'Starting…');
    expect(find.text('No drive is recording.'), findsNothing);

    await tester
        .ensureVisible(find.byKey(const ValueKey('network-stats-expander')));
    await tester.tap(find.byKey(const ValueKey('network-stats-expander')));
    await settle(tester);
    // Nodes, packets and route are the tiles above; the stats don't repeat
    // them (2026-11-30).
    expect(find.byKey(const ValueKey('network-stats-nodes')), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('network-stats-traces')),
            matching: find.textContaining('1 sent · 1 answered')),
        findsOneWidget);
    expect(find.textContaining('You → HILL (6 dB)'), findsOneWidget);
    expect(find.byKey(const ValueKey('network-stats-route')), findsNothing);
    expect(
        find.byKey(const ValueKey('network-stats-strongest')), findsOneWidget);

    // Turning asking off hides the window and is remembered.
    await tester
        .ensureVisible(find.byKey(const ValueKey('network-auto-trace')));
    await tester.tap(find.byKey(const ValueKey('network-auto-trace')));
    await settle(tester);
    expect(prefs.getBool(NetworkTraceRunner.prefEnabled), isFalse);
    expect(find.byKey(const ValueKey('network-quiet-window')), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });
}
