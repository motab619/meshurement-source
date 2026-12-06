// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The demo site's antenna comparison as Field Report cards, one PNG per
// style, for the framed store screenshots (tool/store_shots/README.md):
//
//   STORE_SHOTS_CARD_DIR=<dir> flutter test test/store_shots/demo_cards_test.dart
//
// Without the variable the test does nothing.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/demo/demo_mesh_screens.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/demo/demo_seeder.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/field_report/field_report_loader.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/comparison_report_card.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/report_style.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/report_theme.dart';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  final dir = Platform.environment['STORE_SHOTS_CARD_DIR'];

  testWidgets('demo comparison cards', (tester) async {
    if (dir == null) return;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    DemoMode.screen = 'report-compare';
    DemoMode.site = 'cove';
    DemoMeshScreens.ids = null;
    addTearDown(() => DemoMode.screen = 'map');
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    addTearDown(c.dispose);

    final data = await tester.runAsync(() async {
      await _font('B612', [
        'B612-Regular.ttf',
        'B612-Italic.ttf',
        'B612-Bold.ttf',
        'B612-BoldItalic.ttf',
      ]);
      await _font('B612Mono', ['B612Mono-Regular.ttf', 'B612Mono-Bold.ttf']);
      await _font('CourierPrime',
          ['CourierPrime-Regular.ttf', 'CourierPrime-Bold.ttf']);
      await _font('Fredoka', ['Fredoka-Variable.ttf']);
      final radio = c.read(meshRadioProvider);
      await DemoSeeder.run(
        db: db,
        radio: radio,
        sessions: c.read(sessionManagerProvider),
        monitor: c.read(outOfRangeMonitorProvider),
        gps: c.read(gpsServiceProvider),
        airtime: c.read(airtimeMeterProvider),
        channelKey: await RadioProfileService(radio, prefs).obtainChannelKey(),
      );
      final maps = await db.getAllCoverageMaps();
      final ids = [
        for (final s in await db.watchSessionsForMap(maps.first.id).first)
          s.id,
      ]..sort();
      // The same two sides as the demo's report-compare screen (app.dart).
      return FieldReportLoader(db).comparison(maps.first.id, [
        ('Stock stubby', [ids.first]),
        ('5.8 dBi whip', [ids[1]]),
      ]);
    });
    expect(data, isNotNull);

    const format = ReportFormat.feed;
    for (final theme in ReportTheme.values) {
      final key = GlobalKey();
      tester.view.physicalSize = format.size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox.fromSize(
            size: format.size,
            child: ComparisonReportCard(
              data: data!,
              title: defaultReportTitle(data.presetName, data.startedAt),
              format: format,
              miles: true,
              theme: theme,
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull, reason: theme.name);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/${theme.name}-compare2-feed.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
