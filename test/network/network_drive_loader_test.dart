// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Loading a network map's drives from the database and analysing them
// (phase 4): receptions, track and link gaps per session, the grid anchored
// at the map's first fix, density limited to drives recorded with Pro (D3).

import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/services/network/network_drive_loader.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import 'net_fixtures.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> session(int mapId, DateTime start,
          {bool pro = false, bool active = false}) async =>
      db.createSession(
          coverageMapId: mapId,
          name: '',
          mode: SessionMode.network,
          recordedWithPro: pro);

  Future<void> row(int session, num s, int from,
      {int hops = 0, int? relay, double east = 0, String? kind}) async {
    final node = await db.getNodeByMeshId(from) ??
        await db.upsertNode(nodeId: from).then((_) => db.getNodeByMeshId(from));
    final p = at(east);
    await db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: session,
      timestamp: sec(s),
      direction: PacketDirection.rx,
      sourceNodeId: node!.id,
      packetType: PacketType.position,
      rxSnr: const Value(5),
      rxRssi: const Value(-100),
      hopCount: Value(hops),
      relayNode: Value(relay),
      fromNodeNum: Value(from),
      rxLat: Value(p.lat),
      rxLon: Value(p.lon),
      sourceKind: Value(kind ?? SourceKind.passive),
    ));
  }

  Future<void> drive(int session, num fromS, num toS) async {
    for (final f in straightDrive(fromS: fromS, toS: toS, every: 5)) {
      await db.insertTrackPoint(
          sessionId: session,
          at: f.time,
          lat: f.lat,
          lon: f.lon,
          accuracyM: f.accuracyM);
    }
  }

  test('loads receptions, track and link gaps per drive', () async {
    final map =
        await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
    final s1 = await session(map, sec(0));
    final s2 = await session(map, sec(1000), pro: true);
    await drive(s1, 0, 300);
    await drive(s2, 1000, 1300);
    await row(s1, 10, 0x11110029);
    await row(s1, 20, 0x22220077, hops: 1, relay: 0x29);
    await row(s1, 30, 0x99, kind: SourceKind.traceroute); // not a reception
    await row(s1, 40, 0x1234); // our own node
    await row(s2, 1010, 0x11110029);
    await db.openLinkGap(s2, sec(1100));
    await db.closeLinkGaps(s2, sec(1150));
    await db.openLinkGap(s2, sec(1200)); // still open

    final drives =
        await db.loadNetworkDrives(map, own: {0x1234}, now: sec(1250));
    expect(drives.map((d) => d.sessionId), [s1, s2]);
    expect(drives[0].receptions.map((r) => r.fromNodeNum),
        [0x11110029, 0x22220077]);
    expect(drives[0].track, hasLength(61));
    expect(drives[1].linkDown.map((g) => g.duration.inSeconds), [50, 50]);
  });

  test('analysis: grid at the first fix; density for Pro drives only',
      () async {
    final map =
        await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
    final free = await session(map, sec(0));
    final pro = await session(map, sec(1000), pro: true);
    await drive(free, 0, 300);
    await drive(pro, 1000, 1300);
    await row(free, 10, 0x11110029, east: 150);
    await row(free, 20, 0x22220077, hops: 1, relay: 0x29, east: 300);
    await row(pro, 1010, 0x33330011, east: 150);

    final drives = await db.loadNetworkDrives(map);
    final first = drives.first.track.first;
    final all = buildNetworkMapReport(drives, proSessions: {free, pro});
    expect(all.analysis.density.grid.originLat, first.lat);
    expect(all.analysis.density.grid.originLon, first.lon);
    expect(all.density.cellsWith(0x11110029), isNotEmpty);
    expect(all.combined.uniqueNodes, 2);
    expect(all.nodeCounts[free], (direct: 1, viaRelay: 1));
    expect(all.mapNodeCounts, (direct: 2, viaRelay: 1));

    // Pro lapsed: only the drive recorded with Pro keeps density/filter.
    final lapsed = buildNetworkMapReport(drives, proSessions: {pro});
    expect(lapsed.proAvailable, isTrue);
    expect(lapsed.density.cellsWith(0x11110029), isEmpty);
    expect(lapsed.density.cellsWith(0x33330011), isNotEmpty);
    expect(lapsed.filterFor(0x11110029).receptions, isEmpty);
    expect(lapsed.filterFor(0x33330011).receptions, hasLength(1));
    // Summary and map stay free: the same either way.
    expect(lapsed.combined.uniqueNodes, all.combined.uniqueNodes);

    // Recorded free and not Pro now: no density at all.
    final none = buildNetworkMapReport(drives, proSessions: {});
    expect(none.proAvailable, isFalse);
    expect(none.density.cells, isEmpty);
  });

  test('a few hours of driving: measured, and the same off the UI isolate',
      () async {
    final rnd = Random(3);
    final drives = <NetworkDrive>[];
    for (var session = 1; session <= 2; session++) {
      final startS = (session - 1) * 20000;
      final track = <TrackFix>[];
      final recs = <NetReception>[];
      var east = 0.0, north = 0.0, heading = rnd.nextDouble() * 2 * pi;
      for (var s = 0; s < 2 * 3600; s++) {
        heading += (rnd.nextDouble() - 0.5) * 0.05;
        east += cos(heading) * 12;
        north += sin(heading) * 12;
        track.add(fixAt(startS + s, east, north: north, session: session));
        if (s % 7 == 0) {
          final node = 0x10000 + rnd.nextInt(150);
          recs.add(rx(startS + s, node,
              east: east,
              north: north,
              hops: rnd.nextInt(4) == 0 ? 1 : 0,
              relay: 0x10000 + rnd.nextInt(150) & 0xff,
              session: session));
        }
      }
      drives.add(NetworkDrive(
          sessionId: session,
          start: sec(startS),
          end: sec(startS + 2 * 3600),
          track: track,
          receptions: recs));
    }
    final sw = Stopwatch()..start();
    final sync = buildNetworkMapReport(drives, proSessions: {1, 2});
    sw.stop();
    // ignore: avoid_print
    print('network map analysis: 2 × 2 h at 1 Hz (14,400 fixes, '
        '${drives.fold(0, (n, d) => n + d.receptions.length)} receptions) '
        'in ${sw.elapsedMilliseconds} ms');
    expect(sw.elapsed, lessThan(const Duration(seconds: 10)));

    final off = await analyzeNetworkMap(drives, proSessions: {1, 2});
    expect(off.combined.uniqueNodes, sync.combined.uniqueNodes);
    expect(off.combined.coverage.coveredM,
        closeTo(sync.combined.coverage.coveredM, 1e-6));
    expect(off.density.cells.length, sync.density.cells.length);
  });
}
