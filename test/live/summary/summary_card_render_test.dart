// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Survey summary card (live view 1.1, package E) in Night and Bright
// at phone width, 320 wide at text 1.3 and iPad width: the field drive,
// a rich drive (88 nodes + 12 relays), one node, nothing heard, MeshCore
// only. Fails on any exception or overflow. LIVE_RENDER_DIR=<dir> writes
// each as a PNG (the whole card, taller than the screen).

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/network/network_coverage.dart';
import 'package:mesh_analyzer/services/network/network_story.dart';
import 'package:mesh_analyzer/services/network/network_summary.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_summary_card.dart';

import 'story_scenarios.dart';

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

const _summary = NetworkSummary(
  coverage: RouteCoverage.empty,
  uniqueNodes: 0,
  nodesPerUnit: null,
  miles: true,
  strongest: null,
  strongestName: null,
  hopMix: HopMix({}),
  duration: Duration.zero,
  stops: [],
);

final _cases = <String, NetworkStoryFacts>{
  'field': fieldDrive,
  'rich': ownerExample,
  'one-node': storyScenarios['one node, direct']!,
  'nothing': storyScenarios['nothing heard']!,
  'meshcore': storyScenarios['MeshCore only, all through repeaters']!,
};

final _sizes = <String, (Size, double)>{
  'phone': (const Size(390, 844), 1.0),
  'narrow13': (const Size(320, 640), 1.3),
  'ipad': (const Size(834, 1112), 1.0),
};

void main() {
  setUpAll(_loadFonts);

  for (final c in _cases.entries) {
    for (final size in _sizes.entries) {
      for (final dark in [true, false]) {
        // 320 at 1.3 and iPad: Night only, plus Bright for the field drive.
        if (size.key != 'phone' && !dark && c.key != 'field') continue;
        final name = '${c.key}-${size.key}-${dark ? 'night' : 'bright'}';
        testWidgets(name, (tester) async {
          final (window, scale) = size.value;
          tester.view.devicePixelRatio = 2;
          tester.view.physicalSize = window * 2;
          addTearDown(tester.view.reset);
          final boundary = GlobalKey();
          // The whole card, however tall: laid out in a tall window, the
          // first screenful marked by the window height in the PNG's name.
          tester.view.physicalSize = Size(window.width, 4000) * 2;
          await tester.pumpWidget(ProviderScope(
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: dark ? AppTheme.dark() : AppTheme.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topCenter,
                  child: RepaintBoundary(
                    key: boundary,
                    child: Builder(
                      builder: (context) => Container(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
                        child: NetworkSummaryCard(
                          key: const ValueKey('network-summary-card'),
                          title: 'This drive',
                          summary: _summary,
                          story: c.value,
                          headline: true,
                          hardware: const ['Heltec V3, stock stubby'],
                          footer: 'Tap a square or a tower on the map',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ));
          await tester.pump();
          expect(tester.takeException(), isNull);
          final story = NetworkStory.of(c.value);
          expect(find.text(story.headline), findsOneWidget);
          expect(find.text(story.findings.join(' ')), findsOneWidget);
          if (story.nextStep != null) {
            expect(find.byKey(const ValueKey('network-summary-next')),
                findsOneWidget);
          }
          if (_dir != null && _dir!.isNotEmpty) {
            final ro = boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final image = await ro.toImage(pixelRatio: 2);
              final png =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              Directory(_dir!).createSync(recursive: true);
              File('$_dir/summary-$name.png')
                  .writeAsBytesSync(png!.buffer.asUint8List());
            });
          }
        });
      }
    }
  }

  testWidgets('long groups collapse to the first few with Show all',
      (tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(390, 4000) * 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: NetworkSummaryCard(
                title: 'This drive', summary: _summary, story: ownerExample),
          ),
        ),
      ),
    ));
    final node80 =
        find.textContaining(RegExp(r'^Node 80 '), findRichText: true);
    expect(find.text('VIA A RELAY (80)'), findsOneWidget);
    expect(find.text('Show all 80'), findsOneWidget);
    expect(node80, findsNothing);
    await tester
        .tap(find.byKey(const ValueKey('network-summary-show-all-via-relay')));
    await tester.pump();
    expect(node80, findsOneWidget);
    expect(find.text('Show all 80'), findsNothing);
    expect(find.text('SEEN ONLY AS A RELAY (12)'), findsOneWidget);
  });
}
