// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Classic pings on a mesh with relays (test mesh requirements §5): a relay's
// implicit ACK no longer ends the ping; the base's own receipt is awaited
// until the timeout, and its hops and relay byte come back with it. Also the
// raw hop fields and relay byte on every received packet.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/portnums.pbenum.dart' as pb;

import 'fake_meshtastic_transport.dart';

const mobileNum = 0x10;
const baseNum = 0x20;
const relayNum = 0xA130; // last byte 0x30

/// The implicit ACK our own radio hands the phone when it overhears a relay
/// rebroadcast the ping (firmware ReliableRouter: from = our node; 2.8.2+
/// adds the relay's relay_node and how we heard it).
pb.FromRadio implicitAck(pb.MeshPacket ping, {bool v282 = true}) {
  final f = routingFrame(ping, from: mobileNum, rssi: v282 ? -99 : 0, snr: 2);
  if (v282) f.packet.relayNode = relayNum & 0xFF;
  return f;
}

/// The base's own ACK, relayed once by the relay.
pb.FromRadio baseAck(pb.MeshPacket ping, {int hops = 1}) {
  final f = routingFrame(ping, from: baseNum, rssi: -104, snr: -3.5);
  f.packet
    ..hopStart = 3
    ..hopLimit = 3 - hops
    ..relayNode = hops > 0 ? relayNum & 0xFF : baseNum & 0xFF;
  return f;
}

bool isPing(pb.MeshPacket p) =>
    p.to == baseNum && p.decoded.portnum == pb.PortNum.PRIVATE_APP;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMeshtasticTransport t;
  late MeshtasticRadio radio;

  Future<void> connect() async {
    t = FakeMeshtasticTransport(myNodeNum: mobileNum, nodes: [
      pb.NodeInfo(num: mobileNum, user: pb.User(longName: 'Mobile')),
      pb.NodeInfo(num: baseNum, user: pb.User(longName: 'Base')),
    ]);
    radio = MeshtasticRadio(transport: t);
    await radio.connect(const RadioDescriptor(id: 'mob', name: 'Mobile'));
    expect(radio.isReady, isTrue);
  }

  tearDown(() => radio.dispose());

  Future<PingOutcome> ping({Duration timeout = const Duration(seconds: 2)}) =>
      radio.ping(baseNum, timeout: timeout);

  test('an implicit ACK then the base\'s own: received, with hops and relay',
      () async {
    await connect();
    t.onPacket = (p) => isPing(p) ? [implicitAck(p), baseAck(p)] : null;
    final o = await ping();
    expect(o.status, PingStatus.received);
    expect(o.responder, baseNum);
    expect(o.hops, 1);
    expect(o.relayNode, 0x30);
    expect(o.snr, -3.5);
    expect(o.rssi, -104);
  });

  test('a direct reply from the base: received, 0 hops', () async {
    await connect();
    t.onPacket = (p) => isPing(p) ? [baseAck(p, hops: 0)] : null;
    final o = await ping();
    expect(o.status, PingStatus.received);
    expect(o.hops, 0);
    expect(o.relayNode, 0x20, reason: 'raw: the base itself transmitted it');
  });

  test('only the implicit ACK: implicit at the timeout, naming the relay',
      () async {
    await connect();
    t.onPacket = (p) => isPing(p) ? [implicitAck(p)] : null;
    final clock = Stopwatch()..start();
    final o = await ping(timeout: const Duration(milliseconds: 400));
    expect(clock.elapsedMilliseconds, greaterThanOrEqualTo(350),
        reason: 'waits for the base\'s receipt until the timeout');
    expect(o.status, PingStatus.implicit);
    expect(o.responder, mobileNum);
    expect(o.relayNode, 0x30);
    expect(o.hops, 1, reason: 'our ping, passed on once');
    expect(o.roundTrip.inMilliseconds, lessThan(350),
        reason: 'when the relay was heard, not the timeout');
  });

  test('firmware before 2.8.2: the implicit ACK names no relay', () async {
    await connect();
    t.onPacket = (p) => isPing(p) ? [implicitAck(p, v282: false)] : null;
    final o = await ping(timeout: const Duration(milliseconds: 300));
    expect(o.status, PingStatus.implicit);
    expect(o.relayNode, isNull);
    expect(o.hops, 0);
    expect(o.rssi, isNull);
  });

  test('an implicit ACK from another node (not ours) is implicit too',
      () async {
    await connect();
    t.onPacket =
        (p) => isPing(p) ? [routingFrame(p, from: relayNum, rssi: -90)] : null;
    final o = await ping(timeout: const Duration(milliseconds: 300));
    expect(o.status, PingStatus.implicit);
    expect(o.responder, relayNum);
  });

  test('a NAK after an implicit ACK still ends the ping', () async {
    await connect();
    t.onPacket = (p) => isPing(p)
        ? [
            implicitAck(p),
            routingFrame(p,
                from: baseNum, error: pb.Routing_Error.PKI_UNKNOWN_PUBKEY),
          ]
        : null;
    final clock = Stopwatch()..start();
    final o = await ping();
    expect(o.status, PingStatus.error);
    expect(o.errorReason, 'PKI_UNKNOWN_PUBKEY');
    expect(clock.elapsedMilliseconds, lessThan(1500));
  });

  test('nothing at all: timeout', () async {
    await connect();
    t.onPacket = (p) => isPing(p) ? const [] : null;
    final o = await ping(timeout: const Duration(milliseconds: 200));
    expect(o.status, PingStatus.timeout);
  });

  group('receivedPacketFrom', () {
    pb.MeshPacket heard({
      int to = 0xFFFFFFFF,
      int hopStart = 3,
      int hopLimit = 1,
      int relayNode = 0x30,
    }) =>
        pb.MeshPacket(
          from: baseNum,
          to: to,
          id: 5,
          hopStart: hopStart,
          hopLimit: hopLimit,
          relayNode: relayNode,
          rxSnr: 4,
          rxRssi: -90,
          decoded: pb.Data(portnum: pb.PortNum.POSITION_APP),
        );

    test('keeps destination, raw hop fields and the relay byte', () {
      final r = receivedPacketFrom(heard(), myNodeNum: mobileNum)!;
      expect(r.to, 0xFFFFFFFF);
      expect(r.hopStart, 3);
      expect(r.hopLimit, 1);
      expect(r.hops, 2);
      expect(r.relayNode, 0x30);
    });

    test('relay_node 0 is unknown; hop_start 0 is stored as is', () {
      final r = receivedPacketFrom(
          heard(hopStart: 0, hopLimit: 0, relayNode: 0),
          myNodeNum: mobileNum)!;
      expect(r.relayNode, isNull);
      expect(r.hopStart, 0);
      expect(r.hops, 0, reason: 'unchanged: unknown hops read as 0');
    });

    test('only the last byte of relay_node counts', () {
      final r =
          receivedPacketFrom(heard(relayNode: 0x1A2B), myNodeNum: mobileNum)!;
      expect(r.relayNode, 0x2B);
    });
  });
}
