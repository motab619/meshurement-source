// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The new Live screen (live view 1.1, package B) in every mode: mode line
// at the top, one alert slot, the map, the living element and its keys at
// the bottom. Pumped inside the tab shell from the shared providers
// overridden with values (as test/live/foundation/live_stubs_test.dart
// does), Night and Bright at 390 x 844, one at 320 x 640 with text 1.3,
// one iPad. Fails on any exception or overflow; measures the map's share
// of the screen. LIVE_RENDER_DIR=<dir> writes each as a PNG.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/network/network_density.dart'
    show networkDensityMinNodes;
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/ble/radio_scanner.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/heading_service.dart';
import 'package:mesh_analyzer/ui/layout/app_nav_shell.dart';
import 'package:mesh_analyzer/ui/live/live.dart';
import 'package:mesh_analyzer/ui/live/shell/live_bottom_dock.dart';
import 'package:mesh_analyzer/ui/screens/map_screen.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_location_backend.dart';
import '../../fakes/fake_mesh_radio.dart';
import '../../fakes/fake_radio_scanner.dart';

const _phone = Size(390, 844);
const _narrow = Size(320, 640);
const _ipad = Size(1024, 1366);

final String? _dir = Platform.environment['LIVE_RENDER_DIR'];

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var any = false;
  for (final p in paths) {
    final f = File(p);
    if (!f.existsSync()) continue;
    any = true;
    loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  if (any) await loader.load();
}

Future<void> _loadFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/develop/flutter';
  final material = '$flutterRoot/bin/cache/artifacts/material_fonts';
  await _font('B612', [
    'assets/fonts/B612-Regular.ttf',
    'assets/fonts/B612-Bold.ttf',
  ]);
  await _font('B612Mono', [
    'assets/fonts/B612Mono-Regular.ttf',
    'assets/fonts/B612Mono-Bold.ttf',
  ]);
  await _font(
      'Roboto', ['$material/Roboto-Regular.ttf', '$material/Roboto-Bold.ttf']);
  await _font('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
}

const _mockChannels = [
  'plugins.flutter.io/path_provider',
  'dev.fluttercommunity.plus/wakelock_plus',
  'flutter.baseflow.com/geolocator',
  'mesh_analyzer/app',
  'mesh_analyzer/live_activity',
];

void _mockPlatform(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  for (final c in _mockChannels) {
    messenger.setMockMethodCallHandler(MethodChannel(c), (call) async {
      if (call.method.startsWith('get') && call.method.contains('Directory')) {
        return Directory.systemTemp.path;
      }
      return null;
    });
  }
  addTearDown(() {
    for (final c in _mockChannels) {
      messenger.setMockMethodCallHandler(MethodChannel(c), null);
    }
  });
}

const _tabs = [
  AppNavDestination(
      icon: Icons.radar_outlined, selectedIcon: Icons.radar, label: 'Live'),
  AppNavDestination(
      icon: Icons.layers_outlined,
      selectedIcon: Icons.layers,
      label: 'Results'),
  AppNavDestination(
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      label: 'Settings'),
];

final _now = DateTime(2026, 11, 27, 10, 12, 40);

Session _session({required bool network}) => Session(
      id: 1,
      coverageMapId: 1,
      name: 'Cove',
      startedAt: _now.subtract(const Duration(minutes: 12, seconds: 40)),
      isActive: true,
      hwAntenna: '',
      hwNodeModel: '',
      hwNotes: '',
      loraPreset: network ? 'LONG_FAST' : 'MEDIUM_FAST',
      protocol: 'meshtastic',
      pingIntervalSec: 30,
      packetAirtimeMs: 300,
      beaconKind: 'telemetry',
      beaconIntervalSec: 60,
      rangeTestActive: false,
      packetCount: 0,
      mode: network ? 'network' : 'base',
      recordedWithPro: false,
    );

LiveNodeLine _main(StartMode mode, {RadioConnectionState? link}) =>
    LiveNodeLine(
      slot: LiveNodeSlot.main,
      protocol: RadioProtocol.meshtastic,
      rangeSetting: mode == StartMode.survey ? 'Long Fast' : 'Medium Fast',
      channelName: mode == StartMode.survey ? 'LongFast' : 'MeshTest',
      onPublicChannel: mode == StartMode.survey,
      frequencyMHz: 906.875,
      identity: 'Cove Rover',
      nodeNum: 0x0a1b2c3d,
      link: link ?? RadioConnectionState.ready,
    );

const _second = LiveNodeLine(
  slot: LiveNodeSlot.second,
  protocol: RadioProtocol.meshcore,
  rangeSetting: 'USA',
  channelName: 'Public',
  onPublicChannel: true,
  frequencyMHz: 910.525,
  identity: 'Heltec 9C',
  nodeNum: 0x9c00aa00,
  link: RadioConnectionState.ready,
);

/// One state of the Live screen.
class _State {
  const _State(
    this.name, {
    required this.mode,
    this.recording = false,
    this.twoNodes = false,
    this.connected = true,
    this.alerts = const [],
  });

  final String name;
  final StartMode mode;
  final bool recording;
  final bool twoNodes;
  final bool connected;
  final List<LiveAlert> alerts;
}

const _red = LiveAlert(
  level: LiveAlertLevel.red,
  id: LiveAlertId.bluetoothLinkLost,
  title: 'Bluetooth link lost',
  text: 'Nothing is being recorded. Reconnecting to your node over '
      'Bluetooth.',
);
final _amber = LiveAlert(
  level: LiveAlertLevel.amber,
  id: LiveAlertId.baseMovingWithYou,
  title: 'Base moving with you',
  text: 'Looks like the base is riding with you since 10:02. Stop the '
      'session and drop the 14 points since then?',
  actions: const [
    LiveAlertAction.stopAndTrim,
    LiveAlertAction.stopOnly,
    LiveAlertAction.keepGoing,
  ],
  since: _now.subtract(const Duration(minutes: 10)),
);
final _neutral = LiveAlert(
  level: LiveAlertLevel.neutral,
  id: LiveAlertId.quietSpell,
  title: 'Quiet',
  text: 'Nothing heard since 10:04. Still listening.',
  actions: const [LiveAlertAction.dismiss],
  since: _now.subtract(const Duration(minutes: 8)),
);
const _settings = LiveAlert(
  level: LiveAlertLevel.amber,
  id: LiveAlertId.settingsDiffer,
  title: 'Settings differ',
  text: "Radio settings don't match: Base is on Long Fast, mobile on "
      "Medium Fast. They can't hear each other.",
  actions: [LiveAlertAction.openNodeSetup],
);

final _states = [
  const _State('idle-link', mode: StartMode.linkTest),
  const _State('idle-survey', mode: StartMode.survey),
  const _State('rec-link', mode: StartMode.linkTest, recording: true),
  const _State('rec-survey', mode: StartMode.survey, recording: true),
  const _State('rec-survey-two',
      mode: StartMode.survey, recording: true, twoNodes: true),
  const _State('alert-red',
      mode: StartMode.linkTest, recording: true, alerts: [_red, _settings]),
  _State('alert-amber',
      mode: StartMode.linkTest, recording: true, alerts: [_amber]),
  _State('alert-note',
      mode: StartMode.survey, recording: true, alerts: [_neutral]),
  const _State('disconnected', mode: StartMode.linkTest, connected: false),
];

LiveReading _reading(StartMode mode) => mode == StartMode.survey
    ? LiveReading(
        time: _now.subtract(const Duration(seconds: 40)),
        protocol: RadioProtocol.meshtastic,
        nodeNum: 0xa385,
        nodeLabel: 'Cedar Roof Node',
        hops: 1,
        snr: -2,
        rssi: -120,
        marginDb: 15.5,
        firstThisSession: true,
      )
    : LiveReading(
        time: _now.subtract(const Duration(seconds: 8)),
        protocol: RadioProtocol.meshtastic,
        nodeNum: 20,
        nodeLabel: 'MeshTest Base',
        fromBase: true,
        hops: 0,
        snr: 4.5,
        rssi: -104,
        marginDb: 14.2,
        kind: LiveReadingKind.pingReply,
      );

/// Pump the Live tab in [s]; returns the screen rect of the visible map
/// window (between the mode line / alert and the dock).
Future<Rect> _pump(WidgetTester tester, _State s,
    {required Size size,
    required bool dark,
    double scale = 1,
    String? png}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = size * 3;
  // A notched phone: status bar and home indicator.
  tester.view.padding = size.width < 600
      ? const FakeViewPadding(top: 47 * 3, bottom: 34 * 3)
      : const FakeViewPadding(top: 24 * 3, bottom: 20 * 3);
  addTearDown(tester.view.reset);
  _mockPlatform(tester);
  SharedPreferences.setMockInitialValues({
    AppConstants.prefMapTilesEnabled: false,
    'session_start_mode_v1': s.mode.name,
  });
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final radio = FakeMeshRadio(
      myNodeId: 0x0a1b2c3d,
      currentPreset: MeshtasticPresets.mediumFast,
      state: s.connected
          ? RadioConnectionState.ready
          : RadioConnectionState.disconnected)
    ..displayName = 'Cove Rover';
  final line = LiveModeLineData(
    recording: s.recording,
    startedAt: s.recording ? _session(network: false).startedAt : null,
    mode: s.mode,
    nodes: [
      if (s.connected) _main(s.mode),
      if (s.twoNodes) _second,
    ],
  );
  final reading = s.connected ? _reading(s.mode) : null;
  final session =
      s.recording ? _session(network: s.mode == StartMode.survey) : null;
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    sharedPreferencesProvider.overrideWithValue(prefs),
    meshRadioProvider.overrideWithValue(radio),
    radioScannerProvider.overrideWithValue(FakeRadioScanner(const [])),
    bleAdapterStateProvider
        .overrideWith((ref) => Stream.value(RadioAdapterState.on)),
    gpsServiceProvider
        .overrideWithValue(GpsService(backend: FakeLocationBackend())),
    gpsStatusProvider.overrideWith(
        (ref) => Stream.value(const GpsState(GpsStatus.fix, accuracy: 5))),
    headingSourceProvider.overrideWithValue(const NoHeadingSource()),
    meshLinkStateProvider.overrideWith((ref) => Stream.value(s.connected
        ? RadioConnectionState.ready
        : RadioConnectionState.disconnected)),
    activeSessionProvider.overrideWith((ref) => Stream.value(session)),
    liveClockProvider.overrideWithValue(() => _now),
    liveTickProvider.overrideWith((ref) => Stream.value(_now)),
    liveModeLineProvider.overrideWithValue(line),
    liveAlertProvider.overrideWithValue(s.alerts.firstOrNull),
    liveAlertsProvider.overrideWithValue(s.alerts),
    liveReadingProvider.overrideWithValue(reading),
    recentReadingsProvider.overrideWithValue([if (reading != null) reading]),
    nodesHeardProvider.overrideWith((ref) => Stream.value(
        s.recording && s.mode == StartMode.survey
            ? NodesHeard(total: s.twoNodes ? 17 : 9, direct: s.twoNodes ? 5 : 3)
            : null)),
    secondNodeStatusProvider.overrideWithValue(SecondNodeStatus.none),
  ]);
  addTearDown(() async {
    container.dispose();
    await tester.runAsync(db.close);
  });
  final key = GlobalKey();
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: c!,
        ),
        home: AppNavShell(
          selectedIndex: 0,
          onSelect: (_) {},
          destinations: _tabs,
          body: const MapScreen(),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(tester.takeException(), isNull, reason: '${s.name} threw');
  final dir = _dir;
  if (png != null && dir != null && dir.isNotEmpty) {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(dir).createSync(recursive: true);
      File('$dir/$png.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }
  return tester.getRect(find.byKey(const ValueKey('live-map-window')));
}

Future<void> _unpump(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(_loadFonts);

  // Two-node fixtures: let density show (the app needs 3 in a square).
  setUp(() => networkDensityMinNodes = 1);
  tearDown(() => networkDensityMinNodes = 3);

  for (final s in _states) {
    for (final dark in [true, false]) {
      final look = dark ? 'dark' : 'light';
      testWidgets('${s.name}: phone $look', (tester) async {
        final window = await _pump(tester, s,
            size: _phone, dark: dark, png: '${s.name}-phone-$look');
        final line = find.byKey(const ValueKey('live-mode-line'));
        expect(line, findsOneWidget);
        expect(find.byKey(const ValueKey('live-bottom-dock')), findsOneWidget);
        // One map, never the side by side pair.
        expect(find.byKey(const ValueKey('live-map-second')), findsNothing);
        // Mode word, always.
        expect(
            find.descendant(
                of: line,
                matching: find
                    .text(s.mode == StartMode.survey ? 'SURVEY' : 'LINK TEST')),
            findsOneWidget);
        if (s.connected) {
          // What it is tuned to, with no tap.
          expect(
              find.descendant(
                  of: line,
                  matching: find.text(s.mode == StartMode.survey
                      ? 'Long Fast'
                      : 'Medium Fast')),
              findsOneWidget);
        } else {
          expect(find.byKey(const ValueKey('connect-radio-button')),
              findsOneWidget);
        }
        if (s.twoNodes) {
          expect(
              find.byKey(const ValueKey('live-node-second')), findsOneWidget);
          expect(find.text('USA'), findsOneWidget);
          // A Survey never names a role.
          expect(find.textContaining('MOBILE'), findsNothing);
        }
        // Keys: START TEST idle; END and DETAILS while recording.
        expect(find.byKey(const ValueKey('session-key')),
            s.recording ? findsNothing : findsOneWidget);
        expect(find.byKey(const ValueKey('live-end-key')),
            s.recording ? findsOneWidget : findsNothing);
        expect(find.byKey(const ValueKey('live-details-key')),
            s.recording ? findsOneWidget : findsNothing);
        for (final k in ['session-key', 'live-end-key', 'live-details-key']) {
          final f = find.byKey(ValueKey(k));
          if (f.evaluate().isEmpty) continue;
          expect(tester.getSize(f).height, greaterThanOrEqualTo(56));
        }
        // The living element of the mode.
        expect(find.byType(LinkMeter),
            s.mode == StartMode.linkTest ? findsOneWidget : findsNothing);
        expect(find.byType(SurveyLastHeard),
            s.mode == StartMode.survey ? findsOneWidget : findsNothing);
        // The alert slot: nothing when all is well, else one card.
        if (s.alerts.isEmpty) {
          expect(find.byType(LiveAlertCard), findsNothing);
        } else {
          expect(find.byType(LiveAlertCard), findsOneWidget);
          expect(find.byKey(ValueKey('live-alert-${s.alerts.first.id.name}')),
              findsOneWidget);
          expect(find.byKey(const ValueKey('live-alert-more')),
              s.alerts.length > 1 ? findsOneWidget : findsNothing);
        }
        // Gone from the map: the LCD, charts, mesh choice, pane labels,
        // Signal/Density row, legend box.
        for (final k in [
          'network-nodes-heard',
          'charts',
          'live-mesh-choice',
          'network-live-controls',
          'network-legend',
          'base-status',
          'setup-mismatch-banner',
          'ride-along-banner',
        ]) {
          expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
        }
        if (s.recording && s.alerts.isEmpty) {
          final share =
              window.width * window.height / (_phone.width * _phone.height);
          final host =
              tester.getSize(find.byKey(const ValueKey('live-element-host')));
          // ignore: avoid_print
          print('map share ${s.name}: ${(share * 100).toStringAsFixed(1)} % '
              'of 390 x 844 (map window ${window.width.round()} x '
              '${window.height.round()}, living element '
              '${host.height.toStringAsFixed(1)} pt)');
          // The element keeps its reserved height: no jump.
          expect(host.height, closeTo(livingElementReserve(s.mode), 0.5));
          // Design target 55 %; with the living elements' own heights
          // (C) and the keys row under them this layout gives 50.5 % in a
          // Link test and 52.7 % in a Survey (one or two nodes). Guard
          // against losing more.
          expect(share, greaterThanOrEqualTo(0.50));
        }
        await _unpump(tester);
      });
    }
  }

  for (final s in [_states[2], _states[4], _states[5], _states[8]]) {
    testWidgets('${s.name}: 320 at text 1.3', (tester) async {
      await _pump(tester, s,
          size: _narrow, dark: true, scale: 1.3, png: '${s.name}-narrow-x1.3');
      // Everything fits: the tuning is still on screen.
      if (s.connected) {
        expect(
            find.text('Medium Fast').evaluate().isNotEmpty ||
                find.text('Long Fast').evaluate().isNotEmpty,
            isTrue);
      }
      await _unpump(tester);
    });
  }

  for (final s in [_states[2], _states[4]]) {
    testWidgets('${s.name}: iPad', (tester) async {
      await _pump(tester, s, size: _ipad, dark: true, png: '${s.name}-ipad');
      await _unpump(tester);
    });
  }

  testWidgets('+N opens the list of every alert', (tester) async {
    await _pump(tester, _states[5], size: _phone, dark: true);
    await tester.tap(find.byKey(const ValueKey('live-alert-more')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('live-alert-list')), findsOneWidget);
    expect(find.byKey(const ValueKey('live-alert-settingsDiffer')),
        findsOneWidget);
    expect(
        find.byKey(const ValueKey('live-alert-openNodeSetup')), findsOneWidget);
    await _unpump(tester);
  });

  testWidgets('the layers key opens map style and the key; density only where it matters',
      (tester) async {
    await _pump(tester, _states[3], size: _phone, dark: false);
    await tester.tap(find.byKey(const ValueKey('live-layers')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('live-layers-sheet')), findsOneWidget);
    // Nothing heard yet: no square holds any node, so no density choice.
    expect(find.byKey(const ValueKey('network-density-toggle')), findsNothing);
    expect(find.byKey(const ValueKey('network-legend')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _unpump(tester);
  });

  testWidgets('a node entry opens the node sheet', (tester) async {
    await _pump(tester, _states[0], size: _phone, dark: true);
    await tester.tap(find.byKey(const ValueKey('node-pill')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('sheet-switch-radio')), findsOneWidget);
    expect(find.byKey(const ValueKey('sheet-disconnect')), findsOneWidget);
    await _unpump(tester);
  });
}
