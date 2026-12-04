// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Network Mode's paint rule (D2) and its 50 m cells.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/network_cells.dart';
import 'package:mesh_analyzer/services/network_paint.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';

var _id = 0;
final _t0 = DateTime(2026, 11, 20, 9);

PacketEvent ev(
  int from, {
  int hops = 0,
  int? relay,
  double? snr = 2,
  int? rssi = -100,
  double lat = 33.7,
  double lon = -116.2,
  int session = 1,
  int sec = 0,
  String dir = PacketDirection.rx,
  String kind = SourceKind.passive,
  bool mqtt = false,
  bool position = true,
}) =>
    PacketEvent(
      id: ++_id,
      sessionId: session,
      timestamp: _t0.add(Duration(seconds: sec)),
      direction: dir,
      sourceNodeId: from,
      rxSnr: snr,
      rxRssi: rssi,
      hopCount: hops,
      rxLat: position ? lat : null,
      rxLon: position ? lon : null,
      packetType: PacketType.position,
      channelIndex: 0,
      viaMqtt: mqtt,
      sourceKind: kind,
      fromNodeNum: from,
      relayNode: relay,
    );

void main() {
  group('paint rule (D2)', () {
    test('a direct packet paints for its sender', () {
      final r = classifyReceptions([ev(0xA1B2C301, snr: 4)]).single;
      expect(r.paintsFor, 0xA1B2C301);
      expect(r.viaRelay, isFalse);
      expect(r.snr, 4);
    });

    test('a relayed packet paints for the one directly heard relay', () {
      final relay = ev(0x11110029); // heard directly somewhere on the map
      final relayed = ev(0x22220077, hops: 2, relay: 0x29, snr: 7);
      final rs = classifyReceptions([relay, relayed]);
      final r = rs.singleWhere((r) => r.eventId == relayed.id);
      expect(r.paintsFor, 0x11110029);
      expect(r.viaRelay, isTrue);
      expect(r.originNum, 0x22220077);
      expect(r.snr, 7, reason: "the relay's signal, painted for the relay");
    });

    test('a relay heard directly on another drive of the map resolves', () {
      final earlier = ev(0x11110029, session: 1);
      final now = ev(0x22220077, hops: 1, relay: 0x29, session: 2);
      final r = classifyReceptions([earlier, now])
          .singleWhere((r) => r.eventId == now.id);
      expect(r.paintsFor, 0x11110029);
    });

    test('unknown, ambiguous or missing relay: stored but does not paint', () {
      final a = ev(0x11110029), b = ev(0x33330029);
      final ambiguous = ev(0x22220077, hops: 1, relay: 0x29);
      final unknown = ev(0x22220077, hops: 1, relay: 0x55);
      final none = ev(0x22220077, hops: 1);
      final rs = classifyReceptions([a, b, ambiguous, unknown, none]);
      for (final e in [ambiguous, unknown, none]) {
        final r = rs.singleWhere((r) => r.eventId == e.id);
        expect(r.paints, isFalse, reason: 'event ${e.id}');
        expect(r.marginDb, isNull);
      }
      expect(paintableReceptions([a, b, ambiguous, unknown, none]).length, 2);
    });

    test("a relayed packet's signal never lands on its originator", () {
      // The originator was heard directly too and its number ends in the
      // relay byte: the only candidate would be itself.
      final originDirect = ev(0x22220029);
      final relayed = ev(0x22220029, hops: 1, relay: 0x29, snr: 9);
      final r = classifyReceptions([originDirect, relayed])
          .singleWhere((r) => r.eventId == relayed.id);
      expect(r.paints, isFalse);
      // And with another candidate besides: still ambiguous.
      final other = ev(0x44440029);
      expect(
          resolveRelay(0x29, {0x22220029, 0x44440029}, originNum: 0x22220029),
          isNull);
      expect(
          classifyReceptions([originDirect, other, relayed])
              .singleWhere((r) => r.eventId == relayed.id)
              .paints,
          isFalse);
    });

    test('our own node never paints, as sender or as relay', () {
      const own = 0x99990029;
      final mine = ev(own);
      final other = ev(0x11110029);
      final relayed = ev(0x22220077, hops: 1, relay: 0x29);
      final rs = classifyReceptions([mine, other, relayed], own: {own});
      expect(rs.any((r) => r.eventId == mine.id), isFalse);
      expect(directlyHeardNodes([mine, other], own: {own}), {0x11110029});
      expect(rs.singleWhere((r) => r.eventId == relayed.id).paints, isFalse,
          reason: 'the byte could be ours');
    });

    test('MQTT, own sends, misses, log-only, no position: not receptions', () {
      final rs = classifyReceptions([
        ev(5, mqtt: true),
        ev(5, dir: PacketDirection.tx),
        ev(5, dir: PacketDirection.ack, kind: SourceKind.ack),
        ev(5, kind: SourceKind.telemetryMiss),
        ev(5, kind: SourceKind.logOnly),
        ev(5, position: false),
      ]);
      expect(rs, isEmpty);
      // MQTT never makes a node "heard directly".
      expect(directlyHeardNodes([ev(0x11110029, mqtt: true)]), isEmpty);
    });

    test('margin on the session scale', () {
      final r = classifyReceptions([ev(5, snr: -10, rssi: null)],
          scales: {1: MarginScale.forPresetId('LONG_FAST')}).single;
      expect(r.marginDb,
          closeTo(-10 - MarginScale.forPresetId('LONG_FAST').snrFloorDb, 1e-9));
    });
  });

  group('cells', () {
    final grid = NetworkGrid(refLat: 33.7);

    test('50 m cells: best margin, per node best SNR, min hops, last heard',
        () {
      const lat = 33.70001, lon = -116.20001;
      final relay = ev(0x11110029, snr: -5, lat: lat, lon: lon, sec: 10);
      final direct2 = ev(0x11110029, snr: 3, lat: lat, lon: lon, sec: 20);
      final other = ev(0x55550001, snr: -12, lat: lat, lon: lon, sec: 5);
      final relayed = ev(0x22220077,
          hops: 2, relay: 0x29, snr: 8, lat: lat, lon: lon, sec: 30);
      final rs = classifyReceptions([relay, direct2, other, relayed]);
      final cells = aggregateNetworkCells(rs, grid: grid);
      expect(cells, hasLength(1));
      final c = cells.single;
      expect(c.contains(lat, lon), isTrue);
      expect(c.north - c.south, closeTo(50 / 111320, 1e-9));
      expect(c.bestMarginDb,
          closeTo(MarginScale.fallback.marginDb(snr: 8, rssi: -100)!, 1e-9));

      final byNum = {for (final n in c.nodes) n.nodeNum: n};
      // The relay: its own packets and the one it relayed, all direct.
      expect(byNum[0x11110029]!.bestSnr, 8);
      expect(byNum[0x11110029]!.minHops, 0);
      expect(
          byNum[0x11110029]!.lastHeard, _t0.add(const Duration(seconds: 30)));
      expect(byNum[0x11110029]!.count, 3);
      // The originator of the relayed packet: two hops, no signal of its own.
      expect(byNum[0x22220077]!.bestSnr, isNull);
      expect(byNum[0x22220077]!.minHops, 2);
      expect(byNum[0x55550001]!.bestSnr, -12);
      // Best SNR first, the one with no signal of its own last.
      expect(c.nodes.first.nodeNum, 0x11110029);
      expect(c.nodes.last.nodeNum, 0x22220077);
      expect(c.directNodeCount, 2);
      expect(cellAt(cells, lat, lon), same(c));
      expect(cellAt(cells, 33.71, lon), isNull);
    });

    test(
        'a relayed reading whose relay has no name makes a hollow cell: the '
        "signal that reached us, the sender's row, never a node of its own",
        () {
      final rs = classifyReceptions([
        ev(0x22220077, hops: 1, relay: 0x99, lat: 33.70001),
        ev(0x33330001, lat: 33.71001),
      ]);
      final cells = aggregateNetworkCells(rs, grid: grid);
      expect(cells, hasLength(2));
      final direct = cells.singleWhere((c) => !c.viaRelayOnly);
      expect(direct.contains(33.71001, -116.2), isTrue);
      final hollow = cells.singleWhere((c) => c.viaRelayOnly);
      expect(hollow.contains(33.70001, -116.2), isTrue);
      // The unnamed relay's signal as it reached us.
      expect(hollow.bestMarginDb, rs.first.heardMarginDb);
      expect(hollow.bestMarginDb, isNotNull);
      expect(rs.first.marginDb, isNull);
      expect(rs.first.paints, isFalse);
      // The sender is listed by its hops, with no signal of its own, and
      // nothing counts as heard directly.
      expect(hollow.nodes.single.nodeNum, 0x22220077);
      expect(hollow.nodes.single.minHops, 1);
      expect(hollow.nodes.single.bestSnr, isNull);
      expect(hollow.directNodeCount, 0);
      expect(paintedNodeCount(rs), 1);
    });

    test('a square with a painted reading is never hollow', () {
      final rs = classifyReceptions([
        ev(0x22220077, hops: 1, relay: 0x99, lat: 33.71001),
        ev(0x33330001, lat: 33.71001),
      ]);
      final cells = aggregateNetworkCells(rs, grid: grid);
      expect(cells.single.viaRelayOnly, isFalse);
      expect(cells.single.nodes.map((n) => n.nodeNum),
          containsAll([0x33330001, 0x22220077]));
    });

    test('points 60 m apart fall in different cells; 10 m apart in one', () {
      const dLat = 60 / 111320;
      final base = grid.cellOf(33.700001, -116.2);
      expect(grid.cellOf(33.700001 + dLat, -116.2), isNot(base));
      final rs = classifyReceptions([
        ev(1, lat: 33.700001),
        ev(2, lat: 33.700001 + 10 / 111320),
      ]);
      final cells = aggregateNetworkCells(rs, grid: grid);
      if (grid.cellOf(33.700001, -116.2) ==
          grid.cellOf(33.700001 + 10 / 111320, -116.2)) {
        expect(cells, hasLength(1));
        expect(cells.single.nodes, hasLength(2));
      }
    });

    test('nodes heard count: distinct painted nodes', () {
      final rs = classifyReceptions([
        ev(1),
        ev(1),
        ev(0x11110029),
        ev(7, hops: 1, relay: 0x29),
        ev(8, hops: 1, relay: 0x42),
      ]);
      expect(paintedNodeCount(rs), 2);
    });
  });
}
