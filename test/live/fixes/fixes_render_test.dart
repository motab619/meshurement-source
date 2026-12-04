// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Package A renders: the Link test keys ("AT RELAY", "TRACE") as panel
// hard keys, and both signal ramps (default and color-blind safe) as map
// dots, in dark and light, at 390 wide, 320 wide with text scale 1.3 and
// iPad size. LIVE_RENDER_DIR=<dir> writes PNGs.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/ui/panel/panel.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/ui/widgets/test_mesh_live_controls.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';
import 'package:mesh_analyzer/utils/signal_color_mapper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_mesh_radio.dart';

final _dir = Platform.environment['LIVE_RENDER_DIR'];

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

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 50));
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

/// A row of map dots across the margin scale with the band words, on a
/// stand-in for the map in this appearance.
class _Ramp extends StatelessWidget {
  const _Ramp({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: PanelText.body(context)),
        const SizedBox(height: 6),
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (var m = -5.0; m <= 25; m += 2.5)
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: SignalColorMapper.fromMargin(m),
                shape: BoxShape.circle,
                border: Border.all(color: c.edge, width: 1),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 10, children: [
          for (final b in MarginBand.values)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 12, height: 12, color: b.colour),
              const SizedBox(width: 4),
              Text(b.label, style: PanelText.body(context)),
            ]),
        ]),
      ],
    );
  }
}

void main() {
  setUpAll(_loadFonts);
  tearDown(() => SignalColorMapper.colourBlindSafe = false);

  final cases = [
    ('390-dark', const Size(390, 600), true, 1.0),
    ('390-light', const Size(390, 600), false, 1.0),
    ('320-dark-1.3', const Size(320, 600), true, 1.3),
    ('ipad-light', const Size(1024, 700), false, 1.0),
  ];
  for (final (name, size, dark, scale) in cases) {
    testWidgets('link test keys and ramps: $name', (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = size * 2;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await RadioRoles(prefs).putRelay(
          const RelayNode(nodeNum: 0xA1B2C329, name: 'Solar', index: 1));
      final radio = FakeMeshRadio();
      late AppDatabase db;
      final session = await tester.runAsync<Session?>(() async {
        db = AppDatabase.forTesting(NativeDatabase.memory());
        final base = await db.upsertNode(nodeId: 0xBA5E, longName: 'Base');
        final mapId = await db.createCoverageMap(name: 'Park');
        final sid = await db.createSession(
            coverageMapId: mapId, baseNodeId: base, protocol: 'meshtastic');
        return db.getSessionById(sid);
      });
      addTearDown(() => tester.runAsync(db.close));
      final key = GlobalKey();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          meshRadioProvider.overrideWithValue(radio),
          activeSessionProvider.overrideWith((ref) => Stream.value(session)),
        ],
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Builder(builder: (context) {
              return Scaffold(
                backgroundColor:
                    dark ? const Color(0xFF1B1F24) : const Color(0xFFE8E4DA),
                body: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _Ramp(title: 'Default colors'),
                        const SizedBox(height: 16),
                        Builder(builder: (context) {
                          SignalColorMapper.colourBlindSafe = true;
                          final ramp =
                              const _Ramp(title: 'Color-blind safe colors')
                                  .build(context);
                          SignalColorMapper.colourBlindSafe = false;
                          return ramp;
                        }),
                      ],
                    ),
                  ),
                ),
                floatingActionButton: const TestMeshFabs(),
              );
            }),
          ),
        ),
      ));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('im-at-relay')), findsOneWidget);
      expect(find.byKey(const ValueKey('trace-route-now')), findsOneWidget);
      await _png(tester, key, 'fixes-$name');
    });
  }
}
