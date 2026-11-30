// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/network/network_stops.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';

import 'net_fixtures.dart';

void main() {
  test('a steady drive has no stops', () {
    expect(findStops(straightDrive(fromS: 0, toS: 1200)), isEmpty);
  });

  test('parked 5 min with GPS jitter is one stop, marker where it parked', () {
    final rnd = Random(1);
    final track = [
      ...straightDrive(fromS: 0, toS: 60), // ends at 900 m
      for (var s = 61; s <= 360; s++)
        fixAt(s, 900 + rnd.nextDouble() * 10 - 5,
            north: rnd.nextDouble() * 10 - 5),
      ...straightDrive(fromS: 361, toS: 420, startEast: 915),
    ];
    final stops = findStops(track);
    expect(stops, hasLength(1));
    final s = stops.single;
    expect(s.minutes, inInclusiveRange(4, 5));
    expect(s.start.isBefore(sec(62)), isTrue);
    expect(s.end.isAfter(sec(359)), isTrue);
    final c = at(900);
    expect(geoDistanceM(s.lat, s.lon, c.lat, c.lon), lessThan(10));
    expect(s.sessionId, 1);
  });

  test('2 min parked is not a stop', () {
    final track = [
      ...straightDrive(fromS: 0, toS: 60),
      for (var s = 61; s <= 180; s++) fixAt(s, 900),
      ...straightDrive(fromS: 181, toS: 240, startEast: 915),
    ];
    expect(findStops(track), isEmpty);
  });

  test('a gap with no fixes while parked (distance filter) is a stop', () {
    final track = [
      ...straightDrive(fromS: 0, toS: 100),
      fixAt(400, 1505), // 5 m on, 5 min later
      ...straightDrive(fromS: 401, toS: 460, startEast: 1520),
    ];
    final stops = findStops(track);
    expect(stops, hasLength(1));
    // The fix a second earlier (15 m back) is within 30 m too.
    expect(stops.single.start, sec(99));
    expect(stops.single.end, sec(400));
    expect(stops.single.minutes, 5);
  });

  test('displacement, not speed: creeping under 30 m in 3 min is a stop', () {
    // 8 m/min with 1 Hz fixes (GPS speed would read > 0 throughout).
    final creep = [for (var s = 0; s <= 300; s++) fixAt(s, s * 8 / 60)];
    expect(findStops(creep), hasLength(1));
    // 15 m/min covers 45 m in 3 min: moving.
    final walk = [for (var s = 0; s <= 300; s++) fixAt(s, s * 15 / 60)];
    expect(findStops(walk), isEmpty);
  });

  test('two stops on one drive', () {
    final track = [
      ...straightDrive(fromS: 0, toS: 30),
      for (var s = 31; s <= 250; s++) fixAt(s, 450),
      ...straightDrive(fromS: 251, toS: 300, startEast: 465),
      for (var s = 301; s <= 700; s++) fixAt(s, 1215),
      ...straightDrive(fromS: 701, toS: 720, startEast: 1230),
    ];
    final stops = findStops(track);
    expect(stops.map((s) => s.minutes), [3, 6]);
  });

  test('inStop finds times within any stop', () {
    final stops = [
      NetworkStop(sessionId: 1, start: sec(100), end: sec(300), lat: 0, lon: 0),
      NetworkStop(sessionId: 1, start: sec(500), end: sec(900), lat: 0, lon: 0),
    ];
    expect(inStop(sec(99), stops), isFalse);
    expect(inStop(sec(100), stops), isTrue);
    expect(inStop(sec(300), stops), isTrue);
    expect(inStop(sec(400), stops), isFalse);
    expect(inStop(sec(700), stops), isTrue);
    expect(inStop(sec(901), stops), isFalse);
    expect(inStop(sec(1), const []), isFalse);
  });
}
