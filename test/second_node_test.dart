// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/nearby_trace.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/network/network_trace_runner.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:mesh_analyzer/services/out_of_range_monitor.dart';
import 'package:mesh_analyzer/services/range_test_detector.dart';
import 'package:mesh_analyzer/services/second_node.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_mesh_radio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late FakeMeshRadio primary;
  late FakeMeshRadio second;
  late OutOfRangeMonitor monitor;
  late SharedPreferences prefs;
  late StreamController<Session?> sessions;
  late SecondNode node;
  Session? active;

  const core = RadioDescriptor(
      id: 'core', name: 'Heltec 9C', protocol: RadioProtocol.meshcore);

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  Future<Session> startMain({String mode = SessionMode.network}) async {
    final mapId = await db.createCoverageMap(
        name: 'Drive',
        kind: mode == SessionMode.network ? MapKind.network : MapKind.base);
    final id = await db.createSession(coverageMapId: mapId, mode: mode);
    active = await db.getSessionById(id);
    sessions.add(active);
    await settle();
    return active!;
  }

  Future<void> endMain() async {
    await db.endSession(active!.id);
    active = null;
    sessions.add(null);
    await settle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    primary = FakeMeshRadio(myNodeId: 1)
      ..descriptor = const RadioDescriptor(id: 'tastic', name: 'T1000');
    second = FakeMeshRadio(
        myNodeId: 2,
        protocol: RadioProtocol.meshcore,
        state: RadioConnectionState.disconnected);
    monitor = OutOfRangeMonitor(
        notifications: FlutterLocalNotificationsPlugin(), radio: primary);
    sessions = StreamController<Session?>.broadcast();
    active = null;
    node = SecondNode(
      db: db,
      gps: GpsService(),
      primary: primary,
      factory: (_) => second,
      prefs: prefs,
      rangeTestDetector: RangeTestDetector(),
      outOfRangeMonitor: monitor,
      sessions: sessions.stream,
      activeSession: () => active,
      traceRunner: (radio, receptions) => NetworkTraceRunner(
          radio: radio, prefs: prefs, receptions: receptions),
    );
  });

  tearDown(() async {
    node.dispose();
    monitor.dispose();
    await sessions.close();
    await primary.dispose();
    await db.close();
  });

  test('refuses a node of the main node\'s protocol, and the main node',
      () async {
    expect(node.whyNot(const RadioDescriptor(id: 'x', name: 'Other T1000')),
        contains('must be a MeshCore one'));
    expect(
        node.whyNot(const RadioDescriptor(
            id: 'tastic', name: 'T1000', protocol: RadioProtocol.meshcore)),
        'That is your main node');
    expect(node.whyNot(core), isNull);
    await expectLater(
        node.connect(const RadioDescriptor(id: 'x', name: 'Other')),
        throwsStateError);
    expect(node.wanted, isFalse);
  });

  test('records its own session on the Survey\'s map, only during it',
      () async {
    await node.connect(core);
    expect(node.isReady, isTrue);
    expect(node.recording, isFalse);

    final main = await startMain();
    expect(node.recording, isTrue);
    final mine = node.session!;
    expect(mine.id, isNot(main.id));
    expect(mine.coverageMapId, main.coverageMapId);
    expect(mine.protocol, 'meshcore');
    expect(mine.isNetwork, isTrue);

    second.pushPacket(ReceivedPacket(
        from: 77, type: PacketType.other, snr: 5, rssi: -90, hops: 2));
    // The main node's own packets are never the second node's.
    primary.pushPacket(ReceivedPacket(
        from: 88, type: PacketType.telemetry, snr: 1, rssi: -100));
    await settle();
    final events = await db.networkEventsForMap(main.coverageMapId);
    expect([for (final e in events) e.sessionId], [mine.id]);
    expect(node.packets, 1);

    await endMain();
    expect(node.recording, isFalse);
    expect((await db.getSessionById(mine.id))!.isActive, isFalse);
    expect(prefs.getInt(SecondNode.sessionPrefKey), isNull);
    // Still connected for the next drive.
    expect(node.isReady, isTrue);
  });

  test('a Link test session records nothing on the second node', () async {
    await node.connect(core);
    await startMain(mode: SessionMode.base);
    expect(node.recording, isFalse);
  });

  test('connected mid-drive: starts then; disconnect ends its session',
      () async {
    final main = await startMain();
    expect(node.recording, isFalse);
    await node.connect(core);
    await settle();
    expect(node.recording, isTrue);
    final id = node.session!.id;

    await node.disconnect();
    expect(node.recording, isFalse);
    expect(node.wanted, isFalse);
    expect((await db.getSessionById(id))!.isActive, isFalse);
    expect((await db.getSessionById(main.id))!.isActive, isTrue);
    expect(prefs.getString(SecondNode.nodePrefKey), isNull);
  });

  test('a link drop mid-drive keeps the session (a gap, not an end)', () async {
    await node.connect(core);
    await startMain();
    final id = node.session!.id;
    second.setState(RadioConnectionState.disconnected);
    await settle();
    expect(node.session?.id, id);
    second.setState(RadioConnectionState.ready);
    await settle();
    expect(node.session?.id, id);
  });

  test('after a restart: the killed recording resumes with the main one',
      () async {
    await node.connect(core);
    final main = await startMain();
    final id = node.session!.id;
    // The app dies: prefs and rows stay, the service is new.
    final again = SecondNode(
      db: db,
      gps: GpsService(),
      primary: primary,
      factory: (_) => second,
      prefs: prefs,
      rangeTestDetector: RangeTestDetector(),
      outOfRangeMonitor: monitor,
      sessions: sessions.stream,
      activeSession: () => active,
    );
    addTearDown(again.dispose);
    expect(main.isActive, isTrue);
    await again.restore();
    await settle();
    expect(again.session?.id, id);
  });

  test('after a restart with no Survey running: the old recording is ended',
      () async {
    final mapId =
        await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
    final id = await db.createSession(
        coverageMapId: mapId, mode: SessionMode.network, protocol: 'meshcore');
    await prefs.setInt(SecondNode.sessionPrefKey, id);
    await node.restore();
    await settle();
    expect((await db.getSessionById(id))!.isActive, isFalse);
    expect(prefs.getInt(SecondNode.sessionPrefKey), isNull);
  });

  test('a Meshtastic second node asks nearby nodes during the drive', () async {
    // The other way round: MeshCore is the main node.
    final core = FakeMeshRadio(myNodeId: 1, protocol: RadioProtocol.meshcore)
      ..descriptor = const RadioDescriptor(
          id: 'core', name: 'Heltec 9C', protocol: RadioProtocol.meshcore);
    final tastic = _NearbyFake();
    final made = <MeshRadio>[];
    final both = SecondNode(
      db: db,
      gps: GpsService(),
      primary: core,
      factory: (_) => tastic,
      prefs: prefs,
      rangeTestDetector: RangeTestDetector(),
      outOfRangeMonitor: monitor,
      sessions: sessions.stream,
      activeSession: () => active,
      traceRunner: (radio, receptions) {
        made.add(radio);
        return NetworkTraceRunner(
            radio: radio, prefs: prefs, receptions: receptions);
      },
    );
    addTearDown(() async {
      both.dispose();
      await core.dispose();
    });
    await both.connect(const RadioDescriptor(id: 'tastic', name: 'T1000'));
    expect(both.willTrace, isTrue);
    expect(both.traces, isNull, reason: 'only while a Survey records');

    await startMain();
    expect(both.recording, isTrue);
    expect(made, [tastic]);
    expect(both.traces!.session!.id, both.session!.id);
    expect(both.traces!.running, isTrue);

    await endMain();
    expect(both.traces, isNull);
  });

  test('a MeshCore second node never traces; it asks repeaters', () async {
    await node.connect(core);
    expect(node.willTrace, isFalse);
    expect(node.willAskRepeaters, isTrue);
    await startMain();
    expect(node.recording, isTrue);
    expect(node.traces!.asksRepeaters, isTrue);
  });
}

/// A Meshtastic node that can ask nearby nodes (zero-hop broadcast trace).
class _NearbyFake extends FakeMeshRadio implements NearbyTrace {
  _NearbyFake() : super(myNodeId: 2, state: RadioConnectionState.disconnected);

  @override
  Future<bool> traceNearbyNodes() async => true;
}
