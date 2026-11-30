// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// "Be the base logger" (docs/design/test-mesh/requirements.md §4, phase
// T3): a second phone or iPad connected to the base node answers every hop
// test ping (0x13) addressed to that node with a pong (0x14) saying how the
// ping was heard. It sends nothing else.
//
// Phase T4: while on, it also records a base log (schema v14 tables,
// `base_log/base_log_recorder.dart`): every packet the base node hears,
// every probe, the node's own counters and a summary per minute. On a
// MeshCore node it is a listener only: it records, sends nothing and
// answers nothing (a link check already measures both directions). T3
// builds kept the pings heard in `base_logger_heard.json`; that file is
// read once into the screen's list and then deleted.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/database/app_database.dart' show BaseLogProbe;
import '../data/radio/hop_probe.dart';
import '../data/radio/hop_probe_radio.dart';
import '../data/radio/mesh_radio.dart';
import '../data/radio/radio_counters.dart';
import '../data/radio/switchable_radio.dart' show radioAs;
import '../utils/constants.dart';
import 'base_log/base_log_recorder.dart';
import 'diag_log.dart';

/// A position for the pong: where the base is.
class BasePosition {
  final double latitude;
  final double longitude;
  final HopPositionSource source;

  /// Horizontal accuracy, metres, when known.
  final double? accuracyM;

  const BasePosition({
    required this.latitude,
    required this.longitude,
    required this.source,
    this.accuracyM,
  });

  /// The base doesn't move, so its position
  /// only ever improves. The device's own fix beats the node's, a more
  /// accurate device fix beats a less accurate one.
  static BasePosition? better(BasePosition? old, BasePosition? cand) {
    if (cand == null) return old;
    if (old == null) return cand;
    if (old.source == HopPositionSource.device &&
        cand.source == HopPositionSource.radio) {
      return old;
    }
    if (old.source == HopPositionSource.device &&
        cand.source == HopPositionSource.device &&
        (cand.accuracyM ?? double.infinity) >
            (old.accuracyM ?? double.infinity)) {
      return old;
    }
    return cand;
  }
}

/// One ping the logger heard (and, normally, answered).
class LoggedPing {
  /// When the app got it.
  final DateTime at;

  /// The walker's node.
  final int from;
  final int runId;
  final int seq;

  /// Hops the ping took (null = unknown), its SNR / RSSI at the base and
  /// the last relay's byte (only when relayed).
  final int? hops;
  final double? snr;
  final int? rssi;
  final int? relay;

  /// The walker radio's TX power and role, as its ping says.
  final int? fromTxPowerDbm;
  final int? fromRole;

  /// Receive → pong handed to the radio, ms (null when not answered).
  final int? procMs;

  /// The pong's packet id, null when none was sent.
  final int? pongPacketId;

  /// Why no pong went out (or our radio refused it), null when it did.
  final String? error;

  const LoggedPing({
    required this.at,
    required this.from,
    required this.runId,
    required this.seq,
    this.hops,
    this.snr,
    this.rssi,
    this.relay,
    this.fromTxPowerDbm,
    this.fromRole,
    this.procMs,
    this.pongPacketId,
    this.error,
  });

  bool get answered => pongPacketId != null && error == null;

  LoggedPing withError(String e) => LoggedPing(
        at: at,
        from: from,
        runId: runId,
        seq: seq,
        hops: hops,
        snr: snr,
        rssi: rssi,
        relay: relay,
        fromTxPowerDbm: fromTxPowerDbm,
        fromRole: fromRole,
        procMs: procMs,
        pongPacketId: pongPacketId,
        error: e,
      );

  /// As the base log stores it.
  ProbeRow toProbeRow() => ProbeRow(
        at: at,
        runId: runId,
        seq: seq,
        from: from,
        hops: hops,
        relay: relay,
        snr: snr,
        rssi: rssi,
        fromTxPowerDbm: fromTxPowerDbm,
        fromRole: fromRole,
        procMs: procMs,
        answered: answered,
        error: error,
        pongPacketId: pongPacketId,
      );

  /// A stored probe row.
  static LoggedPing fromProbe(BaseLogProbe p) => LoggedPing(
        at: p.timestamp,
        from: p.fromNodeNum,
        runId: p.runId,
        seq: p.seq,
        hops: p.hopCount,
        snr: p.rxSnr,
        rssi: p.rxRssi,
        relay: p.relayNode,
        fromTxPowerDbm: p.fromTxPowerDbm,
        fromRole: p.fromRole,
        procMs: p.processingMs,
        pongPacketId: p.answered ? (p.pongPacketId ?? -1) : null,
        error: p.answered ? null : (p.error ?? 'not answered'),
      );

  Map<String, Object?> toJson() => {
        'at': at.toUtc().toIso8601String(),
        'from': from,
        'runId': runId,
        'seq': seq,
        if (hops != null) 'hops': hops,
        if (snr != null) 'snr': snr,
        if (rssi != null) 'rssi': rssi,
        if (relay != null) 'relay': relay,
        if (fromTxPowerDbm != null) 'fromTx': fromTxPowerDbm,
        if (fromRole != null) 'fromRole': fromRole,
        if (procMs != null) 'procMs': procMs,
        if (pongPacketId != null) 'pongId': pongPacketId,
        if (error != null) 'error': error,
      };

  static LoggedPing? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return LoggedPing(
        at: DateTime.parse(j['at'] as String),
        from: j['from'] as int,
        runId: j['runId'] as int,
        seq: j['seq'] as int,
        hops: j['hops'] as int?,
        snr: (j['snr'] as num?)?.toDouble(),
        rssi: j['rssi'] as int?,
        relay: j['relay'] as int?,
        fromTxPowerDbm: j['fromTx'] as int?,
        fromRole: j['fromRole'] as int?,
        procMs: j['procMs'] as int?,
        pongPacketId: j['pongId'] as int?,
        error: j['error'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// The pings heard by T3 builds (`Documents/base_logger_heard.json`): read
/// once into the screen's list after the upgrade, then deleted. New runs
/// go to the base log tables.
abstract class BaseLoggerStore {
  /// The saved rows; the store is empty afterwards.
  Future<List<LoggedPing>> takeAll();
}

/// `Documents/base_logger_heard.json` (T3).
class FileBaseLoggerStore implements BaseLoggerStore {
  static const fileName = 'base_logger_heard.json';

  Future<File> _file() async =>
      File(p.join((await getApplicationDocumentsDirectory()).path, fileName));

  @override
  Future<List<LoggedPing>> takeAll() async {
    try {
      final f = await _file();
      if (!await f.exists()) return [];
      final list = jsonDecode(await f.readAsString());
      await f.delete();
      if (list is! List) return [];
      return list.map(LoggedPing.fromJson).nonNulls.toList();
    } catch (e) {
      print('BaseLogger: old heard list not read: $e');
      return [];
    }
  }
}

/// In memory only (tests, demo).
class MemoryBaseLoggerStore implements BaseLoggerStore {
  List<LoggedPing> rows = [];

  @override
  Future<List<LoggedPing>> takeAll() async {
    final out = rows;
    rows = [];
    return out;
  }
}

/// Answers hop test pings at the base and records the base log (see the
/// file comment). One per app.
class BaseLogger extends ChangeNotifier {
  /// On (or should resume after a restart).
  static const prefKey = 'base_logger_on';

  /// Rows kept in the screen's list.
  static const maxRows = 5000;

  BaseLogger({
    required MeshRadio radio,
    required SharedPreferences prefs,
    BaseLoggerStore? store,
    BaseLogRecorder? recorder,
    Set<int> Function()? testMeshNodes,
    BasePosition? Function()? devicePosition,
    Future<void> Function()? startLocation,
    bool Function()? sessionActive,
    DateTime Function()? clock,
  })  : _radio = radio,
        _prefs = prefs,
        _store = store ?? FileBaseLoggerStore(),
        _recorder = recorder,
        _testMeshNodes = testMeshNodes ?? (() => const {}),
        _devicePosition = devicePosition ?? (() => null),
        _startLocation = startLocation,
        _sessionActive = sessionActive ?? (() => false),
        _now = clock ?? DateTime.now {
    _recorder?.onStorageStop = _onStorageStop;
  }

  final MeshRadio _radio;
  final SharedPreferences _prefs;
  final BaseLoggerStore _store;
  final BaseLogRecorder? _recorder;
  final Set<int> Function() _testMeshNodes;
  final BasePosition? Function() _devicePosition;
  final Future<void> Function()? _startLocation;
  final bool Function() _sessionActive;
  final DateTime Function() _now;

  bool _on = false;
  bool _loaded = false;
  final List<LoggedPing> _heard = [];
  BasePosition? _basePos;
  BasePosition? _basePosLogged;
  String? _stoppedBecause;
  StreamSubscription<ReceivedPacket>? _packetSub;
  StreamSubscription<HopSendFailure>? _failSub;
  StreamSubscription<RadioConnectionState>? _stateSub;
  StreamSubscription<RadioCounters>? _countersSub;
  StreamSubscription<RadioChannelStats>? _statsSub;
  Future<void>? _beginning;

  /// Switched on (it may still be waiting for the node's link).
  bool get isOn => _on;

  /// The base log being written (null when off or not recording).
  BaseLogRecorder? get recorder => _recorder;

  /// Why the logger stopped by itself (storage), until started again.
  String? get stoppedBecause => _stoppedBecause;

  /// The pings heard, oldest first (at most [maxRows]).
  List<LoggedPing> get heard => List.unmodifiable(_heard);

  /// Pongs sent since the list was last cleared.
  int get answered => _heard.where((r) => r.answered).length;

  /// Where the pongs say the base is (null = unknown).
  BasePosition? get basePosition => _basePos;

  /// On a MeshCore node the logger only listens (records, answers nothing).
  bool get listenerOnly =>
      _radio.isReady && _radio.protocol == RadioProtocol.meshcore;

  /// Why the logger can't log right now while on (link down, public
  /// channel, …), or null while it logs.
  String? get waitingReason => _on ? _whyNot(starting: false) : null;

  /// Whether pings are being answered now.
  bool get answering => _on && waitingReason == null && !listenerOnly;

  /// Whether the base log is being written now.
  bool get logging => _on && waitingReason == null;

  HopProbeRadio? get _hop => _radio.protocol == RadioProtocol.meshtastic
      ? radioAs<HopProbeRadio>(_radio)
      : null;

  /// Load the list and, if the logger was on when the app stopped, switch
  /// it on again (it logs once the base node is connected).
  Future<void> init() async {
    if (!_loaded) {
      _loaded = true;
      final rows = [
        ...await _store.takeAll(),
        ...await _recentFromLog(),
      ];
      _heard
        ..clear()
        ..addAll(
            rows.length > maxRows ? rows.sublist(rows.length - maxRows) : rows);
    }
    if (_prefs.getBool(prefKey) == true && !_on) {
      DiagLog.instance.log('logger', 'resuming after restart');
      _switchOn(resume: true);
    }
    notifyListeners();
  }

  Future<List<LoggedPing>> _recentFromLog() async {
    final rec = _recorder;
    if (rec == null) return const [];
    try {
      return [
        for (final r in await rec.recentProbes(maxRows)) LoggedPing.fromProbe(r)
      ];
    } catch (e) {
      print('BaseLogger: recent probes not read: $e');
      return const [];
    }
  }

  /// Why [start] would refuse now, or null.
  String? get startBlocker => _whyNot(starting: true);

  String? _whyNot({required bool starting}) {
    if (_sessionActive()) {
      return 'A session is recording on this device. End it first: one '
          'device either logs at the base or records a walk.';
    }
    if (_radio.isDemo && !_demo) {
      return 'Demo mode: the demo node sends nothing.';
    }
    if (!_radio.isReady) {
      return starting
          ? 'Connect to the base node first.'
          : 'Waiting for the base node over Bluetooth.';
    }
    // MeshCore: a listener, so no channel or probe checks.
    if (_radio.protocol == RadioProtocol.meshcore) return null;
    if (_radio.onPublicChannel) {
      return 'The node is on the public channel. The base logger only '
          'answers on the private test channel: run Node Setup on it first.';
    }
    if (_hop == null) return 'This node can\'t answer pings.';
    return null;
  }

  /// Switch the logger on. Returns why it can't (nothing changes then), or
  /// null.
  Future<String?> start() async {
    final why = startBlocker;
    if (why != null) return why;
    _stoppedBecause = null;
    await _prefs.setBool(prefKey, true);
    _switchOn(resume: false);
    DiagLog.instance.log('logger', 'started');
    // Ask for location now, with the user looking (the base position).
    final start = _startLocation;
    if (start != null) {
      try {
        await start();
      } catch (_) {}
      _refreshBasePos();
    }
    await _beginning;
    notifyListeners();
    return null;
  }

  /// On for demo mode's screenshot ([startDemo]).
  bool _demo = false;

  /// Demo mode (`-demoScreen logger`): on and answering, with [heard] in
  /// the list as if those pings had come in, and [packets] / [counters]
  /// in the base log for the header figures. Nothing is sent: the demo
  /// node hears nothing, so it never answers anything.
  Future<void> startDemo({
    required List<LoggedPing> heard,
    List<(ReceivedPacket, bool stranger)> packets = const [],
    List<RadioCounters> counters = const [],
  }) async {
    if (!_radio.isDemo) return;
    _demo = true;
    _stoppedBecause = null;
    _switchOn(resume: false);
    await _beginning;
    for (final r in heard) {
      _add(r);
    }
    for (final (p, stranger) in packets) {
      _recorder?.packet(p, stranger: stranger);
    }
    for (final c in counters) {
      _recorder?.counters(c);
    }
    notifyListeners();
  }

  void _switchOn({required bool resume}) {
    _on = true;
    _basePos = null;
    _basePosLogged = null;
    _refreshBasePos();
    _packetSub?.cancel();
    _packetSub = _radio.packets.listen(_onPacket);
    _statsSub?.cancel();
    _statsSub = _radio.channelStats.listen((s) => _recorder?.load(s));
    _stateSub?.cancel();
    _stateSub = _radio.connectionState.listen((_) {
      _bindRadio();
      _updateHeader();
      notifyListeners();
    });
    _bindRadio();
    final rec = _recorder;
    if (rec != null) {
      _beginning = rec.begin(_header(), resume: resume).then((_) {
        _updateHeader();
        notifyListeners();
      }).catchError((Object e) {
        print('BaseLogger: base log not started: $e');
      });
    }
  }

  /// The settings of the connected node, as far as known.
  BaseLogHeader _header() {
    if (!_radio.isReady) return const BaseLogHeader();
    final me = _radio.myNodeId;
    final node = me == null ? null : _radio.nodes[me];
    final hop = _hop;
    final role = hop?.deviceRole;
    final settings = _radio.radioSettings;
    final fw = _radio.capabilities.firmwareVersion;
    return BaseLogHeader(
      nodeNum: me,
      nodeName: _radio.displayName,
      protocol: _radio.protocol.name,
      loraPreset: _radio.currentPreset?.id,
      region: settings?.region ?? _radio.regionName,
      frequencyMhz: settings?.frequencyMHz,
      txPowerDbm: settings?.txPowerDbm,
      deviceRole: role == null ? null : (hop!.deviceRoleName(role) ?? '$role'),
      hopLimit: settings?.hopLimit ?? hop?.configuredHopLimit,
      firmware: fw.isEmpty ? null : fw,
      hwModel: node == null || node.hwModel.isEmpty ? null : node.hwModel,
    );
  }

  void _updateHeader() {
    final rec = _recorder;
    if (rec == null || !rec.recording) return;
    final pos = _basePos;
    final newPos = pos != null && !identical(pos, _basePosLogged);
    if (newPos) _basePosLogged = pos;
    unawaited(rec
        .updateHeader(
          _header(),
          lat: newPos ? pos.latitude : null,
          lon: newPos ? pos.longitude : null,
          posSource: newPos
              ? (pos.source == HopPositionSource.device ? 'device' : 'node_gps')
              : null,
          accuracyM: newPos ? pos.accuracyM : null,
        )
        .catchError((Object e) => print('BaseLogger: header: $e')));
  }

  /// The hop and counter radios may change with the connection
  /// (SwitchableRadio).
  HopProbeRadio? _failRadio;
  RadioCountersSource? _countersRadio;
  void _bindRadio() {
    final hop = _hop;
    if (!identical(hop, _failRadio)) {
      _failSub?.cancel();
      _failRadio = hop;
      _failSub = hop?.hopSendFailures.listen(_onFailure);
    }
    final counters = radioAs<RadioCountersSource>(_radio);
    if (!identical(counters, _countersRadio)) {
      _countersSub?.cancel();
      _countersRadio = counters;
      _countersSub = counters?.counters.listen((c) {
        if (logging) _recorder?.counters(c);
        notifyListeners();
      });
    }
  }

  Future<void> stop() => _stop(reason: null);

  Future<void> _stop({String? reason}) async {
    _on = false;
    final subs = [_packetSub, _stateSub, _failSub, _countersSub, _statsSub];
    _packetSub = null;
    _stateSub = null;
    _failSub = null;
    _countersSub = null;
    _statsSub = null;
    _failRadio = null;
    _countersRadio = null;
    for (final s in subs) {
      unawaited(s?.cancel());
    }
    notifyListeners();
    DiagLog.instance
        .log('logger', 'stopped${reason == null ? '' : ': $reason'}');
    await _prefs.setBool(prefKey, false);
    await _beginning;
    if (reason == null) await _recorder?.end();
  }

  /// The storage guard ended the run.
  void _onStorageStop(String why) {
    _stoppedBecause = why;
    unawaited(_stop(reason: why));
  }

  /// Forget the pings heard on screen (the base log keeps them).
  Future<void> clear() async {
    _heard.clear();
    notifyListeners();
  }

  void _refreshBasePos() {
    _basePos = BasePosition.better(_basePos, _devicePosition());
    final fix = _radio.lastOwnFix;
    if (fix != null && fix.isValid) {
      _basePos = BasePosition.better(
          _basePos,
          BasePosition(
            latitude: fix.latitude,
            longitude: fix.longitude,
            source: HopPositionSource.radio,
            accuracyM: fix.accuracyM,
          ));
    }
    if (!identical(_basePos, _basePosLogged)) _updateHeader();
  }

  /// Whether [from] is one of the test mesh's nodes, as far as this device
  /// knows: our own node, a node Node Setup knows (base, mobile, relays),
  /// or (Meshtastic, whose only channel is MeshTest) a packet the node
  /// could read.
  bool _isTestMesh(ReceivedPacket p) {
    if (p.from == _radio.myNodeId) return true;
    if (_testMeshNodes().contains(p.from)) return true;
    return _radio.protocol == RadioProtocol.meshtastic &&
        baseLogPacketType(p) != 'encrypted';
  }

  void _onPacket(ReceivedPacket packet) {
    if (!_on) return;
    if (logging) _recorder?.packet(packet, stranger: !_isTestMesh(packet));
    if (packet.type != PacketType.hopPing ||
        _radio.protocol != RadioProtocol.meshtastic) {
      return;
    }
    final me = _radio.myNodeId;
    // Only pings sent to this node: a broadcast or a ping for another base
    // is not ours to answer.
    if (me == null || packet.to != me) return;
    final ping = HopPing.decode(packet.payload);
    if (ping == null) return;
    unawaited(_answer(packet, ping));
  }

  Future<void> _answer(ReceivedPacket packet, HopPing ping) async {
    final at = _now();
    _refreshBasePos();
    final hops = hopsTravelled(packet);
    final relay = (hops ?? 0) > 0 ? packet.relayNode : null;
    LoggedPing row({int? procMs, int? pongId, String? error}) => LoggedPing(
          at: at,
          from: packet.from,
          runId: ping.runId,
          seq: ping.seq,
          hops: hops,
          snr: packet.snr,
          rssi: packet.rssi,
          relay: relay,
          fromTxPowerDbm: ping.txPowerDbm,
          fromRole: ping.role,
          procMs: procMs,
          pongPacketId: pongId,
          error: error,
        );

    final hop = _hop;
    // Replayed from the node's buffer after a Bluetooth gap: the walker
    // gave up on it long ago, so answering would only use airtime.
    final why =
        packet.isStale(at) ? 'heard while away' : _whyNot(starting: false);
    if (why != null || hop == null) {
      _add(row(error: why ?? 'no node'));
      return;
    }
    final pos = _basePos;
    final txPower = _radio.radioSettings?.txPowerDbm;
    final role = hop.deviceRole;
    // The processing time runs to handing the pong over.
    final procMs = _now().difference(at).inMilliseconds;
    final frame = HopPong(
      runId: ping.runId,
      seq: ping.seq,
      hops: hops,
      snrDb: packet.snr,
      rssiDbm: packet.rssi,
      relayByte: relay,
      baseTxPowerDbm: txPower,
      baseRole: role,
      baseRxMsOfDay: msOfUtcDay(at),
      baseProcMs: procMs,
      baseLat: pos?.latitude,
      baseLon: pos?.longitude,
      baseSource: pos?.source,
      baseAccuracyM: pos?.accuracyM?.round(),
    ).encode();
    try {
      final id = await hop.sendHopFrame(
        packet.from,
        frame,
        hopLimit: pongHopLimitFor(packet, configured: hop.configuredHopLimit),
        channel: packet.channelIndex,
      );
      _add(row(procMs: procMs, pongId: id));
    } catch (e) {
      print('BaseLogger: pong not sent: $e');
      _add(row(procMs: procMs, error: 'not sent'));
    }
  }

  void _onFailure(HopSendFailure f) {
    for (var i = _heard.length - 1; i >= 0; i--) {
      if (_heard[i].pongPacketId == f.packetId) {
        _heard[i] = _heard[i].withError(f.reason);
        unawaited(_recorder?.probeRefused(f.packetId, f.reason));
        notifyListeners();
        return;
      }
    }
  }

  void _add(LoggedPing r) {
    _heard.add(r);
    if (_heard.length > maxRows) _heard.removeRange(0, _heard.length - maxRows);
    _recorder?.probe(r.toProbeRow());
    notifyListeners();
  }

  /// The app is going away: write what is queued (the run resumes).
  Future<void> suspend() async => _recorder?.flush();

  @override
  void dispose() {
    _packetSub?.cancel();
    _stateSub?.cancel();
    _failSub?.cancel();
    _countersSub?.cancel();
    _statsSub?.cancel();
    _recorder?.dispose();
    super.dispose();
  }
}
