// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Coverage-area render tests' harness: seeds the demo data (the cove
// site plus the test mesh maps) into an in-memory database, pumps a screen
// in Night or Bright at a window size and text scale, and with
// PANEL_RENDER_DIR set writes it as a PNG.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/demo/demo_mesh_screens.dart';
import 'package:mesh_analyzer/demo/demo_mesh_seeder.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/demo/demo_seeder.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/utils/constants.dart';

final renderDir = Platform.environment['PANEL_RENDER_DIR'];

const phoneSize = Size(390, 844);
const narrowSize = Size(320, 640);
const ipadSize = Size(1024, 1366);

/// One render case: a window, an appearance and a text scale.
class RenderCase {
  const RenderCase(this.size, {this.dark = true, this.scale = 1.0});
  final Size size;
  final bool dark;
  final double scale;

  String suffix() => '${size.width.round()}-${dark ? 'dark' : 'light'}-x$scale';
}

/// Phone dark and light, 320 at 1.3 (dark), iPad light.
const standardCases = [
  RenderCase(phoneSize),
  RenderCase(phoneSize, dark: false),
  RenderCase(narrowSize, scale: 1.3),
  RenderCase(ipadSize, dark: false),
];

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
  await font('B612', [
    'assets/fonts/B612-Regular.ttf',
    'assets/fonts/B612-Bold.ttf',
    'assets/fonts/B612-Italic.ttf',
    'assets/fonts/B612-BoldItalic.ttf',
  ]);
  await font('B612Mono',
      ['assets/fonts/B612Mono-Regular.ttf', 'assets/fonts/B612Mono-Bold.ttf']);
  await font(
      'Roboto', ['$material/Roboto-Regular.ttf', '$material/Roboto-Bold.ttf']);
  await font('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
}

/// The seeded demo: its database, maps and the test mesh's session ids.
class Seeded {
  Seeded(this.db, this.container, this.maps);
  final AppDatabase db;
  final ProviderContainer container;
  final List<CoverageMap> maps;

  CoverageMap get cove =>
      maps.firstWhere((m) => !m.name.contains('mesh') && !m.isNetworkKind);
  CoverageMap byId(int id) => maps.firstWhere((m) => m.id == id);
  DemoMeshIds get ids => DemoMeshScreens.ids!;
}

extension on CoverageMap {
  bool get isNetworkKind => kind == 'network';
}

/// Seeds the demo (cove + test mesh maps, or nothing with [empty]) and
/// pumps `home(seeded)` at [rc]; with [renderDir] writes `<name>-<rc>.png`.
/// [tall] renders in a window that tall (to show a whole scrolling page).
Future<Seeded> pumpCoverage(
  WidgetTester tester,
  String name,
  RenderCase rc, {
  required Widget Function(Seeded s) home,
  bool empty = false,
  Map<String, Object> prefs = const {},
  List<Override> overrides = const [],
  Future<void> Function(WidgetTester tester, Seeded s)? afterPump,
  double? tall,
}) async {
  final size = tall == null ? rc.size : Size(rc.size.width, tall);
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  addTearDown(tester.view.reset);
  await tester.runAsync(_loadFonts);
  final messenger = tester.binding.defaultBinaryMessenger;
  for (final c in _channels) {
    messenger.setMockMethodCallHandler(MethodChannel(c), (call) async {
      if (call.method.startsWith('get') && call.method.endsWith('Directory')) {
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
  SharedPreferences.setMockInitialValues(
      {AppConstants.prefMapTilesEnabled: false, ...prefs});
  final sp = await SharedPreferences.getInstance();
  DemoMode.screen = 'relays';
  DemoMode.site = 'cove';
  DemoMeshScreens.ids = null;
  addTearDown(() {
    DemoMode.screen = 'map';
    DemoMeshScreens.ids = null;
  });

  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    sharedPreferencesProvider.overrideWithValue(sp),
    meshLinkStateProvider
        .overrideWith((ref) => Stream.value(RadioConnectionState.disconnected)),
    ...overrides,
  ]);
  final maps = await tester.runAsync(() async {
    if (!empty) {
      final radio = container.read(meshRadioProvider);
      await DemoSeeder.run(
        db: db,
        radio: radio,
        sessions: container.read(sessionManagerProvider),
        monitor: container.read(outOfRangeMonitorProvider),
        gps: container.read(gpsServiceProvider),
        airtime: container.read(airtimeMeterProvider),
        channelKey: await RadioProfileService(radio, sp).obtainChannelKey(),
      );
    }
    return db.getAllCoverageMaps();
  });
  final seeded = Seeded(db, container, maps!);

  final key = GlobalKey();
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: rc.dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(rc.scale)),
          child: c!,
        ),
        home: home(seeded),
      ),
    ),
  ));
  await settle(tester);
  await tester.pump(const Duration(seconds: 1));
  await settle(tester);
  if (afterPump != null) await afterPump(tester, seeded);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
    container.dispose();
    await tester.runAsync(db.close);
  });
  await renderPng(tester, key, '$name-${rc.suffix()}');
  return seeded;
}

/// Writes the boundary under [key] to `$PANEL_RENDER_DIR/<name>.png`.
Future<void> renderPng(WidgetTester tester, GlobalKey key, String name) async {
  final dir = renderDir;
  if (dir == null || dir.isEmpty) return;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
