// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Pumps one demo mode screen the way the app opens it: the demo seeder
// over an in-memory database and the pretend radio, then the screen named
// by `-demoScreen`. Optionally writes the screen as a PNG
// (DEMO_RENDER_DIR=/some/dir), for looking at. Real fonts (the app's
// B612, the SDK's Roboto and Material icons) are loaded either way.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/demo/demo_mesh_screens.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/demo/demo_seeder.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_logger_providers.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/ui/demo_mesh_navigator.dart';
import 'package:mesh_analyzer/ui/live/live.dart' show liveTickProvider;
import 'package:mesh_analyzer/ui/screens/map_screen.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../layout/window_sizes.dart';

Future<void> settle(WidgetTester tester, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const _channels = [
  'plugins.flutter.io/path_provider',
  'dev.fluttercommunity.plus/wakelock_plus',
  'flutter.baseflow.com/geolocator',
  'mesh_analyzer/app',
  'mesh_analyzer/live_activity',
];

/// The demo's database, seeded for [screen], and the screen on top.
Future<AppDatabase> pumpDemoScreen(WidgetTester tester, String screen,
    {Size size = phone}) async {
  await setWindow(tester, size);
  // The app's real fonts, so overflow checks measure real text (the test
  // font's square glyphs are much wider).
  await tester.runAsync(_loadFonts);
  final messenger = tester.binding.defaultBinaryMessenger;
  for (final c in _channels) {
    messenger.setMockMethodCallHandler(MethodChannel(c), (call) async {
      if (call.method == 'getApplicationDocumentsDirectory' ||
          call.method == 'getTemporaryDirectory' ||
          call.method == 'getApplicationSupportDirectory') {
        return Directory.systemTemp.path;
      }
      return null;
    });
  }
  addTearDown(() {
    for (final c in _channels) {
      messenger.setMockMethodCallHandler(MethodChannel(c), null);
    }
  });
  PackageInfo.setMockInitialValues(
      appName: 'Meshurement',
      packageName: 'x',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '');
  // Map tiles off: no network in tests (demo mode would turn them on).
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
    // The Live screen's 5 s alert ticker: one value, so no timer is left
    // running after a test that records.
    liveTickProvider.overrideWith((ref) => Stream.value(DateTime.now())),
  ]);
  _log('seeding $screen');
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

  final key = GlobalKey();
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: _Launcher(screen),
      ),
    ),
  ));
  _log('pumped');
  await settle(tester);
  _log('settled');
  await tester.pump(const Duration(seconds: 1));
  await settle(tester);
  _log('settled 2');
  _renderKey = key;
  _container = container;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
    container.dispose();
    await tester.runAsync(db.close);
  });
  return db;
}

GlobalKey? _renderKey;
ProviderContainer? _container;

/// The base logger's log runs timers: stop it inside the test body (the
/// pending-timer check runs before tear-downs).
Future<void> stopDemoLogger(WidgetTester tester) async {
  final stopped = _container!.read(baseLoggerProvider).stop();
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(seconds: 1));
  }
  await stopped;
}

void _log(String s) {
  if (Platform.environment['DEMO_TEST_LOG'] != null) print('[demo-test] $s');
}

/// Writes what is on screen to `$DEMO_RENDER_DIR/<name>.png` (skipped
/// without the variable).
Future<void> renderPng(WidgetTester tester, String name) async {
  final dir = Platform.environment['DEMO_RENDER_DIR'];
  if (dir == null || dir.isEmpty) return;
  final boundary =
      _renderKey!.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

bool _fontsLoaded = false;
Future<void> _loadFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  Future<void> font(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      final f = File(p);
      if (!f.existsSync()) continue;
      final bytes = f.readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/develop/flutter';
  final material = '$flutterRoot/bin/cache/artifacts/material_fonts';
  await font('B612',
      ['assets/fonts/B612-Regular.ttf', 'assets/fonts/B612-Bold.ttf']);
  await font('B612Mono', ['assets/fonts/B612Mono-Regular.ttf']);
  await font('Roboto',
      ['$material/Roboto-Regular.ttf', '$material/Roboto-Bold.ttf']);
  await font('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
}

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
  Widget build(BuildContext context) =>
      // The Live tab for network-live; a blank page under pushed screens.
      widget.screen == 'network-live'
          ? const MapScreen()
          : const Scaffold(body: SizedBox.expand());
}
