// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// One map, two meshes (live view 1.1, package D): a two-node Survey's
// Meshtastic and MeshCore drives painted together, each mesh resolved on
// its own (paint rule D2 per mesh), the route counted once.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/services/network/network_density.dart';
import 'package:mesh_analyzer/services/network/network_drive_loader.dart';
import 'package:mesh_analyzer/services/network/network_links.dart';
import 'package:mesh_analyzer/services/network/network_meshes.dart';
import 'package:mesh_analyzer/services/network/network_paintable.dart';
import 'package:mesh_analyzer/services/network/network_summary.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/services/network_cells.dart';
import 'package:mesh_analyzer/services/network_map_data.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import 'net_fixtures.dart';

const mt = meshMeshtastic, mc = meshMeshCore;

NetReception on(String mesh, NetReception r) => NetReception(
      sessionId: r.sessionId,
      time: r.time,
      fromNodeNum: r.fromNodeNum,
      hops: r.hops,
      relayNode: r.relayNode,
      snr: r.snr,
      lat: r.lat,
      lon: r.lon,
      accuracyM: r.accuracyM,
      mesh: mesh,
    );

void main() {
  group('paint rule D2 per mesh', () {
    const relayMt = 0x11110029; // Meshtastic node ending in 0x29
    const relayMc = 0x29AABB00; // MeshCore node whose key starts 0x29
    const far = 0x22220077;

    test('a relay byte matches only its own mesh\'s direct nodes', () {
      // Only the Meshtastic node ending in 0x29 was heard directly: a
      // MeshCore packet relayed by "..29" must not paint for it.
      final recs = [
        on(mt, rx(0, relayMt)),
        on(mc, rx(1, far, hops: 1, relay: 0x29, session: 2)),
      ];
      final p = NetworkPaintable.fromReceptions(recs);
      expect(p.paintsFor(recs[1]), isNull);
      expect(p.directNodesOf(mt), {relayMt});
      expect(p.directNodesOf(mc), isEmpty);
      // Once a MeshCore node whose key starts 0x29 is heard directly, it does.
      final both = [...recs, on(mc, rx(2, relayMc, session: 2))];
      final q = NetworkPaintable.fromReceptions(both);
      expect(q.paintsFor(both[1]), relayMc);
      expect(q.directNodes, {relayMt, relayMc});
    });

    test('the same byte on both meshes is not ambiguous across them', () {
      final recs = [
        on(mt, rx(0, relayMt)),
        on(mc, rx(0, relayMc, session: 2)),
        on(mt, rx(1, far, hops: 1, relay: 0x29)),
      ];
      expect(NetworkPaintable.fromReceptions(recs).paintsFor(recs[2]), relayMt);
    });

    test('own nodes never paint on either mesh', () {
      const me = 0x29990029; // starts and ends in 0x29
      final recs = [
        on(mt, rx(0, me)),
        on(mc, rx(0, relayMc, session: 2)),
        on(mc, rx(1, far, hops: 1, relay: 0x29, session: 2)),
      ];
      final p = NetworkPaintable.fromReceptions(recs, exclude: {me});
      expect(p.paintsFor(recs[0]), isNull);
      // A byte that could be one of our own nodes is ambiguous: no paint.
      expect(p.paintsFor(recs[2]), isNull);
      expect(p.directNodes, {relayMc});
    });

    test('one-mesh callers (mesh not named) behave as before', () {
      final recs = [rx(0, relayMt), rx(1, far, hops: 1, relay: 0x29)];
      expect(NetworkPaintable.fromReceptions(recs).paintsFor(recs[1]), relayMt);
      final live = LiveNetworkPaintable(seedDirect: [relayMt]);
      expect(live.add(recs[1]), relayMt);
    });
  });

  group('route groups', () {
    NetworkDrive d(int id, String p, num from, num to) => NetworkDrive(
        sessionId: id, protocol: p, start: sec(from), end: sec(to));

    test('two meshes over the same time are one route; the first is it', () {
      final g = driveRouteGroups([d(2, mc, 60, 500), d(1, mt, 0, 600)]);
      expect(g, hasLength(1));
      expect([for (final x in g.single) x.sessionId], [1, 2]);
    });

    test('same mesh, or not at the same time: separate', () {
      expect(driveRouteGroups([d(1, mt, 0, 600), d(2, mt, 100, 500)]),
          hasLength(2));
      expect(driveRouteGroups([d(1, mt, 0, 600), d(2, mc, 700, 900)]),
          hasLength(2));
    });

    test('the merged link is down only when every node was down', () {
      final main = NetworkDrive(
          sessionId: 1,
          protocol: mt,
          start: sec(0),
          end: sec(600),
          linkDown: [TimeSpan(sec(100), sec(300))]);
      final second = NetworkDrive(
          sessionId: 2,
          protocol: mc,
          start: sec(200),
          end: sec(600),
          linkDown: [TimeSpan(sec(250), sec(280))]);
      final m = mergedRouteDrive([main, second]);
      // 100-200: second not recording yet; 250-280: both down.
      expect([
        for (final s in m.linkDown) (s.start, s.end)
      ], [
        (sec(100), sec(200)),
        (sec(250), sec(280)),
      ]);
    });
  });

  group('analysis over both meshes', () {
    // One phone track, two drives (one per mesh) over it.
    List<NetworkDrive> pair(
        {List<NetReception> mtRecs = const [],
        List<NetReception> mcRecs = const []}) {
      final track1 = straightDrive(fromS: 0, toS: 400, speed: 10);
      final track2 = straightDrive(fromS: 0, toS: 400, speed: 10, session: 2);
      return [
        NetworkDrive(
            sessionId: 1,
            protocol: mt,
            start: sec(0),
            end: sec(400),
            track: track1,
            receptions: [for (final r in mtRecs) on(mt, r)]),
        NetworkDrive(
            sessionId: 2,
            protocol: mc,
            start: sec(0),
            end: sec(400),
            track: track2,
            receptions: [for (final r in mcRecs) on(mc, r)]),
      ];
    }

    test('the route is counted once and covered where either mesh heard', () {
      final drives = pair(
        mtRecs: [rx(30, 0xA1, east: 300)],
        mcRecs: [rx(330, 0xC1, east: 3300, session: 2)],
      );
      final one = NetworkMapAnalysis.analyze([drives.first]);
      final both = NetworkMapAnalysis.analyze(drives);
      // Not doubled by the second drive over the same track.
      expect(both.combined.routeM, closeTo(one.combined.routeM, 1));
      expect(both.combined.duration, one.combined.duration);
      // The MeshCore reception covers the end of the route too.
      expect(both.combined.coverage.coveredM,
          greaterThan(one.combined.coverage.coveredM));
      expect(both.combined.uniqueNodes, 2);
      // Each drive keeps its own summary.
      expect(both.perDrive.keys, {1, 2});
    });

    test('stops are drawn once per route', () {
      final park = [
        for (var s = 0; s <= 300; s += 5) fixAt(s, 0),
        for (var s = 305; s <= 400; s += 1) fixAt(s, (s - 300) * 10.0),
      ];
      final drives = [
        NetworkDrive(
            sessionId: 1,
            protocol: mt,
            start: sec(0),
            end: sec(400),
            track: park),
        NetworkDrive(
            sessionId: 2,
            protocol: mc,
            start: sec(0),
            end: sec(400),
            track: [
              for (final f in park)
                TrackFix(sessionId: 2, time: f.time, lat: f.lat, lon: f.lon)
            ]),
      ];
      final report = buildNetworkMapReport(drives, proSessions: {1, 2});
      expect(report.analysis.stopsBySession[1], hasLength(1));
      expect(report.analysis.stopsBySession[2], hasLength(1));
      expect(report.stops, hasLength(1));
      expect(report.twoMeshes, isTrue);
      expect(report.meshes, [mt, mc]);
    });

    test('density counts the nodes of both meshes in one cell', () {
      final drives = pair(
        mtRecs: [rx(10, 0xA1, east: 100)],
        mcRecs: [rx(12, 0xC1, east: 120, session: 2)],
      );
      final p = NetworkPaintable.fromReceptions(
          [for (final d in drives) ...d.receptions]);
      final density = networkDensity(drives, paintable: p);
      expect(density.maxCount, 2);
      final report = buildNetworkMapReport(drives, proSessions: {1, 2});
      expect(report.filterFor(0xC1).densityCells, isNotEmpty);
      expect(report.mapNodeCounts, (direct: 2, viaRelay: 0));
      expect(report.nodeMeshes, {
        0xA1: {mt},
        0xC1: {mc},
      });
    });

    test('links and unnamed relays say their mesh', () {
      final drives = pair(
        mtRecs: [rx(10, 0xA1, east: 100)],
        mcRecs: [
          rx(12, 0xC1, east: 120, session: 2),
          // Relayed by a MeshCore "..A1", which isn't heard directly on
          // MeshCore: unnamed, never the Meshtastic 0xA1.
          rx(14, 0xC2, east: 140, hops: 1, relay: 0xA1, session: 2),
        ],
      );
      final report = buildNetworkMapReport(drives, proSessions: {1, 2})
          .withTraces(const []);
      expect({for (final l in report.links) (l.node, l.mesh)},
          {(0xA1, mt), (0xC1, mc)});
      expect(report.unnamed.single.mesh, mc);
      expect(report.unnamed.single.relayByte, 0xA1);
      expect(meshLinks(drives, report.analysis.paintable).length, 2);
    });
  });

  group('cells', () {
    PacketEvent e(int id, int session, int from, double lat, double snr,
            {int hops = 0, int? relay}) =>
        PacketEvent(
          id: id,
          sessionId: session,
          timestamp: DateTime(2026, 11, 20, 9, id),
          direction: PacketDirection.rx,
          sourceNodeId: 1,
          rxSnr: snr,
          hopCount: hops,
          relayNode: relay,
          rxLat: lat,
          rxLon: -116.2,
          packetType: PacketType.position,
          channelIndex: 0,
          viaMqtt: false,
          sourceKind: SourceKind.passive,
          fromNodeNum: from,
        );
    Session s(int id, String protocol, {bool active = false}) => Session(
          id: id,
          coverageMapId: 1,
          name: '',
          startedAt: DateTime(2026, 11, 20, 9),
          endedAt: active ? null : DateTime(2026, 11, 20, 10),
          isActive: active,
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
          mode: SessionMode.network,
          recordedWithPro: false,
        );

    test('one mesh: cells tagged with it, no second mesh', () {
      final data = buildNetworkMapData(
          [e(1, 1, 0xA1, 33.70001, 3), e(2, 1, 0xA2, 33.71001, -5)],
          [s(1, mt)]);
      expect(data.meshes, [mt]);
      expect(data.twoMeshes, isFalse);
      expect({for (final c in data.allCells) c.protocol}, {mt});
    });

    test('a square heard on both meshes is two cells, one per mesh', () {
      final data = buildNetworkMapData([
        e(1, 1, 0xA1, 33.70001, 8), // Meshtastic, strong
        e(2, 2, 0xC1, 33.70002, -12), // MeshCore, same square, weak
        e(3, 2, 0xC1, 33.71001, -12), // MeshCore only
      ], [
        s(1, mt, active: true),
        s(2, mc, active: true),
      ], activeSessionId: 1);
      expect(data.twoMeshes, isTrue);
      final here = cellsAt(data.allCells, 33.70001, -116.2);
      expect({for (final c in here) c.protocol}, {mt, mc});
      expect(here.map((c) => c.key).toSet(), hasLength(1));
      final byMesh = {for (final c in here) c.protocol: c.bestMarginDb!};
      expect(byMesh[mt]!, greaterThan(byMesh[mc]!));
      expect(cellsAt(data.allCells, 33.71001, -116.2).single.protocol, mc);
      // Both meshes' recording drives are the current (bright) layer.
      expect(data.currentSessionIds, {1, 2});
      expect(data.earlierCells, isEmpty);
      // One track drawn for the pair: the main node's.
      expect(data.drawsTrack(1), isTrue);
      expect(data.drawsTrack(2), isFalse);
    });

    test('relays resolve per mesh in the map cells', () {
      final data = buildNetworkMapData([
        e(1, 1, 0x11110029, 33.70001, 5), // Meshtastic ..29 direct
        // MeshCore packet relayed by ..29: no MeshCore ..29 heard directly.
        e(2, 2, 0x22220077, 33.71001, 4, hops: 1, relay: 0x29),
      ], [
        s(1, mt),
        s(2, mc),
      ]);
      // Not put on the Meshtastic ..29: a hollow MeshCore mark where it
      // reached us, nothing heard directly.
      final hollow = cellsAt(data.allCells, 33.71001, -116.2).single;
      expect(hollow.viaRelayOnly, isTrue);
      expect(hollow.protocol, mc);
      expect(hollow.directNodeCount, 0);
      expect(data.notPainted, 1);
      expect(data.nodesHeard, 1);
    });
  });
}
