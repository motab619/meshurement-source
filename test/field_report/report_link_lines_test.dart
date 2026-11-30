// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/field_report/comparison_report_data.dart';
import 'package:mesh_analyzer/services/field_report/field_report_data.dart';
import 'package:mesh_analyzer/services/field_report/field_report_loader.dart';
import 'package:mesh_analyzer/services/ping_path.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/report_link_text.dart';

import 'fixtures.dart';

/// One session [id] with two walking readings and [kinds] pings.
SessionReportInput _input(int id, List<String> kinds,
    {double down = 2, double? up, bool relays = false}) {
  final p = testPings(id, 10, kinds, down: down, up: up);
  return SessionReportInput(
    session: testSession(id),
    events: [
      testEvent(id, 0, 0, 100, snr: 3),
      testEvent(id, 1, 0, 120, snr: 3),
      ...p.events,
    ],
    pings: p.pings,
    relays: relays ? [testRelay(id)] : const [],
  );
}

FieldReportData _build(List<SessionReportInput> i) =>
    FieldReportData.build(i, base: (lat: baseLat, lon: baseLon));

void main() {
  group('both directions', () {
    test('none without an out-leg reading or relays', () {
      final d = _build([_input(1, List.filled(6, 'direct'))]);
      expect(d.bothWays, isNull);
      expect(d.paths, isNull);
      expect(d.hasLinkLines, isFalse);
    });

    test('out and back medians, and the weak side', () {
      // Short Turbo floor −7.5 dB: back 2 dB SNR = +9.5, out −2 = +5.5.
      final d = _build([_input(1, List.filled(6, 'direct'), down: 2, up: -2)]);
      final b = d.bothWays!;
      expect(b.outMarginDb, closeTo(5.5, 0.01));
      expect(b.backMarginDb, closeTo(9.5, 0.01));
      expect(b.asymmetry!.count, 6);
      expect(bothWaysText(b), 'Out +6 dB · Back +10 dB · out is the weak side');
      expect(bothWaysShort(b), 'Out +6 · Back +10 dB · out weaker');
      expect(d.paths, isNull);
    });

    test('back weaker, about the same, too few for the difference', () {
      expect(
          _build([_input(1, List.filled(5, 'direct'), down: -2, up: 2)])
              .bothWays!
              .weakSide,
          'back is the weak side');
      final same =
          _build([_input(1, List.filled(5, 'direct'), down: 2, up: 1.2)])
              .bothWays!;
      expect(same.weakSide, 'about the same');
      expect(bothWaysShort(same), endsWith(' · same'));
      final few = _build([_input(1, List.filled(4, 'direct'), down: 2, up: -2)])
          .bothWays!;
      expect(few.asymmetry, isNull);
      expect(bothWaysText(few), 'Out +6 dB · Back +10 dB');
    });

    test('relayed answers count for neither leg', () {
      final d = _build([
        _input(1, [...List.filled(3, 'direct'), ...List.filled(4, 'relay')],
            down: 2, up: -2, relays: true)
      ]);
      expect(d.bothWays!.backMarginDb, closeTo(9.5, 0.01));
      expect(d.bothWays!.asymmetry, isNull); // 3 direct answers only
    });
  });

  group('path', () {
    test('shares of the pings on air, as the map detail says them', () {
      final kinds = ['direct', 'direct', 'direct', 'relay', 'relay', 'lost'];
      final input = _input(1, kinds, relays: true);
      final d = _build([input]);
      final p = d.paths!;
      expect((p.onAir, p.direct, p.viaRelay, p.lost), (6, 3, 2, 1));
      expect(pathText(p), 'Direct 50% · via relay 33% · no contact 17%');
      expect(d.bothWays, isNull); // no out leg measured
      // The app's sentence over the same rows gives the same numbers.
      final byId = {for (final e in input.events) e.id: e};
      final summary = sessionRelaySummary(
        relays: input.relays,
        pings: [
          for (final c in input.pings.values)
            PingResult(tx: byId[c.txEventId]!, correlation: c),
        ],
        eventsById: byId,
      );
      expect(
          summary,
          'Direct on 50 % of the route, only through Solar on 33 %, no '
          'contact on 17 %.');
    });

    test('no names, zero parts left out, under 1 %', () {
      final d = _build([
        _input(1, [...List.filled(299, 'direct'), 'relay'], relays: true)
      ]);
      expect(pathText(d.paths!), 'Direct 100% · via relay <1%');
      expect(pathText(d.paths!), isNot(contains('Solar')));
    });

    test('several sessions add up', () {
      final d = _build([
        _input(1, ['direct', 'lost'], relays: true),
        _input(2, ['relay', 'direct']),
      ]);
      expect((d.paths!.onAir, d.paths!.direct, d.paths!.viaRelay), (4, 2, 1));
    });

    test('relays but nothing on air: no line', () {
      final d = _build([_input(1, const [], relays: true)]);
      expect(d.paths, isNull);
    });
  });

  group('comparison', () {
    test('a side without them gets the lines when another has them', () {
      final c = ComparisonReportData.build([
        ComparisonSideInput('A', [
          _input(1, ['direct', 'direct', 'relay', 'lost'], up: -2, relays: true)
        ]),
        ComparisonSideInput('B', [
          _input(2, ['direct', 'lost'])
        ]),
      ], base: (
        lat: baseLat,
        lon: baseLon
      ));
      final b = c.sides[1].data;
      expect(b.paths!.viaRelay, 0);
      expect(pathText(b.paths!), 'Direct 50% · no contact 50%');
      expect(b.bothWays!.outMarginDb, isNull);
      expect(bothWaysShort(b.bothWays!), 'Out not measured · Back +10 dB');
      expect(c.sides[0].data.bothWays!.outMarginDb, closeTo(5.5, 0.01));
    });

    test('a side that sent nothing still gets both rows', () {
      final c = ComparisonReportData.build([
        ComparisonSideInput('A', [
          _input(1, ['direct', 'relay'], up: -2, relays: true)
        ]),
        ComparisonSideInput('B', [_input(2, const [])]),
      ], base: (
        lat: baseLat,
        lon: baseLon
      ));
      expect(
          linkLineShortRows(c.sides[1].data), [noDirectAnswers, noPingsOnAir]);
    });

    test('no side has them: none', () {
      final c = ComparisonReportData.build([
        testSide('A', 1, 300, 2),
        testSide('B', 2, 500, 4),
      ], base: (
        lat: baseLat,
        lon: baseLon
      ));
      expect(anyLinkLines(c.sides.map((s) => s.data)), isFalse);
    });
  });

  group('loader', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('session 32 has no lines', () async {
      final s = await seedSession32(db);
      final d = (await FieldReportLoader(db).session(s.sessionId))!;
      expect(d.hasLinkLines, isFalse);
    });

    test('test mesh session 32 reads relays and both legs', () async {
      final s = await seedSession32(db, testMesh: true);
      final d = (await FieldReportLoader(db).session(s.sessionId))!;
      final b = d.bothWays!;
      expect(b.outMarginDb! - b.backMarginDb!, closeTo(-6, 0.01));
      expect(b.weakSide, 'out is the weak side');
      // 12 direct + 6 via Solar + 10 timeouts + 1 relay-only receipt.
      final p = d.paths!;
      expect((p.onAir, p.direct, p.viaRelay, p.lost), (29, 12, 6, 11));
      expect(pathText(p), 'Direct 41% · via relay 21% · no contact 38%');
    });
  });
}
