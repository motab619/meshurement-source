// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Test mesh T2 on the map detail: relay pins, the Margin / Path colouring
// of the round-trip layer with path shapes, Weaker / Out / Back when both
// legs are known, and the session's summary sentence. Phone-sized window
// (flutter_test's default 800 × 600 is a wide one).

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/ui/screens/coverage_map_detail_screen.dart';
import 'package:mesh_analyzer/ui/widgets/relay_path_summary.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout/window_sizes.dart';

const solar = 0xA1B2C329;

void main() {
  /// A walk: 3 pings answered directly, 2 only through Solar, 1 lost. With
  /// [bothLegs] the direct replies also carry the out leg (MeshCore trace).
  Future<void> pumpMap(WidgetTester tester, {bool bothLegs = false}) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.path);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null));
    await setWindow(tester, phone);
    SharedPreferences.setMockInitialValues({});
    final (db, map) = (await tester.runAsync(() async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final node = await db.upsertNode(nodeId: 2, longName: 'Base');
      final mapId = await db.createCoverageMap(
          name: 'Park', baseNodeId: node, baseLat: 33.68, baseLon: -116.24);
      final sid = await db.createSession(
        coverageMapId: mapId,
        name: 'walk',
        baseNodeId: node,
        protocol: bothLegs ? 'meshcore' : 'meshtastic',
        pingIntervalSec: 30,
      );
      await db.recordSessionRelays([
        SessionRelaysCompanion.insert(
          sessionId: sid,
          nodeNum: solar,
          name: const Value('Solar'),
          lat: const Value(33.685),
          lon: const Value(-116.235),
          positionSource: const Value('pin'),
        ),
      ]);
      final t0 = DateTime(2026, 11, 20, 12);
      for (var i = 0; i < 6; i++) {
        final at = t0.add(Duration(seconds: 30 * i));
        final lat = 33.68 + i * 0.001;
        final tx = await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: sid,
          timestamp: at,
          direction: PacketDirection.tx,
          sourceNodeId: node,
          packetType: PacketType.ping,
          rxLat: Value(lat),
          rxLon: const Value(-116.24),
        ));
        if (i == 5) {
          await db.insertPingCorrelation(PingCorrelationsCompanion.insert(
              txEventId: tx, ackStatus: const Value(AckStatus.timeout)));
          continue;
        }
        final relayed = i >= 3;
        final ack = await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: sid,
          timestamp: at.add(const Duration(seconds: 2)),
          direction: PacketDirection.ack,
          sourceNodeId: node,
          packetType: PacketType.ack,
          sourceKind: const Value(SourceKind.ack),
          hopCount: Value(relayed ? 1 : 0),
          relayNode: Value(relayed ? 0x29 : null),
          rxSnr: Value(relayed ? null : -2),
          relayRxSnr: Value(relayed ? 7 : null),
          uplinkSnr: Value(bothLegs && !relayed ? -9 : null),
          rxLat: Value(lat),
          rxLon: const Value(-116.24),
        ));
        await db.insertPingCorrelation(PingCorrelationsCompanion.insert(
          txEventId: tx,
          ackEventId: Value(ack),
          roundTripMs: const Value(3100),
          ackStatus: const Value(AckStatus.received),
        ));
      }
      await db.endSession(sid);
      final map =
          (await db.getAllCoverageMaps()).firstWhere((m) => m.id == mapId);
      return (db, map);
    }))!;
    addTearDown(() => tester.runAsync(db.close));
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(home: CoverageMapDetailScreen(map: map)),
    ));
    await settle(tester);
    // Open the results sheet: the session rows sit under the layer keys
    // and the headline.
    await tester.drag(
        find.byKey(const ValueKey('layer-signal')), const Offset(0, -420));
    await settle(tester);
  }

  int circles(WidgetTester tester) => tester
      .widgetList<CircleLayer>(find.byType(CircleLayer))
      .fold(0, (n, l) => n + l.circles.length);

  Future<void> unpump(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('relay pin, summary sentence, Margin and Path colourings',
      (tester) async {
    await pumpMap(tester);
    expect(
        find.text('Direct on 50 % of the route, only through Solar on 33 %, '
            'no contact on 17 %.'),
        findsOneWidget);
    expect(find.byType(MarkerLayer), findsWidgets);
    expect(find.byKey(const ValueKey('relay-pin-$solar')), findsOneWidget);
    // Signal layer: the 3 direct replies; a reply that came back through
    // the relay has no base → you reading.
    expect(circles(tester), 3);
    expect(find.byKey(const ValueKey('ping-colouring')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('layer-pings')));
    await settle(tester);
    expect(find.byKey(const ValueKey('ping-colouring')), findsOneWidget);
    // One leg known (Meshtastic): no Weaker / Out / Back.
    expect(find.byKey(const ValueKey('leg-choice')), findsNothing);
    // 3 filled + 2 ringed (dot and ring) + 1 hollow.
    expect(circles(tester), 8);
    expect(find.text('Through a relay'), findsOneWidget);
    expect(find.text('No reply'), findsOneWidget);

    await tester.tap(find.text('PATH'));
    await settle(tester);
    expect(find.text('Through Solar'), findsOneWidget);
    expect(find.text('Direct'), findsOneWidget);
    expect(circles(tester), 8, reason: 'same dots, other colours');
    await unpump(tester);
  });

  testWidgets('both legs known: Weaker / Out / Back', (tester) async {
    await pumpMap(tester, bothLegs: true);
    await tester.tap(find.byKey(const ValueKey('layer-pings')));
    await settle(tester);
    expect(find.byKey(const ValueKey('leg-choice')), findsOneWidget);
    expect(find.text("Colour: the weaker leg's margin"), findsOneWidget);
    await tester.tap(find.text('OUT'));
    await settle(tester);
    expect(find.text('Colour: out leg (you → base)'), findsOneWidget);
    // Path colouring has no leg to choose.
    await tester.tap(find.text('PATH'));
    await settle(tester);
    expect(find.byKey(const ValueKey('leg-choice')), findsNothing);
    await unpump(tester);
  });

  testWidgets('the session panel\'s summary after End', (tester) async {
    await setWindow(tester, phone);
    final db = (await tester.runAsync(() async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final node = await db.upsertNode(nodeId: 2);
      final mapId = await db.createCoverageMap(name: 'Park');
      final sid = await db.createSession(coverageMapId: mapId);
      await db.recordSessionRelays([
        SessionRelaysCompanion.insert(
            sessionId: sid, nodeNum: solar, name: const Value('Solar')),
      ]);
      for (final (i, relayed) in [(0, false), (1, true)]) {
        final tx = await db.insertPacketEvent(PacketEventsCompanion.insert(
            sessionId: sid,
            timestamp: DateTime(2026, 11, 20, 12, i),
            direction: PacketDirection.tx,
            sourceNodeId: node,
            packetType: PacketType.ping));
        final ack = await db.insertPacketEvent(PacketEventsCompanion.insert(
            sessionId: sid,
            timestamp: DateTime(2026, 11, 20, 12, i, 2),
            direction: PacketDirection.ack,
            sourceNodeId: node,
            packetType: PacketType.ack,
            hopCount: Value(relayed ? 1 : 0),
            relayNode: Value(relayed ? 0x29 : null)));
        await db.insertPingCorrelation(PingCorrelationsCompanion.insert(
            txEventId: tx,
            ackEventId: Value(ack),
            ackStatus: const Value(AckStatus.received)));
      }
      await db.endSession(sid);
      return db;
    }))!;
    addTearDown(() => tester.runAsync(db.close));
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(
          home: Scaffold(body: RelayPathSummaryText(sessionId: 1))),
    ));
    await settle(tester);
    expect(
        find.text('Direct on 50 % of the route, only through Solar on 50 %.'),
        findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('no relays recorded: no summary sentence', (tester) async {
    await setWindow(tester, phone);
    SharedPreferences.setMockInitialValues({});
    final (db, map) = (await tester.runAsync(() async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final mapId = await db.createCoverageMap(name: 'Park');
      await db.createSession(coverageMapId: mapId, name: 'walk');
      return (
        db,
        (await db.getAllCoverageMaps()).firstWhere((m) => m.id == mapId)
      );
    }))!;
    addTearDown(() => tester.runAsync(db.close));
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(home: CoverageMapDetailScreen(map: map)),
    ));
    await settle(tester);
    expect(find.textContaining('of the route'), findsNothing);
    await unpump(tester);
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}
