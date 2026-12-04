// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// MeshtasticRadio.traceroute against a scripted radio. The answers are
// shaped as firmware 2.7.26 / 2.8.2 TraceRouteModule builds them: relays
// append their node number and SNR, the target appends only its SNR to
// snr_towards, our own radio appends only its SNR to snr_back, missing
// hops are 0xFFFFFFFF with an INT8_MIN SNR.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/portnums.pbenum.dart' as pn;

import 'fake_meshtastic_transport.dart';

const mobileNum = 0x10;
const baseNum = 0x20;
const relayNum = 0x30;
const relay2Num = 0x40;

FakeMeshtasticTransport fakeMobile() => FakeMeshtasticTransport(
      myNodeNum: mobileNum,
      nodes: [
        pb.NodeInfo(num: mobileNum, user: pb.User(longName: 'Mobile')),
        pb.NodeInfo(num: baseNum, user: pb.User(longName: 'Base')),
      ],
    );

/// The target's TRACEROUTE_APP answer to [request].
pb.FromRadio traceAnswer(
  pb.MeshPacket request, {
  int from = baseNum,
  List<int> route = const [],
  List<int> snrTowards = const [],
  List<int> routeBack = const [],
  List<int> snrBack = const [],
}) =>
    pb.FromRadio(
      packet: pb.MeshPacket(
        from: from,
        to: mobileNum,
        id: (request.id + 3000000) & 0xFFFFFFFF,
        rxSnr: 6,
        rxRssi: -80,
        hopStart: 3,
        hopLimit: 3 - routeBack.length,
        decoded: pb.Data(
          portnum: pn.PortNum.TRACEROUTE_APP,
          requestId: request.id,
          payload: pb.RouteDiscovery(
            route: route,
            snrTowards: snrTowards,
            routeBack: routeBack,
            snrBack: snrBack,
          ).writeToBuffer(),
        ),
      ),
    );

bool isTrace(pb.MeshPacket p) =>
    p.to == baseNum && p.decoded.portnum == pn.PortNum.TRACEROUTE_APP;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(MeshtasticRadio, FakeMeshtasticTransport)> connected(
      List<pb.FromRadio>? Function(pb.MeshPacket p) onTrace) async {
    final t = fakeMobile();
    t.onPacket = (p) => isTrace(p) ? onTrace(p) : null;
    final radio = MeshtasticRadio(transport: t);
    await radio.connect(const RadioDescriptor(id: 'mob', name: 'Mobile'));
    expect(radio.isReady, isTrue);
    return (radio, t);
  }

  test('direct trace: no relays, one SNR each way', () async {
    final (radio, t) = await connected((p) => [
          traceAnswer(p, snrTowards: [25], snrBack: [-30])
        ]);
    final r =
        await radio.traceroute(baseNum).timeout(const Duration(seconds: 2));
    expect(r.ok, isTrue);
    expect(r.target, baseNum);
    expect(r.route, isEmpty);
    expect(r.routeBack, isEmpty);
    expect(r.snrTowards, [6.25]);
    expect(r.snrBack, [-7.5]);
    expect(r.snrAtTarget, 6.25);
    expect(r.snrAtUs, -7.5);
    expect(r.hasBack, isTrue);

    // What went on air: an empty RouteDiscovery, want_response, the hop
    // limit set explicitly (the radio's configured 3), no want_ack.
    final sent = t.packets.where(isTrace).single;
    expect(sent.decoded.wantResponse, isTrue);
    expect(sent.wantAck, isFalse);
    expect(sent.hopLimit, 3);
    expect(pb.RouteDiscovery.fromBuffer(sent.decoded.payload),
        pb.RouteDiscovery());
    await radio.dispose();
  });

  test('one relay each way (different relays), hop limit passed', () async {
    final (radio, t) = await connected((p) => [
          traceAnswer(p,
              route: [relayNum],
              snrTowards: [-10, 41],
              routeBack: [relay2Num],
              snrBack: [3, -1]),
        ]);
    final r = await radio
        .traceroute(baseNum, hopLimit: 2)
        .timeout(const Duration(seconds: 2));
    expect(r.ok, isTrue);
    expect(r.route, [relayNum]);
    expect(r.snrTowards, [-2.5, 10.25]);
    expect(r.routeBack, [relay2Num]);
    expect(r.snrBack, [0.75, -0.25]);
    expect(r.hopsTowards, 1);
    expect(r.hopsBack, 1);
    expect(r.snrAtTarget, 10.25);
    expect(r.snrAtUs, -0.25);
    expect(t.packets.where(isTrace).single.hopLimit, 2);
    await radio.dispose();
  });

  test('unknown hops and SNR entries are null', () async {
    final (radio, _) = await connected((p) => [
          traceAnswer(p,
              route: [0xFFFFFFFF, relayNum],
              snrTowards: [-128, 12, -128],
              routeBack: [relayNum],
              snrBack: [8, -128]),
        ]);
    final r =
        await radio.traceroute(baseNum).timeout(const Duration(seconds: 2));
    expect(r.ok, isTrue);
    expect(r.route, [null, relayNum]);
    expect(r.snrTowards, [null, 3.0, null]);
    expect(r.snrAtTarget, isNull);
    expect(r.snrBack, [2.0, null]);
    expect(r.snrAtUs, isNull);
    await radio.dispose();
  });

  test('an answer with no way back (old firmware)', () async {
    final (radio, _) = await connected((p) => [
          traceAnswer(p, route: [relayNum])
        ]);
    final r =
        await radio.traceroute(baseNum).timeout(const Duration(seconds: 2));
    expect(r.ok, isTrue);
    expect(r.hasBack, isFalse);
    expect(r.snrAtTarget, isNull);
    await radio.dispose();
  });

  test('silence is a TIMEOUT', () async {
    final (radio, _) = await connected((p) => const []);
    final r = await radio
        .traceroute(baseNum, timeout: const Duration(milliseconds: 50))
        .timeout(const Duration(seconds: 2));
    expect(r.ok, isFalse);
    expect(r.failureReason, 'TIMEOUT');
    expect(r.route, isEmpty);
    expect(r.roundTrip.inMilliseconds, greaterThanOrEqualTo(40));
    await radio.dispose();
  });

  test('a NAK from our own radio fails with its error name', () async {
    final (radio, _) = await connected((p) =>
        [routingFrame(p, from: mobileNum, error: pb.Routing_Error.NO_CHANNEL)]);
    final r =
        await radio.traceroute(baseNum).timeout(const Duration(seconds: 2));
    expect(r.failureReason, 'NO_CHANNEL');
    await radio.dispose();
  });

  // Firmware v2.8.2 adds want_ack to a phone's trace route to one node
  // (PhoneAPI.cpp:1905-1909); our node resends it and then NAKs it itself
  // with MAX_RETRANSMIT (NextHopRouter.cpp:473-477) when no answer came.
  test('our node giving up resending is not the end: a late answer counts',
      () async {
    late pb.MeshPacket sent;
    final (radio, t) = await connected((p) {
      sent = p;
      return [
        routingFrame(p, from: mobileNum, error: pb.Routing_Error.MAX_RETRANSMIT)
      ];
    });
    final f = radio.traceroute(baseNum,
        timeout: const Duration(milliseconds: 500));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    t.push(traceAnswer(sent, snrTowards: [-40], snrBack: [-44]));
    final r = await f.timeout(const Duration(seconds: 2));
    expect(r.ok, isTrue);
    expect(r.snrAtTarget, -10.0);
    await radio.dispose();
  });

  test('our node gave up and nothing came: MAX_RETRANSMIT at the timeout',
      () async {
    final (radio, _) = await connected((p) => [
          routingFrame(p,
              from: mobileNum, error: pb.Routing_Error.MAX_RETRANSMIT)
        ]);
    final r = await radio
        .traceroute(baseNum, timeout: const Duration(milliseconds: 100))
        .timeout(const Duration(seconds: 2));
    expect(r.failureReason, 'MAX_RETRANSMIT');
    expect(r.roundTrip.inMilliseconds, greaterThanOrEqualTo(90));
    await radio.dispose();
  });

  test('a second trace within 30 s is RATE_LIMITED and not sent', () async {
    final (radio, t) = await connected((p) => [
          traceAnswer(p, snrTowards: [4], snrBack: [8])
        ]);
    expect((await radio.traceroute(baseNum)).ok, isTrue);
    final r = await radio.traceroute(baseNum);
    expect(r.failureReason, 'RATE_LIMITED');
    expect(t.packets.where(isTrace), hasLength(1));
    await radio.dispose();
  });

  test('a trace the node turns away with a notice ends at once', () async {
    final (radio, _) = await connected((p) => [
          pb.FromRadio(
              clientNotification: pb.ClientNotification(
                  replyId: p.id,
                  level: pb.LogRecord_Level.WARNING,
                  message: 'TraceRoute can only be sent once every 30 seconds'))
        ]);
    final r =
        await radio.traceroute(baseNum).timeout(const Duration(seconds: 2));
    expect(r.failureReason, 'RATE_LIMITED');
    await radio.dispose();
  });

  test('the trace goes out on the channel asked for', () async {
    final (radio, t) = await connected((p) => [
          traceAnswer(p, snrTowards: [4], snrBack: [8])
        ]);
    await radio.traceroute(baseNum, hopLimit: 1, channel: 2);
    final sent = t.packets.where(isTrace).single;
    expect(sent.channel, 2);
    expect(sent.hopLimit, 1);
    expect(sent.pkiEncrypted, isFalse);
    expect(sent.to, baseNum);
    await radio.dispose();
  });

  test('an ACK does not end the trace; the answer does', () async {
    final (radio, _) = await connected((p) => [
          routingFrame(p, from: baseNum),
          traceAnswer(p, snrTowards: [4], snrBack: [8]),
        ]);
    final r =
        await radio.traceroute(baseNum).timeout(const Duration(seconds: 2));
    expect(r.ok, isTrue);
    expect(r.snrTowards, [1.0]);
    await radio.dispose();
  });

  test('answers from another node or to another request are ignored', () async {
    final (radio, _) = await connected((p) => [
          traceAnswer(p, from: relayNum, snrTowards: [1]),
          traceAnswer(pb.MeshPacket(id: p.id ^ 0x5a5a), snrTowards: [2]),
        ]);
    final r = await radio
        .traceroute(baseNum, timeout: const Duration(milliseconds: 100))
        .timeout(const Duration(seconds: 2));
    expect(r.failureReason, 'TIMEOUT');
    await radio.dispose();
  });

  test('a link drop ends a trace in flight as LINK_LOST', () async {
    final (radio, _) = await connected((p) => const []);
    final f = radio.traceroute(baseNum);
    await Future<void>.delayed(Duration.zero);
    await radio.disconnect();
    final r = await f.timeout(const Duration(seconds: 2));
    expect(r.failureReason, 'LINK_LOST');
    await radio.dispose();
  });

  test('refuses itself, broadcast, and when not ready', () async {
    final (radio, t) = await connected((p) => const []);
    expect((await radio.traceroute(mobileNum)).failureReason, 'BAD_TARGET');
    expect((await radio.traceroute(0xFFFFFFFF)).failureReason, 'BAD_TARGET');
    expect(
        t.packets.where((p) => p.decoded.portnum == pn.PortNum.TRACEROUTE_APP),
        isEmpty);
    await radio.disconnect();
    expect((await radio.traceroute(baseNum)).failureReason, 'NOT_READY');
    await radio.dispose();
  });

  test('tracerouteResultFrom maps the wire values', () {
    final r = tracerouteResultFrom(
      pb.RouteDiscovery(
          route: [relayNum], snrTowards: [-127, 127], snrBack: [0]),
      target: baseNum,
      roundTrip: const Duration(milliseconds: 1234),
    );
    expect(r.snrTowards, [-31.75, 31.75]);
    expect(r.snrBack, [0.0]);
    expect(r.roundTrip.inMilliseconds, 1234);
    expect(r.toString(), contains('!30(-31.75 dB) > !20(31.75 dB)'));
  });
}
