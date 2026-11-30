// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/field_report/comparison_report_data.dart';
import 'package:mesh_analyzer/services/field_report/field_report_data.dart';
import 'package:mesh_analyzer/services/field_report/field_report_loader.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/comparison_report_card.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/field_report_card.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/report_style.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/report_theme.dart';

import 'fixtures.dart';

// The test mesh lines on every style and format: there when the data has
// them, absent otherwise (pixel-identical cards without them are checked
// by comparing render_themes_test.dart PNGs before and after).

/// A side of [n] walking readings plus, with [mesh], 8 pings (one via a
/// relay, one lost) whose answers carry an out leg.
ComparisonSideInput _side(String name, int id, {bool mesh = false}) {
  final p = mesh
      ? testPings(
          id,
          100,
          [
            'direct',
            'direct',
            'direct',
            'direct',
            'direct',
            'relay',
            'lost',
            'direct'
          ],
          down: 4,
          up: 0)
      : null;
  return ComparisonSideInput(name, [
    SessionReportInput(
      session: testSession(id),
      events: [
        for (var i = 0; i < 20; i++)
          testEvent(id, i, 40.0 * i, 15.0 * i * id, snr: 8 - i * 0.6),
        ...?p?.events,
      ],
      pings: p?.pings ?? const {},
      relays: mesh ? [testRelay(id)] : const [],
    ),
  ]);
}

FieldReportData _withLines(FieldReportData d, FieldReportData from) =>
    FieldReportData(
      sessionIds: d.sessionIds,
      startedAt: d.startedAt,
      duration: d.duration,
      presetId: d.presetId,
      presetName: d.presetName,
      snrFloorDb: d.snrFloorDb,
      protocol: d.protocol,
      origin: d.origin,
      geoOrigin: d.geoOrigin,
      track: d.track,
      samples: d.samples,
      routeM: d.routeM,
      farthestM: d.farthestM,
      medianMarginDb: d.medianMarginDb,
      buckets: d.buckets,
      marginOverTime: d.marginOverTime,
      baseHeard: d.baseHeard,
      baseExpected: d.baseExpected,
      setup: d.setup,
      notes: d.notes,
      bothWays: from.bothWays,
      paths: from.paths,
    );

ComparisonReportData _comparison(int n, {required bool mesh}) =>
    ComparisonReportData.build(
        [
          _side('Stock', 1, mesh: mesh),
          _side('Whip', 2, mesh: mesh),
          _side('Yagi', 3),
          _side('Roof', 4, mesh: mesh),
        ].take(n).toList(),
        base: (lat: baseLat, lon: baseLon));

void main() {
  Future<void> pump(WidgetTester tester, Widget card, Size size,
      {bool ahemOverflowKnown = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester
        .pumpWidget(Center(child: SizedBox.fromSize(size: size, child: card)));
    final e = tester.takeException();
    // Bridge wide's signal bars overflow under the test font (Ahem) with
    // or without these lines (it did before them too); with the real
    // fonts render_themes_test.dart checks it.
    if (!ahemOverflowKnown) expect(e, isNull);
  }

  Future<(FieldReportData, FieldReportData)> load(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        final plain = AppDatabase.forTesting(NativeDatabase.memory());
        final mesh = AppDatabase.forTesting(NativeDatabase.memory());
        final a = await seedSession32(plain);
        final b = await seedSession32(mesh, testMesh: true);
        final p = (await FieldReportLoader(plain).session(a.sessionId))!;
        final m = (await FieldReportLoader(mesh).session(b.sessionId))!;
        // Session 32 itself with the test mesh session's lines, so the
        // two cards differ only by the lines.
        final r = (p, _withLines(p, m));
        await plain.close();
        await mesh.close();
        return r;
      }))!;

  for (final theme in ReportTheme.values) {
    testWidgets('${theme.label}: single card lines only with the data',
        (tester) async {
      final (plain, mesh) = await load(tester);
      for (final f in ReportFormat.values) {
        await pump(
            tester,
            FieldReportCard(
                data: mesh, title: 'x', format: f, miles: true, theme: theme),
            f.size,
            ahemOverflowKnown:
                theme == ReportTheme.bridge && f == ReportFormat.wide);
        expect(
            find.textContaining('Direct 41% · via relay 21%'), findsOneWidget,
            reason: '${theme.name} ${f.name}');
        expect(find.textContaining('out is the weak side'), findsOneWidget,
            reason: '${theme.name} ${f.name}');
        expect(find.textContaining('Solar'), findsNothing);
        await pump(
            tester,
            FieldReportCard(
                data: plain, title: 'x', format: f, miles: true, theme: theme),
            f.size,
            ahemOverflowKnown:
                theme == ReportTheme.bridge && f == ReportFormat.wide);
        expect(find.textContaining('via relay'), findsNothing);
        expect(
            find.textContaining(
                RegExp('both directions', caseSensitive: false)),
            findsNothing);
      }
    });

    testWidgets('${theme.label}: comparison lines only with the data',
        (tester) async {
      for (final f in ReportFormat.values) {
        for (final n in [2, 4]) {
          await pump(
              tester,
              ComparisonReportCard(
                  data: _comparison(n, mesh: true),
                  title: 'x',
                  format: f,
                  miles: true,
                  theme: theme),
              f.size);
          // 6 direct, 1 via relay, 1 lost of 8: 75 / 13 / 12.
          expect(
              find.textContaining(theme == ReportTheme.mission
                  ? '75 / 13%'
                  : 'Direct 75% · via relay 13%'),
              findsWidgets,
              reason: '${theme.name} ${f.name} $n');
          await pump(
              tester,
              ComparisonReportCard(
                  data: _comparison(n, mesh: false),
                  title: 'x',
                  format: f,
                  miles: true,
                  theme: theme),
              f.size);
          expect(find.textContaining('Direct'), findsNothing);
          expect(find.textContaining('OUT / BACK'), findsNothing);
          expect(find.byKey(const ValueKey('report-link-table')), findsNothing);
        }
      }
    });
  }
}
