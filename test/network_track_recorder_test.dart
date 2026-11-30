// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// A network drive's GPS track (thinned: 10 m or 15 s) and the spans when
// the phone's Bluetooth link to its node was down.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/network_track_recorder.dart';

import 'fakes/fake_location_backend.dart';
import 'fakes/fake_mesh_radio.dart';

void main() {
  late AppDatabase db;
  late FakeMeshRadio radio;
  late StreamController<Position> positions;
  late NetworkTrackRecorder rec;
  late DateTime now;
  late int session;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    radio = FakeMeshRadio();
    positions = StreamController<Position>.broadcast();
    now = DateTime(2026, 11, 20, 10);
    rec = NetworkTrackRecorder(
        db: db, positions: positions.stream, radio: radio, clock: () => now);
    final map = await db.createCoverageMap(name: 'D', kind: MapKind.network);
    session =
        await db.createSession(coverageMapId: map, mode: SessionMode.network);
  });

  tearDown(() async {
    await rec.dispose();
    await positions.close();
    await radio.dispose();
    await db.close();
  });

  Future<void> fix(double lat, double lon, {int afterSec = 1}) async {
    now = now.add(Duration(seconds: afterSec));
    positions.add(FakeLocationBackend.at(lat, lon));
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  test('keeps a fix every 10 m or 15 s, whichever first', () async {
    await rec.start(session);
    await fix(33.70000, -116.2); // first: kept
    await fix(33.70003, -116.2); // ~3 m, 1 s: dropped
    await fix(33.70012, -116.2); // ~13 m: kept
    await fix(33.70013, -116.2, afterSec: 5); // dropped
    await fix(33.70013, -116.2, afterSec: 16); // 15 s passed: kept
    await rec.stop();
    final pts = await db.getTrackPoints(session);
    expect(pts.map((p) => p.lat), [33.70000, 33.70012, 33.70013]);
    expect(pts.first.accuracyM, 8);
    await fix(33.8, -116.2);
    expect(await db.getTrackPoints(session), hasLength(3),
        reason: 'nothing after stop');
  });

  test('link gaps open on a drop, close on reconnect and at the end', () async {
    await rec.start(session);
    now = now.add(const Duration(seconds: 30));
    radio.setState(RadioConnectionState.disconnected);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    now = now.add(const Duration(seconds: 20));
    radio.setState(RadioConnectionState.ready);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    now = now.add(const Duration(minutes: 1));
    radio.setState(RadioConnectionState.disconnected);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    now = now.add(const Duration(seconds: 5));
    await rec.stop();
    final gaps = await db.getLinkGaps(session);
    expect(gaps, hasLength(2));
    expect(gaps[0].end!.difference(gaps[0].start).inSeconds, 20);
    expect(gaps[1].end!.difference(gaps[1].start).inSeconds, 5,
        reason: 'closed at the session end');
  });

  test('starting with the link down opens a gap', () async {
    radio.setState(RadioConnectionState.disconnected);
    await rec.start(session);
    expect((await db.getLinkGaps(session)).single.end, isNull);
  });
}
