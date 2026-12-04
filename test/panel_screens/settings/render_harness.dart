// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Shared by the settings-area render tests: loads the B612 fonts, pumps a
// screen in Night or Bright at a size and text scale, fails on any
// exception or overflow, and with PANEL_RENDER_DIR set writes a PNG of the
// whole scrolled content (the window is made tall enough to hold it).

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mesh_analyzer/ui/theme/app_theme.dart';

final renderDir = Platform.environment['PANEL_RENDER_DIR'];

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

Future<void> loadPanelFonts() async {
  await _font('B612', [
    'B612-Regular.ttf',
    'B612-Italic.ttf',
    'B612-Bold.ttf',
    'B612-BoldItalic.ttf',
  ]);
  await _font('B612Mono', ['B612Mono-Regular.ttf', 'B612Mono-Bold.ttf']);
}

/// One render case.
class RenderCase {
  const RenderCase(this.name, this.size,
      {this.dark = true, this.scale = 1.0, this.png = true});
  final String name;
  final Size size;
  final bool dark;
  final double scale;
  final bool png;

  String get file =>
      '$name-${size.width.round()}-${dark ? 'dark' : 'light'}-x$scale';
}

const phoneSize = Size(390, 844);
const narrowSize = Size(320, 640);
const ipadSize = Size(1024, 1366);

/// The standard set: phone dark and light, 320 at 1.3, iPad dark.
List<RenderCase> standardCases(String name) => [
      RenderCase(name, phoneSize),
      RenderCase(name, phoneSize, dark: false),
      RenderCase(name, narrowSize, scale: 1.3),
      RenderCase(name, ipadSize, dark: false),
    ];

/// Pumps [home] (built fresh for each pump) under [overrides] and checks
/// it at the real window size, then (with [renderDir]) in a tall window
/// so the PNG shows the whole page.
Future<void> renderScreen(
  WidgetTester tester,
  RenderCase rc, {
  required Widget Function() home,
  List<Override> Function()? overrides,
  Future<void> Function(WidgetTester tester)? afterPump,
  void Function()? check,
  double tallHeight = 3200,
  bool realAsync = false,
}) async {
  Future<void> pumpAt(Size size, GlobalKey? boundary) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    final theme = rc.dark ? AppTheme.dark() : AppTheme.light();
    Widget app = MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(rc.scale)),
        child: c!,
      ),
      home: home(),
    );
    if (boundary != null) app = RepaintBoundary(key: boundary, child: app);
    final scope = ProviderScope(
      key: UniqueKey(),
      overrides: overrides?.call() ?? const [],
      child: app,
    );
    // Screens that read files in initState need the pump in the real
    // zone, or their file futures never finish.
    if (realAsync) {
      await tester.runAsync(() => tester.pumpWidget(scope));
    } else {
      await tester.pumpWidget(scope);
    }
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (afterPump != null) await afterPump(tester);
  }

  addTearDown(tester.view.reset);
  // Backups and logs look for the documents folder.
  final docs = Directory.systemTemp.createTempSync('panel_render_');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => docs.path);
  await pumpAt(rc.size, null);
  expect(tester.takeException(), isNull, reason: '${rc.file} threw');
  check?.call();

  // Unmount at the end so drift streams and providers dispose.
  Future<void> unmount() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  final dir = renderDir;
  if (dir == null || !rc.png) return unmount();
  final key = GlobalKey();
  await pumpAt(Size(rc.size.width, tallHeight), key);
  expect(tester.takeException(), isNull, reason: '${rc.file} (tall) threw');
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/${rc.file}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  await unmount();
}

/// Writes the widget under [boundary] to `<renderDir>/<name>.png` (no-op
/// without PANEL_RENDER_DIR).
Future<void> writePng(
    WidgetTester tester, GlobalKey boundary, String name) async {
  final dir = renderDir;
  if (dir == null) return;
  final box =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
