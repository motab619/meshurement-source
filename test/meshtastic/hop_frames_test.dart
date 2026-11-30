// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// MeshtasticRadio's hop test frames (test mesh requirements §5): what goes
// on the link for a 0x13 / 0x14, how received frames are typed, a local
// NAK, and the classic ping's hop limit.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/hop_probe.dart';
import 'package:mesh_analyzer/data/radio/hop_probe_radio.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/config.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/portnums.pbenum.dart' as pb;
import 'package:mesh_analyzer/utils/constants.dart';

import 'fake_meshtastic_transport.dart';

const mobileNum = 0x10;
const baseNum = 0x20;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMeshtasticTransport t;
  late MeshtasticRadio radio;

  setUp(() async {
    t = FakeMeshtasticTransport(myNodeNum: mobileNum, nodes: [
      pb.NodeInfo(num: mobileNum, user: pb.User(longName: 'Mobile')),
      pb.NodeInfo(num: baseNum, user: pb.User(longName: 'Base')),
    ]);
    radio = MeshtasticRadio(transport: t);
    await radio.connect(const RadioDescriptor(id: 'mob', name: 'Mobile'));
    expect(radio.isReady, isTrue);
  });

  tearDown(() => radio.dispose());

  pb.MeshPacket lastHop() => t.packets.lastWhere(
      (p) => p.hasDecoded() && p.decoded.portnum == pb.PortNum.PRIVATE_APP);

  test('is a HopProbeRadio, reached through radioAs', () {
    expect(radio, isA<HopProbeRadio>());
    expect(radio.configuredHopLimit, 3);
    expect(radio.deviceRoleName(1), 'CLIENT_MUTE');
    expect(radio.deviceRoleName(2), 'ROUTER');
  });

  test('a hop frame: private-app DM, no want_ack, the exact hop limit',
      () async {
    final frame =
        const HopPing(runId: 0xbeef, seq: 513, txPowerDbm: 1, role: 0).encode();
    int? before;
    final id = await radio.sendHopFrame(baseNum, frame,
        hopLimit: 0, beforeSend: (i) => before = i);
    final p = lastHop();
    expect(p.id, id);
    expect(before, id, reason: 'id handed over before writing');
    expect(p.to, baseNum);
    expect(p.wantAck, isFalse);
    expect(p.hasHopLimit(), isTrue, reason: 'set explicitly, even 0');
    expect(p.hopLimit, 0);
    expect(p.decoded.payload, [0x13, 0xbe, 0xef, 0x02, 0x01, 0x01, 0x00]);
    expect(p.decoded.wantResponse, isFalse);

    await radio.sendHopFrame(baseNum, frame, hopLimit: 2);
    expect(lastHop().hopLimit, 2);
  });

  test('refuses to send to itself', () async {
    expect(() => radio.sendHopFrame(mobileNum, [0x13], hopLimit: 1),
        throwsArgumentError);
  });

  test('a local NAK for a hop frame comes out as a HopSendFailure', () async {
    t.onPacket = (p) => p.decoded.portnum == pb.PortNum.PRIVATE_APP
        ? [
            routingFrame(p,
                from: mobileNum,
                rssi: 0,
                error: pb.Routing_Error.PKI_SEND_FAIL_PUBLIC_KEY)
          ]
        : null;
    final failures = <HopSendFailure>[];
    final sub = radio.hopSendFailures.listen(failures.add);
    final id = await radio.sendHopFrame(
        baseNum, const HopPing(runId: 1, seq: 1).encode(),
        hopLimit: 1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(failures.single.packetId, id);
    expect(failures.single.reason, 'PKI_SEND_FAIL_PUBLIC_KEY');
    await sub.cancel();
  });

  test('received hop frames are typed hop_ping / hop_pong with their link',
      () async {
    final got = <ReceivedPacket>[];
    final sub = radio.packets.listen(got.add);
    pb.FromRadio frameOf(List<int> payload) => pb.FromRadio(
          packet: pb.MeshPacket(
            from: baseNum,
            to: mobileNum,
            id: 77,
            rxSnr: -3.25,
            rxRssi: -104,
            hopStart: 3,
            hopLimit: 1,
            relayNode: 0x3f,
            decoded: pb.Data(portnum: pb.PortNum.PRIVATE_APP, payload: payload),
          ),
        );
    t.push(frameOf(const HopPong(runId: 1, seq: 2).encode()));
    t.push(frameOf(const HopPing(runId: 1, seq: 2).encode()));
    t.push(frameOf('ping'.codeUnits));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(got.map((p) => p.type),
        [PacketType.hopPong, PacketType.hopPing, PacketType.other]);
    final pong = got.first;
    expect(pong.to, mobileNum);
    expect(pong.snr, -3.25);
    expect(pong.rssi, -104);
    expect(hopsTravelled(pong), 2);
    expect(pong.relayNode, 0x3f);
    await sub.cancel();
  });

  test('the classic ping goes out with classicPingHopLimit (1..7)', () async {
    unawaited(radio.ping(baseNum, timeout: const Duration(milliseconds: 20)));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(lastHop().hopLimit, 1);
    expect(lastHop().wantAck, isTrue);
    radio.classicPingHopLimit = 3;
    unawaited(radio.ping(baseNum, timeout: const Duration(milliseconds: 20)));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(lastHop().hopLimit, 3);
    radio.classicPingHopLimit = 0; // the firmware would replace 0
    expect(radio.classicPingHopLimit, 1);
    await Future<void>.delayed(const Duration(milliseconds: 40));
  });

  group('hopsTravelled / pongHopLimitFor', () {
    ReceivedPacket heard({int? hopStart, int? hopLimit, int? relay}) =>
        ReceivedPacket(
            from: 0xA155,
            type: PacketType.hopPing,
            hopStart: hopStart,
            hopLimit: hopLimit,
            relayNode: relay);

    test('hop_start − hop_limit; unknown when hop_start is 0', () {
      expect(hopsTravelled(heard(hopStart: 3, hopLimit: 3, relay: 0x55)), 0);
      expect(hopsTravelled(heard(hopStart: 3, hopLimit: 1, relay: 0x3f)), 2);
      expect(hopsTravelled(heard(hopStart: 0, hopLimit: 0)), isNull);
      // Sent with no hops left: the sender's own relay byte says direct.
      expect(hopsTravelled(heard(hopStart: 0, hopLimit: 0, relay: 0x55)), 0);
    });

    test('a pong answers with the ping\'s hop_start, 0 for Direct only', () {
      expect(
          pongHopLimitFor(heard(hopStart: 2, hopLimit: 1), configured: 3), 2);
      expect(
          pongHopLimitFor(heard(hopStart: 0, hopLimit: 0, relay: 0x55),
              configured: 3),
          0);
      // Firmware 2.7.26 gives a Direct-only ping no relay byte (bench
      // 2026-11-23): 0/0 alone still means "sent with hop limit 0".
      expect(
          pongHopLimitFor(heard(hopStart: 0, hopLimit: 0), configured: 5), 0);
      // hop_start 0 with hops left (pre-2.3 firmware): the radio's hop
      // limit, else 3.
      expect(
          pongHopLimitFor(heard(hopStart: 0, hopLimit: 2), configured: 5), 5);
      expect(pongHopLimitFor(heard(hopStart: 0, hopLimit: 2)), 3);
    });
  });

  test('device role from the config', () async {
    t.push(pb.FromRadio(
        config: pb.Config(
            device: pb.Config_DeviceConfig(
                role: pb.Config_DeviceConfig_Role.CLIENT_MUTE))));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(radio.deviceRole, 1);
  });
}
