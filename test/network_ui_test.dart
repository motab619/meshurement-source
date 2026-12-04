// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Network Mode UI: the start sheet's states (D5), the Coverage list's
// network tag, the Nodes list filter, the network map detail and its cell
// popover. Phone-sized windows (flutter_test's default is wide).

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/ui/panel/panel.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/network_cells.dart';
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/services/network_map_data.dart';
import 'package:mesh_analyzer/ui/screens/coverage_map_list_screen.dart';
import 'package:mesh_analyzer/ui/screens/network_map_detail_screen.dart';
import 'package:mesh_analyzer/ui/screens/node_list_screen.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_map_layers.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_providers.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_start_form.dart';
import 'package:mesh_analyzer/ui/panel_screens/start/start_kit.dart'
    show startModePrefKey;
import 'package:mesh_analyzer/ui/widgets/session_panel.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_mesh_radio.dart';
import 'layout/window_sizes.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
  }
}

Future<(AppDatabase, FakeMeshRadio)> pump(
  WidgetTester tester,
  Widget Function() child, {
  void Function(FakeMeshRadio)? radioSetup,
  Future<void> Function(AppDatabase)? seed,
  Map<String, Object> prefsValues = const {},
  RadioProtocol protocol = RadioProtocol.meshtastic,
}) async {
  await setWindow(tester, phone);
  SharedPreferences.setMockInitialValues(
      {AppConstants.prefMapTilesEnabled: false, ...prefsValues});
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  final radio = FakeMeshRadio(
      myNodeId: 0x1234abcd,
      currentPreset: MeshtasticPresets.longFast,
      protocol: protocol);
  await radio.connect(const RadioDescriptor(id: 'A', name: 'Pocket'));
  radioSetup?.call(radio);
  if (seed != null) await tester.runAsync(() => seed(db));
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
    ],
    child: MaterialApp(home: Scaffold(body: child())),
  ));
  await settle(tester);
  return (db, radio);
}

Future<void> tearDownTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(Duration.zero);
}

void main() {
  group('start sheet (D5)', () {
    testWidgets('Base and Network are separate; Network on the public channel',
        (tester) async {
      // Link test chosen last time (the shared chosen mode would
      // otherwise open on Survey: the node is on a public channel).
      await pump(tester, () => const SessionPanel(),
          prefsValues: {startModePrefKey: 'linkTest'},
          radioSetup: (r) => r
            ..primaryChannelName = ''
            ..onPublicChannel = true);
      expect(find.byKey(const ValueKey('session-mode')), findsOneWidget);
      expect(find.byType(NetworkStartForm), findsNothing);
      // Base on the public channel: Node Setup is offered, as before.
      expect(find.text('OPEN NODE SETUP'), findsOneWidget);

      // Below the Ready block now: scroll to the key first.
      await tester
          .ensureVisible(find.byKey(const ValueKey('session-mode-survey')));
      await tester.tap(find.byKey(const ValueKey('session-mode-survey')));
      await settle(tester);
      expect(find.byType(NetworkStartForm), findsOneWidget);
      expect(find.text('OPEN NODE SETUP'), findsNothing);
      expect(
          find.text('Meshtastic: Default channel (public) · Long Fast · US'),
          findsOneWidget);
      final start =
          tester.widget<RecKey>(find.byKey(const ValueKey('network-start')));
      expect(start.onPressed, isNotNull);
      // No network map yet: only "start from scratch" (a name field).
      expect(find.byKey(const ValueKey('network-map-choice')), findsNothing);
      expect(
          find.byKey(const ValueKey('network-new-map-name')), findsOneWidget);
      await tearDownTree(tester);
    });

    testWidgets('on MeshTest: Start off, ways back offered with a warning',
        (tester) async {
      await pump(tester, () => const SessionPanel());
      // Below the Ready block now: scroll to the key first.
      await tester
          .ensureVisible(find.byKey(const ValueKey('session-mode-survey')));
      await tester.tap(find.byKey(const ValueKey('session-mode-survey')));
      await settle(tester);
      expect(find.byKey(const ValueKey('network-on-meshtest')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('network-public-default')), findsOneWidget);
      expect(find.text('The node restarts and reconnects by itself.'),
          findsOneWidget);
      final start =
          tester.widget<RecKey>(find.byKey(const ValueKey('network-start')));
      expect(start.onPressed, isNull);
      await tearDownTree(tester);
    });

    testWidgets('MeshCore: listens on what the node is on, says so',
        (tester) async {
      await pump(tester, () => const SessionPanel(),
          protocol: RadioProtocol.meshcore);
      // Below the Ready block now: scroll to the key first.
      await tester
          .ensureVisible(find.byKey(const ValueKey('session-mode-survey')));
      await tester.tap(find.byKey(const ValueKey('session-mode-survey')));
      await settle(tester);
      expect(
          find.byKey(const ValueKey('network-meshcore-note')), findsOneWidget);
      expect(find.byKey(const ValueKey('network-meshcore-change')),
          findsOneWidget);
      await tearDownTree(tester);
    });

    testWidgets('continue a previous drive lists network maps only',
        (tester) async {
      await pump(tester, () => const SessionPanel(),
          radioSetup: (r) => r.primaryChannelName = 'Club',
          seed: (db) async {
            await db.createCoverageMap(name: 'Yard');
            await db.createCoverageMap(name: 'Valley', kind: MapKind.network);
          });
      // Below the Ready block now: scroll to the key first.
      await tester
          .ensureVisible(find.byKey(const ValueKey('session-mode-survey')));
      await tester.tap(find.byKey(const ValueKey('session-mode-survey')));
      await settle(tester);
      await tester
          .ensureVisible(find.byKey(const ValueKey('network-map-continue')));
      await tester.tap(find.byKey(const ValueKey('network-map-continue')));
      await settle(tester);
      expect(find.byKey(const ValueKey('network-map-pick')), findsOneWidget);
      expect(find.text('Valley'), findsOneWidget);
      expect(find.text('Yard'), findsNothing);
      await tearDownTree(tester);
    });

    test('node status', () {
      final r = FakeMeshRadio()..primaryChannelName = 'Club';
      expect(networkNodeStatus(r), NetworkNodeStatus.ready);
      r.primaryChannelName = 'MeshTest';
      expect(networkNodeStatus(r), NetworkNodeStatus.onTestChannel);
      r
        ..primaryChannelName = ''
        ..regionName = 'UNSET';
      expect(networkNodeStatus(r), NetworkNodeStatus.noRegion);
      r.setState(RadioConnectionState.disconnected);
      expect(networkNodeStatus(r), NetworkNodeStatus.notConnected);
    });
  });

  testWidgets('Coverage list tags network maps', (tester) async {
    await pump(tester, () => const CoverageMapListScreen(), seed: (db) async {
      await db.createCoverageMap(name: 'Yard');
      await db.createCoverageMap(name: 'Valley', kind: MapKind.network);
    });
    expect(find.byKey(const ValueKey('network-map-tag')), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('map-tile-2')),
            matching: find.byKey(const ValueKey('network-map-tag'))),
        findsOneWidget);
    await tearDownTree(tester);
  });

  testWidgets('Nodes list: My nodes / Heard on drives', (tester) async {
    await pump(tester, () => const NodeListScreen(), seed: (db) async {
      final base = await db.upsertNode(nodeId: 2, longName: 'MeshTest Base');
      final stranger = await db.upsertNode(nodeId: 9, longName: 'Hilltop');
      final baseMap = await db.createCoverageMap(name: 'Yard');
      final b = await db.createSession(coverageMapId: baseMap);
      final netMap =
          await db.createCoverageMap(name: 'D', kind: MapKind.network);
      final n = await db.createSession(
          coverageMapId: netMap, mode: SessionMode.network);
      for (final (s, node) in [(b, base), (n, stranger), (n, base)]) {
        await db.insertPacketEvent(PacketEventsCompanion.insert(
            sessionId: s,
            timestamp: DateTime(2026, 11, 20),
            direction: PacketDirection.rx,
            sourceNodeId: node,
            packetType: PacketType.position,
            fromNodeNum: Value(node == base ? 2 : 9)));
      }
    });
    expect(find.byKey(const ValueKey('node-list-filter')), findsOneWidget);
    expect(find.text('MeshTest Base'), findsOneWidget);
    expect(find.text('Hilltop'), findsNothing);
    await tester.tap(find.text('HEARD ON DRIVES (1)'));
    await settle(tester);
    expect(find.text('Hilltop'), findsOneWidget);
    expect(find.text('MeshTest Base'), findsNothing);
    await tearDownTree(tester);
  });

  testWidgets('Nodes list: no filter without drives', (tester) async {
    await pump(tester, () => const NodeListScreen(), seed: (db) async {
      await db.upsertNode(nodeId: 2, longName: 'MeshTest Base');
    });
    expect(find.byKey(const ValueKey('node-list-filter')), findsNothing);
    expect(find.text('MeshTest Base'), findsOneWidget);
    await tearDownTree(tester);
  });

  testWidgets('network map detail: drives, no base things; popover rows',
      (tester) async {
    late CoverageMap map;
    await pump(tester, () => NetworkMapDetailScreen(map: map),
        seed: (db) async {
      final hill = await db.upsertNode(
          nodeId: 0x11110029, longName: 'Hilltop', shortName: 'HILL');
      final id =
          await db.createCoverageMap(name: 'Valley', kind: MapKind.network);
      map = (await db.getCoverageMap(id))!;
      final s = await db.createSession(
          coverageMapId: id, mode: SessionMode.network, channelName: '');
      await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: s,
          timestamp: DateTime.now(),
          direction: PacketDirection.rx,
          sourceNodeId: hill,
          packetType: PacketType.position,
          rxSnr: const Value(4.5),
          rxLat: const Value(33.7),
          rxLon: const Value(-116.2),
          fromNodeNum: const Value(0x11110029)));
    });
    final container = ProviderScope.containerOf(
        tester.element(find.byType(NetworkMapDetailScreen)));
    // The summary's headline (live view 1.1: a written summary; its
    // spoken label carries the one count).
    expect(
        tester
            .widget<Semantics>(find.byKey(const ValueKey('network-summary')))
            .properties
            .label,
        allOf(startsWith('You heard 1 node'), endsWith('1 node (1 direct).')));
    expect(find.byIcon(Icons.cell_tower), findsNothing, reason: 'no base');
    expect(find.byKey(const ValueKey('network-legend')), findsOneWidget);
    // The drives list under the summary card (phase 4).
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('network-summary-card')), 100,
        scrollable: find
            .descendant(
                of: find.byKey(const ValueKey('network-results')),
                matching: find.byType(Scrollable))
            .first);
    expect(find.byKey(const ValueKey('network-summary-card')), findsOneWidget);
    // The list itself: the AI card's question field scrolls too.
    await tester.scrollUntilVisible(find.textContaining('Default channel'), 100,
        scrollable: find
            .descendant(
                of: find.byKey(const ValueKey('network-results')),
                matching: find.byType(Scrollable))
            .first);
    expect(find.textContaining('Default channel'), findsOneWidget);

    // The popover of a cell.
    final data = container.read(networkMapDataProvider(map.id)).valueOrNull!;
    final cell = data.allCells.single;
    showNetworkCellPopover(
        tester.element(find.byType(NetworkMapDetailScreen)), cell);
    await settle(tester);
    expect(find.byKey(const ValueKey('network-cell-node-${0x11110029}')),
        findsOneWidget);
    final popover = find.byKey(const ValueKey('network-cell-popover'));
    expect(find.descendant(of: popover, matching: find.text('Hilltop')),
        findsOneWidget);
    expect(find.textContaining('4.5 dB SNR · direct'), findsOneWidget);
    await tearDownTree(tester);
  });

  test('map data: newest drive on top, earlier ones below', () {
    PacketEvent e(int id, int session, double lat) => PacketEvent(
          id: id,
          sessionId: session,
          timestamp: DateTime(2026, 11, 20, 9, id),
          direction: PacketDirection.rx,
          sourceNodeId: 1,
          rxSnr: 3,
          hopCount: 0,
          rxLat: lat,
          rxLon: -116.2,
          packetType: PacketType.position,
          channelIndex: 0,
          viaMqtt: false,
          sourceKind: SourceKind.passive,
          fromNodeNum: 0x10 + session,
        );
    Session s(int id, int day) => Session(
          id: id,
          coverageMapId: 1,
          name: '',
          startedAt: DateTime(2026, 11, day),
          isActive: false,
          hwAntenna: '',
          hwNodeModel: '',
          hwNotes: '',
          loraPreset: 'LONG_FAST',
          protocol: 'meshtastic',
          pingIntervalSec: 0,
          packetAirtimeMs: 0,
          beaconKind: '',
          beaconIntervalSec: 0,
          rangeTestActive: false,
          packetCount: 0,
          mode: SessionMode.network,
          recordedWithPro: false,
        );
    final data = buildNetworkMapData(
        [e(1, 1, 33.70001), e(2, 2, 33.71001), e(3, 2, 33.71002)],
        [s(2, 19), s(1, 18)]);
    expect(data.currentSessionId, 2);
    expect(data.currentCells, hasLength(1));
    expect(data.earlierCells, hasLength(1));
    expect(data.allCells, hasLength(2));
    expect(data.tracks[2], hasLength(2));
    expect(data.nodesHeard, 2);
    final active = buildNetworkMapData(
        [e(1, 1, 33.70), e(2, 2, 33.71)], [s(2, 19), s(1, 18)],
        activeSessionId: 1);
    expect(active.currentSessionId, 1);
    expect(cellAt(active.currentCells, 33.70, -116.2), isNotNull);
  });
}
