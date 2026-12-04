// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/network/network_coverage.dart';
import 'package:mesh_analyzer/services/network/network_paintable.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';

import 'net_fixtures.dart';

void main() {
  const a = 0x1111;

  RouteCoverage cover(NetworkDrive d) => routeCoverage(d,
      paintable: NetworkPaintable.fromReceptions(d.receptions));

  test('no route: no percentage', () {
    final c = cover(NetworkDrive(sessionId: 1, start: t0));
    expect(c.coveredPercent, isNull);
    expect(c.label, isNull);
    expect(c.totalM, 0);
  });

  test('a step is covered within ±60 s and 250 m of a paintable reception', () {
    // 15 m/s for 600 s (9 km); heard every 30 s for the first 300 s.
    final c = cover(NetworkDrive(
      sessionId: 1,
      start: t0,
      track: straightDrive(fromS: 0, toS: 600),
      receptions: [for (var s = 0; s <= 300; s += 30) rx(s, a, east: s * 15.0)],
    ));
    expect(c.totalM, closeTo(9000, 20));
    // Covered up to 250 m (16.7 s) past the last reception at 4500 m.
    expect(c.coveredM, closeTo(4750, 16));
    expect(c.coveredPercent, closeTo(4750 / 9000 * 100, 0.3));
    expect(c.radioOfflineM, 0);
    expect(c.noGpsM, 0);
    expect(c.label, matches(r'^5[23] % covered$'));
    expect(c.segments.map((s) => s.state),
        [RouteStepState.covered, RouteStepState.uncovered]);
  });

  test('the time window binds when driving slowly', () {
    // 2 m/s: the reception at 0 s covers steps with midpoints up to 60 s.
    final c = cover(NetworkDrive(
      sessionId: 1,
      start: t0,
      track: straightDrive(fromS: 0, toS: 200, speed: 2),
      receptions: [rx(0, a)],
    ));
    expect(c.coveredM, closeTo(120, 2));
  });

  test('unpaintable receptions cover nothing', () {
    final c = cover(NetworkDrive(
      sessionId: 1,
      start: t0,
      track: straightDrive(fromS: 0, toS: 60),
      receptions: [rx(0, 0xdead, hops: 1, relay: 0x42)],
    ));
    expect(c.coveredM, 0);
    expect(c.coveredPercent, 0);
  });

  test('link down: unknown, out of the percentage, reported apart', () {
    final c = cover(NetworkDrive(
      sessionId: 1,
      start: t0,
      track: straightDrive(fromS: 0, toS: 600),
      receptions: [for (var s = 0; s <= 600; s += 20) rx(s, a, east: s * 15.0)],
      linkDown: [TimeSpan(sec(300), sec(318))],
    ));
    expect(c.radioOfflineM, closeTo(18 * 15, 15.1));
    expect(c.coveredPercent, 100);
    expect(c.radioOfflinePercent, closeTo(3, 0.2));
    expect(c.label, '100 % covered · 3 % radio offline');
    final grey = c.segments.where((s) => s.state.unknown).single;
    expect(grey.state, RouteStepState.radioOffline);
    expect(grey.points.length, greaterThan(2));
    expect(grey.start.isAfter(sec(298)) && grey.end.isBefore(sec(320)), isTrue);
  });

  test('fixes worse than 50 m are skipped and the step is no-GPS', () {
    final track = [
      for (final f in straightDrive(fromS: 0, toS: 300))
        f.time.isAfter(sec(100)) && f.time.isBefore(sec(130))
            ? TrackFix(time: f.time, lat: f.lat, lon: f.lon, accuracyM: 90)
            : f,
    ];
    final c = cover(NetworkDrive(
        sessionId: 1, start: t0, track: track, receptions: [rx(0, a)]));
    // One step from 100 s to 130 s, 450 m.
    expect(c.noGpsM, closeTo(450, 2));
    expect(c.totalM, closeTo(4500, 10));
    expect(c.noGpsPercent, closeTo(10, 0.1));
    expect(c.label, contains('10 % no GPS'));
  });

  test('a fix gap while moving is no-GPS; a gap while parked is not', () {
    final moving = cover(NetworkDrive(sessionId: 1, start: t0, track: [
      ...straightDrive(fromS: 0, toS: 100),
      ...straightDrive(fromS: 200, toS: 300, startEast: 3000),
    ]));
    expect(moving.noGpsM, closeTo(1500, 5));

    final parked = cover(NetworkDrive(sessionId: 1, start: t0, track: [
      ...straightDrive(fromS: 0, toS: 100),
      ...straightDrive(fromS: 400, toS: 500, startEast: 1510),
    ]));
    expect(parked.noGpsM, 0);
  });

  test('stop receptions still cover', () {
    final c = cover(NetworkDrive(
      sessionId: 1,
      start: t0,
      track: [
        ...straightDrive(fromS: 0, toS: 20),
        for (var s = 21; s <= 300; s++) fixAt(s, 300),
        ...straightDrive(fromS: 301, toS: 320, startEast: 315),
      ],
      receptions: [rx(290, a, east: 300)],
    ));
    // Steps from 230 s to 350 s that are within 500 m: the parked ones and
    // the first moving ones.
    expect(c.coveredM, greaterThan(0));
  });

  test('combine adds drives up', () {
    NetworkDrive drive(int id, int startS, bool heard) => NetworkDrive(
          sessionId: id,
          start: sec(startS),
          track: straightDrive(fromS: startS, toS: startS + 100, session: id),
          receptions: [
            if (heard)
              for (var s = startS; s <= startS + 100; s += 20)
                rx(s, a, east: (s - startS) * 15.0, session: id),
          ],
        );
    final one = cover(drive(1, 0, true));
    final two = cover(drive(2, 1000, false));
    final both = RouteCoverage.combine([one, two]);
    expect(both.totalM, closeTo(3000, 10));
    expect(both.coveredPercent, closeTo(50, 0.1));
    expect(both.segments, hasLength(2));
    expect(both.segments.map((s) => s.sessionId), [1, 2]);
  });
}
