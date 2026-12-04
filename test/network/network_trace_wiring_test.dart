// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// A Survey's "ask nearby nodes" wired into a session (2026-11-29, replaced
// the automatic trace route to the strongest node): on a Meshtastic
// network session, once no node has been heard directly for the quiet
// window, one zero-hop broadcast trace route; each answer is stored once
// by PacketProcessor as a direct packet from the answering node with both
// directions, and paints. 5 min apart, 6 an hour (kept across a restart),
// 250 m apart; never in Base Mode, on a node that can't, or in demo mode;
// stopped at the session's end.

import 'package:drift/native.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/data/radio/nearby_trace.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/services/active_probe_service.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/network/network_paintable.dart';
import 'package:mesh_analyzer/services/network/network_probe_planner.dart';
import 'package:mesh_analyzer/services/network/network_trace_runner.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/services/out_of_range_monitor.dart';
import 'package:mesh_analyzer/services/packet_processor.dart';
import 'package:mesh_analyzer/services/range_test_detector.dart';
import 'package:mesh_analyzer/services/session_manager.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_location_backend.dart';
import '../fakes/fake_mesh_radio.dart';

class _NearbyRadio extends FakeMeshRadio implements NearbyTrace {
  _NearbyRadio({super.protocol})
      : super(myNodeId: 1, currentPreset: MeshtasticPresets.longFast);
  int asked = 0;

  /// The answers each request brings (pushed as packets).
  List<ReceivedPacket> answers = const [];

  @override
  Future<bool> traceNearbyNodes() async {
    asked++;
    for (final a in answers) {
      pushPacket(a);
    }
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late SharedPreferences prefs;
  late _NearbyRadio radio;
  late PacketProcessor processor;
  late SessionManager manager;
  late NetworkTraceRunner runner;
  late FakeLocationBackend location;
  late OutOfRangeMonitor monitor;
  late ActiveProbeService probe;
  late RangeTestDetector detector;
  var offset = Duration.zero;
  var lat = 33.70;

  Future<void> setUpWith(
      {RadioProtocol protocol = RadioProtocol.meshtastic,
      Map<String, Object> prefValues = const {}}) async {
    SharedPreferences.setMockInitialValues(prefValues);
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    radio = _NearbyRadio(protocol: protocol)
      ..primaryChannelName = ''
      ..onPublicChannel = true
      ..regionName = 'US';
    location = FakeLocationBackend();
    final gps = GpsService(backend: location);
    monitor = OutOfRangeMonitor(
        notifications: FlutterLocalNotificationsPlugin(), radio: radio);
    detector = RangeTestDetector();
    processor = PacketProcessor(
      db: db,
      radio: radio,
      gps: gps,
      rangeTestDetector: detector,
      outOfRangeMonitor: monitor,
    )..start();
    probe = ActiveProbeService(db: db, radio: radio, gps: gps);
    offset = Duration.zero;
    lat = 33.70;
    runner = NetworkTraceRunner(
      radio: radio,
      prefs: prefs,
      receptions: processor.networkReceptions,
      clock: () => DateTime.now().add(offset),
      position: () => (lat: lat, lon: -116.2, alt: null, accuracy: 5.0),
    );
    manager = SessionManager(
      db: db,
      radio: radio,
      gps: gps,
      packetProcessor: processor,
      rangeTestDetector: detector,
      activeProbeService: probe,
      outOfRangeMonitor: monitor,
      prefs: prefs,
      networkTraces: runner,
    );
  }

  tearDown(() async {
    DemoMode.enabled = false;
    await manager.endSession();
    manager.dispose();
    runner.dispose();
    probe.dispose();
    processor.dispose();
    monitor.dispose();
    detector.dispose();
    await radio.dispose();
    await db.close();
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 40));

  test(
      'a Meshtastic Survey asks nearby nodes once it goes quiet; each '
      'answer is stored once as a direct packet with both directions and '
      'paints', () async {
    await setUpWith();
    location.positions.add(FakeLocationBackend.at(33.70, -116.20));
    final s = await manager.startNetworkSession();
    await settle();
    expect(runner.running, isTrue);
    expect(runner.blocked, isNull);
    expect(runner.asksRepeaters, isFalse);

    await runner.tick();
    expect(radio.asked, 0);
    expect(runner.decisionText, contains('Listening first'));

    // The quiet window on Long Fast is 60 s.
    expect(runner.quietWindowFor(MeshtasticPresets.longFast),
        const Duration(seconds: 60));
    radio.answers = [
      ReceivedPacket(
          from: 0x2222,
          type: PacketType.discover,
          snr: 4.5,
          rssi: -95,
          hops: 0,
          uplinkSnr: 6.5),
      ReceivedPacket(
          from: 0x3333,
          type: PacketType.discover,
          snr: -7,
          rssi: -118,
          hops: 0,
          uplinkSnr: -9.25),
    ];
    offset = const Duration(seconds: 61);
    await runner.tick();
    await settle();
    expect(radio.asked, 1);
    expect(runner.hourCountText, '1 of 6 this hour');

    final events = await db.networkEventsForMap(s.coverageMapId);
    final answers =
        events.where((e) => e.packetType == PacketType.discover).toList();
    expect(answers, hasLength(2), reason: 'each answer stored once');
    final a = answers.firstWhere((e) => e.fromNodeNum == 0x2222);
    expect(a.hopCount, 0);
    expect(a.rxSnr, 4.5);
    expect(a.uplinkSnr, 6.5);
    expect(a.sourceKind, SourceKind.passive);

    // They paint like any direct packet.
    final receptions = [
      for (final e in events) NetReception.fromEvent(e),
    ].nonNulls.toList();
    final paint = NetworkPaintable.fromReceptions(receptions);
    expect(paint.directNodes, containsAll([0x2222, 0x3333]));

    // An answer is a node heard directly: no need to ask again. (The
    // processor stamps rows with the real clock, the runner's is offset:
    // 30 s on the runner's clock is ~30 s after the answers.)
    offset = const Duration(seconds: 30);
    await runner.tick();
    expect(radio.asked, 1);
    expect(runner.decisionText, contains('Heard a node directly'));

    await manager.endSession();
    expect(runner.running, isFalse);
    offset = const Duration(minutes: 20);
    lat += 0.01;
    await runner.tick();
    expect(radio.asked, 1, reason: 'stopped at the end');
  });

  test('5 min apart and 250 m apart; the gap survives a restart', () async {
    await setUpWith();
    location.positions.add(FakeLocationBackend.at(33.70, -116.20));
    await manager.startNetworkSession();
    await settle();
    offset = const Duration(minutes: 2);
    await runner.tick();
    expect(radio.asked, 1);

    lat += 0.003; // ~330 m
    offset = const Duration(minutes: 4);
    await runner.tick();
    expect(radio.asked, 1, reason: '${NetworkProbePlanner.minTraceGap} gap');

    // A setting change mid-drive restarts the planner: the gap holds.
    await runner.setQuietWindow(const Duration(seconds: 90));
    offset = const Duration(minutes: 6);
    await runner.tick();
    expect(radio.asked, 1, reason: 'still within 5 min of the last');
    offset = const Duration(minutes: 8);
    await runner.tick();
    expect(radio.asked, 2);
    expect(runner.requestsInLastHour, 2);

    // Parked: never again here.
    offset = const Duration(minutes: 20);
    await runner.tick();
    expect(radio.asked, 2);
  });

  test('at most 6 an hour, counted across a restart', () async {
    final now = DateTime.now();
    await setUpWith(prefValues: {
      NetworkTraceRunner.prefSentTimes(RadioProtocol.meshtastic): [
        for (var i = 1; i <= NetworkProbePlanner.maxTracesPerHour; i++)
          '${now.subtract(Duration(minutes: 6 * i)).millisecondsSinceEpoch}'
      ],
    });
    location.positions.add(FakeLocationBackend.at(33.70, -116.20));
    await manager.startNetworkSession();
    await settle();
    offset = const Duration(minutes: 2);
    lat += 0.01;
    await runner.tick();
    expect(radio.asked, 0);
    expect(runner.decisionText, contains('6 times this hour'));
  });

  test('not on a busy channel', () async {
    await setUpWith();
    await manager.startNetworkSession();
    await settle();
    radio.lastChannelStats = RadioChannelStats(
        airUtilTxPercent: 1,
        channelUtilizationPercent: 40,
        measuredAt: DateTime.now());
    offset = const Duration(minutes: 2);
    await runner.tick();
    expect(radio.asked, 0);
    expect(runner.decisionText, contains('busy'));
  });

  test('never in Base Mode', () async {
    await setUpWith();
    radio
      ..primaryChannelName = 'MeshTest'
      ..onPublicChannel = false;
    await db.upsertNode(nodeId: 2, longName: 'Base');
    final map = await db.createCoverageMap(name: 'Park');
    await manager.startSession(
        coverageMapId: map, baseMeshNodeId: 2, pingIntervalSec: 0);
    expect(runner.running, isFalse);
    expect(runner.session, isNull);
    offset = const Duration(minutes: 10);
    await runner.tick();
    expect(radio.asked, 0);
  });

  test('a Meshtastic node that can\'t ask is blocked, not sent', () async {
    await setUpWith();
    final plain =
        FakeMeshRadio(myNodeId: 1, currentPreset: MeshtasticPresets.longFast);
    final other = NetworkTraceRunner(
        radio: plain, prefs: prefs, receptions: processor.networkReceptions);
    final mapId =
        await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
    final id = await db.createSession(
        coverageMapId: mapId,
        mode: SessionMode.network,
        protocol: 'meshtastic');
    await other.start((await db.getSessionById(id))!);
    expect(other.blocked, NetworkTraceBlock.noNearbyTrace);
    expect(other.decisionText, contains('can\'t ask nearby nodes'));
    other.dispose();
    await plain.dispose();
  });

  test('never in demo mode', () async {
    await setUpWith();
    DemoMode.enabled = true;
    await manager.startNetworkSession();
    expect(runner.running, isFalse);
    expect(runner.blocked, NetworkTraceBlock.demo);
  });

  test('the setting turns it off and back on mid-drive', () async {
    await setUpWith();
    await manager.startNetworkSession();
    await runner.setEnabled(false);
    expect(runner.running, isFalse);
    expect(runner.blocked, NetworkTraceBlock.off);
    expect(runner.decisionText, 'Asking nearby nodes is off.');
    expect(prefs.getBool(NetworkTraceRunner.prefEnabled), isFalse);
    await runner.setEnabled(true);
    expect(runner.running, isTrue);
    await runner.setQuietWindow(const Duration(seconds: 10));
    expect(runner.quietWindowFor(MeshtasticPresets.longFast),
        const Duration(seconds: 30),
        reason: 'never below 30 s');
    await runner.setQuietWindow(const Duration(seconds: 90));
    expect(runner.quietWindowFor(MeshtasticPresets.longFast),
        const Duration(seconds: 90));
    expect(runner.running, isTrue);
  });
}
