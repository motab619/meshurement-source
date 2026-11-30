// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The walker side of the two-way probe (test mesh requirements §5): the
// detector's state machine driven through ActiveProbeService with a fake
// radio, and where a pong's numbers land in the database.

import 'package:drift/native.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/hop_probe.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/active_probe_service.dart';
import 'package:mesh_analyzer/services/airtime_model.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/out_of_range_monitor.dart';
import 'package:mesh_analyzer/services/packet_processor.dart';
import 'package:mesh_analyzer/services/range_test_detector.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import 'fakes/fake_hop_radio.dart';

const me = 0x10;
const base = 0x20;
const runId = 0x4242;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // DiagLog's file lookup

  late AppDatabase db;
  late FakeHopRadio radio;
  late ActiveProbeService probe;
  late int sessionId;

  /// Whether the fake base logger answers, and how it says it heard us.
  var loggerOn = true;
  HopPong defaultPong(HopPing ping) => HopPong(
        runId: ping.runId,
        seq: ping.seq,
        hops: 0,
        snrDb: -6.25,
        rssiDbm: -110,
        baseTxPowerDbm: 22,
        baseRole: 0,
        baseRxMsOfDay: msOfUtcDay(DateTime.now()),
        baseProcMs: 3,
        baseLat: 33.5,
        baseLon: -116.5,
        baseSource: HopPositionSource.device,
        baseAccuracyM: 5,
      );
  var pongFor = defaultPong;

  Future<void> start({int relayHops = 0, bool directOnly = false}) async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    radio = FakeHopRadio(myNodeId: me);
    radio.radioSettings = const RadioSettings(txPowerDbm: 17, hopLimit: 3);
    radio.onHopFrame = (sent) {
      if (!loggerOn) return;
      final ping = HopPing.decode(sent.frame);
      if (ping == null) return;
      Future<void>.delayed(const Duration(milliseconds: 5),
          () => radio.pushPong(pongFor(ping).encode(), from: base));
    };
    probe = ActiveProbeService(db: db, radio: radio, gps: GpsService())
      ..lostWindowOverride = const Duration(milliseconds: 150)
      ..detectorFactory = () =>
          ProbeModeDetector(hopRetryInterval: const Duration(milliseconds: 1));
    final baseId = await db.upsertNode(nodeId: base);
    final mapId = await db.createCoverageMap(name: 'm', baseNodeId: baseId);
    sessionId = await db.createSession(
        coverageMapId: mapId, runId: runId, probeKind: 'classic');
    probe.start(
      sessionId: sessionId,
      baseMeshNodeId: base,
      runId: runId,
      relayHops: relayHops,
      directOnly: directOnly,
    );
  }

  setUp(() {
    loggerOn = true;
    pongFor = defaultPong;
  });

  tearDown(() async {
    probe.dispose();
    await radio.dispose();
    await db.close();
  });

  Future<List<PacketEvent>> rows(String direction) async =>
      (await db.getEventsForSession(sessionId,
              includeMisses: true, includeRelayed: true))
          .where((e) => e.direction == direction)
          .toList();

  Future<List<String>> statuses() async => [
        for (final p in (await db.getPingsForSession(sessionId)).values)
          p.ackStatus
      ];

  PingOutcome receipt(int id) => PingOutcome(
      pingId: id,
      status: PingStatus.received,
      responder: base,
      snr: 1,
      rssi: -100,
      roundTrip: const Duration(milliseconds: 900));

  test('start → hop: the opening probe gets a pong, logger mode', () async {
    await start();
    expect(probe.probeMode.value, ProbeMode.detecting);
    await probe.pingNow();
    expect(radio.sentFrames, hasLength(1));
    expect(radio.pingTargets, isEmpty, reason: 'no classic ping');
    final ping = HopPing.decode(radio.sentFrames.single.frame)!;
    expect(ping.runId, runId);
    expect(ping.seq, 1);
    expect(ping.txPowerDbm, 17);
    expect(ping.role, 1);
    expect(radio.sentFrames.single.to, base);
    expect(radio.sentFrames.single.hopLimit, 1);
    expect(probe.probeMode.value, ProbeMode.hop);
    expect(probe.intervalSec,
        AirtimeModel.hopIntervalSecFor(radio.currentPreset, 60),
        reason: 'the pong costs more air than an ACK: same share');
    expect(probe.intervalSec, greaterThan(60));
    expect((await db.getSessionById(sessionId))!.probeKind, 'hop');
    expect(await statuses(), [AckStatus.received]);
    expect(probe.pingsOk, 1);
    // Next ones are hop probes too, with the next seq.
    await probe.pingNow();
    expect(HopPing.decode(radio.sentFrames.last.frame)!.seq, 2);
    expect(radio.pingTargets, isEmpty);
  });

  test('pong rows: back leg in rx_*, out leg in uplink_* and base_*', () async {
    await start();
    final samples = <PingSample>[];
    probe.outcomes.listen(samples.add);
    await probe.pingNow();

    final tx = (await rows(PacketDirection.tx)).single;
    expect(tx.packetType, PacketType.ping);
    expect(tx.seq, 1);
    expect(tx.hopLimit, 1);
    expect(tx.meshPacketId, radio.sentFrames.single.packetId);

    final reply = (await rows(PacketDirection.ack)).single;
    expect(reply.sourceKind, SourceKind.ack);
    expect(reply.seq, 1);
    // Back: how we heard the pong.
    expect(reply.rxSnr, 4.5);
    expect(reply.rxRssi, -97);
    expect(reply.hopCount, 0);
    // Out: how the base heard the probe.
    expect(reply.uplinkSnr, -6.25);
    expect(reply.uplinkRssi, -110);
    expect(reply.uplinkHopCount, 0);
    expect(reply.uplinkRelay, isNull);
    expect(reply.baseTxPowerDbm, 22);
    expect(reply.baseDeviceRole, 'CLIENT');
    expect(reply.baseProcessingMs, 3);
    expect(reply.baseRxAt, isNotNull);
    expect(reply.outLegMs, isNotNull);
    expect(reply.backLegMs, isNotNull);
    final corr = (await db.getPingsForSession(sessionId)).values.single;
    expect(corr.ackEventId, reply.id);
    expect(corr.roundTripMs, isNotNull);

    await Future<void>.delayed(Duration.zero);
    final s = samples.single;
    expect(s.hopProbe, isTrue);
    expect(s.twoWay, isTrue);
    expect(s.snr, 4.5);
    expect(s.uplinkSnr, -6.25);
    expect(s.uplinkRssi, -110);
    expect(s.fromBase, isTrue);
    expect(probe.lastAckSnr, 4.5);
    expect(probe.lastUplinkSnr, -6.25);
  });

  test('a relayed leg keeps hops and relay, not the relay\'s signal', () async {
    pongFor = (ping) => HopPong(
        runId: ping.runId,
        seq: ping.seq,
        hops: 1,
        snrDb: 2,
        rssiDbm: -90,
        relayByte: 0x3f);
    await start(relayHops: 2);
    radio.onHopFrame = (sent) {
      final ping = HopPing.decode(sent.frame)!;
      Future<void>.delayed(
          const Duration(milliseconds: 5),
          () => radio.pushPong(pongFor(ping).encode(),
              from: base, hopStart: 2, hopLimit: 1, relayNode: 0x3f));
    };
    await probe.pingNow();
    expect(radio.sentFrames.single.hopLimit, 2, reason: 'relay count');
    expect(radio.classicPingHopLimit, 2);
    final reply = (await rows(PacketDirection.ack)).single;
    expect(reply.hopCount, 1);
    expect(reply.relayNode, 0x3f);
    expect(reply.rxSnr, isNull);
    expect(reply.rxRssi, isNull);
    expect(reply.uplinkHopCount, 1);
    expect(reply.uplinkRelay, 0x3f);
    expect(reply.uplinkSnr, isNull);
    expect(reply.uplinkRssi, isNull);
    expect(await statuses(), [AckStatus.received]);
  });

  test('Direct only: hop probes go out with hop limit 0', () async {
    await start(relayHops: 2, directOnly: true);
    await probe.pingNow();
    expect(radio.sentFrames.single.hopLimit, 0);
    expect(probe.directOnly, isTrue);
    // A classic ping can't: the firmware replaces 0 on want_ack packets.
    expect(radio.classicPingHopLimit, 2);
    final tx = (await rows(PacketDirection.tx)).single;
    expect(tx.hopLimit, 0);
  });

  test('start → classic: no pong in the window, classic pings follow',
      () async {
    loggerOn = false;
    await start();
    probe.detectorFactory = ProbeModeDetector.new; // default 5 min retry
    probe.start(sessionId: sessionId, baseMeshNodeId: base, runId: runId);
    await probe.pingNow();
    expect(probe.probeMode.value, ProbeMode.classic);
    expect(await statuses(), [AckStatus.timeout]);
    expect((await db.getSessionById(sessionId))!.probeKind, 'classic');
    radio.script.add(receipt);
    await probe.pingNow();
    expect(radio.pingTargets, [base]);
    expect(radio.sentFrames, hasLength(1), reason: 'no hop retry yet');
  });

  test('a late pong is stored but the probe stays lost', () async {
    loggerOn = false;
    await start();
    await probe.pingNow();
    expect(await statuses(), [AckStatus.timeout]);
    final ping = HopPing.decode(radio.sentFrames.single.frame)!;
    radio.pushPong(pongFor(ping).encode(), from: base);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(await statuses(), [AckStatus.timeout]);
    expect(await rows(PacketDirection.ack), isEmpty);
    final late = (await rows(PacketDirection.rx)).single;
    expect(late.sourceKind, SourceKind.lateReply);
    expect(SourceKind.notSamples, contains(late.sourceKind));
    expect(late.uplinkSnr, -6.25);
    expect(probe.probeMode.value, ProbeMode.classic);
  });

  test('late logger: classic, then a retry hop gets a pong', () async {
    loggerOn = false;
    await start();
    await probe.pingNow(); // opening hop, lost
    expect(probe.probeMode.value, ProbeMode.classic);
    loggerOn = true;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await probe.pingNow(); // retry interval (1 ms here) is up: hop
    expect(radio.sentFrames, hasLength(2));
    expect(probe.probeMode.value, ProbeMode.hop);
    expect((await db.getSessionById(sessionId))!.probeKind, 'hop');
  });

  test('logger stopped: 3 lost pongs, a classic receipt → banner, classic',
      () async {
    await start();
    await probe.pingNow();
    expect(probe.probeMode.value, ProbeMode.hop);
    loggerOn = false;
    for (var i = 0; i < 3; i++) {
      await probe.pingNow();
    }
    expect(radio.pingTargets, isEmpty);
    radio.script.add(receipt);
    await probe.pingNow(); // the check
    expect(radio.pingTargets, [base]);
    expect(probe.probeMode.value, ProbeMode.classic);
    expect(probe.intervalSec, 60, reason: 'back to the interval asked for');
    expect(probe.loggerStoppedAt.value, isNotNull);
    probe.dismissLoggerStopped();
    expect(probe.loggerStoppedAt.value, isNull);
  });

  test('3 lost pongs and no receipt either: still logger mode', () async {
    await start();
    await probe.pingNow();
    loggerOn = false;
    for (var i = 0; i < 3; i++) {
      await probe.pingNow();
    }
    await probe.pingNow(); // the check times out (empty script)
    expect(radio.pingTargets, [base]);
    expect(probe.probeMode.value, ProbeMode.hop);
    expect(probe.loggerStoppedAt.value, isNull);
    await probe.pingNow();
    expect(radio.sentFrames, hasLength(5), reason: 'hop probes again');
  });

  test('our radio refusing a hop probe: error, not a loss', () async {
    loggerOn = false;
    await start();
    radio.onHopFrame = (sent) => Future<void>.delayed(
        const Duration(milliseconds: 5),
        () => radio.refuse(sent.packetId, 'PKI_SEND_FAIL_PUBLIC_KEY'));
    await probe.pingNow();
    expect(await statuses(), ['error:PKI_SEND_FAIL_PUBLIC_KEY']);
    expect(probe.probeMode.value, ProbeMode.detecting);
  });

  test('a resumed session carries on after the highest seq', () async {
    await start();
    await probe.pingNow();
    await probe.pingNow();
    probe.stop();
    probe.start(sessionId: sessionId, baseMeshNodeId: base, runId: runId);
    await probe.pingNow();
    expect(HopPing.decode(radio.sentFrames.last.frame)!.seq, 3);
  });

  test('MeshCore and sessions without a run id: no hop probe', () async {
    await start();
    probe.start(sessionId: sessionId, baseMeshNodeId: base); // no run id
    expect(probe.probeMode.value, isNull);
    await probe.pingNow();
    expect(radio.sentFrames, isEmpty);
    expect(radio.pingTargets, [base]);
  });

  test('out of range in hop mode: a pong is the base answering, stored once',
      () async {
    await start();
    final monitor = OutOfRangeMonitor(
        notifications: FlutterLocalNotificationsPlugin(), radio: radio);
    final processor = PacketProcessor(
      db: db,
      radio: radio,
      gps: GpsService(),
      rangeTestDetector: RangeTestDetector(),
      outOfRangeMonitor: monitor,
    )..activeSessionId = sessionId;
    processor.start();
    monitor.configure(baseNodeId: base, timeoutSec: 120);
    expect(monitor.lastHeardBase, isNull);
    await probe.pingNow();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(monitor.lastHeardBase, isNotNull);
    expect(monitor.state, RangeState.inRange);
    // PacketProcessor leaves the pong to the probe: one reply row only.
    final all = await db.getEventsForSession(sessionId);
    expect(all.where((e) => e.direction != PacketDirection.tx), hasLength(1));
    processor.dispose();
    monitor.dispose();
  });
}
