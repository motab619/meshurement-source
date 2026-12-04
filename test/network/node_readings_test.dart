// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// What a heard node says about itself: read out of Meshtastic packets,
// kept per session (schema v17) and shown as tiles on the node sheet.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/config.pb.dart' as pbc;
import 'package:mesh_analyzer/proto/meshtastic/portnums.pb.dart' as pbp;
import 'package:mesh_analyzer/proto/meshtastic/telemetry.pb.dart' as pbt;
import 'package:mesh_analyzer/ui/widgets/network/network_node_readings.dart';

void main() {
  test('device telemetry, environment, position and role are read', () {
    final dev = nodeReadingFrom(
        pbp.PortNum.TELEMETRY_APP.value,
        (pbt.Telemetry()
              ..deviceMetrics = (pbt.DeviceMetrics()
                ..batteryLevel = 87
                ..voltage = 4.05
                ..channelUtilization = 12.5
                ..airUtilTx = 1.25
                ..uptimeSeconds = 90000))
            .writeToBuffer())!;
    expect(dev.batteryPct, 87);
    expect(dev.voltage, closeTo(4.05, 0.001));
    expect(dev.channelUtilPct, 12.5);
    expect(dev.uptimeSec, 90000);
    expect(dev.temperatureC, isNull);

    final env = nodeReadingFrom(
        pbp.PortNum.TELEMETRY_APP.value,
        (pbt.Telemetry()
              ..environmentMetrics = (pbt.EnvironmentMetrics()
                ..temperature = 21.5
                ..relativeHumidity = 40
                ..barometricPressure = 1013))
            .writeToBuffer())!;
    expect(env.temperatureC, 21.5);
    expect(env.humidityPct, 40);
    expect(env.pressureHpa, 1013);

    final pos = nodeReadingFrom(
        pbp.PortNum.POSITION_APP.value,
        (pb.Position()
              ..altitude = 412
              ..satsInView = 9)
            .writeToBuffer())!;
    expect(pos.altitudeM, 412);
    expect(pos.satellites, 9);

    final info = nodeReadingFrom(
        pbp.PortNum.NODEINFO_APP.value,
        (pb.User()..role = pbc.Config_DeviceConfig_Role.ROUTER)
            .writeToBuffer())!;
    expect(info.role, 'ROUTER');

    // Nothing to keep: an empty position, a text message, garbage.
    expect(
        nodeReadingFrom(
            pbp.PortNum.POSITION_APP.value, pb.Position().writeToBuffer()),
        isNull);
    expect(nodeReadingFrom(pbp.PortNum.TEXT_MESSAGE_APP.value, [104, 105]),
        isNull);
    expect(nodeReadingFrom(pbp.PortNum.TELEMETRY_APP.value, [255, 255, 255]),
        isNull);
  });

  test('readings are kept per session and read back per map and node',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final map = await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
    final other =
        await db.createCoverageMap(name: 'Other', kind: MapKind.network);
    final s = await db.createSession(
        coverageMapId: map, mode: SessionMode.network, channelName: '');
    final s2 = await db.createSession(
        coverageMapId: other, mode: SessionMode.network, channelName: '');
    final t0 = DateTime(2026, 11, 26, 14);
    await db.insertNodeReading(s, 0xa1, t0.add(const Duration(minutes: 2)),
        const NodeReading(batteryPct: 80));
    await db.insertNodeReading(
        s, 0xa1, t0, const NodeReading(batteryPct: 82, voltage: 4.0));
    await db.insertNodeReading(
        s, 0xb2, t0, const NodeReading(temperatureC: 20));
    await db.insertNodeReading(
        s2, 0xa1, t0, const NodeReading(batteryPct: 10));
    final rows = await db.nodeReadingsForMap(map, 0xa1);
    expect([for (final r in rows) r.batteryPct], [82, 80]);
    expect(rows.first.voltage, 4.0);
  });

  test('a v16 database gains node_readings; old rows stay', () async {
    final fresh = AppDatabase.forTesting(NativeDatabase.memory());
    final rows = await fresh
        .customSelect("SELECT sql FROM sqlite_master WHERE type = 'table' "
            "AND sql IS NOT NULL AND name NOT LIKE 'sqlite_%'")
        .get();
    final ddl = [
      for (final r in rows)
        if (!r.read<String>('sql').contains('"node_readings"'))
          r.read<String>('sql')
    ];
    await fresh.close();
    final db = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
      for (final d in ddl) {
        raw.execute(d);
      }
      raw.execute("INSERT INTO coverage_maps (name, created_at) "
          "VALUES ('Park', 1700000000)");
      raw.execute("INSERT INTO sessions (coverage_map_id, started_at) "
          "VALUES (1, 1700000000)");
      raw.execute('PRAGMA user_version = 16');
    }));
    addTearDown(db.close);
    expect(db.schemaVersion, 18);
    expect((await db.getSessionById(1))!.coverageMapId, 1);
    await db.insertNodeReading(
        1, 7, DateTime(2026), const NodeReading(altitudeM: 400));
    expect((await db.nodeReadingsForMap(1, 7)).single.altitudeM, 400);
  });

  testWidgets('tiles: newest value, units, role', (tester) async {
    NodeReadingRow row(int min,
            {int? battery,
            double? temp,
            double? busy,
            int? alt,
            int? up,
            String? role}) =>
        NodeReadingRow(
            id: min,
            sessionId: 1,
            nodeNum: 1,
            timestamp: DateTime(2026, 11, 26, 14, min),
            batteryPct: battery,
            temperatureC: temp,
            channelUtilPct: busy,
            altitudeM: alt,
            uptimeSec: up,
            role: role);
    final rows = [
      row(0, battery: 90, temp: 20, busy: 30),
      row(1, battery: 88, temp: 21),
      row(2, battery: 87, temp: 21.5, alt: 412, up: 3 * 86400),
      row(3, role: 'CLIENT_MUTE'),
    ];
    expect(NodeReadingTiles.hasAny(rows), isTrue);
    expect(NodeReadingTiles.hasAny([row(9, role: 'ROUTER')]), isFalse);
    expect(NodeReadingTiles.roleOf(rows), 'Client mute');
    expect(NodeReadingTiles.uptimeLabel(3 * 86400), '3 d');
    expect(NodeReadingTiles.uptimeLabel(3 * 3600), '3 h');

    Future<void> pump(bool imperial) => tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 360,
                child: NodeReadingTiles(readings: rows, imperial: imperial)))));
    await pump(false);
    expect(find.text('87%'), findsOneWidget);
    expect(find.text('21.5 °C'), findsOneWidget);
    expect(find.text('412 m'), findsOneWidget);
    expect(find.text('30%'), findsOneWidget);
    expect(find.text('3 d'), findsOneWidget);
    expect(find.byKey(const ValueKey('reading-humidity')), findsNothing);
    await pump(true);
    expect(find.text('71 °F'), findsOneWidget);
    expect(find.text('1352 ft'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: HopDots(minHops: 1, maxHops: 6))));
    expect(find.byIcon(Icons.circle), findsNWidgets(6));
    expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
  });
}
