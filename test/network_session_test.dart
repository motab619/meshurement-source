// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Network Mode sessions (docs/design/network-mode.md, phase 1): allowed on
// the public channel (Base Mode still refuses), recorded as `network` with
// the channel, preset, region and mobile rig and no base, into a network
// map; nothing base-centric runs and every packet heard is stored.

import 'package:drift/native.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/services/active_probe_service.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/out_of_range_monitor.dart';
import 'package:mesh_analyzer/services/packet_processor.dart';
import 'package:mesh_analyzer/services/range_test_detector.dart';
import 'package:mesh_analyzer/services/rig_math.dart';
import 'package:mesh_analyzer/services/session_manager.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drift/drift.dart' show Value;

import 'fakes/fake_location_backend.dart';
import 'fakes/fake_mesh_radio.dart';

void main() {
  late AppDatabase db;
  late FakeMeshRadio radio;
  late OutOfRangeMonitor monitor;
  late PacketProcessor processor;
  late ActiveProbeService probe;
  late RangeTestDetector detector;
  late SessionManager manager;
  late FakeLocationBackend location;
  late SharedPreferences prefs;
  var pro = false;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    radio =
        FakeMeshRadio(myNodeId: 1, currentPreset: MeshtasticPresets.longFast)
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
    pro = false;
    manager = SessionManager(
      db: db,
      radio: radio,
      gps: gps,
      packetProcessor: processor,
      rangeTestDetector: detector,
      activeProbeService: probe,
      outOfRangeMonitor: monitor,
      prefs: prefs,
      isPro: () => pro,
    );
    await db.upsertNode(nodeId: 2, longName: 'MeshTest Base');
  });

  tearDown(() async {
    await manager.endSession();
    manager.dispose();
    probe.dispose();
    processor.dispose();
    monitor.dispose();
    detector.dispose();
    await radio.dispose();
    await db.close();
  });

  test('Base Mode still refuses the public channel; Network Mode starts',
      () async {
    final baseMap = await db.createCoverageMap(name: 'Park');
    await expectLater(
        manager.startSession(coverageMapId: baseMap, baseMeshNodeId: 2),
        throwsA(isA<SessionStartError>()
            .having((e) => e.message, 'message', contains('public channel'))));

    final s = await manager.startNetworkSession(newMapName: 'Valley drive');
    expect(s.isNetwork, isTrue);
    final map = (await db.getCoverageMap(s.coverageMapId))!;
    expect(map.isNetwork, isTrue);
    expect(map.name, 'Valley drive');
    expect(map.baseNodeId, isNull);
    expect(s.baseNodeId, isNull);
    expect(s.channelName, '');
    expect(s.loraPreset, MeshtasticPresets.longFast.id);
    expect(s.protocol, RadioProtocol.meshtastic.name);
    expect(s.pingIntervalSec, 0);
    expect(s.beaconKind, '');
    expect(s.probeKind, isNull);
    expect(s.recordedWithPro, isFalse);
    expect(s.uuid, isNotNull);
  });

  test('records region, Pro at start and the mobile rig only', () async {
    pro = true;
    radio
      ..primaryChannelName = 'Club'
      ..onPublicChannel = false
      ..radioSettings = const RadioSettings(region: 'EU_868', txPowerDbm: 20);
    final rig = await db.insertRigProfile(RigProfilesCompanion.insert(
      name: 'Roof whip',
      radioModel: const Value('Heltec V3'),
      antennaName: const Value('Whip'),
      antennaGainDbi: const Value(5.8),
      createdAt: DateTime(2026, 11, 20),
      updatedAt: DateTime(2026, 11, 20),
    ));
    final s = await manager.startNetworkSession(mobileRigId: rig);
    expect(s.recordedWithPro, isTrue);
    expect(s.channelName, 'Club');
    expect(s.region, 'EU_868');
    expect(s.txPowerDbm, 20);
    expect(RigSpec.decode(s.mobileRigJson)?.name, 'Roof whip');
    expect(s.baseRigJson, isNull);
    expect(s.hwNodeModel, 'Heltec V3');
    // A map started from scratch gets a dated name.
    final map = (await db.getCoverageMap(s.coverageMapId))!;
    expect(map.name, startsWith('Drive '));
  });

  test('continues a network map; refuses a base map', () async {
    final first = await manager.startNetworkSession();
    await manager.endSession();
    final again =
        await manager.startNetworkSession(coverageMapId: first.coverageMapId);
    expect(again.coverageMapId, first.coverageMapId);
    expect(again.id, isNot(first.id));
    await manager.endSession();

    final baseMap = await db.createCoverageMap(name: 'Park');
    await expectLater(manager.startNetworkSession(coverageMapId: baseMap),
        throwsA(isA<SessionStartError>()));
  });

  test('refuses without a node', () async {
    radio.setState(RadioConnectionState.disconnected);
    await expectLater(
        manager.startNetworkSession(), throwsA(isA<SessionStartError>()));
  });

  test('base-centric services stay off; every packet is stored', () async {
    final prompts = <RangeTestPrompt>[];
    final sub = detector.promptStream.listen(prompts.add);
    addTearDown(sub.cancel);

    final s = await manager.startNetworkSession();
    expect(probe.isActive, isFalse, reason: 'no pings');
    expect(monitor.baseNodeId, isNull, reason: 'no out-of-range monitor');
    expect(processor.beacons.active, isFalse, reason: 'no beacon tracker');
    expect(processor.otherRadios.active, isFalse, reason: 'no stranger banner');
    expect(processor.networkSession, isTrue);

    location.positions.add(FakeLocationBackend.at(33.70, -116.20));
    await Future<void>.delayed(Duration.zero);
    // A stranger's Range Test packet: stored, never a prompt.
    radio.pushPacket(ReceivedPacket(
        from: 0x1111, type: PacketType.rangeTest, snr: 4, rssi: -100));
    // A direct packet and a relayed one.
    radio.pushPacket(ReceivedPacket(
        from: 0x2222, type: PacketType.position, snr: -3, rssi: -110));
    radio.pushPacket(ReceivedPacket(
        from: 0x3333,
        type: PacketType.nodeinfo,
        snr: 6,
        rssi: -90,
        hops: 1,
        hopStart: 3,
        hopLimit: 2,
        relayNode: 0x22,
        rxTime: DateTime.now()));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(prompts, isEmpty);
    final rows = await db.getEventsForSession(s.id, includeRelayed: true);
    expect(
        rows.map((e) => e.fromNodeNum), containsAll([0x1111, 0x2222, 0x3333]));
    final relayed = rows.singleWhere((e) => e.fromNodeNum == 0x3333);
    expect(relayed.hopCount, 1);
    expect(relayed.relayNode, 0x22);
    expect(relayed.radioRxTime, isNotNull);
    expect(relayed.rxLat, 33.70);

    // The GPS track is written for a network session.
    expect(await db.getTrackPoints(s.id), isNotEmpty);
    radio.setState(RadioConnectionState.disconnected);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    await manager.endSession();
    expect(processor.networkSession, isFalse);
    final gaps = await db.getLinkGaps(s.id);
    expect(gaps, hasLength(1));
    expect(gaps.single.end, isNotNull, reason: 'closed at the end');
  });

  test('a Base session afterwards is Base Mode again', () async {
    await manager.startNetworkSession();
    await manager.endSession();
    radio
      ..primaryChannelName = 'MeshTest'
      ..onPublicChannel = false;
    final baseMap = await db.createCoverageMap(name: 'Park');
    final s = await manager.startSession(
        coverageMapId: baseMap, baseMeshNodeId: 2, pingIntervalSec: 0);
    expect(s.isNetwork, isFalse);
    expect(s.mode, SessionMode.base);
    expect(s.channelName, 'MeshTest');
    expect(processor.networkSession, isFalse);
    location.positions.add(FakeLocationBackend.at(33.70, -116.20));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await db.getTrackPoints(s.id), isEmpty,
        reason: 'Base sessions write no track');
    expect(monitor.baseNodeId, 2);
  });

  test('a network session resumes as one after a restart', () async {
    final s = await manager.startNetworkSession();
    processor.networkSession = false;
    final again = SessionManager(
      db: db,
      radio: radio,
      gps: GpsService(backend: location),
      packetProcessor: processor,
      rangeTestDetector: detector,
      activeProbeService: probe,
      outOfRangeMonitor: monitor,
      prefs: prefs,
    );
    addTearDown(again.dispose);
    await again.initialize();
    expect(again.activeSession?.id, s.id);
    expect(processor.networkSession, isTrue);
    expect(monitor.baseNodeId, isNull);
  });
}
