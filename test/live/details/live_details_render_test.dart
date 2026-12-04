// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The live details sheet (live view 1.1, package F) in each state: Link
// test, Link test with a base logger (two-way), Survey with one node and
// with two, several alerts at once, MeshCore; phone dark and light, 320
// wide at text 1.3, iPad docked. Fails on any exception or overflow, and
// checks that nothing of the Live screen's primary surface (last-signal
// readout, lamps row) is repeated. With LIVE_RENDER_DIR=<dir> it writes
// PNGs.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/hop_probe.dart' show ProbeMode;
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_logger_providers.dart';
import 'package:mesh_analyzer/services/base_node.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/ui/live/details/link_test_details.dart'
    show signalSectionPrefKey;
import 'package:mesh_analyzer/ui/live/live.dart';
import 'package:mesh_analyzer/ui/widgets/signal_charts_panel.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_mesh_radio.dart';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

enum _Kind { link, twoWay, survey, surveyTwo, alerts, meshCore }

const _alerts = [
  LiveAlert(
      level: LiveAlertLevel.red,
      id: LiveAlertId.gpsLost,
      title: 'GPS lost',
      text: 'No position for 2 min: readings are not placed on the map.',
      actions: [LiveAlertAction.openLocationSettings]),
  LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.baseNotHeard,
      title: 'Base not heard',
      text: 'Nothing from the base for 2:10.'),
  LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.anotherNode,
      title: 'Another node',
      text: 'Hilltop is on your test channel.',
      actions: [LiveAlertAction.dismiss]),
];

void main() {
  final dir = Platform.environment['LIVE_RENDER_DIR'];
  final now = DateTime(2026, 11, 27, 10, 30);

  setUpAll(() async {
    await _font('B612', [
      'B612-Regular.ttf',
      'B612-Italic.ttf',
      'B612-Bold.ttf',
      'B612-BoldItalic.ttf',
    ]);
    await _font('B612Mono', ['B612Mono-Regular.ttf', 'B612Mono-Bold.ttf']);
    final root = Platform.environment['FLUTTER_ROOT'];
    final icons = File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (root != null && icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
      await loader.load();
    }
  });

  Future<void> run(WidgetTester tester, _Kind kind,
      {required Size size,
      required bool dark,
      double scale = 1,
      bool docked = false,
      LiveDetailsFocus? focus,
      double height = 2400}) async {
    final name = '${kind.name}-${size.width.round()}-'
        '${dark ? 'dark' : 'light'}-x$scale${docked ? '-docked' : ''}'
        '${focus == null ? '' : '-at-${focus.name}'}';
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = Size(size.width, height) * 2;
    addTearDown(tester.view.reset);

    final survey = kind == _Kind.survey || kind == _Kind.surveyTwo;
    final meshCore = kind == _Kind.meshCore;
    final protocol =
        meshCore ? RadioProtocol.meshcore : RadioProtocol.meshtastic;

    late SharedPreferences prefs;
    late AppDatabase db;
    late Session session;
    Session? second;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({
        AppConstants.prefMapTilesEnabled: false,
        baseNodePrefKey: 0xa385,
        RadioRoles.mobileNodeKey: 0x1234abcd,
      });
      prefs = await SharedPreferences.getInstance();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      final base = await db.upsertNode(
          nodeId: 0xa385, longName: 'MeshTest Base', hwModel: 'HELTEC_V3');
      final map = survey
          ? await db.createCoverageMap(name: 'Valley', kind: MapKind.network)
          : await db.createCoverageMap(name: 'Cove', baseNodeId: base);
      final id = await db.createSession(
        coverageMapId: map,
        name: survey ? 'Valley loop' : 'Walk to the park',
        baseNodeId: survey ? null : base,
        mode: survey ? SessionMode.network : SessionMode.base,
        channelName: survey ? '' : null,
        loraPreset: meshCore ? 'MC_SF10_BW250_CR5' : 'LONG_FAST',
        protocol: protocol.name,
        pingIntervalSec: survey ? 0 : 30,
        radioSettings: survey
            ? null
            : const RadioSettings(
                region: 'US',
                frequencySlot: 20,
                frequencyMHz: 906.875,
                txPowerDbm: 27),
      );
      session = (await db.getSessionById(id))!;
      if (kind == _Kind.surveyTwo) {
        final id2 = await db.createSession(
            coverageMapId: map,
            mode: SessionMode.network,
            protocol: RadioProtocol.meshcore.name,
            loraPreset: 'MC_SF10_BW250_CR5',
            channelName: 'Public');
        second = await db.getSessionById(id2);
      }
      // A few heard packets and replies, so the totals have numbers.
      final from = await db.upsertNode(nodeId: 0x5a17, longName: 'Hilltop');
      for (var i = 0; i < 6; i++) {
        await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: id,
          timestamp: now.subtract(Duration(minutes: 6 - i)),
          direction: PacketDirection.rx,
          sourceNodeId: survey ? from : base,
          rxSnr: Value(4.0 + i),
          rxRssi: Value(-100 + i),
          hopCount: Value(i.isEven ? 0 : 1),
          packetType: 'telemetry',
          fromNodeNum: Value(survey ? 0x5a17 : 0xa385),
        ));
      }
      if (kind == _Kind.twoWay || meshCore) {
        for (var i = 0; i < 6; i++) {
          final t = now.subtract(Duration(minutes: 5 - i));
          final tx = await db.insertPacketEvent(PacketEventsCompanion.insert(
              sessionId: id,
              timestamp: t,
              direction: PacketDirection.tx,
              sourceNodeId: base,
              packetType: 'ping'));
          final ack = await db.insertPacketEvent(PacketEventsCompanion.insert(
              sessionId: id,
              timestamp: t,
              direction: PacketDirection.ack,
              sourceNodeId: base,
              rxSnr: const Value(3),
              rxRssi: const Value(-104),
              uplinkSnr: const Value(6),
              packetType: 'ack',
              sourceKind: const Value(SourceKind.ack)));
          await db.insertPingCorrelation(PingCorrelationsCompanion.insert(
              txEventId: tx,
              ackEventId: Value(ack),
              ackStatus: const Value(AckStatus.received)));
        }
      }
    });
    addTearDown(() => tester.runAsync(db.close));

    final radio = FakeMeshRadio(
        myNodeId: 0x1234abcd,
        protocol: protocol,
        currentPreset: meshCore ? null : MeshtasticPresets.longFast)
      ..primaryChannelName = survey ? '' : 'MeshTest'
      ..onPublicChannel = survey
      ..displayName = 'MeshTest Mobile'
      ..lastBattery = RadioBattery(percent: 82, measuredAt: now)
      ..radioSettings = const RadioSettings(
          region: 'US', frequencySlot: 20, frequencyMHz: 906.875);
    await tester.runAsync(
        () => radio.connect(const RadioDescriptor(id: 'A', name: 'Pocket')));
    final secondRadio = kind == _Kind.surveyTwo
        ? (FakeMeshRadio(myNodeId: 0xd9a913af, protocol: RadioProtocol.meshcore)
          ..displayName = 'Heltec 9C'
          ..primaryChannelName = 'Public'
          ..onPublicChannel = true)
        : null;

    final line = LiveModeLineData(
      recording: true,
      startedAt: now.subtract(const Duration(minutes: 12, seconds: 40)),
      mode: survey ? StartMode.survey : StartMode.linkTest,
      nodes: [
        LiveNodeLine(
            slot: LiveNodeSlot.main,
            protocol: protocol,
            rangeSetting: meshCore ? 'USA' : 'Long Fast',
            channelName: survey ? '' : 'MeshTest',
            onPublicChannel: survey,
            frequencyMHz: 906.875,
            identity: 'MeshTest Mobile',
            nodeNum: 0x1234abcd,
            link: RadioConnectionState.ready),
        if (secondRadio != null)
          const LiveNodeLine(
              slot: LiveNodeSlot.second,
              protocol: RadioProtocol.meshcore,
              rangeSetting: 'USA',
              channelName: 'Public',
              onPublicChannel: true,
              frequencyMHz: 910.525,
              identity: 'Heltec 9C',
              nodeNum: 0xd9a913af,
              link: RadioConnectionState.reconnecting),
      ],
    );
    final reading = LiveReading(
      time: now.subtract(const Duration(seconds: 8)),
      protocol: protocol,
      nodeNum: survey ? 0x5a17 : 0xa385,
      nodeLabel: survey ? 'Hilltop' : 'MeshTest Base',
      hops: 0,
      snr: 3.5,
      rssi: -104,
      marginDb: 21,
    );

    final theme = dark ? AppTheme.dark() : AppTheme.light();
    final key = GlobalKey();
    final panelWidth = docked ? 380.0 : size.width;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        activeSessionProvider.overrideWith((ref) => Stream.value(session)),
        meshLinkStateProvider
            .overrideWith((ref) => Stream.value(RadioConnectionState.ready)),
        gpsStatusProvider.overrideWith(
            (ref) => Stream.value(const GpsState(GpsStatus.fix, accuracy: 5))),
        isProProvider.overrideWith((ref) => Stream.value(false)),
        liveTickProvider.overrideWith((ref) => Stream.value(now)),
        liveClockProvider.overrideWithValue(() => now),
        liveModeLineProvider.overrideWithValue(line),
        liveAlertsProvider.overrideWithValue(
            kind == _Kind.alerts ? _alerts : const <LiveAlert>[]),
        liveAlertProvider
            .overrideWithValue(kind == _Kind.alerts ? _alerts.first : null),
        liveReadingProvider.overrideWithValue(reading),
        recentReadingsProvider.overrideWithValue([reading]),
        nodesHeardProvider.overrideWith((ref) => Stream.value(survey
            ? (kind == _Kind.surveyTwo
                ? const NodesHeard(total: 17, direct: 5, relayOnly: 2)
                : const NodesHeard(total: 4, direct: 2))
            : null)),
        secondNodeStatusProvider.overrideWithValue(secondRadio == null
            ? SecondNodeStatus.none
            : SecondNodeStatus(
                radio: secondRadio,
                state: RadioConnectionState.reconnecting,
                session: second,
                name: 'Heltec 9C')),
        airtimeDutyProvider.overrideWith((ref) => Stream.value(0.012)),
        radioChannelStatsProvider.overrideWith((ref) => Stream.value(
            RadioChannelStats(
                airUtilTxPercent: 1.4,
                channelUtilizationPercent: kind == _Kind.alerts ? 31 : 8,
                measuredAt: DateTime.now()))),
        probeModeProvider
            .overrideWithValue(kind == _Kind.twoWay ? ProbeMode.hop : null),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: panelWidth,
                height: height,
                child: ColoredBox(
                  color: theme.scaffoldBackgroundColor,
                  child: docked
                      ? Material(
                          type: MaterialType.transparency,
                          child:
                              LiveDetailsContent(onClose: () {}, focus: focus))
                      : LiveDetailsContent(focus: focus),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    expect(tester.takeException(), isNull, reason: '$name threw');
    if (focus != null) {
      // Opened at the section: scrolled so it is on screen, near the top.
      await tester.pumpAndSettle();
      final target = focus == LiveDetailsFocus.nodes
          ? find.byKey(const ValueKey('details-nodes'))
          : find.byKey(const ValueKey('details-signal'));
      final scroll = tester
          .state<ScrollableState>(find.descendant(
              of: find.byKey(const ValueKey('live-details')),
              matching: find.byType(Scrollable)))
          .position;
      expect(scroll.pixels, greaterThan(0), reason: '$name scrolled');
      final top = tester.getTopLeft(target).dy;
      expect(top, inInclusiveRange(0, height / 3), reason: '$name at top');
      if (focus == LiveDetailsFocus.signal) {
        // Opened for this visit, not remembered.
        expect(find.byType(SignalChartsPanel), findsOneWidget);
        expect(prefs.getBool(signalSectionPrefKey), isNull);
      }
    }

    // Each fact has one home: no last-signal LCD, no lamps row.
    expect(find.byKey(const ValueKey('recording-lcd')), findsNothing);
    expect(find.byKey(const ValueKey('network-recording-lcd')), findsNothing);
    expect(find.byKey(const ValueKey('recording-lamps')), findsNothing);
    expect(find.textContaining('dB margin'), findsNothing);
    expect(find.byKey(const ValueKey('end-session')), findsOneWidget);
    expect(find.byKey(const ValueKey('details-air')), findsOneWidget);
    expect(find.byKey(const ValueKey('details-nodes')), findsOneWidget);
    expect(find.text(line.titleText), findsOneWidget);
    switch (kind) {
      case _Kind.link || _Kind.twoWay || _Kind.alerts || _Kind.meshCore:
        expect(
            find.byKey(const ValueKey('session-stats-grid')), findsOneWidget);
        expect(find.byKey(const ValueKey('details-signal')), findsOneWidget);
        expect(find.byKey(const ValueKey('details-node-base')), findsOneWidget);
        expect(find.byKey(const ValueKey('stat-elapsed')), findsNothing);
      case _Kind.survey || _Kind.surveyTwo:
        expect(find.byKey(const ValueKey('network-recording')), findsOneWidget);
        expect(find.byKey(const ValueKey('details-signal')), findsNothing);
    }
    if (kind == _Kind.surveyTwo) {
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('network-recording-heard')),
              matching: find.text('5 direct · 2 relay only')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('details-node-second')), findsOneWidget);
      expect(find.text('Link lost, reconnecting…'), findsOneWidget);
    }
    if (kind == _Kind.twoWay) {
      expect(find.byKey(const ValueKey('stat-asymmetry')), findsOneWidget);
    }
    // The alerts live in the Live screen's slot (its "+N more" list), never
    // in a second copy here; nor do the statuses that became alerts.
    expect(find.byKey(const ValueKey('details-alerts')), findsNothing);
    expect(find.text('Another node'), findsNothing);
    expect(find.textContaining('paused'), findsNothing);
    expect(find.byKey(const ValueKey('beacon-absent')), findsNothing);

    if (dir != null) {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory(dir).createSync(recursive: true);
        File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  for (final kind in _Kind.values) {
    for (final dark in [true, false]) {
      testWidgets(
          '${kind.name} phone ${dark ? 'dark' : 'light'}',
          (tester) =>
              run(tester, kind, size: const Size(390, 844), dark: dark));
    }
    testWidgets(
        '${kind.name} 320 at 1.3',
        (tester) => run(tester, kind,
            size: const Size(320, 640), dark: true, scale: 1.3));
    testWidgets(
        '${kind.name} iPad docked',
        (tester) => run(tester, kind,
            size: const Size(1024, 768), dark: false, docked: true));
  }

  // The second node's entry on the mode line opens the details at the
  // Nodes section; the demo's `charts` screen at Signal, opened.
  testWidgets(
      'opened at the nodes',
      (tester) => run(tester, _Kind.surveyTwo,
          size: const Size(390, 844),
          dark: true,
          height: 700,
          focus: LiveDetailsFocus.nodes));
  testWidgets(
      'opened at the signal charts',
      (tester) => run(tester, _Kind.link,
          size: const Size(390, 844),
          dark: true,
          height: 700,
          focus: LiveDetailsFocus.signal));
}
