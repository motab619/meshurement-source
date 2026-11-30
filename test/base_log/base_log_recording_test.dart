// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Base log recording (test mesh T4): every packet, probe, counter sample
// and minute summary goes to the v14 tables; the MeshCore listener records
// and sends nothing; the storage guard stops by itself and says why.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/base_log_queries.dart';
import 'package:mesh_analyzer/data/radio/hop_probe.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/radio_counters.dart';
import 'package:mesh_analyzer/services/base_log/base_log_model.dart';
import 'package:mesh_analyzer/services/base_log/base_log_recorder.dart';
import 'package:mesh_analyzer/services/base_logger.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_hop_radio.dart';
import '../fakes/fake_mesh_radio.dart';

const baseNum = 0x20;
const walker = 0xA1B2C311;
const stranger = 0x0BADF00D;

class CountingHopRadio extends FakeHopRadio implements RadioCountersSource {
  CountingHopRadio({super.myNodeId});
  final _c = StreamController<RadioCounters>.broadcast();
  void pushCounters(RadioCounters c) {
    lastCounters = c;
    _c.add(c);
  }

  @override
  Stream<RadioCounters> get counters => _c.stream;
  @override
  RadioCounters? lastCounters;
}

class CountingMeshCoreRadio extends FakeMeshRadio
    implements RadioCountersSource {
  CountingMeshCoreRadio()
      : super(myNodeId: baseNum, protocol: RadioProtocol.meshcore);
  final _c = StreamController<RadioCounters>.broadcast();
  void pushCounters(RadioCounters c) => _c.add(c);

  @override
  Stream<RadioCounters> get counters => _c.stream;
  @override
  RadioCounters? lastCounters;
}

ReceivedPacket pkt({
  required int from,
  String type = PacketType.position,
  int id = 1,
  int hopStart = 3,
  int hopLimit = 3,
  int? relay,
  double? snr = 5,
  List<int> payload = const [1, 2, 3],
  int? to = 0xFFFFFFFF,
}) =>
    ReceivedPacket(
      from: from,
      to: to,
      packetId: id,
      type: type,
      snr: snr,
      rssi: -90,
      hops: hopStart - hopLimit,
      hopStart: hopStart,
      hopLimit: hopLimit,
      relayNode: relay,
      wantAck: false,
      payload: Uint8List.fromList(payload),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late SharedPreferences prefs;
  late DateTime now;
  int? freeBytes;
  var sizeLimit = BaseLogRecorder.defaultSizeLimitBytes;

  BaseLogRecorder recorder() => BaseLogRecorder(
        db: db,
        installId: 'install-a',
        appVersion: () => '1.0.0+9',
        clock: () => now,
        freeBytes: () async => freeBytes,
        sizeLimitBytes: () => sizeLimit,
        timers: false,
      );

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 5));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    now = DateTime.utc(2026, 11, 20, 10, 0, 5);
    freeBytes = null;
    sizeLimit = BaseLogRecorder.defaultSizeLimitBytes;
  });
  tearDown(() => db.close());

  group('Meshtastic logger', () {
    late CountingHopRadio radio;
    late BaseLogger logger;

    setUp(() async {
      radio = CountingHopRadio(myNodeId: baseNum)
        ..displayName = 'MeshTest Base'
        ..deviceRole = 0
        ..configuredHopLimit = 3
        ..radioSettings =
            const RadioSettings(region: 'US', txPowerDbm: 1, hopLimit: 3);
      logger = BaseLogger(
        radio: radio,
        prefs: prefs,
        store: MemoryBaseLoggerStore(),
        recorder: recorder(),
        testMeshNodes: () => {walker},
        clock: () => now,
        devicePosition: () => const BasePosition(
            latitude: 33.7,
            longitude: -116.2,
            source: HopPositionSource.device,
            accuracyM: 5),
      );
      await logger.init();
    });
    tearDown(() async {
      logger.dispose();
      await radio.dispose();
    });

    test('records packets, probes, counters and minutes', () async {
      expect(await logger.start(), isNull);
      await settle();
      final rec = logger.recorder!;
      final log = (await db.getBaseLog(rec.logId!))!;
      expect(log.nodeNum, baseNum);
      expect(log.nodeName, 'MeshTest Base');
      expect(log.protocol, 'meshtastic');
      expect(log.txPowerDbm, 1);
      expect(log.deviceRole, 'CLIENT');
      expect(log.installId, 'install-a');
      expect(log.appVersion, '1.0.0+9');
      expect(log.baseLat, 33.7);
      expect(log.basePosSource, 'device');

      radio.pushCounters(RadioCounters(
          measuredAt: now, uptimeS: 100, packetsRx: 1000, rxDupe: 10));
      // A walker's position (direct), a relayed packet, an unreadable one
      // from a stranger, and a hop ping.
      radio.pushPacket(pkt(from: walker, id: 11));
      radio.pushPacket(
          pkt(from: walker, id: 12, hopStart: 3, hopLimit: 2, relay: 0x3f));
      radio.pushPacket(pkt(
          from: stranger,
          id: 13,
          type: PacketType.other,
          payload: const [],
          snr: -12));
      radio.pushPacket(radio.hopPacket(
          const HopPing(runId: 0xbeef, seq: 4).encode(),
          from: walker,
          to: baseNum,
          type: PacketType.hopPing));
      await settle();
      expect(radio.sentFrames, hasLength(1), reason: 'the pong');
      expect(rec.strangersLastHour(), 1);

      // The next minute: the first one closes, rows are written.
      now = now.add(const Duration(minutes: 1));
      radio.pushCounters(RadioCounters(
          measuredAt: now, uptimeS: 160, packetsRx: 1040, rxDupe: 12));
      await settle();
      await rec.tick();
      final data = await db.getBaseLogData(log.id);
      expect(data.packets, hasLength(4));
      final relayed = data.packets.firstWhere((p) => p.meshPacketId == 12);
      expect((relayed.hopCount, relayed.relayNode), (1, 0x3f));
      final direct = data.packets.firstWhere((p) => p.meshPacketId == 11);
      expect((direct.hopCount, direct.relayNode), (0, null));
      expect(direct.stranger, isFalse);
      final unread = data.packets.firstWhere((p) => p.meshPacketId == 13);
      expect(unread.packetType, 'encrypted');
      expect(unread.payloadBytes, isNull);
      expect(unread.stranger, isTrue);
      expect(data.probes.single.seq, 4);
      expect(data.probes.single.answered, isTrue);
      expect(data.counters, hasLength(2));
      final m = data.minutes.single;
      expect(m.packets, 4);
      expect(m.distinctSenders, 2);
      expect(m.strangers, 1);
      expect(m.hops0, 3);
      expect(m.hops1, 1);
      expect(m.relayedPct, 25);
      expect(jsonDecode(m.typesJson), {
        'position': 2,
        'encrypted': 1,
        'hop_ping': 1,
      });
      expect(m.rxSnrMedian, 4.75); // 5, 5, 4.5 and −12

      await logger.stop();
      final ended = (await db.getBaseLog(log.id))!;
      expect(ended.endedAt, isNotNull);
      expect(ended.stopReason, isNull);
    });

    test('a crash loses only what was queued; 200 rows flush at once',
        () async {
      await logger.start();
      await settle();
      for (var i = 0; i < 200; i++) {
        radio.pushPacket(pkt(from: walker, id: 100 + i));
      }
      await settle();
      final data = await db.getBaseLogData(logger.recorder!.logId!);
      expect(data.packets, hasLength(200));
    });

    test('storage guard: under 1 GB free stops and says why', () async {
      await logger.start();
      await settle();
      final id = logger.recorder!.logId!;
      radio.pushPacket(pkt(from: walker));
      await settle();
      freeBytes = 400 * 1000 * 1000;
      now = now.add(const Duration(minutes: 1));
      await logger.recorder!.tick();
      await settle();
      expect(logger.isOn, isFalse);
      expect(logger.stoppedBecause, contains('less than 1 GB'));
      final log = (await db.getBaseLog(id))!;
      expect(log.stopReason, contains('less than 1 GB'));
      expect(log.endedAt, isNotNull);
      expect((await db.getBaseLogData(id)).packets, hasLength(1),
          reason: 'nothing deleted');
    });

    test('storage guard: the size limit', () async {
      sizeLimit = 1000;
      logger.dispose();
      logger = BaseLogger(
          radio: radio,
          prefs: prefs,
          store: MemoryBaseLoggerStore(),
          recorder: recorder(),
          clock: () => now);
      await logger.init();
      await logger.start();
      await settle();
      for (var i = 0; i < 10; i++) {
        radio.pushPacket(pkt(from: walker, id: i + 1));
      }
      await settle();
      now = now.add(const Duration(minutes: 1));
      await logger.recorder!.tick();
      await settle();
      expect(logger.stoppedBecause, contains('size limit'));
    });
  });

  test('MeshCore: a listener that records and sends nothing', () async {
    final radio = CountingMeshCoreRadio();
    final logger = BaseLogger(
      radio: radio,
      prefs: prefs,
      store: MemoryBaseLoggerStore(),
      recorder: recorder(),
      clock: () => now,
    );
    addTearDown(() async {
      logger.dispose();
      await radio.dispose();
    });
    await logger.init();
    radio.onPublicChannel = true; // MeshCore listens on any channel
    expect(await logger.start(), isNull);
    await settle();
    expect(logger.listenerOnly, isTrue);
    expect(logger.answering, isFalse);
    expect(logger.logging, isTrue);
    final rec = logger.recorder!;
    expect((await db.getBaseLog(rec.logId!))!.protocol, 'meshcore');

    radio.pushPacket(ReceivedPacket(
        from: walker, type: PacketType.advert, snr: 6, rssi: -80, hops: 0));
    radio.pushPacket(ReceivedPacket(
        from: stranger, type: PacketType.trace, snr: -3, hops: 2));
    radio.pushCounters(RadioCounters(
        measuredAt: now, packetsRx: 50, packetsRxBad: 4, noiseFloorDbm: -117));
    await settle();
    expect(rec.noiseFloorDbm, -117);
    await rec.flush();
    final data = await db.getBaseLogData(rec.logId!);
    expect(data.packets, hasLength(2));
    expect(data.packets.first.hopCount, 0);
    expect(data.packets.first.hopStart, isNull);
    expect(data.counters.single.noiseFloorDbm, -117);
    expect(radio.pingTargets, isEmpty, reason: 'sends nothing');
    expect(logger.heard, isEmpty);
  });

  group('model', () {
    CounterPoint c(int minute, int rx, int dupe, {int? up}) => CounterPoint(
        at: DateTime.utc(2026, 1, 1, 0, minute),
        packetsRx: rx,
        rxDupe: dupe,
        uptimeS: up);

    test("unreadable share needs 30 packets at least", () {
      final d = counterDeltas(c(0, 100, 0), c(15, 300, 50))!;
      expect(d.spanS, 900);
      // 200 received, 90 handed to the app + 50 duplicates readable.
      expect(unreadableShare(d, 90), closeTo(0.3, 1e-9));
      expect(
          unreadableShare(counterDeltas(c(0, 0, 0), c(15, 20, 0)), 0), isNull);
      expect(counterDeltas(c(0, 100, 0, up: 900), c(5, 120, 0, up: 10)), isNull,
          reason: 'the node restarted');
    });

    test('the counter window needs two samples 3 minutes apart', () {
      final now = DateTime.utc(2026, 1, 1, 0, 16);
      expect(counterWindow([c(14, 1, 0), c(15, 2, 0)], now), isNull);
      final w = counterWindow([c(5, 1, 0), c(10, 2, 0), c(15, 3, 0)], now)!;
      expect(w.$1.at.minute, 5);
      expect(w.$2.at.minute, 15);
    });

    test('median and nearest-rank p10', () {
      expect(median([3, 1, 2]), 2);
      expect(median([1, 2, 3, 4]), 2.5);
      expect(percentile([for (var i = 1; i <= 20; i++) i], 10), 2);
      expect(median([]), isNull);
    });
  });
}
