// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// All drives on the demo's Survey drives (`-demoScreen network-all`):
// the map with the node list (a sheet on a phone, docked under the map on
// an upright iPad, beside it on a wide iPad), a node picked, the search,
// in Night and Bright, at a phone, a 320 px phone at text 1.3 and two
// iPads. Fails on any exception or overflow. With
// ALL_DRIVES_RENDER_DIR=<dir> it writes each case as a PNG:
//   ALL_DRIVES_RENDER_DIR=/some/dir flutter test test/panel_screens/survey-map/all_drives_render_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/demo/demo_mesh_screens.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/demo/demo_seeder.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/ui/demo_mesh_navigator.dart';
import 'package:mesh_analyzer/services/network/all_drives.dart';
import 'package:mesh_analyzer/ui/screens/all_drives_screen.dart';
import 'package:mesh_analyzer/ui/widgets/network/all_drives_providers.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _phone = Size(390, 844);
const _narrow = Size(320, 640);
const _ipad = Size(1024, 1366);

final _dir = Platform.environment['ALL_DRIVES_RENDER_DIR'];

Future<void> _settle(WidgetTester tester, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 100));
  }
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
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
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

const _channels = [
  'plugins.flutter.io/path_provider',
  'dev.fluttercommunity.plus/wakelock_plus',
  'flutter.baseflow.com/geolocator',
  'mesh_analyzer/app',
  'mesh_analyzer/live_activity',
];

final _shot = GlobalKey();

Future<void> _png(WidgetTester tester, String name) async {
  final dir = _dir;
  if (dir == null || dir.isEmpty) return;
  final boundary =
      _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _window(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  addTearDown(tester.view.reset);
  await tester.runAsync(_loadFonts);
}

Widget _app(Widget home, {required bool dark, double scale = 1}) =>
    RepaintBoundary(
      key: _shot,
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

/// The demo's Survey map ("Cove drive") opened as the app opens it.
Future<ProviderContainer> _pumpDemo(WidgetTester tester,
    {required Size size, required bool dark, double scale = 1}) async {
  await _window(tester, size);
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
      {AppConstants.prefMapTilesEnabled: false});
  final prefs = await SharedPreferences.getInstance();
  DemoMode.screen = 'network-all';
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
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: _app(const _Launcher(), dark: dark, scale: scale),
  ));
  await _settle(tester);
  await tester.pump(const Duration(seconds: 1));
  await _settle(tester);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
    container.dispose();
    await tester.runAsync(db.close);
  });
  return container;
}

class _Launcher extends ConsumerStatefulWidget {
  const _Launcher();
  @override
  ConsumerState<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends ConsumerState<_Launcher> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) openDemoMeshScreen(context, ref, 'network-all');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.expand());
}

void main() {
  final cases = <(String, Size, double)>[
    ('phone', _phone, 1.0),
    ('narrow', _narrow, 1.3),
    ('ipad', _ipad, 1.0),
    ('ipad-wide', const Size(1366, 1024), 1.0),
  ];

  for (final (sizeName, size, scale) in cases) {
    for (final dark in [true, false]) {
      final name = '$sizeName-${dark ? 'dark' : 'light'}';

      testWidgets('all drives $name', (tester) async {
        final container =
            await _pumpDemo(tester, size: size, dark: dark, scale: scale);
        expect(find.byType(AllDrivesScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        final data = await tester
            .runAsync(() => container.read(allDrivesProvider.future));
        expect(data!.sessions, isNotEmpty);
        expect(data.nodes, isNotEmpty);
        await _settle(tester, 4);
        expect(
            find.byKey(const ValueKey('all-drives-summary')), findsOneWidget);
        expect(find.byKey(const ValueKey('all-drives-cells')), findsOneWidget);
        // Phone: the list is a sheet; iPad: docked.
        expect(find.byKey(const ValueKey('all-drives-sheet')),
            size.width < 600 ? findsOneWidget : findsNothing);
        await _png(tester, 'all-$name');

        // Pull the phone's sheet up: the list.
        if (size.width < 600) {
          await tester.drag(find.byKey(const ValueKey('all-drives-summary')),
              const Offset(0, -300));
          await _settle(tester, 4);
          expect(tester.takeException(), isNull);
          await _png(tester, 'all-list-$name');
        }

        // Pick a node in view, the one that relayed the most.
        final pick = [...data.nodes]
          ..sort((a, b) => b.relayed.compareTo(a.relayed));
        Finder rowOf(AllDrivesNode n) =>
            find.byKey(ValueKey('all-drives-node-${n.mesh}-${n.nodeNum}'));
        final n = pick
            .firstWhere((n) => rowOf(n).hitTestable().evaluate().isNotEmpty);
        final row = rowOf(n);
        await tester.tap(row);
        await _settle(tester, 6);
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('all-drives-focus-chip')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('all-drives-node-cells')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('all-drives-cells')), findsNothing);
        await _png(tester, 'all-node-$name');

        // Back to every node.
        await tester.tap(find.descendant(
            of: find.byKey(const ValueKey('all-drives-focus-chip')),
            matching: find.byIcon(Icons.close)));
        await _settle(tester, 4);
        expect(find.byKey(const ValueKey('all-drives-cells')), findsOneWidget);

        // Search.
        await tester.scrollUntilVisible(
            find.byKey(const ValueKey('all-drives-search')), -200,
            scrollable: find
                .descendant(
                    of: find.byKey(const ValueKey('all-drives-list')),
                    matching: find.byType(Scrollable))
                .first);
        await tester.pump();
        await tester.enterText(
            find.byKey(const ValueKey('all-drives-search')), 'zzzz-none');
        await tester.pump();
        expect(find.textContaining('No node matches'), findsOneWidget);
        await _png(tester, 'all-search-$name');
        expect(tester.takeException(), isNull);
      });
    }
  }
}
