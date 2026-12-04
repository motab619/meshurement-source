// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/models/processed_signal_event.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/active_probe_service.dart';
import 'package:mesh_analyzer/services/live/live_mode.dart';
import 'package:mesh_analyzer/services/live/live_queries.dart';
import 'package:mesh_analyzer/services/live/live_reading.dart';
import 'package:mesh_analyzer/services/live/second_node_status.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_mesh_radio.dart';
import 'foundation_fixtures.dart';

void main() {
  final t0 = DateTime(2026, 11, 27, 10);

  LiveReadingRow row(int id,
          {int session = 1,
          int node = 0xa1,
          int hops = 0,
          int? relay,
          String dir = PacketDirection.rx,
          String? status,
          double? snr = 5,
          int? rssi = -90,
          double? relaySnr,
          String name = '',
          double? temp,
          int secs = 0}) =>
      LiveReadingRow(
        id: id,
        sessionId: session,
        timestamp: t0.add(Duration(seconds: secs == 0 ? id : secs)),
        direction: dir,
        nodeNum: node,
        longName: name,
        rxSnr: snr,
        rxRssi: rssi,
        relayRxSnr: relaySnr,
        hopCount: hops,
        relayNode: relay,
        ackStatus: status,
        temperatureC: temp,
      );

  const longFast = MarginScale(snrFloorDb: -17.5, bwKHz: 250);
  LiveSessionContext survey(int id,
          {RadioProtocol p = RadioProtocol.meshtastic,
          LiveNodeSlot slot = LiveNodeSlot.main}) =>
      LiveSessionContext(
          sessionId: id,
          protocol: p,
          heardBy: slot,
          scale: longFast,
          survey: true);

  group('LiveReadingLog', () {
    test('newest first, capped, a row updated in place', () {
      final log = LiveReadingLog(capacity: 3)..addSession(survey(1));
      log.addRows([row(1), row(2), row(3), row(4)]);
      expect([for (final r in log.readings) r.rowId], [4, 3, 2]);
      // The same row again with its telemetry: replaced, not added.
      expect(log.addRows([row(4, temp: 35)]), isTrue);
      expect(log.readings.first.telemetry!.snippet, '35 °C');
      expect(log.readings.length, 3);
      expect(log.addRows([row(4, temp: 35)]), isFalse);
    });

    test('ties in time go by row id', () {
      final log = LiveReadingLog()..addSession(survey(1));
      log.addRows([row(7, secs: 5), row(9, secs: 5), row(8, secs: 5)]);
      expect([for (final r in log.readings) r.rowId], [9, 8, 7]);
    });

    test('margin once, on the session scale; band', () {
      final log = LiveReadingLog()..addSession(survey(1));
      log.addRows([row(1, snr: -2.5, rssi: -120)]);
      final r = log.readings.single;
      expect(r.marginDb, closeTo(15, 0.01));
      expect(r.band, MarginBand.good);
    });

    test('a relayed packet names its originator and, when known, its relay',
        () {
      final log = LiveReadingLog()
        ..addSession(survey(1), senders: [
          (sessionId: 1, nodeNum: 0x10b2, firstRowId: 1, direct: true),
        ], names: {
          0x10b2: 'Solar'
        });
      log.addRows([
        row(2, node: 0x20c3, hops: 2, relay: 0xb2, name: 'Cedar Roof Node'),
        row(3, node: 0x30d4, hops: 1, relay: 0x77),
      ]);
      final viaSolar = log.readings.last;
      expect(viaSolar.nodeLabel, 'Cedar Roof Node');
      expect(viaSolar.viaRelay, isTrue);
      expect(viaSolar.hops, 2);
      expect(viaSolar.relayLabel, 'Solar');
      expect(viaSolar.relayNodeNum, 0x10b2);
      final unknown = log.readings.first;
      expect(unknown.relayByte, 0x77);
      expect(unknown.relayLabel, isNull);
      expect(unknown.nodeLabel, '!30d4');
    });

    test('1st / again per session', () {
      final log = LiveReadingLog()
        ..addSession(survey(1), senders: [
          (sessionId: 1, nodeNum: 0xa1, firstRowId: 1, direct: true),
        ]);
      log.addRows([row(5, node: 0xa1), row(6, node: 0xb2), row(7, node: 0xb2)]);
      final byId = {for (final r in log.readings) r.rowId: r};
      expect(byId[5]!.firstThisSession, isFalse);
      expect(byId[6]!.firstThisSession, isTrue);
      expect(byId[7]!.firstThisSession, isFalse);
    });

    test('a Link test: direct rows only, replies from the base, no implicit',
        () {
      final log = LiveReadingLog()
        ..addSession(const LiveSessionContext(
            sessionId: 1,
            protocol: RadioProtocol.meshtastic,
            heardBy: LiveNodeSlot.main,
            scale: longFast,
            baseNodeNum: 0xba5e));
      log.addRows([
        row(1, node: 0xba5e),
        row(2, node: 0xa1, hops: 1, relay: 0x22),
        row(3, node: 0xba5e, dir: PacketDirection.ack, status: 'received'),
        row(4, node: 0x22, dir: PacketDirection.ack, status: 'implicit'),
        row(5,
            node: 0xba5e,
            dir: PacketDirection.ack,
            status: 'received',
            snr: null,
            rssi: null,
            relaySnr: -3,
            hops: 1),
      ]);
      final ids = [for (final r in log.readings) r.rowId];
      expect(ids, [5, 3, 1]);
      final beacon = log.readings.last;
      expect(beacon.fromBase, isTrue);
      expect(beacon.kind, LiveReadingKind.packetHeard);
      final reply = log.readings[1];
      expect(reply.kind, LiveReadingKind.pingReply);
      expect(reply.fromBase, isTrue);
      final relayed = log.readings.first;
      expect(relayed.snr, -3, reason: 'the last link, relay → us');
      expect(relayed.viaRelay, isTrue);
    });

    test('own nodes and rows with no signal are not readings', () {
      final log = LiveReadingLog(own: {0x01})..addSession(survey(1));
      log.addRows([row(1, node: 0x01), row(2, snr: null, rssi: null)]);
      expect(log.readings, isEmpty);
    });
  });

  group('stream conversions (idle)', () {
    test('a packet heard', () {
      final r = LiveReading.fromSignal(
        ProcessedSignalEvent(
            timestamp: t0,
            sourceNodeId: 0xa385,
            sourceNodeName: 'Unknown',
            rxSnr: 4,
            rxRssi: -100,
            packetType: 'telemetry',
            direction: PacketDirection.rx),
        protocol: RadioProtocol.meshtastic,
        scale: longFast,
      )!;
      expect(r.nodeLabel, '!a385');
      expect(r.direct, isTrue);
      expect(r.marginDb, closeTo(21.5, 0.01));
      expect(
          LiveReading.fromSignal(
              ProcessedSignalEvent(
                  timestamp: t0,
                  sourceNodeId: 1,
                  packetType: 'x',
                  direction: PacketDirection.rx,
                  viaMqtt: true,
                  rxSnr: 1),
              protocol: RadioProtocol.meshtastic,
              scale: longFast),
          isNull);
    });

    test('a ping reply; a timeout is not a reading', () {
      final s = PingSample(
          sentAt: t0,
          answeredAt: t0,
          status: AckStatus.received,
          snr: 2,
          rssi: -110,
          fromBase: true,
          uplinkSnr: 1);
      final r = LiveReading.fromPing(s,
          protocol: RadioProtocol.meshcore,
          scale: longFast,
          baseNodeNum: 0xa3f2c1d0)!;
      expect(r.kind, LiveReadingKind.linkCheckReply);
      expect(r.nodeLabel, 'a3f2…');
      expect(r.uplinkMarginDb, closeTo(18.5, 0.01));
      expect(
          LiveReading.fromPing(
              PingSample(sentAt: t0, answeredAt: t0, status: AckStatus.timeout),
              protocol: RadioProtocol.meshtastic,
              scale: longFast,
              baseNodeNum: 1),
          isNull);
    });
  });

  group('providers', () {
    late AppDatabase db;
    late Rows rows;
    late SharedPreferences prefs;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      rows = Rows(db);
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });
    tearDown(() => db.close());

    Future<void> until(bool Function() ok) async {
      for (var i = 0; i < 100; i++) {
        if (ok()) return;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      fail('timed out');
    }

    test('a two-node Survey: both nodes, relayed, seeded, margin per session',
        () async {
      final map =
          await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
      final main = await db.createSession(
          coverageMapId: map,
          mode: SessionMode.network,
          loraPreset: 'LONG_FAST');
      final second = await db.createSession(
          coverageMapId: map,
          mode: SessionMode.network,
          protocol: RadioProtocol.meshcore.name,
          loraPreset: 'MC_SF7_BW62.5_CR5');
      // Before the app (re)started: seeds the list.
      await rows.rx(main, 0xa1, name: 'Hill');
      final c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(
            myNodeId: 0x01, currentPreset: MeshtasticPresets.shortTurbo)),
        activeSessionProvider.overrideWith((ref) async* {
          yield await db.getSessionById(main);
        }),
        secondNodeStatusProvider.overrideWithValue(SecondNodeStatus(
            radio:
                FakeMeshRadio(myNodeId: 0x02, protocol: RadioProtocol.meshcore),
            state: RadioConnectionState.ready,
            session: await db.getSessionById(second))),
      ]);
      addTearDown(c.dispose);
      c.listen(recentReadingsProvider, (_, __) {});
      await until(() => c.read(recentReadingsProvider).isNotEmpty);
      expect(c.read(liveReadingProvider)!.nodeLabel, 'Hill');

      await rows.rx(main, 0xb2, hops: 1, relay: 0xa1, snr: -2.5, rssi: -125);
      await until(() => c.read(recentReadingsProvider).length == 2);
      final relayed = c.read(liveReadingProvider)!;
      expect(relayed.viaRelay, isTrue);
      expect(relayed.relayLabel, 'Hill');
      // The session's preset (LONG_FAST, -17.5), not the radio's (SHORT_TURBO).
      expect(relayed.marginDb, closeTo(15, 0.01));
      expect(relayed.firstThisSession, isTrue);

      await rows.rx(second, 0xcc00ffee, snr: -2.5, rssi: -125);
      await until(() => c.read(recentReadingsProvider).length == 3);
      final mc = c.read(liveReadingProvider)!;
      expect(mc.protocol, RadioProtocol.meshcore);
      expect(mc.heardBy, LiveNodeSlot.second);
      expect(mc.nodeLabel, 'cc00…');
      // MeshCore Fast: SF7 limit -7.5 dB.
      expect(mc.marginDb, closeTo(5, 0.01));
    });

    test('a Link test reads ping replies (audit bug 3)', () async {
      final map = await db.createCoverageMap(name: 'Cove');
      final baseLocal = await rows.node(0xba5e, name: 'MeshTest Base');
      final s = await db.createSession(
          coverageMapId: map, baseNodeId: baseLocal, loraPreset: 'LONG_FAST');
      final c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 0x01)),
        activeSessionProvider.overrideWith((ref) async* {
          yield await db.getSessionById(s);
        }),
        secondNodeStatusProvider.overrideWithValue(SecondNodeStatus.none),
      ]);
      addTearDown(c.dispose);
      c.listen(recentReadingsProvider, (_, __) {});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await rows.ack(s, 0xba5e, snr: 1, uplinkSnr: 2);
      await until(() => c.read(liveReadingProvider) != null);
      final r = c.read(liveReadingProvider)!;
      expect(r.kind, LiveReadingKind.pingReply);
      expect(r.fromBase, isTrue);
      expect(r.nodeLabel, 'MeshTest Base');
      expect(r.uplinkMarginDb, closeTo(19.5, 0.01));
    });

    test('idle: the main node\'s packets', () async {
      final c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 0x01)),
        activeSessionProvider.overrideWith((ref) => Stream.value(null)),
        secondNodeStatusProvider.overrideWithValue(SecondNodeStatus.none),
        liveSignalProvider.overrideWith((ref) => Stream.value(
            ProcessedSignalEvent(
                timestamp: t0,
                sourceNodeId: 0xa1,
                sourceNodeName: 'Hill',
                rxSnr: 3,
                packetType: 'position',
                direction: PacketDirection.rx))),
        pingSampleProvider.overrideWith((ref) => const Stream.empty()),
      ]);
      addTearDown(c.dispose);
      c.listen(recentReadingsProvider, (_, __) {});
      await until(() => c.read(liveReadingProvider) != null);
      expect(c.read(liveReadingProvider)!.nodeLabel, 'Hill');
      expect(c.read(liveReadingProvider)!.firstThisSession, isNull);
    });
  });
}
