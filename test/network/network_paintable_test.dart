// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/network/network_paintable.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import 'net_fixtures.dart';

void main() {
  const a = 0x11223344,
      b = 0x55667788,
      clash = 0x99aabb44; // a and clash end 0x44

  test('a direct packet paints for its sender', () {
    final p = NetworkPaintable.fromReceptions([rx(0, a)]);
    expect(p.paintsFor(rx(1, a)), a);
    // Direct packets paint for the sender even if nobody else knows it.
    expect(NetworkPaintable(const []).paintsFor(rx(1, b)), b);
  });

  test('a relayed packet paints for the one direct node with its relay byte',
      () {
    final p = NetworkPaintable.fromReceptions([rx(0, a), rx(1, b)]);
    expect(p.paintsFor(rx(2, 0xdeadbeef, hops: 2, relay: 0x44)), a);
    expect(p.paintsFor(rx(2, 0xdeadbeef, hops: 1, relay: 0x88)), b);
  });

  test('no relay byte, no match or an ambiguous byte: not paintable', () {
    final p = NetworkPaintable.fromReceptions([rx(0, a), rx(1, clash)]);
    expect(p.paintsFor(rx(2, b, hops: 1, relay: null)), isNull);
    expect(p.paintsFor(rx(2, b, hops: 1, relay: 0x01)), isNull);
    expect(p.paintsFor(rx(2, b, hops: 1, relay: 0x44)), isNull,
        reason: 'two direct nodes end in 0x44');
  });

  test('a node heard only relayed is not in the direct set', () {
    final recs = [rx(0, a, hops: 1, relay: 0x88), rx(1, b)];
    expect(directlyHeardNodes(recs), {b});
  });

  test('our own node is excluded from the direct set', () {
    final p =
        NetworkPaintable.fromReceptions([rx(0, a), rx(1, b)], exclude: {b});
    expect(p.directNodes, {a});
    expect(p.paintsFor(rx(2, 7, hops: 1, relay: 0x88)), isNull);
    expect(p.paintsFor(rx(2, b)), isNull, reason: 'own packets never paint');
  });

  test('live: a relay paints once it has been heard directly', () {
    final live = LiveNetworkPaintable();
    expect(live.add(rx(0, 0xdead, hops: 1, relay: 0x44)), isNull);
    expect(live.add(rx(1, a)), a);
    expect(live.add(rx(2, 0xdead, hops: 1, relay: 0x44)), a);
    // A second node with the same byte makes it ambiguous from then on.
    expect(live.add(rx(3, clash)), clash);
    expect(live.add(rx(4, 0xdead, hops: 1, relay: 0x44)), isNull);
  });

  test('live: seeded from earlier drives, own node excluded', () {
    final live = LiveNetworkPaintable(seedDirect: [a, b], exclude: {b});
    expect(live.add(rx(0, 0xdead, hops: 2, relay: 0x44)), a);
    expect(live.add(rx(0, 0xdead, hops: 2, relay: 0x88)), isNull);
  });

  test('paintedReceptions keeps paintable ones with their node', () {
    final recs = [
      rx(0, a),
      rx(1, 0xdead, hops: 1, relay: 0x44),
      rx(2, 9, hops: 1)
    ];
    final p = NetworkPaintable.fromReceptions(recs);
    final painted = paintedReceptions(recs, p);
    expect(painted.map((e) => e.node), [a, a]);
    expect(painted.map((e) => e.direct), [true, false]);
  });

  group('NetReception.fromEvent', () {
    PacketEvent row({
      String direction = PacketDirection.rx,
      String kind = SourceKind.passive,
      bool mqtt = false,
      int? from = a,
    }) =>
        PacketEvent(
          id: 1,
          sessionId: 3,
          timestamp: t0,
          direction: direction,
          sourceNodeId: 1,
          rxSnr: 4.5,
          rxRssi: -101,
          hopCount: 1,
          rxLat: lat0,
          rxLon: lon0,
          gpsAccuracy: 8,
          packetType: 'position',
          channelIndex: 0,
          viaMqtt: mqtt,
          sourceKind: kind,
          fromNodeNum: from,
          relayNode: 0x44,
        );

    test('a received row maps across', () {
      final r = NetReception.fromEvent(row())!;
      expect(r.sessionId, 3);
      expect(r.fromNodeNum, a);
      expect(r.hops, 1);
      expect(r.relayNode, 0x44);
      expect(r.snr, 4.5);
      expect(r.rssi, -101);
      expect(r.accuracyM, 8);
    });

    test('tx, MQTT, trace route and missing sender rows are not receptions',
        () {
      expect(
          NetReception.fromEvent(row(direction: PacketDirection.tx)), isNull);
      expect(NetReception.fromEvent(row(mqtt: true)), isNull);
      expect(NetReception.fromEvent(row(kind: SourceKind.traceroute)), isNull);
      expect(NetReception.fromEvent(row(kind: SourceKind.logOnly)), isNull);
      expect(NetReception.fromEvent(row(from: null)), isNull);
    });
  });
}
