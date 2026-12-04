// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// All drives: every Survey drive of every Survey map together. Sessions
// from several maps, a relay resolved across maps, the two meshes kept
// apart, the node list and one node's selection (heard directly, through
// a relay, relayed by it), the Pro rule and the database reads.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/services/network/all_drives.dart';
import 'package:mesh_analyzer/services/network/network_meshes.dart';
import 'package:mesh_analyzer/ui/widgets/network/all_drives_providers.dart';
import 'package:mesh_analyzer/utils/constants.dart';

const mt = meshMeshtastic, mc = meshMeshCore;
const lon = -116.2;

PacketEvent e(int id, int session, int from, double lat,
        {double snr = 5, int hops = 0, int? relay}) =>
    PacketEvent(
      id: id,
      sessionId: session,
      timestamp: DateTime(2026, 11, 20, 9, id),
      direction: PacketDirection.rx,
      sourceNodeId: 1,
      rxSnr: snr,
      hopCount: hops,
      relayNode: relay ?? (hops == 0 ? from & 0xff : null),
      rxLat: lat,
      rxLon: lon,
      packetType: PacketType.position,
      channelIndex: 0,
      viaMqtt: false,
      sourceKind: SourceKind.passive,
      fromNodeNum: from,
    );

Session s(int id, int map, String protocol,
        {bool pro = false, String mode = SessionMode.network}) =>
    Session(
      id: id,
      coverageMapId: map,
      name: '',
      startedAt: DateTime(2026, 11, 20, 8 + id),
      endedAt: DateTime(2026, 11, 20, 9 + id),
      isActive: false,
      hwAntenna: '',
      hwNodeModel: '',
      hwNotes: '',
      loraPreset: 'LONG_FAST',
      protocol: protocol,
      pingIntervalSec: 0,
      packetAirtimeMs: 0,
      beaconKind: '',
      beaconIntervalSec: 0,
      rangeTestActive: false,
      packetCount: 0,
      mode: mode,
      recordedWithPro: pro,
    );

// Nodes: A (..29) heard directly on map 1; B relayed by A on map 2;
// C (..29 on MeshCore) on map 2's MeshCore drive.
const nodeA = 0x11110029, nodeB = 0x22220077, nodeC = 0x33330029;

void main() {
  group('buildAllDrivesData', () {
    final sessions = [s(1, 10, mt), s(2, 20, mt), s(3, 20, mc)];
    final events = [
      e(1, 1, nodeA, 33.70001, snr: 6),
      e(2, 1, nodeA, 33.70101, snr: -2),
      // Map 2: B's packet relayed by ..29. A was heard directly only on
      // map 1: on one map this wouldn't paint, across maps it does.
      e(3, 2, nodeB, 33.80001, snr: 1, hops: 2, relay: 0x29),
      e(4, 2, nodeB, 33.80101, snr: 3),
      // MeshCore: C ends in ..29 too and is heard directly; a MeshCore
      // packet relayed by ..29 is C's, never the Meshtastic A's.
      e(5, 3, nodeC, 33.90001, snr: 4),
      e(6, 3, 0x44440055, 33.90101, snr: 0, hops: 1, relay: 0x29),
    ];
    final data = buildAllDrivesData(events, sessions);

    test('every drive of every map, as one set', () {
      expect(data.sessions.map((x) => x.id), [1, 2, 3]);
      expect(data.mapCount, 2);
      expect(data.packets, 6);
      expect(data.meshes, [mt, mc]);
      expect(data.map.allCells, isNotEmpty);
    });

    test('a relay byte resolves against nodes heard on another map', () {
      final relayed = data.map.receptions.singleWhere((r) => r.eventId == 3);
      expect(relayed.paintsFor, nodeA);
      final a = data.node((mesh: mt, node: nodeA))!;
      expect(a.relayed, 1);
      expect(a.packets, 2);
      expect(a.direct, 2);
      expect(a.drives, 2); // heard on drive 1, relayed on drive 2
      expect(a.bestMarginDb, greaterThan(20));
    });

    test('meshes are kept apart', () {
      // The MeshCore packet relayed by ..29 goes to the MeshCore C, never
      // the Meshtastic A.
      final mcRelayed = data.map.receptions.singleWhere((r) => r.eventId == 6);
      expect(mcRelayed.paintsFor, nodeC);
      expect(data.node((mesh: mt, node: nodeC)), isNull);
      expect(data.node((mesh: mc, node: nodeC))!.relayed, 1);
      expect(data.node((mesh: mc, node: nodeA)), isNull);
    });

    test('the list: most heard first, counts per node', () {
      expect(data.nodes.first.nodeNum, anyOf(nodeA, nodeB));
      final b = data.node((mesh: mt, node: nodeB))!;
      expect(b.packets, 2);
      expect(b.direct, 1);
      expect(b.relayed, 0);
      final counts = [for (final n in data.nodes) n.packets];
      expect(counts, [...counts]..sort((x, y) => y.compareTo(x)));
    });

    test('search by name or id', () {
      String label(int n) => n == nodeA ? 'Ridge' : hexNodeId(n);
      expect(data.search('ridge', label).single.nodeNum, nodeA);
      expect(data.search('!22220077', label).single.nodeNum, nodeB);
      expect(data.search('0029', label).map((n) => n.nodeNum).toSet(),
          {nodeA, nodeC});
      expect(data.search('', label), hasLength(data.nodes.length));
    });

    test('one node: direct, through a relay, relayed by it', () {
      final a = data.select((mesh: mt, node: nodeA));
      expect(a.direct, isNotEmpty);
      expect(a.direct.every((c) => !c.viaRelayOnly), isTrue);
      expect(a.viaRelay, isEmpty);
      expect(a.relayedBy, hasLength(1));
      expect(a.relayedBy.single.contains(33.80001, lon), isTrue);
      expect(a.points, hasLength(3));

      final b = data.select((mesh: mt, node: nodeB));
      expect(b.direct.single.contains(33.80101, lon), isTrue);
      // B's own packet through A: hollow, though it paints for A.
      expect(b.viaRelay.single.viaRelayOnly, isTrue);
      expect(b.viaRelay.single.contains(33.80001, lon), isTrue);
      expect(b.relayedBy, isEmpty);

      // Selection cells sit on the map's own squares.
      final square = data.map.allCells
          .firstWhere((c) => c.contains(33.80001, lon) && c.protocol == mt);
      expect(b.viaRelay.single.key, square.key);
    });

    test('our own nodes never listed', () {
      final mine = buildAllDrivesData(events, sessions, own: {nodeA});
      expect(mine.node((mesh: mt, node: nodeA)), isNull);
      // ..29 now could be ours: the relayed packet doesn't paint.
      expect(mine.map.receptions.singleWhere((r) => r.eventId == 3).paintsFor,
          isNull);
    });

    test('off the UI isolate gives the same', () async {
      final off =
          await buildAllDrivesDataAsync(events, sessions, offThread: true);
      expect(off.nodes.map((n) => (n.mesh, n.nodeNum, n.packets)),
          data.nodes.map((n) => (n.mesh, n.nodeNum, n.packets)));
      expect(off.map.allCells.length, data.map.allCells.length);
    });
  });

  test('showing one node is free (2026-11-30), Pro or not', () {
    expect(
        allDrivesFilterFree([s(1, 1, mt), s(2, 2, mt)], isPro: true), isTrue);
    expect(
        allDrivesFilterFree([s(1, 1, mt, pro: true), s(2, 2, mt)],
            isPro: false),
        isTrue);
    expect(allDrivesFilterFree([s(1, 1, mt)], isPro: false), isTrue);
  });

  test('database: Survey drives of every map, link tests left out', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    Future<int> map(String name, String kind) =>
        db.into(db.coverageMaps).insert(CoverageMapsCompanion.insert(
            name: name, kind: Value(kind), createdAt: DateTime(2026, 11, 1)));
    final m1 = await map('Ridge', MapKind.network);
    final m2 = await map('Canyon', MapKind.network);
    final m3 = await map('Park', MapKind.base);
    Future<int> session(int mapId, String mode) =>
        db.into(db.sessions).insert(SessionsCompanion.insert(
              coverageMapId: mapId,
              startedAt: DateTime(2026, 11, 20, 9),
              mode: Value(mode),
              protocol: const Value(mt),
            ));
    final s1 = await session(m1, SessionMode.network);
    final s2 = await session(m2, SessionMode.network);
    final s3 = await session(m3, SessionMode.base);
    for (final (i, sid) in [s1, s2, s3].indexed) {
      await db.into(db.packetEvents).insert(PacketEventsCompanion.insert(
            sessionId: sid,
            timestamp: DateTime(2026, 11, 20, 9, i),
            direction: PacketDirection.rx,
            sourceNodeId: 1,
            packetType: PacketType.position,
            rxLat: const Value(33.7),
            rxLon: const Value(lon),
            rxSnr: const Value(3),
            hopCount: const Value(0),
            fromNodeNum: Value(0x100 + i),
            sourceKind: const Value(SourceKind.passive),
          ));
      await db.insertTrackPoint(
          sessionId: sid,
          at: DateTime(2026, 11, 20, 9, i),
          lat: 33.7,
          lon: lon);
    }
    final sessions = await db.watchSurveySessions().first;
    expect(sessions.map((x) => x.id), [s1, s2]);
    final events = await db.watchSurveyEvents().first;
    expect(events.map((x) => x.sessionId).toSet(), {s1, s2});
    final track = await db.watchSurveyTrackPoints().first;
    expect(track.map((x) => x.sessionId).toSet(), {s1, s2});
    final data = buildAllDrivesData(events, sessions, trackPoints: track);
    expect(data.mapCount, 2);
    expect(data.nodes, hasLength(2));
  });
}
