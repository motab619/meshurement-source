// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:csv/csv.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/export/csv_v2.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import 'fixture.dart';

void main() {
  late ExportFixture f;
  setUp(() async => f = await ExportFixture.create());
  tearDown(() => f.db.close());

  List<List<dynamic>> parse(String csv) =>
      const CsvToListConverter(eol: '\n').convert(csv.replaceAll('\r\n', '\n'));

  test('timestamps are UTC with Z, local has an offset, unix_ms matches',
      () async {
    final rows = parse(buildCsvV2([await f.session(f.session1)]));
    final h = rows.first.cast<String>();
    final r = rows[1];
    final local = DateTime(2026, 10, 17, 14, 3, 22);
    final utc = r[h.indexOf('timestamp_utc')] as String;
    expect(utc, local.toUtc().toIso8601String());
    expect(utc, endsWith('Z'));
    expect(r[h.indexOf('unix_ms')], local.millisecondsSinceEpoch);
    expect(r[h.indexOf('timestamp_local')] as String,
        matches(RegExp(r'T\d\d:\d\d:\d\d[+-]\d\d:\d\d$')));
  });

  test('offset formatting', () {
    // The offset is whatever zone the test runs in; just check the shape and
    // that it round-trips to the same instant.
    final t = DateTime(2026, 7, 1, 12);
    expect(DateTime.parse(isoWithOffset(t)).isAtSameMomentAs(t), isTrue);
  });

  test('node id keeps leading zeros; num is decimal; names included', () async {
    final rows = parse(buildCsvV2([await f.session(f.session1)]));
    final h = rows.first.cast<String>();
    expect(rows[1][h.indexOf('source_node_id')], '!0000a1b2');
    expect(rows[1][h.indexOf('source_node_num')], 0xa1b2);
    expect(rows[1][h.indexOf('source_short_name')], 'AB');
    expect(nodeIdHex(0xFFFFFFFF), '!ffffffff');
  });

  test('ping status and mesh packet id are exported', () async {
    final rows = parse(buildCsvV2([await f.session(f.session1)]));
    final h = rows.first.cast<String>();
    expect(rows[1][h.indexOf('mesh_packet_id')], 77);
    expect(rows[3][h.indexOf('ping_status')], 'timeout');
    expect(rows[4][h.indexOf('ping_status')], 'received');
    expect(rows[4][h.indexOf('round_trip_ms')], 1500);
  });

  test('formula-like text is neutralised, negative numbers are not', () async {
    final csv = buildCsvV2([await f.session(f.session1)]);
    expect(csv, contains("'=EVIL"));
    expect(csv, contains("'=cmd|x"));
    expect(csv, contains(',-116.24,'));
    expect(csvSafeText('+1'), "'+1");
    expect(csvSafeText('@x'), "'@x");
    expect(csvSafeText('plain'), 'plain');
    // Per-link SNR lists are numbers, not formulas.
    expect(csvSafeText('-2;6.25;?'), '-2;6.25;?');
    expect(csvSafeText('-2;=1'), "'-2;=1");
  });

  test('session_distance_m is the track length, repeated on every row',
      () async {
    final rows = parse(buildCsvV2([await f.session(f.session1)]));
    final h = rows.first.cast<String>();
    final i = h.indexOf('session_distance_m');
    expect([...h.sublist(i, i + 7), ...h.sublist(h.length - 3)], [
      'session_distance_m',
      'session_region',
      'session_frequency_slot',
      'session_frequency_mhz',
      'session_tx_power_dbm',
      'session_hop_limit',
      'uplink_snr', // schema v10
      'session_base_tx_power_dbm', // schema v16, appended last
      'session_tx_power_max',
      'session_base_tx_power_max',
    ]);
    // Two ~144 m steps (0.001 deg lat and lon each).
    final d = rows[1][i] as int;
    expect(d, inInclusiveRange(280, 300));
    for (final r in rows.skip(1)) {
      expect(r[i], d);
    }
    final second = parse(buildCsvV2([await f.session(f.session2)]));
    expect(second[1][i], 0, reason: 'one fix is not a track');
  });

  test('session radio settings are exported, empty when unknown', () async {
    final rows = parse(buildCsvV2([await f.session(f.session1)]));
    final h = rows.first.cast<String>();
    final r = rows[1];
    expect(r[h.indexOf('session_region')], 'US');
    expect(r[h.indexOf('session_frequency_slot')], 20);
    expect(r[h.indexOf('session_frequency_mhz')], 906.875);
    expect(r[h.indexOf('session_tx_power_dbm')], 27);
    expect(r[h.indexOf('session_hop_limit')], 3);
    expect(r[h.indexOf('session_tx_power_max')], 'false');
    // The base at "maximum allowed": no dBm figure, the flag says so.
    expect(r[h.indexOf('session_base_tx_power_dbm')], '');
    expect(r[h.indexOf('session_base_tx_power_max')], 'true');
    final second = parse(buildCsvV2([await f.session(f.session2)]));
    expect(second[1][h.indexOf('session_tx_power_dbm')], '');
    expect(second[1][h.indexOf('session_tx_power_max')], '');
    expect(second[1][h.indexOf('session_base_tx_power_dbm')], '');
    expect(second[1][h.indexOf('session_base_tx_power_max')], '');
    expect(second[1][h.indexOf('session_frequency_slot')], '');
  });

  test('test mesh columns are appended at the end, in order (schema v12)', () {
    final h = csvV2Header;
    final at = h.indexOf('uplink_snr');
    expect(h.sublist(at), [
      'uplink_snr',
      'from_node_num',
      'to_node_num',
      'hop_start',
      'relay',
      'uplink_rssi',
      'uplink_hop_count',
      'uplink_relay',
      'out_leg_ms',
      'back_leg_ms',
      'base_processing_ms',
      'base_tx_power_dbm',
      'base_device_role',
      'run_id',
      'probe_kind',
      // Schema v13: relays and trace routes.
      'relay_rx_snr',
      'relay_rx_rssi',
      'route_out',
      'route_back',
      'snr_out_hops',
      'snr_back_hops',
      'trace_error',
      // Schema v15: Network Mode.
      'session_mode',
      'channel_name',
      'session_uuid',
      'radio_rx_time',
      // Schema v16 (base TX power), after them.
      'session_base_tx_power_dbm',
      'session_tx_power_max',
      'session_base_tx_power_max',
    ]);
  });

  test('a relayed reply and a trace route row (schema v13)', () async {
    final t = DateTime(2026, 11, 20, 10);
    await f.db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: f.session2,
      timestamp: t,
      direction: PacketDirection.ack,
      sourceNodeId: f.nodeIdRow,
      packetType: PacketType.ack,
      hopCount: const Value(1),
      relayNode: const Value(0x29),
      relayRxSnr: const Value(4.25),
      relayRxRssi: const Value(-99),
    ));
    await f.db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: f.session2,
      timestamp: t.add(const Duration(seconds: 5)),
      direction: PacketDirection.rx,
      sourceNodeId: f.nodeIdRow,
      packetType: PacketType.traceroute,
      sourceKind: const Value(SourceKind.traceroute),
      hopCount: const Value(0),
      uplinkHopCount: const Value(1),
      routeOut: const Value('You → Solar (6 dB) → Base (−2 dB)'),
      routeBack: const Value('Base → You (−1 dB)'),
      snrOutHops: const Value('6.25;-2'),
      snrBackHops: const Value('-1'),
    ));
    final rows = parse(buildCsvV2([await f.session(f.session2)]));
    final h = rows.first.cast<String>();
    int col(String n) => h.indexOf(n);
    final reply = rows[rows.length - 2];
    expect(reply[col('rx_snr')], '');
    expect(reply[col('relay_rx_snr')], 4.25);
    expect(reply[col('relay_rx_rssi')], -99);
    expect('${reply[col('relay')]}', '29');
    final trace = rows.last;
    expect(trace[col('source_kind')], SourceKind.traceroute);
    expect(trace[col('route_out')], 'You → Solar (6 dB) → Base (−2 dB)');
    expect(trace[col('route_back')], 'Base → You (−1 dB)');
    expect(trace[col('snr_out_hops')], '6.25;-2');
    expect(trace[col('snr_back_hops')], -1, reason: 'one number reads back as one');
    expect(trace[col('uplink_hop_count')], 1);
    expect(trace[col('trace_error')], '');
  });

  test('relayed rows are in the full CSV with their relay; maps leave them out',
      () async {
    final t = DateTime(2026, 11, 20, 9);
    await f.db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: f.session2,
      timestamp: t,
      direction: PacketDirection.rx,
      sourceNodeId: f.nodeIdRow,
      packetType: PacketType.position,
      rxSnr: const Value(-4.0),
      rxLat: const Value(33.71),
      rxLon: const Value(-116.31),
      hopCount: const Value(1),
      hopStart: const Value(3),
      hopLimit: const Value(2),
      relayNode: const Value(0x0a),
      fromNodeNum: const Value(0xa1b2),
      toNodeNum: const Value(0xFFFFFFFF),
    ));
    final ack = await f.db.insertPacketEvent(PacketEventsCompanion.insert(
      sessionId: f.session2,
      timestamp: t.add(const Duration(seconds: 5)),
      direction: PacketDirection.ack,
      sourceNodeId: f.nodeIdRow,
      packetType: PacketType.ack,
      hopCount: const Value(0),
      relayNode: const Value(0xb2),
      uplinkRssi: const Value(-101),
      uplinkHopCount: const Value(1),
      uplinkRelay: const Value(0x29),
      outLegMs: const Value(1200),
      backLegMs: const Value(900),
      baseProcessingMs: const Value(40),
      baseTxPowerDbm: const Value(22),
      baseDeviceRole: const Value('CLIENT'),
    ));
    await (f.db.update(f.db.sessions)..where((s) => s.id.equals(f.session2)))
        .write(const SessionsCompanion(
            runId: Value(123456), probeKind: Value('classic')));

    final s = await f.session(f.session2);
    final rows = parse(buildCsvV2([s]));
    final h = rows.first.cast<String>();
    int col(String n) => h.indexOf(n);
    expect(rows, hasLength(4), reason: 'header, rx, relayed rx, ack');
    final relayed = rows[2];
    expect(relayed[col('hop_count')], 1);
    expect(relayed[col('hop_start')], 3);
    expect(relayed[col('relay')], '0a');
    expect(relayed[col('from_node_num')], 0xa1b2);
    expect(relayed[col('to_node_num')], 0xFFFFFFFF);
    final reply = rows[3];
    expect(reply[col('event_id')], ack);
    expect(reply[col('relay')], '', reason: 'heard directly: no relay');
    expect(reply[col('uplink_rssi')], -101);
    expect(reply[col('uplink_hop_count')], 1);
    expect('${reply[col('uplink_relay')]}', '29');
    expect(reply[col('out_leg_ms')], 1200);
    expect(reply[col('back_leg_ms')], 900);
    expect(reply[col('base_processing_ms')], 40);
    expect(reply[col('base_tx_power_dbm')], 22);
    expect(reply[col('base_device_role')], 'CLIENT');
    expect(reply[col('run_id')], 123456);
    expect(reply[col('probe_kind')], 'classic');
    expect(rows[1][col('relay')], '');
    expect(rows[1][col('hop_start')], '', reason: 'older rows: unknown');

    // Every other format takes samples only: no relayed row.
    expect(s.heardEvents.where((e) => e.isRelayed), isEmpty);
    expect(s.heardEvents, hasLength(2));
  });

  test('relayHex', () {
    expect(relayHex(0x29, 1), '29');
    expect(relayHex(0x0a, 2), '0a');
    expect(relayHex(0x1ff, 1), 'ff');
    expect(relayHex(0x29, 0), isNull);
    expect(relayHex(0x29, null), isNull);
    expect(relayHex(null, 1), isNull);
  });

  test('header is defined once and has unique names', () {
    expect(csvV2Header.toSet().length, csvV2Header.length);
    expect(csvV2Header.first, 'event_id');
  });
}
