// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The bench server's test mesh, two-way probe, base logger and Network
// Mode commands (scenarios relay-setup, relay-session, two-way,
// base-logger, base-log-import, network-drive, test-mesh-put-back in
// tool/bench), driven directly with scripted radios: no socket, no
// Bluetooth.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/bench/bench_knobs.dart';
import 'package:mesh_analyzer/bench/bench_server.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/hop_probe.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_contacts.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/config.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_log/base_log_recorder.dart';
import 'package:mesh_analyzer/services/base_log/meshlog_file.dart';
import 'package:mesh_analyzer/services/base_logger.dart';
import 'package:mesh_analyzer/services/base_logger_providers.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_hop_radio.dart';
import '../fakes/fake_location_backend.dart';
import '../meshtastic/fake_meshtastic_transport.dart';

const mobileNum = 0x10;
const baseNum = 0x20;
const relayNum = 0x30;
final mobileKey = keyOf([0xA1]);
final baseKey = keyOf([0xB1]);
final relayKey = keyOf([0xC1]);

FakeMeshtasticTransport fakeNode(int num, List<int> key, String name,
        {List<pb.NodeInfo> others = const []}) =>
    FakeMeshtasticTransport(
      myNodeNum: num,
      nodes: [
        pb.NodeInfo(num: num, user: pb.User(longName: name, publicKey: key)),
        ...others,
      ],
      security: pb.Config_SecurityConfig(
          publicKey: key, privateKey: keyOf([num, 0xEE])),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late SharedPreferences prefs;
  late Directory backupsDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    backupsDir = Directory.systemTemp.createTempSync('bench_testmesh');
    BenchKnobs.debugAllowInTests = false;
    addTearDown(() async {
      await db.close();
      backupsDir.deleteSync(recursive: true);
    });
  });

  Future<ProviderContainer> container(MeshRadio radio,
      {MeshRadio Function()? relayRadio}) async {
    final c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      sharedPreferencesProvider.overrideWithValue(prefs),
      meshRadioProvider.overrideWithValue(radio),
      gpsServiceProvider
          .overrideWithValue(GpsService(backend: FakeLocationBackend())),
      radioBackupServiceProvider
          .overrideWithValue(RadioBackupService(directory: backupsDir)),
      radioProfileServiceProvider.overrideWith((ref) => RadioProfileService(
          radio,
          prefs,
          RadioBackupService(directory: backupsDir),
          (_) => relayRadio?.call() ?? radio,
          ref.watch(radioRolesProvider.notifier))),
      baseLoggerProvider.overrideWith((ref) => BaseLogger(
            radio: radio,
            prefs: prefs,
            store: MemoryBaseLoggerStore(),
            recorder: BaseLogRecorder(
                db: db, installId: 'this-phone', timers: false),
            sessionActive: () =>
                ref.read(sessionManagerProvider).activeSession != null,
          )),
    ]);
    addTearDown(() async {
      await c.read(sessionManagerProvider).endSession();
      c.dispose();
    });
    return c;
  }

  group('relay.setup and the put-back checklist', () {
    late FakeMeshtasticTransport mobileT;
    late FakeMeshtasticTransport relayT;
    late MeshtasticRadio mobile;
    late RadioRoles roles;

    setUp(() async {
      roles = RadioRoles(prefs);
      mobileT = fakeNode(mobileNum, mobileKey, 'MeshTest Mobile', others: [
        pb.NodeInfo(
            num: baseNum,
            user: pb.User(longName: 'MeshTest Base', publicKey: baseKey)),
      ]);
      relayT = fakeNode(relayNum, relayKey, 'Solar Node');
      mobile = MeshtasticRadio(transport: mobileT);
      await mobile.connect(const RadioDescriptor(id: 'M', name: 'MOBL_0010'));
      addTearDown(mobile.dispose);
      await roles.assign(RadioRole.mobile, nodeNum: mobileNum, deviceId: 'M');
      await roles.assign(RadioRole.base, nodeNum: baseNum, deviceId: 'B');
      await roles.recordSetup(RadioRole.base,
          presetId: 'MEDIUM_FAST', region: 'US');
      final contacts = MeshtasticContacts(prefs);
      await contacts.save(mobileNum, pb.User(longName: 'M', publicKey: mobileKey));
      await contacts.save(baseNum, pb.User(longName: 'B', publicKey: baseKey));
    });

    test('relay.setup adds Relay 1 through applyToRelay; /state lists it',
        () async {
      final c = await container(mobile,
          relayRadio: () => MeshtasticRadio(transport: relayT));
      final server = BenchServer(c.read);
      final r = await server.runCommand(
          'relay.setup', {'id': 'R', 'name': 'SOLR_0030'}) as Map;
      expect(r['nodeNum'], relayNum);
      expect(r['label'], 'Relay 1');
      expect(r['deviceId'], 'R');
      expect(r['remoteAdminNode'], mobileNum);
      final relays = ((server.state()['roles'] as Map)['relays'] as List);
      expect(relays.single, containsPair('nodeNum', relayNum));
      expect(
          server.events.where((e) => e['type'] == 'setup' && e['role'] == 'relay'),
          isNotEmpty);
      // CLIENT + ALL (not ROUTER: an ESP32 router turns Bluetooth off).
      final writes = [
        for (final m in relayT.localAdmin)
          if (m.hasSetConfig() && m.setConfig.hasDevice()) m.setConfig.device
      ];
      expect(writes, hasLength(1));
      expect(writes.last.role, pb.Config_DeviceConfig_Role.CLIENT);
      expect(writes.last.rebroadcastMode,
          pb.Config_DeviceConfig_RebroadcastMode.ALL);
      // The phone stays on the mobile.
      expect(server.state()['radio'], containsPair('nodeId', mobileNum));

      // The checklist: mobile, base, relay; only the relay has an original
      // here (the scripted base and mobile were never backed up).
      final list = (await server.runCommand('testmesh.list', {}) as List)
          .cast<Map>();
      expect(list.map((e) => e['role']), ['mobile', 'base', 'relay']);
      expect(list.last['hasOriginal'], isTrue);
      expect(list.every((e) => e['restored'] == false), isTrue);
    });

    test('a MeshCore relay is refused with the screen\'s sentence', () async {
      final c = await container(mobile);
      final server = BenchServer(c.read);
      await expectLater(
          server.runCommand(
              'relay.setup', {'id': 'R', 'name': 'x', 'protocol': 'meshcore'}),
          throwsA(isA<StateError>()));
    });

    test('testmesh.putBack restores the connected relay and ticks it off',
        () async {
      final setup = await container(mobile,
          relayRadio: () => MeshtasticRadio(transport: relayT));
      await BenchServer(setup.read)
          .runCommand('relay.setup', {'id': 'R', 'name': 'SOLR_0030'});

      // Now the phone is connected to the relay itself (the scenario's
      // radio.connect), as the checklist screen needs.
      final relay = MeshtasticRadio(transport: relayT);
      await relay.connect(const RadioDescriptor(id: 'R', name: 'SOLR_0030'));
      addTearDown(relay.dispose);
      final c = await container(relay);
      final server = BenchServer(c.read);
      final r = await server.runCommand('testmesh.putBack', {}) as Map;
      expect((r['backup'] as Map)['nodeNum'], relayNum);
      expect((r['steps'] as List), isNotEmpty);
      expect(r['rolesCleared'], isTrue);
      expect(RadioRoles(prefs).relays, isEmpty);
      final list = (await server.runCommand('testmesh.list', {}) as List)
          .cast<Map>();
      final entry = list.firstWhere((e) => e['nodeNum'] == relayNum);
      expect(entry['restored'], isTrue);
    });
  });

  group('two-way probe', () {
    late FakeHopRadio radio;
    late BenchServer server;
    late ProviderContainer c;

    setUp(() async {
      radio = FakeHopRadio(myNodeId: mobileNum);
      await radio.connect(const RadioDescriptor(id: 'M', name: 'MOBL'));
      addTearDown(radio.dispose);
      c = await container(radio);
      server = BenchServer(c.read);
    });

    test('probe.hopRetrySec is refused outside a bench build', () async {
      await expectLater(server.runCommand('probe.hopRetrySec', {'sec': 60}),
          throwsA(isA<StateError>()));
      expect((server.state()['probe'] as Map)['hopRetrySec'], isNull);
    });

    test('probe.hopRetrySec shortens the next detector, null puts it back',
        () async {
      BenchKnobs.debugAllowInTests = true;
      addTearDown(() => BenchKnobs.debugAllowInTests = false);
      final st = await server.runCommand('probe.hopRetrySec', {'sec': 45}) as Map;
      expect(st['hopRetrySec'], 45);
      final probe = c.read(activeProbeServiceProvider);
      expect(probe.detectorFactory().hopRetryInterval,
          const Duration(seconds: 45));
      await server.runCommand('probe.hopRetrySec', {'sec': null});
      expect(probe.detectorFactory().hopRetryInterval,
          const Duration(minutes: 5));
    });

    test('probe events follow the mode and the logger-stopped banner',
        () async {
      server.hook();
      final probe = c.read(activeProbeServiceProvider);
      probe.probeMode.value = ProbeMode.hop;
      probe.loggerStoppedAt.value = DateTime.utc(2026, 11, 20, 12);
      final events = server.events.where((e) => e['type'] == 'probe').toList();
      expect(events.first['mode'], 'hop');
      expect(events.last['loggerStoppedAt'], '2026-11-20T12:00:00.000Z');
      expect((server.state()['probe'] as Map)['mode'], 'hop');
      expect(await server.runCommand('probe.state', {}),
          containsPair('loggerStoppedAt', '2026-11-20T12:00:00.000Z'));
      await server.stop();
    });
  });

  group('session.counts and session.pathSummary', () {
    test('relayed copies are stored but not in Base Mode; path shares',
        () async {
      final radio = FakeHopRadio(myNodeId: mobileNum);
      addTearDown(radio.dispose);
      final server = BenchServer((await container(radio)).read);
      final me = await db.upsertNode(nodeId: mobileNum);
      final base = await db.upsertNode(nodeId: baseNum);
      final mapId = await db.createCoverageMap(name: 'm', baseNodeId: base);
      final sid = await db.createSession(coverageMapId: mapId, baseNodeId: base);
      await db.recordSessionRelays([
        SessionRelaysCompanion.insert(
            sessionId: sid, nodeNum: relayNum, name: const Value('Solar')),
      ]);
      final t0 = DateTime.utc(2026, 11, 20, 12);
      Future<int> row(String dir, int node, {int hops = 0, int? relay}) =>
          db.insertPacketEvent(PacketEventsCompanion.insert(
            sessionId: sid,
            timestamp: t0,
            direction: dir,
            sourceNodeId: node,
            packetType: PacketType.ping,
            hopCount: Value(hops),
            relayNode: Value(relay),
            fromNodeNum: Value(node == me ? mobileNum : baseNum),
          ));
      Future<void> ping(String status, {int hops = 0, bool ack = true}) async {
        final tx = await row(PacketDirection.tx, me);
        await db.insertPingCorrelation(
            PingCorrelationsCompanion.insert(txEventId: tx));
        final ackId = ack
            ? await row(PacketDirection.ack, base,
                hops: hops, relay: hops > 0 ? relayNum & 0xFF : null)
            : null;
        await db.updatePingCorrelation(
            txEventId: tx, ackEventId: ackId, roundTripMs: 900, status: status);
      }

      await ping(AckStatus.received); // direct
      await ping(AckStatus.received, hops: 1); // only through Solar
      await ping(AckStatus.timeout, ack: false); // lost
      await ping(AckStatus.implicit); // relay heard it: lost
      // A relayed copy of a beacon: stored, not a Base Mode sample.
      await row(PacketDirection.rx, base, hops: 1, relay: relayNum & 0xFF);

      final counts =
          await server.runCommand('session.counts', {'sessionId': sid}) as Map;
      expect(counts['relayed'], 1);
      expect(counts['relayedInBaseMode'], 0);
      expect(counts['all'] - counts['baseMode'], 1);

      final p = await server
          .runCommand('session.pathSummary', {'sessionId': sid}) as Map;
      expect(p['onAir'], 4);
      expect(p['direct'], 1);
      expect(p['viaRelay'], 1);
      expect(p['lost'], 2);
      expect(p['text'], contains('only through Solar'));
      expect((p['relays'] as List).single, containsPair('nodeNum', relayNum));
    });
  });

  group('base logger and base logs', () {
    late FakeHopRadio radio;
    late BenchServer server;

    setUp(() async {
      radio = FakeHopRadio(myNodeId: baseNum)
        ..deviceRole = 0
        ..radioSettings = const RadioSettings(txPowerDbm: 1);
      await radio.connect(const RadioDescriptor(id: 'B', name: 'BASE'));
      addTearDown(radio.dispose);
      server = BenchServer((await container(radio)).read);
    });

    test('logger.start refuses the public channel, then answers a ping',
        () async {
      radio.onPublicChannel = true;
      final refused = await server.runCommand('logger.start', {}) as Map;
      expect(refused['refused'], contains('public channel'));
      expect(refused['on'], isFalse);

      radio.onPublicChannel = false;
      final on = await server.runCommand('logger.start', {}) as Map;
      expect(on['refused'], isNull);
      expect(on['answering'], isTrue);
      radio.pushPacket(radio.hopPacket(
          const HopPing(runId: 0xbeef, seq: 7, txPowerDbm: 1, role: 1)
              .encode(),
          from: mobileNum,
          type: PacketType.hopPing,
          hopStart: 1,
          hopLimit: 1));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final pong = HopPong.decode(radio.sentFrames.single.frame)!;
      expect(pong.seq, 7);
      expect(pong.hops, 0);
      final st = await server.runCommand('logger.state', {}) as Map;
      expect(st['answered'], 1);
      expect(st['logId'], isNotNull);

      // The `.meshlog` Share writes, readable, with the probe in it.
      final ex = await server.runCommand('baselog.export', {}) as Map;
      expect(ex['fileName'], endsWith('.meshlog'));
      final bytes = base64Decode(ex['data'] as String);
      expect(bytes.length, ex['size']);
      final c = decodeMeshlog(bytes);
      expect(c.installId, 'this-phone');
      final zip = ZipDecoder().decodeBytes(bytes);
      final probes = utf8.decode(zip.findFile('probes.csv')!.content as List<int>);
      expect(probes.split('\n').where((l) => l.trim().isNotEmpty), hasLength(2));
      final logs = (await server.runCommand('baselog.list', {}) as List).cast<Map>();
      expect(logs.single['probes'], 1);
      expect(logs.single['imported'], isFalse);

      // This phone's own log is refused on import.
      await expectLater(
          server.runCommand('baselog.import', {'data': ex['data']}),
          throwsA(isA<FormatException>()));
      final off = await server.runCommand('logger.stop', {}) as Map;
      expect(off['on'], isFalse);
    });

    test('baselog.import + baselog.merge split lost pings', () async {
      final me = await db.upsertNode(nodeId: mobileNum);
      final base = await db.upsertNode(nodeId: baseNum);
      final mapId = await db.createCoverageMap(name: 'm', baseNodeId: base);
      const runId = 0x4242;
      final sid = await db.createSession(
          coverageMapId: mapId, baseNodeId: base, runId: runId, probeKind: 'hop');
      final started = DateTime.now().toUtc();
      for (final seq in [1, 2, 3, 4]) {
        final tx = await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: sid,
          timestamp: started.add(Duration(seconds: seq * 10)),
          direction: PacketDirection.tx,
          sourceNodeId: me,
          packetType: PacketType.ping,
          seq: Value(seq),
          fromNodeNum: const Value(mobileNum),
          meshPacketId: Value(1000 + seq),
        ));
        await db.insertPingCorrelation(
            PingCorrelationsCompanion.insert(txEventId: tx));
        await db.updatePingCorrelation(
            txEventId: tx,
            ackEventId: null,
            roundTripMs: null,
            status: AckStatus.timeout);
      }
      // A log from another device that heard seq 1 and 3.
      String t(DateTime d) => d.toUtc().toIso8601String();
      final manifest = jsonEncode({
        'format': meshlogFormat,
        'version': meshlogVersion,
        'base_log': {
          'uuid': 'u-1',
          'install_id': 'the-ipad',
          'started_at': t(started.subtract(const Duration(minutes: 1))),
          'ended_at': t(started.add(const Duration(minutes: 5))),
          'node_num': baseNum,
          'node_name': 'MeshTest Base',
          'protocol': 'meshtastic',
        },
      });
      final csv = StringBuffer('${probeColumns.join(',')}\n');
      for (final seq in [1, 3]) {
        final cells = {
          'timestamp_utc': t(started.add(Duration(seconds: seq * 10 + 1))),
          'run_id': '$runId',
          'seq': '$seq',
          'from_node_num': '$mobileNum',
          'hop_count': '0',
          'rx_snr': '-7.5',
          'answered': 'true',
        };
        csv.writeln([for (final c in probeColumns) cells[c] ?? ''].join(','));
      }
      final zip = Archive()
        ..addFile(ArchiveFile.bytes('manifest.json', utf8.encode(manifest)))
        ..addFile(ArchiveFile.bytes('probes.csv', utf8.encode(csv.toString())));
      final data = base64Encode(ZipEncoder().encode(zip));

      final r = await server.runCommand('baselog.import', {'data': data}) as Map;
      expect(r['nodeName'], 'MeshTest Base');
      expect(r['replaced'], isFalse);
      final m = await server.runCommand('baselog.merge', {'sessionId': sid}) as Map;
      expect(m['lostTotal'], 4);
      expect(m['baseHeard'], 2);
      expect(m['baseNeverHeard'], 2);
      expect((m['lost'] as List).where((l) => l['kind'] == 'baseHeard'),
          hasLength(2));
      // No import overlapping: null.
      final other = await db.createSession(coverageMapId: mapId);
      await db.customStatement(
          'update sessions set started_at = 0, ended_at = 1 where id = $other');
      expect(
          await server.runCommand('baselog.merge', {'sessionId': other}), isNull);
    });
  });

  group('Network Mode', () {
    test('network.start, network.state, network.paint', () async {
      final radio = FakeHopRadio(myNodeId: mobileNum);
      await radio.connect(const RadioDescriptor(id: 'M', name: 'MOBL'));
      addTearDown(radio.dispose);
      // Auto traces off: this test checks the rows, not the radio.
      await prefs.setBool('network_auto_trace', false);
      final c = await container(radio);
      await RadioRoles(prefs).assign(RadioRole.mobile, nodeNum: mobileNum);
      final server = BenchServer(c.read);
      final sid = await server
          .runCommand('network.start', {'newMapName': 'Bench drive'}) as int;
      final s = server.state()['session'] as Map;
      expect(s['id'], sid);
      expect(s['mode'], 'network');
      final st = await server.runCommand('network.state', {}) as Map;
      expect(st['blocked'], 'off');
      expect(st['quietWindowSec'], greaterThanOrEqualTo(30));

      final sender = await db.upsertNode(nodeId: 0x0000AB55);
      final relay = await db.upsertNode(nodeId: 0x000000C7);
      Future<void> rx(int node, int from, {int hops = 0, int? relayByte}) =>
          db.insertPacketEvent(PacketEventsCompanion.insert(
            sessionId: sid,
            timestamp: DateTime.now(),
            direction: PacketDirection.rx,
            sourceNodeId: node,
            packetType: 'position',
            hopCount: Value(hops),
            relayNode: Value(relayByte),
            fromNodeNum: Value(from),
            rxSnr: const Value(5),
            rxLat: const Value(33.65),
            rxLon: const Value(-116.3),
          ));
      await rx(sender, 0x0000AB55); // direct: paints for the sender
      await rx(relay, 0x000000C7); // the relay heard directly
      await rx(sender, 0x0000AB55, hops: 1, relayByte: 0xC7); // relayed

      final paint = (await server.runCommand('network.paint', {'sessionId': sid})
              as List)
          .cast<Map>();
      expect(paint, hasLength(3));
      expect(paint[0]['paintsFor'], 0x0000AB55);
      expect(paint[2]['viaRelay'], isTrue);
      expect(paint[2]['paintsFor'], 0x000000C7,
          reason: 'a relayed packet paints for its relay, never the sender');

      // Base Mode still refuses the public channel; Network Mode does not.
      await server.runCommand('session.end', {});
      radio.onPublicChannel = true;
      final mapId = await server.runCommand('map.create', {}) as int;
      await RadioRoles(prefs).assign(RadioRole.base, nodeNum: baseNum);
      await expectLater(
          server.runCommand('session.start', {'mapId': mapId}),
          throwsA(anything));
      final again = await server.runCommand('network.start', {}) as int;
      expect(again, greaterThan(sid));
    });
  });
}
