// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Live tab's front-panel chrome in realistic states, Night and Bright,
// at phone, 320 px (text 1.3) and iPad sizes: the whole Live map on the
// demo data (Link test and Survey), and a board of every overlay part
// (node strip states, signal LCD, base status, notes, scan dialog,
// connect procedure and failure, node sheet, tab bar). Fails on any
// exception or overflow. PANEL_RENDER_DIR=<dir> writes each as a PNG.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/ble/radio_scanner.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/demo/demo_mesh_screens.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/demo/demo_seeder.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_node.dart';
import 'package:mesh_analyzer/services/base_logger_providers.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/ui/demo_mesh_navigator.dart';
import 'package:mesh_analyzer/ui/layout/app_nav_shell.dart';
import 'package:mesh_analyzer/ui/live/live.dart';
import 'package:mesh_analyzer/ui/panel/panel.dart';
import 'package:mesh_analyzer/ui/screens/map_screen.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/ui/widgets/connect_failure.dart';
import 'package:mesh_analyzer/ui/widgets/connect_progress_view.dart';
import 'package:mesh_analyzer/ui/widgets/connection_banner.dart';
import 'package:mesh_analyzer/ui/widgets/signal_legend.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_mesh_radio.dart';
import '../../fakes/fake_radio_scanner.dart';

const _phone = Size(390, 844);
const _narrow = Size(320, 640);
const _ipad = Size(1024, 1366);

final _dir = Platform.environment['PANEL_RENDER_DIR'];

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

Future<void> _setWindow(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester, [int rounds = 10]) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _png(WidgetTester tester, GlobalKey key, String name) async {
  final dir = _dir;
  if (dir == null || dir.isEmpty) return;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _app(
        {required bool dark,
        required double scale,
        required Widget home,
        GlobalKey? key}) =>
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: c!,
        ),
        home: home,
      ),
    );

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

/// The Live tab on the demo's seeded data, inside the tab shell.
Future<void> _pumpLive(WidgetTester tester,
    {required String screen,
    required bool dark,
    required double scale,
    required Size size,
    required String name,
    bool twoMeshes = false}) async {
  await _setWindow(tester, size);
  _mockPlatform(tester);
  PackageInfo.setMockInitialValues(
      appName: 'Meshurement',
      packageName: 'x',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '');
  SharedPreferences.setMockInitialValues(
      {AppConstants.prefMapTilesEnabled: false});
  final prefs = await SharedPreferences.getInstance();
  DemoMode.screen = screen;
  DemoMode.site = 'cove';
  DemoMeshScreens.ids = null;
  addTearDown(() {
    DemoMode.screen = 'map';
    DemoMeshScreens.ids = null;
  });
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    sharedPreferencesProvider.overrideWithValue(prefs),
    // No 5 s alert ticker left running after the test.
    liveTickProvider.overrideWith((ref) => Stream.value(DateTime.now())),
    // A second node recording the other mesh (the demo has none): the
    // mode line, the node count and the details read it from here.
    if (twoMeshes)
      secondNodeStatusProvider.overrideWith((ref) {
        final second = ref.watch(_secondSession);
        return second == null
            ? SecondNodeStatus.none
            : SecondNodeStatus(
                radio: FakeMeshRadio(protocol: RadioProtocol.meshcore),
                state: RadioConnectionState.ready,
                session: second,
                name: 'Heltec 9C');
      }),
  ]);
  await tester.runAsync(() async {
    final radio = container.read(meshRadioProvider);
    await DemoSeeder.run(
      db: db,
      radio: radio,
      sessions: container.read(sessionManagerProvider),
      monitor: container.read(outOfRangeMonitorProvider),
      gps: container.read(gpsServiceProvider),
      airtime: container.read(airtimeMeterProvider),
      channelKey: await RadioProfileService(radio, prefs).obtainChannelKey(),
    );
  });
  if (twoMeshes) {
    await tester.runAsync(() async {
      final main = container.read(sessionManagerProvider).activeSession!;
      final id = await db.createSession(
          coverageMapId: main.coverageMapId,
          mode: 'network',
          protocol: 'meshcore');
      container.read(_secondSession.notifier).state =
          await db.getSessionById(id);
    });
  }
  final key = GlobalKey();
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: _app(
      key: key,
      dark: dark,
      scale: scale,
      home: AppNavShell(
        selectedIndex: 0,
        onSelect: (_) {},
        destinations: _tabs,
        body: screen == 'map' ? const MapScreen() : _Launcher(screen),
      ),
    ),
  ));
  await _settle(tester, 12);
  await tester.pump(const Duration(seconds: 1));
  await _settle(tester, 6);
  expect(tester.takeException(), isNull, reason: '$name threw');
  await _png(tester, key, name);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
    container.dispose();
    await tester.runAsync(db.close);
  });
}

final _secondSession = StateProvider<Session?>((ref) => null);

class _Launcher extends ConsumerStatefulWidget {
  final String screen;
  const _Launcher(this.screen);

  @override
  ConsumerState<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends ConsumerState<_Launcher> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) openDemoMeshScreen(context, ref, widget.screen);
    });
  }

  @override
  Widget build(BuildContext context) => const MapScreen();
}

Session _session({bool network = false}) => Session(
      id: 1,
      coverageMapId: 1,
      name: 'Cove',
      startedAt: DateTime(2026, 11, 27, 9),
      isActive: true,
      hwAntenna: '',
      hwNodeModel: '',
      hwNotes: '',
      loraPreset: 'MEDIUM_FAST',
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

/// A strip of fake map behind an overlay part, so it is judged against
/// tiles (a muted green-grey with a road), not a plain page.
class _MapBehind extends StatelessWidget {
  const _MapBehind({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
          child: Text(label,
              style: const TextStyle(fontSize: 11, color: Color(0xFF888888))),
        ),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xFF2B3230), Color(0xFF3A3F36)]
                  : const [Color(0xFFE9EEE2), Color(0xFFF4F1E8)],
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: child,
        ),
      ],
    );
  }
}

void main() {
  setUpAll(_loadFonts);

  // ---- The whole Live tab on the demo data ----------------------------
  for (final (label, size, dark, scale) in [
    ('phone-dark', _phone, true, 1.0),
    ('phone-light', _phone, false, 1.0),
    ('narrow-dark-x1.3', _narrow, true, 1.3),
    ('narrow-light-x1.3', _narrow, false, 1.3),
    ('ipad-dark', _ipad, true, 1.0),
    ('ipad-light', _ipad, false, 1.0),
  ]) {
    testWidgets('Live map, Link test: $label', (tester) async {
      await _pumpLive(tester,
          screen: 'map',
          dark: dark,
          scale: scale,
          size: size,
          name: 'live-$label');
      expect(find.byType(MapScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('tab-live')), findsOneWidget);
      // The demo records: END and DETAILS under the living element.
      expect(find.byKey(const ValueKey('live-end-key')), findsOneWidget);
      expect(find.byKey(const ValueKey('live-details-key')), findsOneWidget);
      expect(find.byKey(const ValueKey('live-mode-line')), findsOneWidget);
      expect(find.byKey(const ValueKey('compass')), findsOneWidget);
      // The old top-right LCD is gone (SignalDisplay was deleted).
      expect(find.byKey(const ValueKey('hud-snr-rssi')), findsNothing);
    });
  }

  for (final (label, size, dark, scale) in [
    ('phone-dark', _phone, true, 1.0),
    ('phone-light', _phone, false, 1.0),
    ('narrow-dark-x1.3', _narrow, true, 1.3),
  ]) {
    testWidgets('Live map, Survey: $label', (tester) async {
      await _pumpLive(tester,
          screen: 'network-live',
          dark: dark,
          scale: scale,
          size: size,
          name: 'survey-$label');
      final line = find.byKey(const ValueKey('live-mode-line'));
      expect(line, findsOneWidget);
      expect(find.descendant(of: line, matching: find.text('SURVEY')),
          findsOneWidget);
      // A Survey never says "base" or "mobile" on the mode line.
      expect(
          find.descendant(
              of: line,
              matching: find.textContaining(
                  RegExp(r'\b(base|mobile)\b', caseSensitive: false),
                  findRichText: true)),
          findsNothing);
      // No LCD, legend box or Signal/Density row on the map.
      expect(find.byKey(const ValueKey('network-nodes-heard')), findsNothing);
      expect(find.byKey(const ValueKey('network-legend')), findsNothing);
      expect(
          find.byKey(const ValueKey('network-live-controls')), findsNothing);
    });
  }

  for (final (label, size, dark, scale) in [
    ('phone-dark', _phone, true, 1.0),
    ('narrow-light-x1.3', _narrow, false, 1.3),
    ('ipad-dark', _ipad, true, 1.0),
  ]) {
    testWidgets('Live map, two-node Survey on one map: $label',
        (tester) async {
      await _pumpLive(tester,
          screen: 'network-live',
          dark: dark,
          scale: scale,
          size: size,
          name: 'survey-two-$label',
          twoMeshes: true);
      // Both meshes on one map: no second map, no mesh choice, no pane
      // labels (decided 2026-11-27).
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byKey(const ValueKey('live-map-second')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  // ---- A board of every overlay part ----------------------------------
  late SharedPreferences prefs;
  late AppDatabase db;

  Future<Widget> scoped(List<Override> overrides, Widget child,
      {FakeMeshRadio? radio}) async {
    final r = radio ?? FakeMeshRadio(myNodeId: 10);
    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        meshRadioProvider.overrideWithValue(r),
        radioScannerProvider.overrideWithValue(FakeRadioScanner(const [])),
        bleAdapterStateProvider
            .overrideWith((ref) => Stream.value(RadioAdapterState.on)),
        airtimeDutyProvider.overrideWith((ref) => Stream.value(0.012)),
        probeModeProvider.overrideWithValue(null),
        ...overrides,
      ],
      child: child,
    );
  }

  Future<List<Widget>> boardParts() async {
    final now = DateTime.now();
    return [
      _MapBehind(
        label: 'node strip: no node',
        child: Align(
          alignment: Alignment.centerLeft,
          child: await scoped([
            meshLinkStateProvider.overrideWith(
                (ref) => Stream.value(RadioConnectionState.disconnected)),
            activeSessionProvider.overrideWith((ref) => Stream.value(null)),
          ], const ConnectionBanner(),
              radio: FakeMeshRadio(state: RadioConnectionState.disconnected)),
        ),
      ),
      _MapBehind(
        label: 'node strip: reconnecting by itself',
        child: Align(
          alignment: Alignment.centerLeft,
          child: await scoped([
            meshLinkStateProvider.overrideWith(
                (ref) => Stream.value(RadioConnectionState.reconnecting)),
            connectProgressProvider.overrideWith((ref) => Stream.value(
                ConnectProgress(
                    state: RadioConnectionState.reconnecting,
                    step: 'Waiting to retry',
                    stepStartedAt: now,
                    attempt: 2,
                    retryAt: now.add(const Duration(seconds: 9))))),
            activeSessionProvider
                .overrideWith((ref) => Stream.value(_session())),
          ], const ConnectionBanner()),
        ),
      ),
      _MapBehind(
        label: 'alert slot: warning, caution with keys, note',
        child: await scoped(
            [],
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final a in [
                  const LiveAlert(
                      level: LiveAlertLevel.red,
                      id: LiveAlertId.bluetoothLinkLost,
                      title: 'Bluetooth link lost',
                      text: 'Nothing is being recorded.',
                      actions: [LiveAlertAction.retryConnect]),
                  LiveAlert(
                      level: LiveAlertLevel.amber,
                      id: LiveAlertId.baseMovingWithYou,
                      title: 'Base moving with you',
                      text: 'Looks like the base is riding with you since '
                          '14:32. Stop the session and drop the 3 points '
                          'since then?',
                      actions: const [
                        LiveAlertAction.stopAndTrim,
                        LiveAlertAction.stopOnly,
                        LiveAlertAction.keepGoing,
                      ],
                      since: now),
                  const LiveAlert(
                      level: LiveAlertLevel.amber,
                      id: LiveAlertId.oldKey,
                      title: 'Old key',
                      text: 'The base holds an old key for this node.',
                      actions: [
                        LiveAlertAction.openNodeSetup,
                        LiveAlertAction.dismiss
                      ]),
                  const LiveAlert(
                      level: LiveAlertLevel.neutral,
                      id: LiveAlertId.quietSpell,
                      title: 'Quiet',
                      text: 'Nothing heard since 10:04. Still listening.',
                      actions: [LiveAlertAction.dismiss]),
                ]) ...[
                  LiveAlertCard(alert: a),
                  const SizedBox(height: 6),
                ],
              ],
            )),
      ),
      _MapBehind(
        label: 'legend, expanded and collapsed',
        child: await scoped(
            [],
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SignalLegend(showRelayedNote: true),
              ],
            )),
      ),
    ];
  }

  for (final (label, size, dark, scale) in [
    ('phone-dark', _phone, true, 1.0),
    ('phone-light', _phone, false, 1.0),
    ('narrow-dark-x1.3', _narrow, true, 1.3),
    ('narrow-light-x1.3', _narrow, false, 1.3),
  ]) {
    testWidgets('overlay board: $label', (tester) async {
      await _setWindow(tester, Size(size.width, 2600));
      SharedPreferences.setMockInitialValues({
        RadioRoles.mobileNodeKey: 10,
        baseNodePrefKey: 20,
        // The mismatch note: base and mobile on different presets.
        RadioRoles.basePresetKey: 'LONG_FAST',
        RadioRoles.mobilePresetKey: 'MEDIUM_FAST',
      });
      prefs = await SharedPreferences.getInstance();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      final parts = await boardParts();
      final key = GlobalKey();
      await tester.pumpWidget(_app(
        key: key,
        dark: dark,
        scale: scale,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: parts,
            ),
          ),
        ),
      ));
      await _settle(tester, 4);
      expect(tester.takeException(), isNull, reason: 'board $label threw');
      expect(
          find.byKey(const ValueKey('connect-radio-button')), findsOneWidget);
      expect(find.textContaining('RECONNECTING'), findsOneWidget);
      expect(find.text('CONNECT A NODE'), findsOneWidget);
      await _png(tester, key, 'board-$label');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }

  // ---- Scan dialog, connect procedure, failure, node sheet ------------
  for (final (label, size, dark, scale) in [
    ('phone-dark', _phone, true, 1.0),
    ('phone-light', _phone, false, 1.0),
    ('narrow-dark-x1.3', _narrow, true, 1.3),
  ]) {
    testWidgets('scan dialog: $label', (tester) async {
      await _setWindow(tester, size);
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      // Bluetooth permission granted (permission_handler's channel).
      const perms = MethodChannel('flutter.baseflow.com/permissions/methods');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          perms,
          (call) async => call.method == 'checkPermissionStatus'
              ? 1
              : call.method == 'requestPermissions'
                  ? <int, int>{}
                  : null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(perms, null));
      final key = GlobalKey();
      final scanner = FakeRadioScanner(const [
        RadioDescriptor(id: 'A', name: 'Cove Rover', scanRssi: -58),
        RadioDescriptor(
            id: 'B',
            name: 'MeshCore-ab12',
            scanRssi: -91,
            protocol: RadioProtocol.meshcore),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWithValue(db),
          meshRadioProvider.overrideWithValue(
              FakeMeshRadio(state: RadioConnectionState.disconnected)),
          radioScannerProvider.overrideWithValue(scanner),
          activeSessionProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: _app(
          key: key,
          dark: dark,
          scale: scale,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showConnectDialog(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      expect(find.text('CONNECT TO A NODE'), findsOneWidget);
      await _png(tester, key, 'scan-$label');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 16));
    });

    testWidgets('connect procedure, failure, node sheet: $label',
        (tester) async {
      await _setWindow(tester, Size(size.width, 1900));
      SharedPreferences.setMockInitialValues({RadioRoles.mobileNodeKey: 10});
      prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final failure = connectFailure(
          StateError('FlutterBluePlusException | discoverServices | '
              'fbp-code: 6 | Device is disconnected'),
          const RadioDescriptor(id: 'A', name: 'Heltec', scanRssi: -60));
      final key = GlobalKey();
      final radio = FakeMeshRadio(
          myNodeId: 0x0a1b2c3d, currentPreset: MeshtasticPresets.mediumFast)
        ..displayName = 'Cove Rover';
      Widget panel(Widget child) => Padding(
            padding: const EdgeInsets.all(12),
            child: PanelSurface(
              headerLeft: 'Connect to a node',
              headerRight: 'Bluetooth',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: panelGutter),
                child: child,
              ),
            ),
          );
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          meshRadioProvider.overrideWithValue(radio),
          connectProgressProvider.overrideWith((ref) => Stream.value(
              ConnectProgress(
                  state: RadioConnectionState.configuring,
                  step: 'Downloading node list',
                  detail: '87 of 142 nodes',
                  fraction: 0.61,
                  stepStartedAt: now.subtract(const Duration(seconds: 12))))),
          meshLinkStateProvider
              .overrideWith((ref) => Stream.value(RadioConnectionState.ready)),
          radioChannelStatsProvider.overrideWith((ref) => const Stream.empty()),
        ],
        child: _app(
          key: key,
          dark: dark,
          scale: scale,
          home: Builder(
            builder: (context) => Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    panel(const ConnectProgressView()),
                    panel(ConnectFailureView(failure)),
                    TextButton(
                      key: const ValueKey('open-sheet'),
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: PanelColors.of(context).face,
                        builder: (_) => nodeSheetForTest(),
                      ),
                      child: const Text('sheet'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('connect-failure-details')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await _png(tester, key, 'procedure-$label');
      await tester.tap(find.byKey(const ValueKey('open-sheet')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('sheet-switch-radio')), findsOneWidget);
      await _png(tester, key, 'sheet-$label');
    });
  }

  // ---- Tab bar ----------------------------------------------------------
  for (final (label, size, dark, scale) in [
    ('phone-dark', _phone, true, 1.0),
    ('phone-light', _phone, false, 1.0),
    ('narrow-light-x1.3', _narrow, false, 1.3),
    ('ipad-dark', _ipad, true, 1.0),
  ]) {
    testWidgets('tab bar: $label', (tester) async {
      await _setWindow(tester, size);
      var picked = -1;
      final key = GlobalKey();
      await tester.pumpWidget(_app(
        key: key,
        dark: dark,
        scale: scale,
        home: AppNavShell(
          selectedIndex: 1,
          onSelect: (i) => picked = i,
          destinations: _tabs,
          body: const SizedBox.expand(),
        ),
      ));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('tab-settings')));
      expect(picked, 2);
      expect(tester.getSemantics(find.byKey(const ValueKey('tab-results'))),
          isSemantics(isButton: true, isSelected: true, label: 'Results'));
      expect(tester.getSize(find.byKey(const ValueKey('tab-live'))).height,
          greaterThanOrEqualTo(48));
      await _png(tester, key, 'tabs-$label');
    });
  }
}
