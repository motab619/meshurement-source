// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Network counterpart of relayed_rows_regression_test: a network drive reads
// relayed rows (includeRelayed: true) and exports the relayed receptions that
// paint (D2), while a Base Mode session in the same database keeps its
// direct-only reads and exports.

import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/services/export/csv_v2.dart';
import 'package:mesh_analyzer/services/export/export_data.dart';
import 'package:mesh_analyzer/services/export/geojson.dart';
import 'package:mesh_analyzer/services/export/kml.dart';
import 'package:mesh_analyzer/services/network_paint.dart';
import 'package:mesh_analyzer/utils/constants.dart';

void main() {
  late AppDatabase db;
  late int netMap, drive1, drive2, baseSession;
  late Map<String, int> ids;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    ids = {};
    final relayRow = await db.upsertNode(nodeId: 0x11110029, longName: 'Hill');
    final farRow = await db.upsertNode(nodeId: 0x22220077, longName: 'Far');
    final baseRow = await db.upsertNode(nodeId: 2, longName: 'Base');
    netMap = await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
    drive1 = await db.createSession(
        coverageMapId: netMap,
        mode: SessionMode.network,
        loraPreset: 'LONG_FAST');
    drive2 = await db.createSession(
        coverageMapId: netMap,
        mode: SessionMode.network,
        loraPreset: 'LONG_FAST');
    final t = DateTime(2026, 11, 20, 9);
    Future<int> ev(String key, int session, int row, int from,
            {int hops = 0, int? relay, double snr = 2}) async =>
        ids[key] = await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: session,
          timestamp: t.add(Duration(seconds: ids.length)),
          direction: PacketDirection.rx,
          sourceNodeId: row,
          packetType: PacketType.position,
          rxSnr: Value(snr),
          rxRssi: const Value(-100),
          hopCount: Value(hops),
          rxLat: Value(33.7 + ids.length * 0.001),
          rxLon: const Value(-116.2),
          fromNodeNum: Value(from),
          relayNode: Value(relay),
        ));
    // Drive 1 hears the hill relay directly; drive 2 only hears Far through
    // it, and once through an unknown relay.
    await ev('relayDirect', drive1, relayRow, 0x11110029);
    await ev('viaHill', drive2, farRow, 0x22220077,
        hops: 2, relay: 0x29, snr: 6);
    await ev('viaUnknown', drive2, farRow, 0x22220077, hops: 1, relay: 0x55);
    await ev('farDirect', drive2, farRow, 0x22220077, snr: -9);

    // A Base Mode map in the same database, with a relayed row.
    final baseMap =
        await db.createCoverageMap(name: 'Park', baseNodeId: baseRow);
    baseSession =
        await db.createSession(coverageMapId: baseMap, baseNodeId: baseRow);
    await ev('baseDirect', baseSession, baseRow, 2);
    await ev('baseRelayed', baseSession, baseRow, 2, hops: 1, relay: 0x29);
  });

  tearDown(() => db.close());

  test('network reads include relayed rows; base reads do not', () async {
    final net = await db.networkEventsForMap(netMap);
    expect(net.map((e) => e.id),
        containsAll([ids['viaHill'], ids['viaUnknown'], ids['farDirect']]));
    final baseOnly = await db.watchEventsForMap(netMap).first;
    expect(baseOnly.map((e) => e.id), isNot(contains(ids['viaHill'])));
  });

  test('paint: the relayed row via the hill paints for the hill', () async {
    final rs = classifyReceptions(await db.networkEventsForMap(netMap));
    final via = rs.singleWhere((r) => r.eventId == ids['viaHill']);
    expect(via.paintsFor, 0x11110029);
    expect(
        rs.singleWhere((r) => r.eventId == ids['viaUnknown']).paints, isFalse);
    expect(paintableRelayedEventIds(await db.networkEventsForMap(netMap)),
        {ids['viaHill']});
  });

  test('exports: a drive keeps relayed receptions that paint', () async {
    final loader = ExportLoader(db);
    final s2 = (await loader.session(drive2))!;
    expect(s2.heardEvents.map((e) => e.event.id).toSet(),
        {ids['viaHill'], ids['farDirect']});

    final geo = buildGeoJsonMap([s2]);
    final points = [
      for (final f in (geo['features'] as List).cast<Map>())
        if (f['properties']['kind'] == 'event') f
    ];
    expect(points, hasLength(2));
    final viaHill = points
        .singleWhere((f) => f['properties']['event_id'] == ids['viaHill']);
    expect(viaHill['properties']['relay'], '29');
    expect(viaHill['properties']['session_mode'], SessionMode.network);
    expect(buildKml([s2]), contains('<value>${ids['viaHill']}</value>'));

    // The map export resolves the relay across drives the same way.
    final map = (await loader.map(netMap))!;
    final fromMap = map.sessions.singleWhere((s) => s.session.id == drive2);
    expect(fromMap.paintableRelayedIds, {ids['viaHill']});

    // Every row stays in the full CSV, with the network columns.
    final rows = const CsvToListConverter(shouldParseNumbers: false)
        .convert(buildCsvV2([s2]));
    final h = rows.first.cast<String>();
    expect(rows.length - 1, 3);
    for (final r in rows.skip(1)) {
      expect(r[h.indexOf('session_mode')], SessionMode.network);
      expect(r[h.indexOf('session_uuid')], s2.session.uuid);
    }
  });

  test('a Base Mode session exports as before', () async {
    final s = (await ExportLoader(db).session(baseSession))!;
    expect(s.paintableRelayedIds, isEmpty);
    expect(s.heardEvents.map((e) => e.event.id), [ids['baseDirect']]);
    final geo = jsonDecode(buildGeoJson([s])) as Map;
    expect(
        (geo['features'] as List)
            .where((f) => f['properties']['kind'] == 'event'),
        hasLength(1));
  });
}
