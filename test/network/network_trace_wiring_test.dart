// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Network Mode's automatic trace routes wired into a session (Phase 3):
// started on a Meshtastic network session, fed with what PacketProcessor
// stores, each answer saved as a traceroute row; never in Base Mode, on
// MeshCore or in demo mode; stopped at the session's end.

import 'package:drift/native.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/services/active_probe_service.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/network/network_probe_service.dart';
import 'package:mesh_analyzer/services/network/network_trace_runner.dart';
import 'package:mesh_analyzer/services/out_of_range_monitor.dart';
import 'package:mesh_analyzer/services/packet_processor.dart';
import 'package:mesh_analyzer/services/range_test_detector.dart';
import 'package:mesh_analyzer/services/session_manager.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_location_backend.dart';
import '../fakes/fake_mesh_radio.dart';

class _Link implements NetworkTraceLink {
  final calls = <(int, int)>[];
  @override
  RadioChannelStats? lastChannelStats;

  @override
  Future<TracerouteResult> traceroute(int target,
      {required int hopLimit}) async {
    calls.add((target, hopLimit));
    return TracerouteResult(
        target: target,
        snrTowards: const [6.5],
        snrBack: const [4.25],
        roundTrip: const Duration(seconds: 2));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late FakeMeshRadio radio;
  late PacketProcessor processor;
  late SessionManager manager;
  late NetworkTraceRunner runner;
  late _Link link;
  late FakeLocationBackend location;
  late OutOfRangeMonitor monitor;
  late ActiveProbeService probe;
  late RangeTestDetector detector;
  var offset = Duration.zero;

  Future<void> setUpWith(
      {RadioProtocol protocol = RadioProtocol.meshtastic}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    radio = FakeMeshRadio(
        myNodeId: 1,
        currentPreset: MeshtasticPresets.longFast,
        protocol: protocol)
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
    link = _Link();
    offset = Duration.zero;
    runner = NetworkTraceRunner(
      db: db,
      radio: radio,
      prefs: prefs,
      receptions: processor.networkReceptions,
      link: link,
      clock: () => DateTime.now().add(offset),
      position: () => (lat: 33.7, lon: -116.2, alt: null, accuracy: 5.0),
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

  Future<void> hear(int from, {double snr = 5}) async {
    radio.pushPacket(ReceivedPacket(
        from: from, type: PacketType.position, snr: snr, rssi: -100));
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }

  test(
      'a network session on Meshtastic traces once it goes quiet, stores '
      'the answer and stops at the end', () async {
    await setUpWith();
    final s = await manager.startNetworkSession();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(runner.running, isTrue);
    expect(runner.blocked, isNull);
    location.positions.add(FakeLocationBackend.at(33.70, -116.20));
    await hear(0x2222, snr: 7);
    expect(link.calls, isEmpty, reason: 'heard something just now');
    expect(runner.decisionText, contains('Hearing the mesh'));

    // Two minutes later (by the runner's clock) another packet: the quiet
    // window has passed since the last trace-worthy moment, so it traces
    // the strongest node heard directly.
    offset = const Duration(minutes: 2);
    await hear(0x3333, snr: 1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await runner.writesDone;
    expect(link.calls, isNotEmpty);
    expect(link.calls.first, (0x2222, 1));

    final rows = await db.networkTraceRows(s.id);
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.sourceKind, SourceKind.traceroute);
    expect(row.fromNodeNum, 0x2222);
    expect(row.uplinkSnr, 6.5, reason: 'how well the target heard us');
    expect(row.snrOutHops, '6.5');
    expect(row.snrBackHops, '4.25');
    expect(row.routeOut, contains('You →'));
    expect(row.rxLat, 33.7);
    expect(runner.lastText, isNotNull);
    expect(runner.tracesInLastHour, 1);

    // Never painted: a trace row is not a reception.
    final events = await db.networkEventsForMap(s.coverageMapId);
    expect(events.any((e) => e.sourceKind == SourceKind.traceroute), isFalse);

    await manager.endSession();
    expect(runner.running, isFalse);
    final n = link.calls.length;
    offset = const Duration(minutes: 10);
    await hear(0x2222);
    expect(link.calls.length, n, reason: 'stopped at the end');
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
  });

  test('never on MeshCore', () async {
    await setUpWith(protocol: RadioProtocol.meshcore);
    await manager.startNetworkSession();
    expect(runner.running, isFalse);
    expect(runner.blocked, NetworkTraceBlock.meshCore);
    expect(runner.decisionText, contains('Meshtastic'));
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
