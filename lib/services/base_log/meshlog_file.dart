// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The `.meshlog` file (test mesh requirements §4, phase T4): one base log
// as a zip of `manifest.json` and four CSVs (`packets.csv`, `probes.csv`,
// `counters.csv`, `minutes.csv`) with the shared field-data spec's column
// names (docs/MESH-FIELD-DATA-SPEC.md §2–§3). UTF-8, comma-separated, a
// header row, one row per event, empty cell = unknown (never 0 or "null"),
// times UTC ISO 8601 with milliseconds, and the base node's settings
// repeated on every row so each file explains itself. Columns are only
// ever appended. Sharing is free; importing on the walker is Pro.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:drift/drift.dart' show Value;

import '../../data/database/app_database.dart';
import '../../data/database/base_log_queries.dart';

const meshlogFormat = 'meshurement-base-log';
const meshlogVersion = 1;
const meshlogExtension = 'meshlog';

/// The file type's MIME type, as declared in ios/Runner/Info.plist
/// (UTI `com.plateaunerd.meshurement.base-log`) and matched by the
/// AndroidManifest's intent filter, so a share offers this app.
const meshlogMimeType = 'application/x-meshurement-base-log';

String _t(DateTime t) => t.toUtc().toIso8601String();
String _hex8(int n) => '!${n.toRadixString(16).padLeft(8, '0')}';
String? _relayHex(int? b) => b?.toRadixString(16).padLeft(2, '0');

/// `<node>-<date>.meshlog`: the base node's name (or `!xxxxxxxx`) made safe
/// for a file name, and the UTC start date.
String meshlogFileName(BaseLog log) {
  final raw = (log.nodeName?.trim().isNotEmpty ?? false)
      ? log.nodeName!.trim()
      : log.nodeNum != null
          ? _hex8(log.nodeNum!)
          : 'base';
  final safe = raw
      .replaceAll(RegExp(r'[^A-Za-z0-9!._-]+'), '-')
      .replaceAll(RegExp(r'-+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
  final d = log.startedAt.toUtc();
  final date = '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
  return '${safe.isEmpty ? 'base' : safe}-$date.$meshlogExtension';
}

/// The settings columns every CSV ends with (shared spec §3: a file
/// explains itself).
const _settingColumns = [
  'base_log_id',
  'base_node_num',
  'protocol',
  'lora_preset',
  'region',
  'frequency_mhz',
  'session_tx_power_dbm',
  'device_role',
  'session_hop_limit',
  'firmware',
  'hw_model',
];

List<Object?> _settings(BaseLog l) => [
      l.uuid,
      l.nodeNum,
      l.protocol,
      l.loraPreset,
      l.region,
      l.frequencyMhz,
      l.txPowerDbm,
      l.deviceRole,
      l.hopLimit,
      l.firmware,
      l.hwModel,
    ];

const packetColumns = [
  'timestamp_utc',
  'from_node_num',
  'from_id',
  'to_node_num',
  'packet_type',
  'channel_index',
  'hop_count',
  'hop_start',
  'hop_limit',
  'relay',
  'rx_snr',
  'rx_rssi',
  'payload_bytes',
  'mesh_packet_id',
  'want_ack',
  'via_mqtt',
  'stranger',
  ..._settingColumns,
];

const probeColumns = [
  'timestamp_utc',
  'run_id',
  'seq',
  'from_node_num',
  'from_id',
  'hop_count',
  'relay',
  'rx_snr',
  'rx_rssi',
  'from_tx_power_dbm',
  'from_device_role',
  'base_processing_ms',
  'answered',
  'error',
  'pong_packet_id',
  ..._settingColumns,
];

const counterColumns = [
  'timestamp_utc',
  'uptime_s',
  'radio_channel_util_pct',
  'radio_air_util_tx_pct',
  'num_packets_tx',
  'num_packets_rx',
  'num_packets_rx_bad',
  'num_rx_dupe',
  'num_tx_relay',
  'num_tx_relay_canceled',
  'num_tx_dropped',
  'num_online_nodes',
  'num_total_nodes',
  'noise_floor_dbm',
  ..._settingColumns,
];

const minuteColumns = [
  'minute_utc',
  'packets',
  'packet_types',
  'distinct_senders',
  'strangers',
  'hops_0',
  'hops_1',
  'hops_2',
  'hops_3',
  'hops_4_plus',
  'hops_unknown',
  'relayed_pct',
  'rx_snr_median',
  'rx_snr_p10',
  'radio_channel_util_pct',
  'radio_air_util_tx_pct',
  'counters_span_s',
  'num_packets_rx_delta',
  'num_packets_rx_bad_delta',
  'num_rx_dupe_delta',
  'num_tx_relay_delta',
  'num_tx_relay_canceled_delta',
  'num_packets_tx_delta',
  'num_tx_dropped_delta',
  'num_online_nodes',
  'noise_floor_dbm',
  ..._settingColumns,
];

/// `position=2;encrypted=1` from the stored JSON map.
String _typesCell(String json) {
  try {
    final m = (jsonDecode(json) as Map).cast<String, Object?>();
    final keys = m.keys.toList()..sort();
    return [for (final k in keys) '$k=${m[k]}'].join(';');
  } catch (_) {
    return '';
  }
}

String _typesJson(String cell) {
  final out = <String, int>{};
  for (final part in cell.split(';')) {
    final i = part.indexOf('=');
    if (i <= 0) continue;
    final n = int.tryParse(part.substring(i + 1));
    if (n != null) out[part.substring(0, i)] = n;
  }
  return jsonEncode(out);
}

String _csv(List<String> header, Iterable<List<Object?>> rows) {
  String cell(Object? v) => switch (v) {
        null => '',
        DateTime t => _t(t),
        bool b => b ? 'true' : 'false',
        _ => '$v',
      };
  return const ListToCsvConverter(eol: '\n').convert([
    header,
    for (final r in rows) [for (final v in r) cell(v)],
  ]);
}

Map<String, Object?> _logJson(BaseLog l, DateTime exportedAt) => {
      'uuid': l.uuid,
      'started_at': _t(l.startedAt),
      // A log shared while still recording ends at the export.
      'ended_at': _t(l.endedAt ?? exportedAt),
      'still_recording': l.endedAt == null,
      'stop_reason': l.stopReason,
      'node_num': l.nodeNum,
      'node_id': l.nodeNum == null ? null : _hex8(l.nodeNum!),
      'node_name': l.nodeName,
      'protocol': l.protocol,
      'lora_preset': l.loraPreset,
      'region': l.region,
      'frequency_mhz': l.frequencyMhz,
      'tx_power_dbm': l.txPowerDbm,
      'device_role': l.deviceRole,
      'hop_limit': l.hopLimit,
      'firmware': l.firmware,
      'hw_model': l.hwModel,
      'base_lat': l.baseLat,
      'base_lon': l.baseLon,
      'base_pos_source': l.basePosSource,
      'base_accuracy_m': l.baseAccuracyM,
      'install_id': l.installId,
      'app_version': l.appVersion,
    };

/// The `.meshlog` bytes of [d].
Uint8List encodeMeshlog(BaseLogData d,
    {String? appVersion, DateTime? exportedAt}) {
  final at = exportedAt ?? DateTime.now();
  final l = d.log;
  final s = _settings(l);
  final files = <String, String>{
    'packets.csv': _csv(packetColumns, [
      for (final p in d.packets)
        [
          p.timestamp,
          p.fromNodeNum,
          _hex8(p.fromNodeNum),
          p.toNodeNum,
          p.packetType,
          p.channelIndex,
          p.hopCount,
          p.hopStart,
          p.hopLimit,
          _relayHex(p.relayNode),
          p.rxSnr,
          p.rxRssi,
          p.payloadBytes,
          p.meshPacketId,
          p.wantAck,
          p.viaMqtt,
          p.stranger,
          ...s,
        ]
    ]),
    'probes.csv': _csv(probeColumns, [
      for (final p in d.probes)
        [
          p.timestamp,
          p.runId,
          p.seq,
          p.fromNodeNum,
          _hex8(p.fromNodeNum),
          p.hopCount,
          _relayHex(p.relayNode),
          p.rxSnr,
          p.rxRssi,
          p.fromTxPowerDbm,
          p.fromRole,
          p.processingMs,
          p.answered,
          p.error,
          p.pongPacketId,
          ...s,
        ]
    ]),
    'counters.csv': _csv(counterColumns, [
      for (final c in d.counters)
        [
          c.timestamp,
          c.uptimeS,
          c.channelUtilPct,
          c.airUtilTxPct,
          c.packetsTx,
          c.packetsRx,
          c.packetsRxBad,
          c.rxDupe,
          c.txRelay,
          c.txRelayCanceled,
          c.txDropped,
          c.onlineNodes,
          c.totalNodes,
          c.noiseFloorDbm,
          ...s,
        ]
    ]),
    'minutes.csv': _csv(minuteColumns, [
      for (final m in d.minutes)
        [
          m.minuteStart,
          m.packets,
          _typesCell(m.typesJson),
          m.distinctSenders,
          m.strangers,
          m.hops0,
          m.hops1,
          m.hops2,
          m.hops3,
          m.hops4Plus,
          m.hopsUnknown,
          m.relayedPct,
          m.rxSnrMedian,
          m.rxSnrP10,
          m.channelUtilPct,
          m.airUtilTxPct,
          m.countersSpanS,
          m.packetsRxDelta,
          m.packetsRxBadDelta,
          m.rxDupeDelta,
          m.txRelayDelta,
          m.txRelayCanceledDelta,
          m.packetsTxDelta,
          m.txDroppedDelta,
          m.onlineNodes,
          m.noiseFloorDbm,
          ...s,
        ]
    ]),
  };
  final manifest = const JsonEncoder.withIndent('  ').convert({
    'format': meshlogFormat,
    'version': meshlogVersion,
    'app': 'Meshurement',
    'app_version': appVersion,
    'exported_at': _t(at),
    'base_log': _logJson(l, at),
    'files': {
      'packets.csv': d.packets.length,
      'probes.csv': d.probes.length,
      'counters.csv': d.counters.length,
      'minutes.csv': d.minutes.length,
    },
  });
  final zip = Archive()
    ..addFile(ArchiveFile.bytes('manifest.json', utf8.encode(manifest)));
  for (final e in files.entries) {
    zip.addFile(ArchiveFile.bytes(e.key, utf8.encode(e.value)));
  }
  return Uint8List.fromList(ZipEncoder().encode(zip));
}

/// A `.meshlog` read back: the log row and its rows, ready to store.
class MeshlogContents {
  final BaseLogsCompanion log;
  final List<BaseLogPacketsCompanion> Function(int logId) packets;
  final List<BaseLogProbesCompanion> Function(int logId) probes;
  final List<BaseLogCountersCompanion> Function(int logId) counters;
  final List<BaseLogMinutesCompanion> Function(int logId) minutes;
  final String uuid;
  final String installId;
  final String? nodeName;
  final int rowCount;

  const MeshlogContents({
    required this.log,
    required this.packets,
    required this.probes,
    required this.counters,
    required this.minutes,
    required this.uuid,
    required this.installId,
    required this.nodeName,
    required this.rowCount,
  });
}

/// One CSV as maps by header name; a missing column reads as empty.
List<Map<String, String>> _rows(Archive zip, String name) {
  final f = zip.findFile(name);
  if (f == null) return const [];
  final text = utf8.decode(f.content as List<int>);
  final table = const CsvToListConverter(
          eol: '\n', shouldParseNumbers: false, allowInvalid: true)
      .convert(text.replaceAll('\r\n', '\n'));
  if (table.isEmpty) return const [];
  final header = [for (final h in table.first) '$h'];
  return [
    for (final r in table.skip(1))
      if (!(r.length == 1 && '${r.first}'.isEmpty))
        {
          for (var i = 0; i < header.length; i++)
            header[i]: i < r.length ? '${r[i]}' : '',
        }
  ];
}

DateTime _date(String? s, String what) {
  final t = s == null || s.isEmpty ? null : DateTime.tryParse(s);
  if (t == null) throw FormatException('Bad time in $what: "$s"');
  return t.toUtc();
}

int? _int(String? s) => s == null || s.isEmpty ? null : int.tryParse(s);
double? _dbl(String? s) => s == null || s.isEmpty ? null : double.tryParse(s);
bool? _bool(String? s) => switch (s) {
      'true' || '1' => true,
      'false' || '0' => false,
      _ => null,
    };
int? _relay(String? s) =>
    s == null || s.isEmpty ? null : int.tryParse(s, radix: 16);
String? _str(String? s) => s == null || s.isEmpty ? null : s;
Value<T?> _v<T>(T? x) => Value(x);

/// Read a `.meshlog` file. Throws [FormatException] for anything that isn't
/// one (or a newer version this app can't read).
MeshlogContents decodeMeshlog(List<int> bytes, {DateTime? importedAt}) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException('Not a base log file (not a zip).');
  }
  final mf = zip.findFile('manifest.json');
  if (mf == null) {
    throw const FormatException('Not a base log file (no manifest).');
  }
  final Map<String, Object?> manifest;
  try {
    manifest = (jsonDecode(utf8.decode(mf.content as List<int>)) as Map)
        .cast<String, Object?>();
  } catch (_) {
    throw const FormatException('Not a base log file (bad manifest).');
  }
  if (manifest['format'] != meshlogFormat) {
    throw const FormatException('Not a Meshurement base log file.');
  }
  final version = manifest['version'];
  if (version is! int || version > meshlogVersion) {
    throw const FormatException('This base log was written by a newer '
        'version of the app. Update the app to import it.');
  }
  final l = (manifest['base_log'] as Map?)?.cast<String, Object?>();
  final uuid = l?['uuid'];
  final installId = l?['install_id'];
  if (l == null || uuid is! String || uuid.isEmpty || installId is! String) {
    throw const FormatException('The base log file has no id.');
  }
  String? s(String k) => l[k] is String ? l[k] as String : null;
  int? i(String k) => l[k] is int ? l[k] as int : null;
  double? d(String k) => l[k] is num ? (l[k] as num).toDouble() : null;
  final started = _date(s('started_at'), 'manifest');
  final ended = s('ended_at') == null ? null : _date(s('ended_at'), 'manifest');

  final packets = _rows(zip, 'packets.csv');
  final probes = _rows(zip, 'probes.csv');
  final counters = _rows(zip, 'counters.csv');
  final minutes = _rows(zip, 'minutes.csv');

  final log = BaseLogsCompanion.insert(
    uuid: uuid,
    startedAt: started,
    endedAt: _v(ended),
    stopReason: _v(s('stop_reason')),
    nodeNum: _v(i('node_num')),
    nodeName: _v(s('node_name')),
    protocol: _v(s('protocol')),
    loraPreset: _v(s('lora_preset')),
    region: _v(s('region')),
    frequencyMhz: _v(d('frequency_mhz')),
    txPowerDbm: _v(i('tx_power_dbm')),
    deviceRole: _v(s('device_role')),
    hopLimit: _v(i('hop_limit')),
    firmware: _v(s('firmware')),
    hwModel: _v(s('hw_model')),
    baseLat: _v(d('base_lat')),
    baseLon: _v(d('base_lon')),
    basePosSource: _v(s('base_pos_source')),
    baseAccuracyM: _v(d('base_accuracy_m')),
    installId: installId,
    appVersion: _v(s('app_version')),
    imported: const Value(true),
    importedAt: Value(importedAt ?? DateTime.now()),
  );

  // Rows that can't be read are skipped, not fatal: a partly damaged file
  // still gives what it holds.
  List<T> each<T>(
          List<Map<String, String>> rows, T? Function(Map<String, String>) f) =>
      [
        for (final r in rows)
          if (_tryRow(() => f(r)) case final x?) x
      ];

  return MeshlogContents(
    log: log,
    uuid: uuid,
    installId: installId,
    nodeName: s('node_name'),
    rowCount: packets.length + probes.length + counters.length + minutes.length,
    packets: (id) => each(packets, (r) {
      final from = _int(r['from_node_num']);
      if (from == null) return null;
      return BaseLogPacketsCompanion.insert(
        logId: id,
        timestamp: _date(r['timestamp_utc'], 'packets.csv'),
        fromNodeNum: from,
        toNodeNum: _v(_int(r['to_node_num'])),
        packetType: _str(r['packet_type']) ?? 'other',
        channelIndex: _v(_int(r['channel_index'])),
        hopCount: _v(_int(r['hop_count'])),
        hopStart: _v(_int(r['hop_start'])),
        hopLimit: _v(_int(r['hop_limit'])),
        relayNode: _v(_relay(r['relay'])),
        rxSnr: _v(_dbl(r['rx_snr'])),
        rxRssi: _v(_int(r['rx_rssi'])),
        payloadBytes: _v(_int(r['payload_bytes'])),
        meshPacketId: _v(_int(r['mesh_packet_id'])),
        wantAck: _v(_bool(r['want_ack'])),
        viaMqtt: _v(_bool(r['via_mqtt'])),
        stranger: _v(_bool(r['stranger'])),
      );
    }),
    probes: (id) => each(probes, (r) {
      final run = _int(r['run_id']);
      final seq = _int(r['seq']);
      final from = _int(r['from_node_num']);
      if (run == null || seq == null || from == null) return null;
      return BaseLogProbesCompanion.insert(
        logId: id,
        timestamp: _date(r['timestamp_utc'], 'probes.csv'),
        runId: run,
        seq: seq,
        fromNodeNum: from,
        hopCount: _v(_int(r['hop_count'])),
        relayNode: _v(_relay(r['relay'])),
        rxSnr: _v(_dbl(r['rx_snr'])),
        rxRssi: _v(_int(r['rx_rssi'])),
        fromTxPowerDbm: _v(_int(r['from_tx_power_dbm'])),
        fromRole: _v(_int(r['from_device_role'])),
        processingMs: _v(_int(r['base_processing_ms'])),
        answered: _bool(r['answered']) ?? false,
        error: _v(_str(r['error'])),
        pongPacketId: _v(_int(r['pong_packet_id'])),
      );
    }),
    counters: (id) => each(
        counters,
        (r) => BaseLogCountersCompanion.insert(
              logId: id,
              timestamp: _date(r['timestamp_utc'], 'counters.csv'),
              uptimeS: _v(_int(r['uptime_s'])),
              channelUtilPct: _v(_dbl(r['radio_channel_util_pct'])),
              airUtilTxPct: _v(_dbl(r['radio_air_util_tx_pct'])),
              packetsTx: _v(_int(r['num_packets_tx'])),
              packetsRx: _v(_int(r['num_packets_rx'])),
              packetsRxBad: _v(_int(r['num_packets_rx_bad'])),
              rxDupe: _v(_int(r['num_rx_dupe'])),
              txRelay: _v(_int(r['num_tx_relay'])),
              txRelayCanceled: _v(_int(r['num_tx_relay_canceled'])),
              txDropped: _v(_int(r['num_tx_dropped'])),
              onlineNodes: _v(_int(r['num_online_nodes'])),
              totalNodes: _v(_int(r['num_total_nodes'])),
              noiseFloorDbm: _v(_int(r['noise_floor_dbm'])),
            )),
    minutes: (id) => each(
        minutes,
        (r) => BaseLogMinutesCompanion.insert(
              logId: id,
              minuteStart: _date(r['minute_utc'], 'minutes.csv'),
              packets: _int(r['packets']) ?? 0,
              typesJson: Value(_typesJson(r['packet_types'] ?? '')),
              distinctSenders: _int(r['distinct_senders']) ?? 0,
              strangers: _int(r['strangers']) ?? 0,
              hops0: _int(r['hops_0']) ?? 0,
              hops1: _int(r['hops_1']) ?? 0,
              hops2: _int(r['hops_2']) ?? 0,
              hops3: _int(r['hops_3']) ?? 0,
              hops4Plus: _int(r['hops_4_plus']) ?? 0,
              hopsUnknown: _int(r['hops_unknown']) ?? 0,
              relayedPct: _v(_dbl(r['relayed_pct'])),
              rxSnrMedian: _v(_dbl(r['rx_snr_median'])),
              rxSnrP10: _v(_dbl(r['rx_snr_p10'])),
              channelUtilPct: _v(_dbl(r['radio_channel_util_pct'])),
              airUtilTxPct: _v(_dbl(r['radio_air_util_tx_pct'])),
              countersSpanS: _v(_int(r['counters_span_s'])),
              packetsRxDelta: _v(_int(r['num_packets_rx_delta'])),
              packetsRxBadDelta: _v(_int(r['num_packets_rx_bad_delta'])),
              rxDupeDelta: _v(_int(r['num_rx_dupe_delta'])),
              txRelayDelta: _v(_int(r['num_tx_relay_delta'])),
              txRelayCanceledDelta: _v(_int(r['num_tx_relay_canceled_delta'])),
              packetsTxDelta: _v(_int(r['num_packets_tx_delta'])),
              txDroppedDelta: _v(_int(r['num_tx_dropped_delta'])),
              onlineNodes: _v(_int(r['num_online_nodes'])),
              noiseFloorDbm: _v(_int(r['noise_floor_dbm'])),
            )),
  );
}

T? _tryRow<T>(T? Function() f) {
  try {
    return f();
  } on FormatException {
    return null;
  }
}

/// What an import did.
class MeshlogImportResult {
  final int logId;
  final bool replaced;
  final String? nodeName;
  final int rows;

  const MeshlogImportResult(this.logId,
      {required this.replaced, this.nodeName, required this.rows});
}

/// Store [bytes] as an imported base log. The same log imported again
/// replaces the earlier copy; a log this install recorded itself is
/// refused (it is already here). Throws [FormatException].
Future<MeshlogImportResult> importMeshlog(AppDatabase db, List<int> bytes,
    {required String installId, DateTime? now}) async {
  final c = decodeMeshlog(bytes, importedAt: now);
  final existing = await db.getBaseLogByUuid(c.uuid);
  if (c.installId == installId || (existing != null && !existing.imported)) {
    throw const FormatException(
        'This base log was recorded on this device: it is already here.');
  }
  final id = await db.storeImportedBaseLog(
    log: c.log,
    packets: c.packets,
    probes: c.probes,
    counters: c.counters,
    minutes: c.minutes,
  );
  return MeshlogImportResult(id,
      replaced: existing != null, nodeName: c.nodeName, rows: c.rowCount);
}
