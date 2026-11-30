// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Writes the base log (test mesh requirements §4, phase T4; schema v14):
// one `base_logs` row per run and its packets, probes, counters and minute
// summaries. Rows are queued and written in batches every 10 s, at 200
// queued rows and on stop, so a crash loses at most about 10 s. Storage guard: the run stops by itself
// when the device has under 1 GB free or the log passes its size limit,
// and says why; nothing is ever deleted automatically.

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../data/database/app_database.dart';
import '../../data/database/base_log_queries.dart';
import '../../data/radio/mesh_radio.dart';
import '../../data/radio/radio_counters.dart';
import '../../utils/constants.dart';
import '../diag_log.dart';
import 'base_log_model.dart';

/// Free space on the device, bytes, or null when unknown.
typedef FreeBytesProbe = Future<int?> Function();

/// The base node's settings at start (the `base_logs` row).
class BaseLogHeader {
  final int? nodeNum;
  final String? nodeName;
  final String? protocol;
  final String? loraPreset;
  final String? region;
  final double? frequencyMhz;
  final int? txPowerDbm;
  final String? deviceRole;
  final int? hopLimit;
  final String? firmware;
  final String? hwModel;

  const BaseLogHeader({
    this.nodeNum,
    this.nodeName,
    this.protocol,
    this.loraPreset,
    this.region,
    this.frequencyMhz,
    this.txPowerDbm,
    this.deviceRole,
    this.hopLimit,
    this.firmware,
    this.hwModel,
  });
}

/// A probe the logger heard (see `LoggedPing`), as the recorder takes it.
class ProbeRow {
  final DateTime at;
  final int runId;
  final int seq;
  final int from;
  final int? hops;
  final int? relay;
  final double? snr;
  final int? rssi;
  final int? fromTxPowerDbm;
  final int? fromRole;
  final int? procMs;
  final bool answered;
  final String? error;
  final int? pongPacketId;

  const ProbeRow({
    required this.at,
    required this.runId,
    required this.seq,
    required this.from,
    this.hops,
    this.relay,
    this.snr,
    this.rssi,
    this.fromTxPowerDbm,
    this.fromRole,
    this.procMs,
    required this.answered,
    this.error,
    this.pongPacketId,
  });
}

/// The `packet_type` of a received packet in the base log: the app's type,
/// or `encrypted` when the node couldn't read it (Meshtastic: no port).
String baseLogPacketType(ReceivedPacket p) =>
    p.type == PacketType.other && p.payload.isEmpty && p.hopStart != null
        ? 'encrypted'
        : p.type;

/// Hops of [p] as the shared spec counts them: null when unknown.
int? baseLogHops(ReceivedPacket p) {
  if (!p.hopsKnown) return null;
  if (p.hopStart != null) {
    if (p.hopStart == 0) return null;
    return p.hops;
  }
  return p.hops;
}

class BaseLogRecorder {
  /// Default size limit of one log.
  static const defaultSizeLimitBytes = 500 * 1000 * 1000;

  /// Stop below this much free space.
  static const minFreeBytes = 1000 * 1000 * 1000;
  static const flushEvery = Duration(seconds: 10);
  static const maxQueued = 200;

  BaseLogRecorder({
    required AppDatabase db,
    required String installId,
    String? Function()? appVersion,
    FreeBytesProbe? freeBytes,
    int Function()? sizeLimitBytes,
    DateTime Function()? clock,
    bool timers = true,
  })  : _db = db,
        _installId = installId,
        _appVersion = appVersion ?? (() => null),
        _freeBytes = freeBytes ?? (() async => null),
        _sizeLimit = sizeLimitBytes ?? (() => defaultSizeLimitBytes),
        _now = clock ?? DateTime.now,
        _timers = timers;

  final AppDatabase _db;
  final String _installId;
  final String? Function() _appVersion;
  final FreeBytesProbe _freeBytes;
  final int Function() _sizeLimit;
  final DateTime Function() _now;
  final bool _timers;

  /// Called when the storage guard stops the run, with the reason.
  void Function(String reason)? onStorageStop;

  int? _logId;
  BaseLog? _log;
  MinuteModel _model = MinuteModel();
  Timer? _flushTimer;
  Timer? _minuteTimer;
  final List<BaseLogPacketsCompanion> _packets = [];
  final List<BaseLogProbesCompanion> _probes = [];
  final List<BaseLogCountersCompanion> _counters = [];
  final List<BaseLogMinutesCompanion> _minutes = [];
  int _rowsPackets = 0, _rowsProbes = 0, _rowsCounters = 0, _rowsMinutes = 0;
  Future<void>? _flushing;

  /// Senders heard (last 3 h): when, and whether a stranger.
  final Map<int, (DateTime, bool)> _senders = {};

  /// The run being recorded, or null.
  BaseLog? get log => _log;
  int? get logId => _logId;
  bool get recording => _logId != null;

  /// Rough size of the run so far, bytes.
  int get approxBytes => approxLogBytes(
      packets: _rowsPackets + _packets.length,
      probes: _rowsProbes + _probes.length,
      counters: _rowsCounters + _counters.length,
      minutes: _rowsMinutes + _minutes.length);

  /// Start a new run, or continue [resume] (an open run after a restart).
  Future<BaseLog> begin(BaseLogHeader h, {bool resume = false}) async {
    await end(); // never two at once
    final open = resume ? await _db.openBaseLog() : null;
    if (open != null) {
      _logId = open.id;
      final s = await _db.baseLogSummary(open);
      _rowsPackets = s.packets;
      _rowsProbes = s.probes;
      _rowsCounters = s.counters;
      _rowsMinutes = s.minutes;
      DiagLog.instance.log('baselog', 'resumed log ${open.id}');
    } else {
      _logId = await _db.createBaseLog(BaseLogsCompanion.insert(
        uuid: const Uuid().v4(),
        startedAt: _now(),
        installId: _installId,
        appVersion: Value(_appVersion()),
        nodeNum: Value(h.nodeNum),
        nodeName: Value(h.nodeName),
        protocol: Value(h.protocol),
        loraPreset: Value(h.loraPreset),
        region: Value(h.region),
        frequencyMhz: Value(h.frequencyMhz),
        txPowerDbm: Value(h.txPowerDbm),
        deviceRole: Value(h.deviceRole),
        hopLimit: Value(h.hopLimit),
        firmware: Value(h.firmware),
        hwModel: Value(h.hwModel),
      ));
      _rowsPackets = _rowsProbes = _rowsCounters = _rowsMinutes = 0;
      DiagLog.instance.log('baselog', 'new log $_logId');
    }
    _log = await _db.getBaseLog(_logId!);
    _model = MinuteModel();
    _senders.clear();
    _lastStorageCheck = null;
    if (_timers) {
      _flushTimer = Timer.periodic(flushEvery, (_) => unawaited(flush()));
      _minuteTimer =
          Timer.periodic(const Duration(seconds: 5), (_) => unawaited(tick()));
    }
    return _log!;
  }

  /// The probes of the newest run recorded here (the screen's list after
  /// a restart), oldest first.
  Future<List<BaseLogProbe>> recentProbes(int limit) async {
    final log = await _db.newestOwnBaseLog();
    if (log == null) return const [];
    return _db.recentBaseLogProbes(log.id, limit: limit);
  }

  /// Fill in settings that were unknown at start (the node connected
  /// later) and the base position.
  Future<void> updateHeader(BaseLogHeader h,
      {double? lat, double? lon, String? posSource, double? accuracyM}) async {
    final id = _logId;
    final log = _log;
    if (id == null || log == null) return;
    Value<T> fill<T>(T? old, T? v) =>
        old == null && v != null ? Value(v) : const Value.absent();
    final c = BaseLogsCompanion(
      nodeNum: fill(log.nodeNum, h.nodeNum),
      nodeName: fill(log.nodeName, h.nodeName),
      protocol: fill(log.protocol, h.protocol),
      loraPreset: fill(log.loraPreset, h.loraPreset),
      region: fill(log.region, h.region),
      frequencyMhz: fill(log.frequencyMhz, h.frequencyMhz),
      txPowerDbm: fill(log.txPowerDbm, h.txPowerDbm),
      deviceRole: fill(log.deviceRole, h.deviceRole),
      hopLimit: fill(log.hopLimit, h.hopLimit),
      firmware: fill(log.firmware, h.firmware),
      hwModel: fill(log.hwModel, h.hwModel),
      baseLat: lat == null ? const Value.absent() : Value(lat),
      baseLon: lon == null ? const Value.absent() : Value(lon),
      basePosSource:
          posSource == null ? const Value.absent() : Value(posSource),
      baseAccuracyM:
          accuracyM == null ? const Value.absent() : Value(accuracyM),
    );
    final changed = c.toColumns(false).isNotEmpty;
    if (!changed) return;
    await _db.updateBaseLog(id, c);
    _log = await _db.getBaseLog(id);
  }

  /// One packet the base node heard. [stranger]: the sender isn't one of
  /// the test mesh's nodes as far as this device knows.
  void packet(ReceivedPacket p, {required bool stranger}) {
    final id = _logId;
    if (id == null) return;
    final now = _now();
    // A packet replayed from the node's buffer: when the node heard it.
    final at = p.queued && p.rxTime != null ? p.rxTime! : now;
    final hops = baseLogHops(p);
    final type = baseLogPacketType(p);
    _packets.add(BaseLogPacketsCompanion.insert(
      logId: id,
      timestamp: at,
      fromNodeNum: p.from,
      toNodeNum: Value(p.to),
      packetType: type,
      channelIndex: Value(p.channelIndex),
      hopCount: Value(hops),
      hopStart: Value(p.hopStart),
      hopLimit: Value(p.hopLimit),
      relayNode: Value((hops ?? 0) > 0 ? p.relayNode : null),
      rxSnr: Value(p.snr),
      rxRssi: Value(p.rssi),
      payloadBytes: Value(type == 'encrypted' ? null : p.payload.length),
      meshPacketId: Value(p.packetId == 0 ? null : p.packetId),
      wantAck: Value(p.wantAck),
      viaMqtt: Value(p.viaMqtt),
      stranger: Value(stranger),
    ));
    _senders[p.from] = (at, stranger || (_senders[p.from]?.$2 ?? false));
    final closed = _model.add(MinutePacket(
        at: at,
        from: p.from,
        type: type,
        hops: hops,
        snr: p.snr,
        stranger: stranger));
    if (closed != null) _queueMinute(closed);
    _maybeFlush();
  }

  void probe(ProbeRow r) {
    final id = _logId;
    if (id == null) return;
    _probes.add(BaseLogProbesCompanion.insert(
      logId: id,
      timestamp: r.at,
      runId: r.runId,
      seq: r.seq,
      fromNodeNum: r.from,
      hopCount: Value(r.hops),
      relayNode: Value(r.relay),
      rxSnr: Value(r.snr),
      rxRssi: Value(r.rssi),
      fromTxPowerDbm: Value(r.fromTxPowerDbm),
      fromRole: Value(r.fromRole),
      processingMs: Value(r.procMs),
      answered: r.answered,
      error: Value(r.error),
      pongPacketId: Value(r.pongPacketId),
    ));
    _maybeFlush();
  }

  /// Our node refused pong [pongPacketId] after it was recorded.
  Future<void> probeRefused(int pongPacketId, String reason) async {
    final id = _logId;
    if (id == null) return;
    for (var i = 0; i < _probes.length; i++) {
      if (_probes[i].pongPacketId.value == pongPacketId) {
        _probes[i] = _probes[i]
            .copyWith(answered: const Value(false), error: Value(reason));
        return;
      }
    }
    await _db.markBaseLogProbeRefused(id, pongPacketId, reason);
  }

  void counters(RadioCounters c) {
    final id = _logId;
    if (id == null) return;
    _counters.add(BaseLogCountersCompanion.insert(
      logId: id,
      timestamp: c.measuredAt,
      uptimeS: Value(c.uptimeS),
      channelUtilPct: Value(c.channelUtilPct),
      airUtilTxPct: Value(c.airUtilTxPct),
      packetsTx: Value(c.packetsTx),
      packetsRx: Value(c.packetsRx),
      packetsRxBad: Value(c.packetsRxBad),
      rxDupe: Value(c.rxDupe),
      txRelay: Value(c.txRelay),
      txRelayCanceled: Value(c.txRelayCanceled),
      txDropped: Value(c.txDropped),
      onlineNodes: Value(c.onlineNodes),
      totalNodes: Value(c.totalNodes),
      noiseFloorDbm: Value(c.noiseFloorDbm),
    ));
    _model.setLoad(c.channelUtilPct, c.airUtilTxPct);
    _model.addCounters(CounterPoint(
      at: c.measuredAt,
      uptimeS: c.uptimeS,
      packetsRx: c.packetsRx,
      packetsRxBad: c.packetsRxBad,
      rxDupe: c.rxDupe,
      txRelay: c.txRelay,
      txRelayCanceled: c.txRelayCanceled,
      packetsTx: c.packetsTx,
      txDropped: c.txDropped,
      onlineNodes: c.onlineNodes,
      noiseFloorDbm: c.noiseFloorDbm,
    ));
    _maybeFlush();
  }

  /// The node's latest channel figures (DeviceMetrics / channel stats).
  void load(RadioChannelStats s) =>
      _model.setLoad(s.channelUtilizationPercent, s.airUtilTxPercent);

  /// Strangers heard in the hour before now.
  int strangersLastHour() {
    final from = _now().subtract(const Duration(hours: 1));
    _senders.removeWhere(
        (_, v) => v.$1.isBefore(_now().subtract(const Duration(hours: 3))));
    return _senders.values.where((v) => v.$2 && !v.$1.isBefore(from)).length;
  }

  /// Share of what the node received that it couldn't read, or null.
  double? unreadableNow() => _model.unreadableNow(_now());

  /// The latest noise floor the node reported, or null.
  int? get noiseFloorDbm {
    for (final c in _model.counters.reversed) {
      if (c.noiseFloorDbm != null) return c.noiseFloorDbm;
    }
    return null;
  }

  /// Close a finished minute, flush when due and check storage. Called
  /// by the recorder's own timer (tests call it directly).
  Future<void> tick() async {
    if (_logId == null) return;
    final now = _now();
    final closed = _model.tick(now);
    if (closed != null) {
      _queueMinute(closed);
      await flush();
    }
    final last = _lastStorageCheck;
    if (last == null || now.difference(last) >= const Duration(minutes: 1)) {
      _lastStorageCheck = now;
      await _checkStorage();
    }
  }

  DateTime? _lastStorageCheck;

  Future<void> _checkStorage() async {
    if (_logId == null) return;
    String? why;
    try {
      final free = await _freeBytes();
      if (free != null && free < minFreeBytes) {
        why = 'Stopped: this device has less than 1 GB free. Share and '
            'delete old base logs, then start again.';
      }
    } catch (_) {}
    final limit = _sizeLimit();
    if (why == null && approxBytes >= limit) {
      why = 'Stopped: this base log reached its size limit '
          '(${(limit / 1e6).round()} MB). Share it, then start a new one.';
    }
    if (why == null) return;
    DiagLog.instance.log('baselog', why);
    await end(reason: why);
    onStorageStop?.call(why);
  }

  void _queueMinute(MinuteSummary m) {
    final id = _logId;
    if (id == null) return;
    final d = m.counters;
    _minutes.add(BaseLogMinutesCompanion.insert(
      logId: id,
      minuteStart: m.start,
      packets: m.packets,
      typesJson: Value(jsonEncode(m.types)),
      distinctSenders: m.distinctSenders,
      strangers: m.strangers,
      hops0: m.hops[0],
      hops1: m.hops[1],
      hops2: m.hops[2],
      hops3: m.hops[3],
      hops4Plus: m.hops[4],
      hopsUnknown: m.hops[5],
      relayedPct: Value(m.relayedPct),
      rxSnrMedian: Value(m.snrMedian),
      rxSnrP10: Value(m.snrP10),
      channelUtilPct: Value(m.channelUtilPct),
      airUtilTxPct: Value(m.airUtilTxPct),
      countersSpanS: Value(d?.spanS),
      packetsRxDelta: Value(d?.packetsRx),
      packetsRxBadDelta: Value(d?.packetsRxBad),
      rxDupeDelta: Value(d?.rxDupe),
      txRelayDelta: Value(d?.txRelay),
      txRelayCanceledDelta: Value(d?.txRelayCanceled),
      packetsTxDelta: Value(d?.packetsTx),
      txDroppedDelta: Value(d?.txDropped),
      onlineNodes: Value(m.onlineNodes),
      noiseFloorDbm: Value(m.noiseFloorDbm),
    ));
  }

  int get _queued =>
      _packets.length + _probes.length + _counters.length + _minutes.length;

  void _maybeFlush() {
    if (_queued >= maxQueued) unawaited(flush());
  }

  /// Write what is queued.
  Future<void> flush() async {
    while (_flushing != null) {
      await _flushing;
    }
    if (_queued == 0) return;
    final packets = List.of(_packets);
    final probes = List.of(_probes);
    final counters = List.of(_counters);
    final minutes = List.of(_minutes);
    _packets.clear();
    _probes.clear();
    _counters.clear();
    _minutes.clear();
    final f = _db
        .insertBaseLogRows(
            packets: packets,
            probes: probes,
            counters: counters,
            minutes: minutes)
        .then((_) {
      _rowsPackets += packets.length;
      _rowsProbes += probes.length;
      _rowsCounters += counters.length;
      _rowsMinutes += minutes.length;
    }).catchError((Object e) {
      print('BaseLogRecorder: rows not written: $e');
    });
    _flushing = f;
    await f;
    _flushing = null;
  }

  /// Pause without ending the run (the app is going away; it resumes).
  Future<void> suspend() async {
    _flushTimer?.cancel();
    _minuteTimer?.cancel();
    await flush();
  }

  /// End the run: the partial minute, the last rows, `ended_at`.
  Future<void> end({String? reason}) async {
    final id = _logId;
    if (id == null) return;
    _flushTimer?.cancel();
    _minuteTimer?.cancel();
    _flushTimer = _minuteTimer = null;
    final partial = _model.closeNow(_now());
    if (partial != null && partial.packets > 0) _queueMinute(partial);
    await flush();
    _logId = null;
    _log = null;
    try {
      await _db.endBaseLog(id, _now(), reason: reason);
    } catch (e) {
      print('BaseLogRecorder: end not written: $e');
    }
  }

  void dispose() {
    _flushTimer?.cancel();
    _minuteTimer?.cancel();
  }
}
