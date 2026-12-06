// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// MeshtasticRadio.traceNearbyNodes against a scripted radio: one trace
// route to the broadcast address with hop limit 0, want_response and no
// want_ack; each node in range answers (shaped as firmware v2.8.2
// TraceRouteModule builds it for a broadcast request: route = [itself],
// snr_towards = [how it heard us], hop_start = hop_limit = 0), and each
// answer comes out once on [MeshRadio.packets] as a direct `discover`
// packet with both directions. A "Trace route now" answer is unchanged.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/data/radio/nearby_trace.dart';
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/portnums.pbenum.dart' as pn;
import 'package:mesh_analyzer/utils/constants.dart';

import 'fake_meshtastic_transport.dart';
import 'traceroute_test.dart' show fakeMobile, mobileNum, baseNum, traceAnswer;

const nodeA = 0xA1;
const nodeB = 0xB2;

bool isBroadcastTrace(pb.MeshPacket p) =>
    p.to == MeshtasticRadio.broadcastAddr &&
    p.decoded.portnum == pn.PortNum.TRACEROUTE_APP;

/// [from]'s answer to our broadcast [request], heard at [rxSnr] dB, having
/// heard us at [heardQ] / 4 dB.
pb.FromRadio nearbyAnswer(pb.MeshPacket request, int from,
        {int heardQ = 26,
        double rxSnr = 4.5,
        int hopStart = 0,
        int? hopLimit}) =>
    pb.FromRadio(
      packet: pb.MeshPacket(
        from: from,
        to: mobileNum,
        id: (request.id + from) & 0xFFFFFFFF,
        rxSnr: rxSnr,
        rxRssi: -95,
        hopStart: hopStart,
        hopLimit: hopLimit ?? hopStart,
        decoded: pb.Data(
          portnum: pn.PortNum.TRACEROUTE_APP,
          requestId: request.id,
          payload: pb.RouteDiscovery(route: [from], snrTowards: [heardQ])
              .writeToBuffer(),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('is a NearbyTrace', () {
    expect(MeshtasticRadio(transport: fakeMobile()), isA<NearbyTrace>());
  });

  test(
      'sends one zero-hop broadcast trace; each node in range answers once, '
      'as a direct discover packet with both directions', () async {
    final t = fakeMobile();
    t.onPacket = (p) => isBroadcastTrace(p)
        ? [
            nearbyAnswer(p, nodeA, heardQ: 26, rxSnr: 4.5),
            nearbyAnswer(p, nodeB, heardQ: -128, rxSnr: -3),
            // An old node that answered with hops left and was relayed:
            // not a direct answer.
            nearbyAnswer(p, 0xC3, hopStart: 3, hopLimit: 2),
          ]
        : null;
    final radio = MeshtasticRadio(transport: t);
    await radio.connect(const RadioDescriptor(id: 'mob', name: 'Mobile'));
    final got = <ReceivedPacket>[];
    final sub = radio.packets.listen(got.add);

    expect(await radio.traceNearbyNodes(), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final sent = t.packets.where(isBroadcastTrace).single;
    expect(sent.hopLimit, 0);
    expect(sent.wantAck, isFalse);
    expect(sent.decoded.wantResponse, isTrue);
    expect(sent.channel, 0);
    expect(pb.RouteDiscovery.fromBuffer(sent.decoded.payload),
        pb.RouteDiscovery());

    final a = got.where((p) => p.from == nodeA).single;
    expect(a.type, PacketType.discover);
    expect(a.hops, 0);
    expect(a.snr, 4.5); // node → us
    expect(a.rssi, -95);
    expect(a.uplinkSnr, 6.5); // us → node: 26 / 4
    final b = got.where((p) => p.from == nodeB).single;
    expect(b.type, PacketType.discover);
    expect(b.uplinkSnr, isNull, reason: 'INT8_MIN = unknown');
    final c = got.where((p) => p.from == 0xC3).single;
    expect(c.hops, 1);
    expect(c.type, isNot(PacketType.discover));
    expect(c.uplinkSnr, isNull);

    await sub.cancel();
    await radio.dispose();
  });

  test(
      'a "Trace route now" answer still completes traceroute() and is not '
      'taken for a nearby answer', () async {
    final t = fakeMobile();
    t.onPacket =
        (p) => p.to == baseNum && p.decoded.portnum == pn.PortNum.TRACEROUTE_APP
            ? [
                traceAnswer(p, snrTowards: [25], snrBack: [-30])
              ]
            : null;
    final radio = MeshtasticRadio(transport: t);
    await radio.connect(const RadioDescriptor(id: 'mob', name: 'Mobile'));
    final got = <ReceivedPacket>[];
    final sub = radio.packets.listen(got.add);

    final r =
        await radio.traceroute(baseNum).timeout(const Duration(seconds: 2));
    expect(r.ok, isTrue);
    expect(r.snrAtTarget, 6.25);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final p = got.where((p) => p.from == baseNum).single;
    expect(p.type, isNot(PacketType.discover));
    expect(p.uplinkSnr, isNull);

    await sub.cancel();
    await radio.dispose();
  });

  test('refused while a traceroute() waits (the firmware allows one per 30 s)',
      () async {
    final t = fakeMobile();
    t.onPacket = (_) => const []; // nobody answers
    final radio = MeshtasticRadio(transport: t);
    await radio.connect(const RadioDescriptor(id: 'mob', name: 'Mobile'));
    final trace =
        radio.traceroute(baseNum, timeout: const Duration(milliseconds: 200));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await radio.traceNearbyNodes(), isFalse);
    expect(t.packets.where(isBroadcastTrace), isEmpty);
    await trace;
    // Within 30 s of that trace the node would refuse another one too.
    expect(await radio.traceNearbyNodes(), isFalse);
    radio.forgetLastTraceroute();
    expect(await radio.traceNearbyNodes(), isTrue);
    await radio.dispose();
  });

  test('not ready: nothing is sent', () async {
    final radio = MeshtasticRadio(transport: fakeMobile());
    expect(await radio.traceNearbyNodes(), isFalse);
    await radio.dispose();
  });

  group('nearbyTraceUplinkSnr', () {
    pb.MeshPacket answer(int from, List<int> route, List<int> snr) =>
        pb.MeshPacket(
          from: from,
          decoded: pb.Data(
            portnum: pn.PortNum.TRACEROUTE_APP,
            requestId: 1,
            payload: pb.RouteDiscovery(route: route, snrTowards: snr)
                .writeToBuffer(),
          ),
        );

    test('route [answerer] or empty, one SNR', () {
      expect(nearbyTraceUplinkSnr(answer(5, [5], [-10])), -2.5);
      expect(nearbyTraceUplinkSnr(answer(5, [], [8])), 2.0);
    });

    test('anything else says nothing', () {
      expect(nearbyTraceUplinkSnr(answer(5, [6], [8])), isNull);
      expect(nearbyTraceUplinkSnr(answer(5, [6, 5], [8, 9])), isNull);
      expect(nearbyTraceUplinkSnr(answer(5, [5], [])), isNull);
      expect(nearbyTraceUplinkSnr(pb.MeshPacket(from: 5)), isNull);
    });
  });

  group('on air, 2026-11-29 (T1000-E on 2.7.26, public Long Fast, US)', () {
    const us = 4046221921;
    const solar = 178433607; // !0aa2ae47, Seeed solar node, older firmware

    /// Our node's local NO_RESPONSE NAK for [request], from itself to
    /// itself, before any answer.
    pb.FromRadio localNoResponse(pb.MeshPacket request) => pb.FromRadio(
          packet: pb.MeshPacket(
            from: us,
            to: us,
            id: 0x5151,
            decoded: pb.Data(
              portnum: pn.PortNum.ROUTING_APP,
              requestId: request.id,
              payload: pb.Routing(errorReason: pb.Routing_Error.NO_RESPONSE)
                  .writeToBuffer(),
            ),
          ),
        );

    /// The solar node's answer exactly as received: hop_start 3 and
    /// hop_limit 3 (direct, but sent with hops left), our node listed
    /// first in the route with a placeholder SNR 0. [hopLimit] 2 = a copy
    /// a relay passed on.
    pb.FromRadio solarAnswer(pb.MeshPacket request,
            {int hopLimit = 3, int id = 0x7777}) =>
        pb.FromRadio(
          packet: pb.MeshPacket(
            from: solar,
            to: us,
            id: id,
            rxSnr: 7.75,
            rxRssi: -67,
            hopStart: 3,
            hopLimit: hopLimit,
            decoded: pb.Data(
              portnum: pn.PortNum.TRACEROUTE_APP,
              requestId: request.id,
              payload: pb.RouteDiscovery(
                route: [us, solar],
                snrTowards: [0, 23],
                snrBack: [31],
              ).writeToBuffer(),
            ),
          ),
        );

    test(
        'the local NO_RESPONSE NAK is ignored; the answer is one direct '
        'discover packet heard at 7.75 dB that heard us at 5.75 dB; a '
        'relayed copy is dropped', () async {
      final t = FakeMeshtasticTransport(
        myNodeNum: us,
        nodes: [pb.NodeInfo(num: us, user: pb.User(longName: 'T1000-E'))],
      );
      t.onPacket = (p) => isBroadcastTrace(p)
          ? [
              localNoResponse(p),
              solarAnswer(p),
              solarAnswer(p, hopLimit: 2),
            ]
          : null;
      final radio = MeshtasticRadio(transport: t);
      await radio.connect(const RadioDescriptor(id: 'mob', name: 'Mobile'));
      final got = <ReceivedPacket>[];
      final naks = <RoutingReply>[];
      final sub = radio.packets.listen(got.add);
      final nakSub = radio.routingStream.listen(naks.add);

      expect(await radio.traceNearbyNodes(), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // (The fake also ACKs the set-time message sent on connect.)
      expect(naks.where((n) => !n.isAck).single.errorName, 'NO_RESPONSE',
          reason: 'it reaches the routing stream, nothing acts on it');
      expect(got.where((p) => p.from == us), isEmpty);
      final a = got.where((p) => p.from == solar).single;
      expect(a.type, PacketType.discover);
      expect(a.hops, 0);
      expect(a.snr, 7.75);
      expect(a.rssi, -67);
      expect(a.uplinkSnr, 5.75, reason: 'last snr_towards: 23 / 4');

      // A later request's answer (a new packet id) is taken.
      t.onPacket =
          (p) => isBroadcastTrace(p) ? [solarAnswer(p, id: 0x7778)] : null;
      got.clear();
      radio.forgetLastTraceroute(); // requests are minutes apart
      expect(await radio.traceNearbyNodes(), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(got.where((p) => p.from == solar), hasLength(1));

      await sub.cancel();
      await nakSub.cancel();
      await radio.dispose();
    });

    test('the uplink SNR of the solar node\'s answers', () {
      pb.MeshPacket p(List<int> route, List<int> towards) => pb.MeshPacket(
            from: solar,
            decoded: pb.Data(
              portnum: pn.PortNum.TRACEROUTE_APP,
              requestId: 1,
              payload: pb.RouteDiscovery(route: route, snrTowards: towards)
                  .writeToBuffer(),
            ),
          );
      // Broadcast answer: [us, solar], [0, 23].
      expect(
          nearbyTraceUplinkSnr(p([us, solar], [0, 23]), myNodeNum: us), 5.75);
      // One-hop unicast trace to it, for comparison: route empty, [24].
      expect(nearbyTraceUplinkSnr(p([], [24]), myNodeNum: us), 6.0);
      // Our node alone, or a third node in the path: says nothing.
      expect(nearbyTraceUplinkSnr(p([us], [0]), myNodeNum: us), isNull);
      expect(
          nearbyTraceUplinkSnr(p([us, 0x99, solar], [0, 8, 23]), myNodeNum: us),
          isNull);
    });
  });
}
