// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Pumps the front-panel kit gallery at phone and iPad sizes, dark and
// light, text scale 1.0 and 1.3, and fails on any exception or overflow.
// With PANEL_RENDER_DIR=<dir> it also writes each case as a PNG:
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel/panel_gallery_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mesh_analyzer/ui/panel/panel.dart';
import 'package:mesh_analyzer/ui/panel/panel_gallery.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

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
  });

  const sizes = {
    'phone': Size(390, 844),
    'ipad': Size(1024, 1366),
    'narrow': Size(320, 640),
  };

  for (final MapEntry(key: sizeName, value: size) in sizes.entries) {
    for (final dark in [true, false]) {
      for (final scale in [1.0, 1.3]) {
        final name = '$sizeName-${dark ? 'dark' : 'light'}-x$scale';
        testWidgets('gallery $name', (tester) async {
          tester.view.devicePixelRatio = 2;
          tester.view.physicalSize = size * 2;
          addTearDown(tester.view.reset);
          final theme = dark ? AppTheme.dark() : AppTheme.light();

          Widget app(Widget child) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: theme,
                builder: (context, c) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: c!,
                ),
                home: Scaffold(body: child),
              );

          // The real case: scrolling inside the window.
          await tester.pumpWidget(app(const PanelGallery()));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$name threw');
          expect(find.byType(PanelSurface), findsNWidgets(4));

          // Keys respond and report selection.
          await tester.tap(find.text('LINK TEST').first);
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
          expect(
              tester.getSemantics(find.bySemanticsLabel(RegExp('^Link test'))),
              isSemantics(isButton: true, isSelected: true));

          if (dir == null) return;
          // The whole gallery in one image.
          final key = GlobalKey();
          await tester.pumpWidget(app(SingleChildScrollView(
            child: RepaintBoundary(
              key: key,
              child: const PanelGallery(scrollable: false),
            ),
          )));
          await tester.pump();
          expect(tester.takeException(), isNull);
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 2);
            final bytes =
                await image.toByteData(format: ui.ImageByteFormat.png);
            Directory(dir).createSync(recursive: true);
            File('$dir/$name.png')
                .writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        });
      }
    }
  }

  testWidgets('margin meter lights by band and handles no reading',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const Scaffold(
        body: Column(children: [
          SMeter.margin(marginDb: null),
          SMeter.margin(marginDb: -20),
          SMeter.margin(marginDb: 45),
        ]),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('No reading'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Strong')), findsOneWidget);
  });

  testWidgets('a key without onPressed is disabled', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Column(children: [
          const PanelKey(title: 'Off', description: 'Disabled.'),
          PanelKey(title: 'On', onPressed: () => taps++),
        ]),
      ),
    ));
    await tester.tap(find.text('OFF'), warnIfMissed: false);
    await tester.tap(find.text('ON'));
    expect(taps, 1);
    expect(tester.getSize(find.byType(PanelKey).first).height,
        greaterThanOrEqualTo(48));
  });
}
