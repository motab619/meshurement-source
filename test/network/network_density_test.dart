// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/network/network_density.dart';
import 'package:mesh_analyzer/services/network/network_grid.dart';
import 'package:mesh_analyzer/services/network/network_paintable.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';

import 'net_fixtures.dart';

void main() {
  const a = 0x1111, b = 0x2222;
  final grid = NetworkGrid(lat0, lon0);

  NetworkDensity density(List<NetworkDrive> drives) => networkDensity(drives,
      paintable: NetworkPaintable.fromReceptions(
          [for (final d in drives) ...d.receptions]),
      grid: grid);

  Set<int> nodesAt(NetworkDensity d, double east) =>
      d.cells[grid.cellOf(at(east).lat, at(east).lon)]?.nodes ?? {};

  test('grid: 150 m cells, centre and bounds round-trip', () {
    expect(grid.cellMeters, 150);
    expect(grid.cellOf(at(10).lat, at(10).lon), (0, 0));
    expect(grid.cellOf(at(160).lat, at(160).lon), (1, 0));
    expect(grid.cellOf(at(-10).lat, at(-10).lon), (-1, 0));
    final c = grid.centerOf((3, -2));
    expect(grid.cellOf(c.lat, c.lon), (3, -2));
    final b = grid.boundsOf((0, 0));
    expect(geoDistanceM(b.south, b.west, b.south, b.east), closeTo(150, 0.5));
  });

  test('a fix is credited within 250 m ...', () {
    // 15 m/s: 225 m at 15 s; the 300–450 m cell is all beyond 250 m.
    final d = density([
      NetworkDrive(
          sessionId: 1,
          start: t0,
          track: straightDrive(fromS: 0, toS: 60),
          receptions: [rx(0, a, east: 0)]),
    ]);
    expect(nodesAt(d, 0), {a});
    expect(nodesAt(d, 200), {a});
    expect(nodesAt(d, 350), isEmpty);
  });

  test('... and within 60 s', () {
    // 2 m/s: 120 m at 60 s, 140 m at 70 s, both within 500 m.
    final track = straightDrive(fromS: 0, toS: 70, speed: 2);
    final d = networkDensity([
      NetworkDrive(
          sessionId: 1, start: t0, track: track, receptions: [rx(0, a)]),
    ],
        paintable: NetworkPaintable([a]),
        grid: NetworkGrid(lat0, lon0, cellMeters: 10));
    final g = d.grid;
    Set<int>? cell(num s) {
      final f = track.firstWhere((f) => f.time == sec(s));
      return d.cells[g.cellOf(f.lat, f.lon)]?.nodes;
    }

    expect(cell(60), {a});
    expect(cell(70), isNull);
  });

  test('a fix before the reception is credited too (±60 s)', () {
    final d = density([
      NetworkDrive(
          sessionId: 1,
          start: t0,
          track: straightDrive(fromS: 0, toS: 60),
          receptions: [rx(15, a, east: 225)]),
    ]);
    expect(nodesAt(d, 0), {a});
  });

  test('cells union nodes across drives', () {
    final d = density([
      NetworkDrive(
          sessionId: 1,
          start: t0,
          track: straightDrive(fromS: 0, toS: 20),
          receptions: [rx(0, a)]),
      NetworkDrive(
          sessionId: 2,
          start: sec(3600),
          track: straightDrive(fromS: 3600, toS: 3620, session: 2),
          receptions: [rx(3600, b, session: 2)]),
    ]);
    expect(nodesAt(d, 0), {a, b});
    expect(d.maxCount, 2);
    expect(d.cellsWith(b).map((c) => c.key), contains((0, 0)));
  });

  test('relays paint, unpaintable receptions add nothing', () {
    final d = density([
      NetworkDrive(
          sessionId: 1,
          start: t0,
          track: straightDrive(fromS: 0, toS: 5),
          receptions: [
            rx(0, a), // direct: a is in the direct set
            rx(1, 0xdead, hops: 2, relay: a & 0xff), // paints for a
            rx(2, 0xbeef, hops: 1, relay: 0x99), // no direct node 0x99
            rx(3, 0xcafe, hops: 1, relay: null), // no relay byte
          ]),
    ]);
    expect(nodesAt(d, 0), {a});
  });

  test('receptions without a position or during a stop credit nobody', () {
    final track = [
      ...straightDrive(fromS: 0, toS: 30), // to 450 m
      for (var s = 31; s <= 300; s++) fixAt(s, 450), // parked 4.5 min
      ...straightDrive(fromS: 301, toS: 400, startEast: 465),
    ];
    final d = density([
      NetworkDrive(sessionId: 1, start: t0, track: track, receptions: [
        rx(200, a, east: 450), // during the stop
        rx(10, b, east: null), // no fix
      ]),
    ]);
    expect(d.cells, isEmpty);
  });

  test('fixes during a stop are not credited, moving ones are', () {
    final track = [
      ...straightDrive(fromS: 0, toS: 30), // to 450 m
      for (var s = 31; s <= 300; s++) fixAt(s, 450), // parked 4.5 min
      ...straightDrive(fromS: 301, toS: 400, startEast: 465),
    ];
    // Heard while moving again, close enough in time and place to the
    // parked fixes (250–300 s at 450 m) to credit them if they counted.
    final fine = NetworkGrid(lat0, lon0, cellMeters: 10);
    final d = networkDensity([
      NetworkDrive(
          sessionId: 1,
          start: t0,
          track: track,
          receptions: [rx(310, a, east: 600)]),
    ], paintable: NetworkPaintable([a]), grid: fine);
    Set<int>? cell(double east) =>
        d.cells[fine.cellOf(at(east).lat, at(east).lon)]?.nodes;
    expect(cell(452), isNull, reason: 'the parked spot');
    expect(cell(497), {a}, reason: 'moving again (fix at 495 m)');
  });

  test('fixes worse than 50 m accuracy are skipped', () {
    final track = [
      for (final f in straightDrive(fromS: 0, toS: 20))
        TrackFix(time: f.time, lat: f.lat, lon: f.lon, accuracyM: 80),
    ];
    final d = density([
      NetworkDrive(
          sessionId: 1, start: t0, track: track, receptions: [rx(0, a)]),
    ]);
    expect(d.cells, isEmpty);
  });

  test('large drive: 3 × 4 h at 1 Hz, 200 nodes, runs fast', () {
    final rnd = Random(7);
    final drives = <NetworkDrive>[];
    for (var session = 1; session <= 3; session++) {
      final startS = (session - 1) * 20000;
      final track = <TrackFix>[];
      final recs = <NetReception>[];
      // A meandering drive: heading drifts, 12 m/s.
      var east = 0.0, north = 0.0, heading = rnd.nextDouble() * 2 * pi;
      for (var s = 0; s < 4 * 3600; s++) {
        heading += (rnd.nextDouble() - 0.5) * 0.05;
        east += cos(heading) * 12;
        north += sin(heading) * 12;
        track.add(fixAt(startS + s, east, north: north, session: session));
        if (s % 8 == 0) {
          final node = 0x10000 + rnd.nextInt(200);
          recs.add(rx(startS + s, node,
              east: east,
              north: north,
              hops: rnd.nextInt(4) == 0 ? 1 : 0,
              relay: 0x10000 + rnd.nextInt(200) & 0xff,
              session: session));
        }
      }
      drives.add(NetworkDrive(
          sessionId: session,
          start: sec(startS),
          track: track,
          receptions: recs));
    }
    final sw = Stopwatch()..start();
    final d = density(drives);
    sw.stop();
    // ignore: avoid_print
    print(
        'density: 43,200 fixes, ${drives.fold(0, (n, d) => n + d.receptions.length)} '
        'receptions, ${d.cells.length} cells in ${sw.elapsedMilliseconds} ms');
    expect(d.cells, isNotEmpty);
    expect(d.maxCount, greaterThan(1));
    expect(sw.elapsed, lessThan(const Duration(seconds: 10)));
  });
}
