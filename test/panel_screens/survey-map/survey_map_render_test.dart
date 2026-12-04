// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Survey map screens in the front-panel style: the map detail on the
// demo's "Cove drive" (details list, the map keys), the links panel with
// relays without a name, a node's card, a square's popover and the
// share sheet, in Night and Bright, at a phone, a 320 px phone at text
// 1.3 and an iPad. Fails on any exception or overflow. With
// PANEL_RENDER_DIR=<dir> it writes each case as a PNG:
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel_screens/survey-map/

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
import 'package:mesh_analyzer/services/network/network_links.dart';
import 'package:mesh_analyzer/services/network/network_paintable.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/ui/demo_mesh_navigator.dart';
import 'package:mesh_analyzer/ui/screens/network_map_detail_screen.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_links_card.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_map_layers.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_providers.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_share_sheet.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _phone = Size(390, 844);
const _narrow = Size(320, 640);
const _ipad = Size(1024, 1366);

final _dir = Platform.environment['PANEL_RENDER_DIR'];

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
  DemoMode.screen = 'network';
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
      if (mounted) openDemoMeshScreen(context, ref, 'network');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.expand());
}

// A drive with links, two-way and not, and relays heard but never named.
final _t0 = DateTime(2026, 11, 25, 15, 30);
const _d520 = 0x5f8fd520, _n9ddc = 0x310c9ddc, _d48a = 0xb628d48a;

NetReception _rx(int from,
        {int hops = 0, int? relay, double? snr, double? lat, int? rssi}) =>
    NetReception(
        time: _t0,
        fromNodeNum: from,
        hops: hops,
        relayNode: relay,
        snr: snr,
        rssi: rssi,
        lat: lat,
        lon: lat == null ? null : -117.1);

final _drive = NetworkDrive(sessionId: 1, start: _t0, receptions: [
  _rx(_d520, snr: -11.25),
  _rx(_d520, snr: 6.5),
  _rx(_n9ddc, snr: -9.75),
  _rx(_d48a, snr: -14.75),
  _rx(0x27cb0bf4, hops: 2, relay: 0x20, snr: -10),
  _rx(0x658ed221, hops: 3, relay: 0x20, snr: -7.5),
  _rx(0x0a982fa8, hops: 4, relay: 0x20, snr: -4.5),
  _rx(0x02ecff10, hops: 2, relay: 0x20, snr: -12.5),
  for (var i = 0; i < 5; i++)
    _rx(0x27cb0bf4,
        hops: 3,
        relay: 0xca,
        snr: -6.0 + i,
        lat: 33.15 + i * 0.01,
        rssi: -99 + i),
  _rx(0x0a982fa8, hops: 1, relay: 0, snr: 1),
]);

Node _node(int num, String short, String long, {bool placed = false}) => Node(
    id: num & 0xff,
    nodeId: num,
    longName: long,
    shortName: short,
    hwModel: 'HELTEC_V3',
    lastLat: placed ? 33.58 : null,
    lastLon: placed ? -117.2 : null,
    firstSeenAt: _t0,
    lastHeardAt: _t0);

Widget _linksCard() {
  final paintable = NetworkPaintable.fromReceptions(_drive.receptions);
  return Scaffold(
    body: ListView(
      padding: const EdgeInsets.all(12),
      children: [
        NetworkLinksCard(
          links: meshLinks([_drive], paintable,
              traces: [
                LinkTrace(node: _n9ddc, time: _t0, answered: true, outSnr: -8),
                LinkTrace(node: _d520, time: _t0, answered: false),
              ]),
          unnamed: unnamedRelays([_drive], paintable),
          nodes: {
            _d520: _node(_d520, 'ROOF', 'Roof node', placed: true),
            _n9ddc: _node(_n9ddc, 'MESA', 'Mesa solar'),
          },
          bestConnected: (node: 0x27cb0bf4, relays: 3),
          hopLimits: (atMax: 4, known: 11),
          onNode: (_) {},
          onRelay: (_) {},
          miles: true,
        ),
      ],
    ),
  );
}

List<NodeReadingRow> _readings() => [
      for (var i = 0; i < 6; i++)
        NodeReadingRow(
          id: i,
          sessionId: 1,
          nodeNum: _d520,
          timestamp: _t0.add(Duration(minutes: i * 5)),
          batteryPct: 92 - i * 3,
          voltage: 4.1 - i * 0.02,
          temperatureC: 18.5 + i * 0.4,
          humidityPct: 41.0 + i,
          channelUtilPct: 12.0 + i * 3,
          airUtilTxPct: 2.4,
          uptimeSec: 5 * 86400,
          altitudeM: 412,
          satellites: 9,
          role: i == 5 ? 'ROUTER' : null,
        ),
    ];

class _SheetHost extends StatefulWidget {
  const _SheetHost(this.open);
  final void Function(BuildContext) open;
  @override
  State<_SheetHost> createState() => _SheetHostState();
}

class _SheetHostState extends State<_SheetHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.open(context));
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.expand());
}

void main() {
  final cases = <(String, Size, double)>[
    ('phone', _phone, 1.0),
    ('narrow', _narrow, 1.3),
    ('ipad', _ipad, 1.0),
  ];

  for (final (sizeName, size, scale) in cases) {
    for (final dark in [true, false]) {
      final name = '$sizeName-${dark ? 'dark' : 'light'}';

      testWidgets('map detail $name', (tester) async {
        final container =
            await _pumpDemo(tester, size: size, dark: dark, scale: scale);
        expect(find.byType(NetworkMapDetailScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('network-summary')), findsOneWidget);
        await _png(tester, 'detail-$name');

        // The key opened, and the details list scrolled to the links and
        // the drives.
        await tester.tap(find.byKey(const ValueKey('network-legend-toggle')));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await _png(tester, 'detail-key-$name');
        await tester.tap(find.byKey(const ValueKey('network-legend-toggle')));
        await tester.pump();

        final list = find
            .descendant(
                of: find.byKey(const ValueKey('network-results')),
                matching: find.byType(Scrollable))
            .first;
        await tester.scrollUntilVisible(
            find.byKey(const ValueKey('network-links-card')), 200,
            scrollable: list);
        await tester.pump();
        await _png(tester, 'detail-links-$name');
        await tester.scrollUntilVisible(
            find.byKey(const ValueKey('network-show-earlier'),
                skipOffstage: false),
            300,
            scrollable: list);
        await tester.drag(list, const Offset(0, -200));
        await tester.pump();
        // Open the newest drive's summary.
        final drive = find
            .byWidgetPredicate((w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('network-drive-'))
            .first;
        await tester.tap(find.descendant(
            of: drive, matching: find.byIcon(Icons.expand_more)));
        await tester.pump();
        await tester.drag(list, const Offset(0, -300));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await _png(tester, 'detail-drives-$name');

        // Hide the details: the map takes the screen (phones only).
        if (find
            .byKey(const ValueKey('network-results-toggle'))
            .evaluate()
            .isNotEmpty) {
          await tester
              .tap(find.byKey(const ValueKey('network-results-toggle')));
          await tester.pump();
          expect(find.byKey(const ValueKey('network-results')), findsNothing);
          await _png(tester, 'detail-hidden-$name');
          await tester
              .tap(find.byKey(const ValueKey('network-results-toggle')));
          await tester.pump();

          // Pull the strip up: the details cover most of the map.
          final toggle = find.byKey(const ValueKey('network-results-toggle'));
          final results = find.byKey(const ValueKey('network-results'));
          final before = tester.getSize(results).height;
          await tester.drag(toggle, const Offset(0, -2000));
          await tester.pump();
          final screenH = tester.getSize(find.byType(Scaffold).first).height;
          expect(tester.getSize(results).height, greaterThan(before));
          expect(tester.getSize(results).height, greaterThan(screenH * 0.6));
          expect(tester.getTopLeft(toggle).dy, greaterThan(100),
              reason: 'some map stays above the strip');
          expect(tester.takeException(), isNull);
          await _png(tester, 'detail-pulled-up-$name');
          // Pull it to the bottom: the details hide; a tap brings them
          // back at the usual size.
          await tester.drag(toggle, const Offset(0, 2000));
          await tester.pump();
          expect(results, findsNothing);
          await tester.tap(toggle);
          await tester.pump();
          expect(tester.getSize(results).height, closeTo(before, 1));
        }

        // A square's popover.
        final ctx = tester.element(find.byType(NetworkMapDetailScreen));
        final data = await tester.runAsync(() => container.read(
            networkMapDataProvider(tester
                    .widget<NetworkMapDetailScreen>(
                        find.byType(NetworkMapDetailScreen))
                    .map
                    .id)
                .future));
        final cell = data!.allCells
            .reduce((a, b) => a.nodes.length >= b.nodes.length ? a : b);
        showNetworkCellPopover(ctx, cell, drives: 2, onNode: (_) {});
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
            find.byKey(const ValueKey('network-cell-popover')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _png(tester, 'popover-$name');
        Navigator.of(tester
                .element(find.byKey(const ValueKey('network-cell-popover'))))
            .pop();
        await tester.pump(const Duration(milliseconds: 400));

        // The share sheet from the map's menu.
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.tap(find.byKey(const ValueKey('network-map-menu')));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.tap(find.byKey(const ValueKey('network-map-share-card')));
        await _settle(tester, 6);
        expect(find.byType(NetworkShareSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _png(tester, 'share-$name');
        await tester.drag(
            find
                .descendant(
                    of: find.byType(NetworkShareSheet),
                    matching: find.byType(Scrollable))
                .first,
            const Offset(0, -900));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await _png(tester, 'share-controls-$name');
        expect(find.text('SHARE'), findsOneWidget);
      });

      testWidgets('links panel $name', (tester) async {
        await _window(tester, size);
        await tester.pumpWidget(_app(_linksCard(), dark: dark, scale: scale));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('network-best-connected')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('network-unnamed-relay-202')),
            findsOneWidget);
        await _png(tester, 'links-$name');
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
        await tester.pump();
        await _png(tester, 'links-relays-$name');
      });

      testWidgets('node card $name', (tester) async {
        await _window(tester, size);
        final readings = Future.value(_readings());
        await tester.pumpWidget(_app(
            _SheetHost((context) => showNetworkNodeSheet(
                context, _node(_d520, 'ROOF', 'Roof node on the barn'),
                direct: false,
                paths: const [
                  NodePath(direct: false, relayByte: 0xca, packets: 12),
                  NodePath(direct: false, relayByte: 0x4d, packets: 3),
                  NodePath(direct: false, relayByte: null, packets: 2),
                ],
                relayColours: {0xca: relayOutlineColour(0)},
                hops: (minHops: 2, maxHops: 4, hopLimit: 7),
                readings: readings)),
            dark: dark,
            scale: scale));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        expect(
            find.byKey(const ValueKey('network-node-sheet')), findsOneWidget);
        expect(
            find.byKey(const ValueKey('node-reading-tiles')), findsOneWidget);
        expect(find.byKey(const ValueKey('node-role')), findsOneWidget);
        await _png(tester, 'node-$name');
        await tester.drag(find.byKey(const ValueKey('network-node-sheet')),
            const Offset(0, -600));
        await tester.pump();
        await _png(tester, 'node-scrolled-$name');
      });
    }
  }
}
