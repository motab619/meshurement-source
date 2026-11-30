// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The base logger (test mesh requirements §4): answers 0x13 pings with the
// 0x14 pong, byte for byte, and nothing else.

import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/base_log_queries.dart';
import 'package:mesh_analyzer/data/radio/hop_probe.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/base_log/base_log_recorder.dart';
import 'package:mesh_analyzer/services/base_logger.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_hop_radio.dart';

const baseNum = 0x20;
const walker = 0xA1B2C311;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // DiagLog's file lookup

  late FakeHopRadio radio;
  late SharedPreferences prefs;
  late MemoryBaseLoggerStore store;
  late AppDatabase db;
  late BaseLogger logger;
  var sessionActive = false;
  // Just before UTC midnight, as in the hop vectors.
  final at = DateTime.utc(2026, 11, 18, 23, 59, 59, 900);

  BaseLogger build() => BaseLogger(
        radio: radio,
        prefs: prefs,
        store: store,
        devicePosition: () => const BasePosition(
            latitude: 33.6803123,
            longitude: -116.2378456,
            source: HopPositionSource.device,
            accuracyM: 6),
        sessionActive: () => sessionActive,
        clock: () => at,
        recorder: BaseLogRecorder(
            db: db, installId: 'test', clock: () => at, timers: false),
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = MemoryBaseLoggerStore();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sessionActive = false;
    radio = FakeHopRadio(myNodeId: baseNum)
      ..deviceRole = 0 // CLIENT
      ..configuredHopLimit = 3
      ..radioSettings = const RadioSettings(txPowerDbm: 1);
    logger = build();
    await logger.init();
  });

  tearDown(() async {
    logger.dispose();
    await radio.dispose();
    await db.close();
  });

  /// The hop ping vector (run 0xbeef, #513, tx 1 dBm, CLIENT) as the
  /// base heard it: 2 hops, last through …3f, −3.25 dB, −104 dBm.
  final vectorPing = [0x13, 0xbe, 0xef, 0x02, 0x01, 0x01, 0x00];
  ReceivedPacket heardPing(
          {List<int>? payload,
          int? to,
          int hopStart = 3,
          int hopLimit = 1,
          int? relay = 0x3f,
          bool queued = false}) =>
      radio.hopPacket(payload ?? vectorPing,
          from: walker,
          to: to ?? baseNum,
          type: PacketType.hopPing,
          snr: -3.25,
          rssi: -104,
          hopStart: hopStart,
          hopLimit: hopLimit,
          relayNode: relay,
          queued: queued);

  Future<void> hear(ReceivedPacket p) async {
    radio.pushPacket(p);
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  test('answers with the bytes a walker reads', () async {
    expect(await logger.start(), isNull);
    expect(logger.isOn, isTrue);
    expect(prefs.getBool(BaseLogger.prefKey), isTrue);
    await hear(heardPing());

    final sent = radio.sentFrames.single;
    expect(sent.to, walker);
    expect(sent.hopLimit, 3, reason: "the ping's hop_start");
    final ms = msOfUtcDay(at);
    final lat = ByteData(4)..setInt32(0, 336803123);
    final lon = ByteData(4)..setInt32(0, -1162378456);
    expect(sent.frame, [
      0x14, 0xbe, 0xef, 0x02, 0x01, // pong, run id and seq echoed
      0x02, // hops the ping took
      0xf3, // −3.25 dB × 4
      0x98, // −104 dBm
      0x3f, // relay
      0x01, // base tx power
      0x00, // base role CLIENT
      ms >> 24, (ms >> 16) & 0xff, (ms >> 8) & 0xff, ms & 0xff,
      0x00, 0x00, // processing ms
      ...lat.buffer.asUint8List(),
      ...lon.buffer.asUint8List(),
      0x01, // device GPS
      0x06, // ±6 m
    ]);
    // What the decoder (the same vectors) makes of it.
    expect(
        HopPong.decode(sent.frame),
        HopPong(
          runId: 0xbeef,
          seq: 513,
          hops: 2,
          snrDb: -3.25,
          rssiDbm: -104,
          relayByte: 0x3f,
          baseTxPowerDbm: 1,
          baseRole: 0,
          baseRxMsOfDay: ms,
          baseProcMs: 0,
          baseLat: 33.6803123,
          baseLon: -116.2378456,
          baseSource: HopPositionSource.device,
          baseAccuracyM: 6,
        ));

    final row = logger.heard.single;
    expect(row.answered, isTrue);
    expect(row.seq, 513);
    expect(row.hops, 2);
    expect(row.relay, 0x3f);
    expect(row.fromTxPowerDbm, 1);
    expect(logger.answered, 1);
    await logger.recorder!.flush();
    final log = (await db.newestOwnBaseLog())!;
    final probe = (await db.getBaseLogData(log.id)).probes.single;
    expect((probe.seq, probe.hopCount, probe.relayNode), (513, 2, 0x3f));
    expect(probe.answered, isTrue);
  });

  test('a direct ping: hops 0, no relay byte ', () async {
    await logger.start();
    await hear(heardPing(hopStart: 3, hopLimit: 3, relay: walker & 0xff));
    final pong = HopPong.decode(radio.sentFrames.single.frame)!;
    expect(pong.hops, 0);
    expect(pong.relayByte, isNull);
  });

  test('a Direct only ping (hop limit 0) is answered with hop limit 0',
      () async {
    await logger.start();
    await hear(heardPing(hopStart: 0, hopLimit: 0, relay: walker & 0xff));
    expect(radio.sentFrames.single.hopLimit, 0);
    expect(HopPong.decode(radio.sentFrames.single.frame)!.hops, 0);
  });

  test('Direct only as firmware 2.7.26 delivers it (no relay byte)',
      () async {
    // Bench 2026-11-23: hop_start 0, hop_limit 0, relay_node 0.
    await logger.start();
    await hear(heardPing(hopStart: 0, hopLimit: 0, relay: 0));
    expect(radio.sentFrames.single.hopLimit, 0);
    expect(HopPong.decode(radio.sentFrames.single.frame)!.hops, isNull);
  });

  test('hop_start unknown: radio\'s hop limit, hops unknown', () async {
    await logger.start();
    await hear(heardPing(hopStart: 0, hopLimit: 2, relay: 0)); // pre-2.3
    expect(radio.sentFrames.single.hopLimit, 3);
    expect(HopPong.decode(radio.sentFrames.single.frame)!.hops, isNull);
  });

  test('sends nothing else: pings to other nodes, broadcasts, pongs, replays',
      () async {
    await logger.start();
    await hear(heardPing(to: 0x99));
    await hear(heardPing(to: 0xFFFFFFFF));
    await hear(radio.hopPacket(const HopPong(runId: 1, seq: 1).encode(),
        from: walker, type: PacketType.hopPong));
    await hear(heardPing(payload: 'ping'.codeUnits));
    expect(radio.sentFrames, isEmpty);
    // A ping replayed from the node's buffer is logged, not answered.
    await hear(heardPing(queued: true));
    expect(radio.sentFrames, isEmpty);
    expect(logger.heard.single.answered, isFalse);
  });

  test('refuses the public channel', () async {
    radio.onPublicChannel = true;
    final why = await logger.start();
    expect(why, contains('public channel'));
    expect(logger.isOn, isFalse);
    expect(prefs.getBool(BaseLogger.prefKey), isNull);
  });

  test('on, then the node lands on the public channel: answers nothing',
      () async {
    await logger.start();
    radio.onPublicChannel = true;
    await hear(heardPing());
    expect(radio.sentFrames, isEmpty);
    expect(logger.answering, isFalse);
    expect(logger.waitingReason, contains('public channel'));
  });

  test('refuses without a link, in demo, while recording', () async {
    radio.setState(RadioConnectionState.disconnected);
    expect(await logger.start(), contains('Connect to the base node'));
    radio.setState(RadioConnectionState.ready);
    sessionActive = true;
    expect(await logger.start(), contains('session is recording'));
    sessionActive = false;
    radio.isDemo = true;
    expect(await logger.start(), contains('Demo'));
    expect(logger.isOn, isFalse);
  });

  test('resumes after a restart and answers once the node is back', () async {
    await logger.start();
    await hear(heardPing());
    await logger.suspend(); // the app goes away
    logger.dispose();
    radio.setState(RadioConnectionState.disconnected);
    logger = build();
    await logger.init();
    expect(logger.isOn, isTrue);
    expect(logger.heard, hasLength(1), reason: 'list read back');
    final logs = await db.watchBaseLogs().first;
    expect(logs, hasLength(1), reason: 'the same run continues');
    expect(logger.waitingReason, contains('Waiting for the base node'));
    radio.setState(RadioConnectionState.ready);
    await hear(heardPing(payload: const HopPing(runId: 2, seq: 1).encode()));
    expect(radio.sentFrames, hasLength(2));
    await logger.stop();
    expect(prefs.getBool(BaseLogger.prefKey), isFalse);
    await hear(heardPing());
    expect(radio.sentFrames, hasLength(2));
  });

  test('a pong our radio refuses is marked on its row', () async {
    await logger.start();
    await hear(heardPing());
    radio.refuse(radio.sentFrames.single.packetId, 'DUTY_CYCLE_LIMIT');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(logger.heard.single.error, 'DUTY_CYCLE_LIMIT');
    expect(logger.answered, 0);
  });

  test('the base position: device fix beats the node, keeps the better one',
      () {
    const node = BasePosition(
        latitude: 1, longitude: 1, source: HopPositionSource.radio);
    const dev10 = BasePosition(
        latitude: 2,
        longitude: 2,
        source: HopPositionSource.device,
        accuracyM: 10);
    const dev5 = BasePosition(
        latitude: 3,
        longitude: 3,
        source: HopPositionSource.device,
        accuracyM: 5);
    expect(BasePosition.better(null, node), node);
    expect(BasePosition.better(node, dev10), dev10);
    expect(BasePosition.better(dev10, node), dev10);
    expect(BasePosition.better(dev10, dev5), dev5);
    expect(BasePosition.better(dev5, dev10), dev5);
  });

  test('the T3 JSON list is read once into the list, then gone', () async {
    logger.dispose();
    store.rows = [
      LoggedPing(at: at, from: walker, runId: 1, seq: 7, pongPacketId: 3)
    ];
    logger = build();
    await logger.init();
    expect(logger.heard.single.seq, 7);
    expect(store.rows, isEmpty);
  });

  test('rows survive a JSON round trip', () {
    final r = LoggedPing(
        at: at,
        from: walker,
        runId: 1,
        seq: 2,
        hops: 1,
        snr: -3.25,
        rssi: -100,
        relay: 0x3f,
        procMs: 4,
        pongPacketId: 9);
    final back = LoggedPing.fromJson(r.toJson())!;
    expect(back.at, at);
    expect(back.snr, -3.25);
    expect(back.relay, 0x3f);
    expect(back.answered, isTrue);
    expect(LoggedPing.fromJson({'bad': 1}), isNull);
  });
}
