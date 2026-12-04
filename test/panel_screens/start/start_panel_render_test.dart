// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The session panel as a front panel: the start flow (mode panel + Survey
// or Link test procedure) and the recording instrument, at phone size in
// dark and light, at 320 px with text 1.3, and at iPad width. Fails on any
// exception or overflow. With PANEL_RENDER_DIR=<dir> it writes PNGs:
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel_screens/start/

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/models/processed_signal_event.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_node.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/live/live_alert.dart'
    show liveTickProvider;
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/ui/panel/panel.dart';
import 'package:mesh_analyzer/ui/panel_screens/start/start_kit.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/services/range_test_detector.dart';
import 'package:mesh_analyzer/ui/widgets/range_test_dialog.dart';
import 'package:mesh_analyzer/ui/widgets/session_panel.dart';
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

/// One panel state to pump.
class _Case {
  const _Case(
    this.name, {
    this.mode = StartMode.linkTest,
    this.connected = true,
    this.channel = 'MeshTest',
    this.publicChannel = false,
    this.recording,
    this.gps = const GpsState(GpsStatus.fix, accuracy: 5),
  });
  final String name;
  final StartMode mode;
  final bool connected;
  final String channel;
  final bool publicChannel;

  /// null = idle; else the session's mode.
  final String? recording;
  final GpsState gps;
}

const _cases = [
  _Case('link-idle'),
  _Case('link-public',
      publicChannel: true, channel: '', gps: GpsState(GpsStatus.searching)),
  _Case('link-off', connected: false, gps: GpsState(GpsStatus.denied)),
  _Case('survey-meshtest', mode: StartMode.survey),
  _Case('survey-ready',
      mode: StartMode.survey, channel: '', publicChannel: true),
  _Case('rec-link', recording: SessionMode.base),
  _Case('rec-survey',
      recording: SessionMode.network, channel: '', publicChannel: true),
];

void main() {
  final dir = Platform.environment['PANEL_RENDER_DIR'];

  setUpAll(() async {
    await _font('B612', [
      'B612-Regular.ttf',
      'B612-Italic.ttf',
      'B612-Bold.ttf',
      'B612-BoldItalic.ttf',
    ]);
    await _font('B612Mono', ['B612Mono-Regular.ttf', 'B612Mono-Bold.ttf']);
    // Icons in the PNGs (chevrons, close), when the SDK's copy is there.
    final root = Platform.environment['FLUTTER_ROOT'];
    final icons = File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (root != null && icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
      await loader.load();
    }
  });

  Future<void> run(WidgetTester tester, _Case c,
      {required Size size, required bool dark, double scale = 1}) async {
    final name =
        '${c.name}-${size.width.round()}-${dark ? 'dark' : 'light'}-x$scale';
    // Tall enough for the whole panel in one picture.
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = Size(size.width, 2000) * 2;
    addTearDown(tester.view.reset);

    late SharedPreferences prefs;
    late AppDatabase db;
    Session? session;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({
        AppConstants.prefMapTilesEnabled: false,
        baseNodePrefKey: 0xa385,
        RadioRoles.mobileNodeKey: 0x1234abcd,
        startModePrefKey: c.mode == StartMode.survey ? 'survey' : 'linkTest',
      });
      prefs = await SharedPreferences.getInstance();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      final base = await db.upsertNode(
          nodeId: 0xa385, longName: 'MeshTest Base', hwModel: 'HELTEC_V3');
      final map = await db.createCoverageMap(name: 'Cove', baseNodeId: base);
      if (c.recording != null) {
        final net = c.recording == SessionMode.network;
        final m = net
            ? await db.createCoverageMap(name: 'Valley', kind: MapKind.network)
            : map;
        final id = await db.createSession(
          coverageMapId: m,
          name: net ? 'Valley loop' : 'Walk to the park',
          baseNodeId: net ? null : base,
          mode: c.recording!,
          channelName: net ? '' : null,
          loraPreset: 'LONG_FAST',
          pingIntervalSec: net ? 0 : 30,
        );
        session = await db.getSessionById(id);
      }
    });
    addTearDown(() => tester.runAsync(db.close));

    final radio = FakeMeshRadio(
        myNodeId: 0x1234abcd, currentPreset: MeshtasticPresets.longFast)
      ..primaryChannelName = c.channel
      ..onPublicChannel = c.publicChannel
      ..displayName = 'MeshTest Mobile'
      ..radioSettings = const RadioSettings(
          region: 'US', frequencySlot: 20, frequencyMHz: 906.875);
    if (c.connected) {
      await tester.runAsync(
          () => radio.connect(const RadioDescriptor(id: 'A', name: 'Pocket')));
    }

    final theme = dark ? AppTheme.dark() : AppTheme.light();
    final key = GlobalKey();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        radioBackupServiceProvider.overrideWithValue(RadioBackupService(
            directory: Directory.systemTemp.createTempSync('start_backups'))),
        activeSessionProvider.overrideWith((ref) => Stream.value(session)),
        meshLinkStateProvider.overrideWith((ref) => Stream.value(c.connected
            ? RadioConnectionState.ready
            : RadioConnectionState.disconnected)),
        gpsStatusProvider.overrideWith((ref) => Stream.value(c.gps)),
        isProProvider.overrideWith((ref) => Stream.value(false)),
        // The live tick's periodic timer would outlive the test.
        liveTickProvider
            .overrideWith((ref) => Stream.value(DateTime(2026, 11, 27))),
        liveSignalProvider.overrideWith((ref) => Stream.value(
            ProcessedSignalEvent(
                timestamp: DateTime(2026, 11, 27),
                sourceNodeId: 0xa385,
                rxSnr: 3.5,
                rxRssi: -104,
                packetType: 'telemetry',
                direction: 'rx'))),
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
            alignment: Alignment.topCenter,
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: size.width,
                height: 2000,
                child: ColoredBox(
                  color: theme.scaffoldBackgroundColor,
                  // Docked: no bottom sheet, the whole list laid out.
                  child: SessionPanel(onClose: () {}),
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
    if (c.recording == null) {
      expect(find.byType(RecKey), findsWidgets, reason: name);
    } else {
      expect(find.byKey(const ValueKey('end-session')), findsOneWidget);
    }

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
    // No node: a Connect a node key under the display (Andy 2026-11-30).
    expect(find.byKey(const ValueKey('start-connect-node')),
        c.connected ? findsNothing : findsOneWidget);
    // The Ready block offers what is set up.
    final quick = find.byKey(const ValueKey('start-quick'));
    if (c.name == 'link-idle' || c.name == 'survey-meshtest') {
      expect(quick, findsOneWidget);
      expect(tester.widget<RecKey>(quick).onPressed, isNotNull);
      expect(find.byKey(const ValueKey('start-add-relay')), findsOneWidget);
    } else {
      expect(quick, findsNothing);
    }
    if (c.name == 'link-public') {
      expect(find.byKey(const ValueKey('start-ready-survey')), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  for (final c in _cases) {
    for (final dark in [true, false]) {
      testWidgets('${c.name} phone ${dark ? 'dark' : 'light'}',
          (tester) => run(tester, c, size: const Size(390, 844), dark: dark));
    }
    testWidgets(
        '${c.name} 320 at 1.3',
        (tester) =>
            run(tester, c, size: const Size(320, 640), dark: true, scale: 1.3));
  }
  for (final name in ['link-idle', 'rec-link', 'survey-ready']) {
    testWidgets(
        '$name iPad',
        (tester) => run(tester, _cases.firstWhere((c) => c.name == name),
            size: const Size(600, 1000), dark: false));
  }

  test('suggestStart: what the node can do now', () {
    StartSuggestion s(
            {bool connected = true,
            bool public = false,
            bool base = true,
            bool onBase = false}) =>
        suggestStart(
            connected: connected,
            onPublicChannel: public,
            baseKnown: base,
            onBase: onBase);
    expect(s(connected: false), StartSuggestion.connect);
    expect(s(), StartSuggestion.linkTest);
    expect(s(public: true), StartSuggestion.survey);
    expect(s(public: true, base: false), StartSuggestion.survey);
    expect(s(base: false), StartSuggestion.setUpNodes);
    expect(s(onBase: true), StartSuggestion.onBase);
  });

  test('initialStartMode: the remembered mode wins, else the suggestion',
      () async {
    SharedPreferences.setMockInitialValues({});
    var prefs = await SharedPreferences.getInstance();
    expect(initialStartMode(prefs, StartSuggestion.survey), StartMode.survey);
    expect(
        initialStartMode(prefs, StartSuggestion.linkTest), StartMode.linkTest);
    expect(
        initialStartMode(prefs, StartSuggestion.connect), StartMode.linkTest);
    SharedPreferences.setMockInitialValues({startModePrefKey: 'linkTest'});
    prefs = await SharedPreferences.getInstance();
    expect(initialStartMode(prefs, StartSuggestion.survey), StartMode.linkTest);
  });

  testWidgets('mode keys switch the procedure and remember the choice',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 2000);
    addTearDown(tester.view.reset);
    late SharedPreferences prefs;
    late AppDatabase db;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });
    addTearDown(() => tester.runAsync(db.close));
    final radio =
        FakeMeshRadio(myNodeId: 1, currentPreset: MeshtasticPresets.longFast);
    await tester.runAsync(
        () => radio.connect(const RadioDescriptor(id: 'A', name: 'Pocket')));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        radioBackupServiceProvider.overrideWithValue(RadioBackupService(
            directory: Directory.systemTemp.createTempSync('start_backups'))),
        activeSessionProvider.overrideWith((ref) => Stream.value(null)),
        meshLinkStateProvider
            .overrideWith((ref) => Stream.value(RadioConnectionState.ready)),
      ],
      child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(body: SessionPanel(onClose: () {}))),
    ));
    await tester.pump();
    // Nothing stored: Link test, as before the modes had keys.
    expect(find.byKey(const ValueKey('link-test-procedure')), findsOneWidget);
    // No base node known: the Ready block points at Node Setup, no REC.
    expect(find.byKey(const ValueKey('start-ready-setup')), findsOneWidget);
    expect(find.byKey(const ValueKey('start-quick')), findsNothing);
    expect(find.text('START A TEST'), findsOneWidget);
    expect(find.byKey(const ValueKey('network-start-form')), findsNothing);
    // No base yet: REC is off and says which step.
    expect(
        tester
            .widget<RecKey>(find.byKey(const ValueKey('start-session')))
            .onPressed,
        isNull);
    expect(find.byKey(const ValueKey('start-reason')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('session-mode-survey')));
    await tester.pump();
    expect(find.byKey(const ValueKey('network-start-form')), findsOneWidget);
    expect(find.byKey(const ValueKey('link-test-procedure')), findsNothing);
    expect(readStartMode(prefs), StartMode.survey);
    // On MeshTest: step 2 is FIX and REC is off with its reason.
    expect(find.byKey(const ValueKey('network-on-meshtest')), findsOneWidget);
    expect(
        tester
            .widget<RecKey>(find.byKey(const ValueKey('network-start')))
            .onPressed,
        isNull);
    expect(find.byKey(const ValueKey('network-start-reason')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('session-mode-link')));
    await tester.pump();
    expect(readStartMode(prefs), StartMode.linkTest);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  for (final dark in [true, false]) {
    testWidgets('test beacon dialog ${dark ? 'dark' : 'light'}',
        (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(390, 844) * 2;
      addTearDown(tester.view.reset);
      bool? answer;
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: RangeTestDialog(
                prompt:
                    RangeTestPrompt(meshNodeId: 0x5a17, nodeName: 'Hilltop'),
                onResult: (v) => answer = v,
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      if (dir != null) {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/range-test-dialog-${dark ? 'dark' : 'light'}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
      await tester.tap(find.byKey(const ValueKey('range-test-ignore')));
      await tester.pump();
      expect(answer, isFalse);
    });
  }
}
