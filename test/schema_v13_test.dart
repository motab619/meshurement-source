// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Schema v13 (test mesh T2, relays): session_relays; packet_events gains a
// relayed reply's last-link signal and trace route columns. Old rows stay
// null.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/active_probe_service.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import 'fakes/fake_mesh_radio.dart';
import 'schema_helpers.dart';

void main() {
  test('a v12 database gains the v13 table and columns; old rows keep data',
      () async {
    final fresh = AppDatabase.forTesting(NativeDatabase.memory());
    final rows = await fresh
        .customSelect("SELECT sql FROM sqlite_master WHERE type = 'table' "
            "AND sql IS NOT NULL AND name NOT LIKE 'sqlite_%' "
            "AND name != 'session_relays'")
        .get();
    final ddl = [for (final r in rows) r.read<String>('sql').withoutV13];
    await fresh.close();
    expect(ddl.any((d) => d.contains('relay_rx_snr')), isFalse);
    expect(ddl.any((d) => d.contains('route_out')), isFalse);
    expect(ddl.any((d) => d.contains('relay_node')), isTrue,
        reason: 'v12 columns stay');

    final db = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
      for (final d in ddl) {
        raw.execute(d);
      }
      raw.execute("INSERT INTO nodes (node_id, first_seen_at, last_heard_at) "
          "VALUES (2, 1, 1)");
      raw.execute("INSERT INTO coverage_maps (name, created_at) "
          "VALUES ('Park', 1700000000)");
      raw.execute("INSERT INTO sessions (coverage_map_id, started_at) "
          "VALUES (1, 1700000000)");
      raw.execute("INSERT INTO packet_events (session_id, timestamp, "
          "direction, source_node_id, packet_type, rx_snr, hop_count, "
          "relay_node) VALUES (1, 1700000001, 'ack', 1, 'ack', NULL, 1, 41)");
      raw.execute('PRAGMA user_version = 12');
    }));
    addTearDown(db.close);

    expect(db.schemaVersion, 18);
    final old = (await db.getEventsForSession(1)).single;
    expect(old.relayNode, 41);
    expect(old.relayRxSnr, isNull);
    expect(old.routeOut, isNull);
    expect(await db.getSessionRelays(1), isEmpty);

    // The new table and columns take values.
    await db.recordSessionRelays([
      SessionRelaysCompanion.insert(
          sessionId: 1,
          nodeNum: 0xA1B2C329,
          name: const Value('Solar'),
          lat: const Value(33.7),
          lon: const Value(-116.2),
          positionSource: const Value('node_gps')),
    ]);
    // Recorded again (a resumed session): kept as it was.
    await db.recordSessionRelays([
      SessionRelaysCompanion.insert(
          sessionId: 1, nodeNum: 0xA1B2C329, name: const Value('Other')),
    ]);
    var relays = await db.getSessionRelays(1);
    expect(relays.single.name, 'Solar');
    expect(relays.single.firstHeardAt, isNull);
    expect(await db.markSessionRelayHeard(1, 0xA1B2C329, DateTime(2026, 11, 20)),
        isTrue);
    expect(
        await db.markSessionRelayHeard(1, 0xA1B2C329, DateTime(2026, 11, 21)),
        isFalse,
        reason: 'the first time only');
    await db.setSessionRelayPosition([1], 0xA1B2C329,
        lat: 33.8, lon: -116.3, source: 'pin', at: DateTime(2026, 11, 20, 1));
    relays = await db.getSessionRelays(1);
    expect(relays.single.firstHeardAt, DateTime(2026, 11, 20));
    expect((relays.single.lat, relays.single.lon), (33.8, -116.3));
    expect(relays.single.positionSource, 'pin');

    final id = await db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: 1,
      timestamp: DateTime(2026, 11, 20),
      direction: PacketDirection.rx,
      sourceNodeId: 1,
      packetType: PacketType.traceroute,
      sourceKind: const Value(SourceKind.traceroute),
      relayRxSnr: const Value(4.5),
      relayRxRssi: const Value(-101),
      routeOut: const Value('You → Solar (6 dB) → Base (−2 dB)'),
      routeBack: const Value('Base → You (−1 dB)'),
      snrOutHops: const Value('6.25;-2'),
      snrBackHops: const Value('-1'),
      traceError: const Value(null),
    ));
    final e = (await db.getEventsForSession(1, includeMisses: true))
        .singleWhere((e) => e.id == id);
    expect(e.relayRxSnr, 4.5);
    expect(e.relayRxRssi, -101);
    expect(e.routeOut, 'You → Solar (6 dB) → Base (−2 dB)');
    expect(e.snrOutHops, '6.25;-2');

    // A trace route is not a sample: maps leave it out.
    final onMap = await db.watchEventsForMap(1, includeRelayed: true).first;
    expect(onMap.any((x) => x.id == id), isFalse);

    // Deleting the session takes its relays along.
    await db.deleteSessions([1]);
    expect(await db.getSessionRelays(1), isEmpty);
  });

  group('a relayed reply keeps the relay\'s signal apart', () {
    const base = 2;
    late AppDatabase db;
    late FakeMeshRadio radio;
    late ActiveProbeService probe;
    late int sessionId;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      radio = FakeMeshRadio();
      probe = ActiveProbeService(db: db, radio: radio, gps: GpsService());
      final baseId = await db.upsertNode(nodeId: base);
      final mapId = await db.createCoverageMap(name: 'm', baseNodeId: baseId);
      sessionId = await db.createSession(coverageMapId: mapId);
      probe.start(sessionId: sessionId, baseMeshNodeId: base);
    });

    tearDown(() async {
      probe.dispose();
      await radio.dispose();
      await db.close();
    });

    Future<PacketEvent> ack() async => (await db.getEventsForSession(sessionId))
        .singleWhere((e) => e.direction == PacketDirection.ack);

    test('received through a relay: relay_rx_*, not rx_*', () async {
      radio.script.add((id) => PingOutcome(
            pingId: id,
            status: PingStatus.received,
            responder: base,
            snr: 5.5,
            rssi: -90,
            hops: 1,
            relayNode: 0x29,
            roundTrip: const Duration(milliseconds: 1200),
          ));
      await probe.pingNow();
      final a = await ack();
      expect((a.rxSnr, a.rxRssi), (null, null));
      expect((a.relayRxSnr, a.relayRxRssi), (5.5, -90));
      expect(a.relayNode, 0x29);
    });

    test('implicit: the relay\'s signal in relay_rx_*', () async {
      radio.script.add((id) => PingOutcome(
            pingId: id,
            status: PingStatus.implicit,
            responder: 9,
            snr: 2,
            rssi: -100,
            roundTrip: const Duration(milliseconds: 900),
          ));
      await probe.pingNow();
      final a = await ack();
      expect((a.rxSnr, a.rxRssi), (null, null));
      expect((a.relayRxSnr, a.relayRxRssi), (2.0, -100));
    });

    test('direct: rx_* as before, relay_rx_* empty', () async {
      radio.script.add((id) => PingOutcome(
            pingId: id,
            status: PingStatus.received,
            responder: base,
            snr: 5.5,
            rssi: -90,
            roundTrip: const Duration(milliseconds: 1200),
          ));
      await probe.pingNow();
      final a = await ack();
      expect((a.rxSnr, a.rxRssi), (5.5, -90));
      expect((a.relayRxSnr, a.relayRxRssi), (null, null));
    });
  });
}
