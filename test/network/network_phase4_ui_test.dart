// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Network Mode phase 4 on the network map detail: the summary card (free),
// Signal only / Signal + density and tap-to-filter (Pro, D3: drives
// recorded with Pro keep them after Pro lapses, drives recorded free never
// had them), the covered route and stops; rename. Phone-sized windows
// (flutter_test's default is wide).

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/network/network_density.dart'
    show networkDensityMinNodes;
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/pro_entitlement.dart';
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/ui/screens/network_map_detail_screen.dart';
import 'package:mesh_analyzer/ui/screens/pro_paywall_screen.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_providers.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_mesh_radio.dart';
import '../layout/window_sizes.dart';
import '../pro_entitlement_test.dart' show FakeStore;
import 'net_fixtures.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
  }
}

const hill = 0x11110029, solar = 0x22220077;

/// A network map with one drive east along a straight road: Hilltop heard
/// directly along the first km, Solar relayed through Hilltop.
Future<CoverageMap> seedDrive(AppDatabase db,
    {required bool recordedWithPro}) async {
  final hillRow =
      await db.upsertNode(nodeId: hill, longName: 'Hilltop', shortName: 'HILL');
  final solarRow = await db.upsertNode(nodeId: solar, shortName: 'SOLR');
  final id = await db.createCoverageMap(name: 'Valley', kind: MapKind.network);
  final s = await db.createSession(
      coverageMapId: id,
      mode: SessionMode.network,
      channelName: '',
      loraPreset: 'LONG_FAST',
      recordedWithPro: recordedWithPro);
  for (final f in straightDrive(fromS: 0, toS: 300, every: 5)) {
    await db.insertTrackPoint(
        sessionId: s, at: f.time, lat: f.lat, lon: f.lon, accuracyM: 5);
  }
  for (var t = 0; t <= 60; t += 10) {
    final p = at(t * 15.0);
    await db.insertPacketEvent(PacketEventsCompanion.insert(
        sessionId: s,
        timestamp: sec(t),
        direction: PacketDirection.rx,
        sourceNodeId: hillRow,
        packetType: PacketType.position,
        rxSnr: Value(4.5 + t / 10),
        rxRssi: const Value(-100),
        rxLat: Value(p.lat),
        rxLon: Value(p.lon),
        fromNodeNum: const Value(hill)));
  }
  final p = at(450);
  await db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: s,
      timestamp: sec(30),
      direction: PacketDirection.rx,
      sourceNodeId: solarRow,
      packetType: PacketType.position,
      rxSnr: const Value(2),
      hopCount: const Value(1),
      relayNode: const Value(0x29),
      rxLat: Value(p.lat),
      rxLon: Value(p.lon),
      fromNodeNum: const Value(solar)));
  await db.endSession(s);
  return (await db.getCoverageMap(id))!;
}

Future<AppDatabase> pumpDetail(WidgetTester tester,
    {required bool pro,
    required bool recordedWithPro,
    bool miles = true}) async {
  await setWindow(tester, phone);
  SharedPreferences.setMockInitialValues(
      {AppConstants.prefMapTilesEnabled: false});
  PackageInfo.setMockInitialValues(
      appName: 'Meshurement',
      packageName: 'x',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '');
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  final radio = FakeMeshRadio(
      myNodeId: 0x1234abcd, currentPreset: MeshtasticPresets.longFast);
  await radio.connect(const RadioDescriptor(id: 'A', name: 'Pocket'));
  late CoverageMap map;
  await tester.runAsync(() async {
    map = await seedDrive(db, recordedWithPro: recordedWithPro);
  });
  final entitlement =
      ProEntitlement(prefs: prefs, store: FakeStore(), proOverride: pro);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      sharedPreferencesProvider.overrideWithValue(prefs),
      meshRadioProvider.overrideWithValue(radio),
      radioBackupServiceProvider.overrideWithValue(RadioBackupService(
          directory: Directory.systemTemp.createTempSync('net_backups'))),
      activeSessionProvider.overrideWith((ref) => Stream.value(null)),
      meshLinkStateProvider
          .overrideWith((ref) => Stream.value(RadioConnectionState.ready)),
      proEntitlementProvider.overrideWithValue(entitlement),
      isProProvider.overrideWith((ref) => Stream.value(pro)),
      useMilesProvider.overrideWithValue(miles),
    ],
    child: MaterialApp(home: NetworkMapDetailScreen(map: map)),
  ));
  await settle(tester);
  // The links card sits above the summary card: bring the summary into
  // view (finders skip what is scrolled off screen).
  await tester.drag(
      find.byKey(const ValueKey('network-results')), const Offset(0, -220));
  await tester.pump();
  return db;
}

Future<void> tearDownTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(Duration.zero);
}

void main() {
  // Two-node fixtures: let density show (the app needs 3 in a square).
  setUp(() => networkDensityMinNodes = 1);
  tearDown(() => networkDensityMinNodes = 3);

  testWidgets('summary card: free, per map; nodes per mile, covered route',
      (tester) async {
    await pumpDetail(tester, pro: false, recordedWithPro: false);
    final card = find.byKey(const ValueKey('network-summary-card'));
    // The links card sits above it, so the summary may start off screen.
    await tester.scrollUntilVisible(card, 120,
        scrollable: find
            .descendant(
                of: find.byKey(const ValueKey('network-results')),
                matching: find.byType(Scrollable))
            .first);
    expect(card, findsOneWidget);
    // The written summary (live view 1.1): headline, paragraph, groups.
    expect(
        find.descendant(
            of: card,
            matching: find.textContaining('You heard 2 nodes in 2.8 miles')),
        findsOneWidget);
    expect(
        find.descendant(
            of: card, matching: find.textContaining('% of the route')),
        findsOneWidget,
        reason: 'covered route, in words');
    expect(find.descendant(of: card, matching: find.text('DIRECT (1)')),
        findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('VIA A RELAY (1)')),
        findsOneWidget);
    expect(find.descendant(of: card, matching: find.textContaining('PER MI')),
        findsOneWidget);
    expect(
        find.descendant(
            of: card, matching: find.textContaining('Hilltop · 10.5 dB SNR')),
        findsOneWidget);
    // The covered route is drawn with its legend.
    // The key starts folded on the map detail.
    expect(find.text('Route: something heard'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('network-legend-toggle')));
    await tester.pump();
    expect(find.text('Route: something heard'), findsOneWidget);
    await tearDownTree(tester);
  });

  testWidgets('summary card in km', (tester) async {
    await pumpDetail(tester, pro: false, recordedWithPro: false, miles: false);
    expect(find.textContaining('PER KM'), findsOneWidget);
    await tearDownTree(tester);
  });

  testWidgets('density: a drive recorded free opens the paywall',
      (tester) async {
    await pumpDetail(tester, pro: false, recordedWithPro: false);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('network-signal-density')),
            matching: find.text('PRO')),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('network-signal-density')));
    await tester.pumpAndSettle();
    expect(find.byType(ProPaywallScreen), findsOneWidget);
    expect(proIncludedFeatures, contains(ProFeature.networkDensity));
    // The node filter is free since 2026-11-30: not on the paywall.
    expect(proIncludedFeatures, isNot(contains(ProFeature.networkFilter)));
    expect(ProFeature.values.indexOf(ProFeature.networkDensity),
        ProFeature.values.indexOf(ProFeature.baseLogImport) + 1,
        reason: 'appended, never reordered');
    expect(ProFeature.values.last, ProFeature.networkFilter);
    await tearDownTree(tester);
  });

  testWidgets(
      'density: a drive recorded with Pro keeps it after Pro lapses; '
      'toggle back to signal only', (tester) async {
    await pumpDetail(tester, pro: false, recordedWithPro: true);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('network-signal-density')),
            matching: find.text('PRO')),
        findsNothing,
        reason: 'no tag');
    expect(find.byKey(const ValueKey('network-density-cells')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('network-signal-density')));
    await settle(tester);
    expect(find.byType(ProPaywallScreen), findsNothing);
    expect(find.byKey(const ValueKey('network-density-cells')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('network-legend-toggle')));
    await tester.pump();
    expect(find.text('Number = different nodes heard within ~250 m'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('network-signal-only')));
    await settle(tester);
    expect(find.byKey(const ValueKey('network-density-cells')), findsNothing);
    await tearDownTree(tester);
  });

  testWidgets('filter: tap the strongest node, clear with the chip',
      (tester) async {
    await pumpDetail(tester, pro: true, recordedWithPro: false);
    expect(find.byKey(const ValueKey('network-filter-chip')), findsNothing);
    final strongest = find.descendant(
        of: find.byKey(const ValueKey('network-summary-card')),
        matching: find.byKey(const ValueKey('network-summary-strongest')));
    // One name per node on the card: the story's long name, not "HILL".
    expect(
        find.descendant(
            of: strongest, matching: find.textContaining('Hilltop · ')),
        findsOneWidget);
    expect(
        find.descendant(of: strongest, matching: find.textContaining('HILL')),
        findsNothing);
    await tester.ensureVisible(strongest);
    await tester.pump();
    await tester.tap(strongest);
    await settle(tester);
    expect(find.byKey(const ValueKey('network-filter-chip')), findsOneWidget);
    expect(find.text('ONLY HILLTOP'), findsOneWidget);
    final container = ProviderScope.containerOf(
        tester.element(find.byType(NetworkMapDetailScreen)));
    final mapId = (tester.widget<NetworkMapDetailScreen>(
            find.byType(NetworkMapDetailScreen)))
        .map
        .id;
    expect(container.read(networkFilterProvider(mapId)), hill);
    await tester.tap(find.byTooltip('Show every node'));
    await settle(tester);
    expect(find.byKey(const ValueKey('network-filter-chip')), findsNothing);
    expect(container.read(networkFilterProvider(mapId)), isNull);
    await tearDownTree(tester);
  });

  testWidgets('filter without Pro on a free drive: free, no paywall',
      (tester) async {
    await pumpDetail(tester, pro: false, recordedWithPro: false);
    final strongest = find
        .descendant(
            of: find.byKey(const ValueKey('network-summary-card')),
            matching: find.byKey(const ValueKey('network-summary-strongest')))
        .first;
    await tester.ensureVisible(strongest);
    await tester.pump();
    await tester.tap(strongest);
    await tester.pumpAndSettle();
    expect(find.byType(ProPaywallScreen), findsNothing);
    await tearDownTree(tester);
  });

  testWidgets('rename the map', (tester) async {
    final db = await pumpDetail(tester, pro: false, recordedWithPro: false);
    await tester.tap(find.byKey(const ValueKey('network-map-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('network-map-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('network-rename-field')), 'Canyon loop');
    await tester.tap(find.byKey(const ValueKey('network-rename-save')));
    await settle(tester);
    final maps = await tester.runAsync(() => db.getAllCoverageMaps());
    expect(maps!.single.name, 'Canyon loop');
    await tearDownTree(tester);
  });

  testWidgets('density is not offered while no square holds 3 nodes',
      (tester) async {
    networkDensityMinNodes = 3;
    await pumpDetail(tester, pro: true, recordedWithPro: true);
    expect(find.byKey(const ValueKey('network-density-toggle')), findsNothing);
    await tearDownTree(tester);
  });
}
