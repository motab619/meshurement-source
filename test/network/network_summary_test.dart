// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/network/network_grid.dart';
import 'package:mesh_analyzer/services/network/network_summary.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';

import 'net_fixtures.dart';

void main() {
  const a = 0x1101, b = 0x2202, c = 0x3303, d = 0x4404, e = 0x5505;
  const parkedOnly = 0x6606, stranger = 0x7707, me = 0x0909;

  /// 10 km east at 15 m/s with a 5 min stop at 3000 m, ending at 10 km.
  List<TrackFix> track({int session = 1, int offset = 0}) => [
        ...straightDrive(fromS: offset, toS: offset + 200, session: session),
        for (var s = offset + 201; s <= offset + 500; s++)
          fixAt(s, 3000, session: session),
        ...straightDrive(
            fromS: offset + 501,
            toS: offset + 501 + 466,
            startEast: 3015,
            session: session),
      ];

  NetworkDrive drive1() => NetworkDrive(
        sessionId: 1,
        start: t0,
        end: sec(1000),
        track: track(),
        receptions: [
          rx(10, a, east: 150, snr: 4),
          rx(60, b, east: 900, snr: -3),
          rx(100, c, east: 1500, snr: 1),
          // A relayed packet heard from a: paints for a, at a's SNR.
          rx(120, stranger, east: 1800, hops: 2, relay: a & 0xff, snr: 9.5),
          rx(300, parkedOnly, east: 3000, snr: 2), // during the stop
          rx(600, d, east: 4500, snr: 0),
          rx(800, e, east: 7500, snr: -8),
          rx(900, 0xbad, east: 9000, hops: 1, relay: 0x99), // unpaintable
          rx(950, me, east: 9500, snr: 20), // our own node
        ],
      );

  test('per-drive KPIs', () {
    final m = NetworkMapAnalysis.analyze([drive1()],
        exclude: {me}, names: {a: 'Ridge Router'});
    final s = m.perDrive[1]!;
    expect(s.routeM, closeTo(10000, 20));
    // Paintable: a (direct + as relay), b, c, d, e, parkedOnly.
    expect(s.uniqueNodes, 6);
    // Per km, stops excluded: 5 nodes over 10 km.
    expect(s.nodesPerUnit, closeTo(0.5, 0.01));
    expect(s.unitLabel, 'km');
    expect(s.strongest!.node, a);
    expect(s.strongest!.snr, 9.5);
    expect(s.strongest!.direct, isFalse, reason: 'heard as a relay');
    expect(s.strongestName, 'Ridge Router');
    expect(s.duration, const Duration(seconds: 1000));
    expect(s.stops, hasLength(1));
    expect(s.stops.single.minutes, 5);
    // Hop mix counts every reception, paintable or not.
    expect(s.hopMix.total, 9);
    expect(s.hopMix.countFor(0), 7);
    expect(s.hopMix.countFor(1), 1);
    expect(s.hopMix.countFor(3), 0);
    expect(s.hopMix.countFor(2), 1);
    expect(s.hopMix.percentFor(0), closeTo(77.8, 0.1));
    expect(s.coverage.coveredPercent, isNotNull);
  });

  test('nodes per mile', () {
    final m =
        NetworkMapAnalysis.analyze([drive1()], exclude: {me}, miles: true);
    expect(m.combined.nodesPerUnit, closeTo(5 / (10000 / metresPerMile), 0.02));
    expect(m.combined.unitLabel, 'mi');
  });

  test('our own node never paints or counts as strongest', () {
    final m = NetworkMapAnalysis.analyze([drive1()], exclude: {me});
    expect(m.paintable.directNodes, isNot(contains(me)));
    expect(m.combined.strongest!.node, isNot(me));
  });

  test('strongest without names leaves the name out', () {
    final m = NetworkMapAnalysis.analyze([drive1()], exclude: {me});
    expect(m.combined.strongestName, isNull);
  });

  test('a short route gives no rate', () {
    final m = NetworkMapAnalysis.analyze([
      NetworkDrive(
          sessionId: 1,
          start: t0,
          track: straightDrive(fromS: 0, toS: 10),
          receptions: [rx(0, a)]),
    ]);
    expect(m.combined.routeM, lessThan(minRouteForRateM));
    expect(m.combined.nodesPerUnit, isNull);
    expect(m.combined.uniqueNodes, 1);
  });

  test('combined across drives: relays resolve against the whole map', () {
    // Drive 2 hears only a relayed packet through a; a was heard directly
    // on drive 1 only.
    final d2 = NetworkDrive(
      sessionId: 2,
      start: sec(5000),
      end: sec(5300),
      track: straightDrive(fromS: 5000, toS: 5300, session: 2),
      receptions: [
        rx(5100, stranger,
            east: 1500, hops: 1, relay: a & 0xff, snr: 3, session: 2),
      ],
    );
    final m = NetworkMapAnalysis.analyze([drive1(), d2], exclude: {me});
    expect(m.perDrive[2]!.uniqueNodes, 1);
    expect(m.combined.uniqueNodes, 6);
    expect(m.combined.duration, const Duration(seconds: 1300));
    expect(m.combined.routeM, closeTo(10000 + 4500, 30));
    expect(m.combined.stops, hasLength(1));
    expect(m.combined.hopMix.total, 10);
  });

  test('tap-to-filter: a node\'s receptions and density cells', () {
    final m = NetworkMapAnalysis.analyze([drive1()], exclude: {me});
    final f = m.filterFor(a);
    expect(f.receptions.map((p) => p.reception.fromNodeNum), [a, stranger]);
    expect(f.densityCells, isNotEmpty);
    expect(f.densityCells.every((c) => c.nodes.contains(a)), isTrue);
    final hue = NetworkGrid(lat0, lon0, cellMeters: 50);
    expect(f.receptionCells(hue), {
      hue.cellOf(at(150).lat, at(150).lon),
      hue.cellOf(at(1800).lat, at(1800).lon),
    });
    // A node only heard while parked has receptions but no density.
    final p = m.filterFor(parkedOnly);
    expect(p.receptions, hasLength(1));
    expect(p.densityCells, isEmpty);
    // A node that never painted has nothing.
    expect(m.filterFor(0xbad).receptions, isEmpty);
  });

  test('a recording drive uses its last fix as the end', () {
    final dr = NetworkDrive(
        sessionId: 1, start: t0, track: straightDrive(fromS: 0, toS: 90));
    expect(dr.duration, const Duration(seconds: 90));
  });
}
