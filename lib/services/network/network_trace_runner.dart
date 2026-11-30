// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/database/app_database.dart';
import '../../data/database/network_queries.dart';
import '../../data/radio/mesh_radio.dart';
import '../../demo/demo_mode.dart';
import '../../ui/protocol_text.dart' show presetForId;
import '../../utils/constants.dart';
import '../diag_log.dart';
import '../trace_route_now.dart';
import 'network_paintable.dart';
import 'network_probe_planner.dart';
import 'network_probe_service.dart';
import 'network_types.dart';

/// Why automatic trace routes are not running for the session recording.
enum NetworkTraceBlock {
  /// No network session records.
  noSession,

  /// "Trace routes when it goes quiet" is off.
  off,

  /// The session is on a MeshCore node (no trace route to a stranger).
  meshCore,

  /// Demo mode never transmits.
  demo,
}

/// Network Mode's automatic trace routes (`docs/design/network-mode.md`
/// Phase 3, §4 Q1) for the session recording: runs [NetworkProbeService]
/// with the session's range setting, fed with what [PacketProcessor] stores,
/// and saves each answer as a `traceroute` row the way "Trace route now"
/// does (`route_out`/`route_back`, `snr_*_hops`; how well a directly-heard
/// target heard us in `uplink_snr`). Path nodes are logged, never painted.
///
/// Only Network sessions on a Meshtastic node, never in demo mode; started
/// and stopped by SessionManager.
class NetworkTraceRunner extends ChangeNotifier {
  /// "Trace routes when it goes quiet" (on by default).
  static const prefEnabled = 'network_auto_trace';

  /// The user's quiet window in seconds; unset = automatic (from the range
  /// setting).
  static const prefQuietSec = 'network_quiet_window_sec';

  final AppDatabase _db;
  final MeshRadio _radio;
  final SharedPreferences _prefs;
  final Stream<NetReception> _receptions;
  final NetworkTraceLink _link;
  final ({double lat, double lon, double? alt, double? accuracy})? Function()
      _position;
  final DateTime Function() _now;
  final Set<int> Function() _own;

  NetworkTraceRunner({
    required AppDatabase db,
    required MeshRadio radio,
    required SharedPreferences prefs,
    required Stream<NetReception> receptions,
    NetworkTraceLink? link,
    ({double lat, double lon, double? alt, double? accuracy})? Function()?
        position,
    DateTime Function()? clock,
    Set<int> Function()? own,
  })  : _db = db,
        _radio = radio,
        _prefs = prefs,
        _receptions = receptions,
        _link = link ?? RadioTraceLink(radio),
        _position = position ?? (() => null),
        _now = clock ?? DateTime.now,
        _own = own ?? (() => const {});

  Session? _session;
  NetworkProbeService? _service;
  StreamSubscription<NetReception>? _recSub;
  StreamSubscription<NetworkTraceOutcome>? _resSub;
  StreamSubscription<ProbeDecision>? _decSub;
  NetworkTraceBlock? _blocked = NetworkTraceBlock.noSession;
  Future<void> _writes = Future.value();

  /// The last trace's answer this run, and its route line(s).
  NetworkTraceOutcome? lastOutcome;
  String? lastText;

  /// The session automatic traces are for (null when none records).
  Session? get session => _session;

  /// Whether traces run now.
  bool get running => _service?.running ?? false;

  /// Why they don't (null while running).
  NetworkTraceBlock? get blocked => _blocked;

  /// The planner's latest decision.
  ProbeDecision? get decision => _service?.lastDecision;

  bool get enabled => _prefs.getBool(prefEnabled) ?? true;

  /// The user's quiet window; null = automatic.
  Duration? get quietOverride {
    final s = _prefs.getInt(prefQuietSec);
    return s == null ? null : Duration(seconds: s);
  }

  /// The quiet window in force for [preset] (the user's, or 60 s scaled
  /// by the preset's airtime; 30 s floor).
  Duration quietWindowFor(RadioPreset? preset) =>
      NetworkProbePlanner.quietWindowFor(preset, override: quietOverride);

  /// The automatic quiet window for [preset] (no override).
  static Duration automaticQuietWindow(RadioPreset? preset) =>
      NetworkProbePlanner.quietWindowFor(preset);

  /// Traces sent in the last hour (the cap is
  /// [NetworkProbePlanner.maxTracesPerHour]).
  int get tracesInLastHour => _service?.planner.tracesInLastHour(_now()) ?? 0;

  /// One sentence on what the planner does now.
  String get decisionText {
    switch (_blocked) {
      case NetworkTraceBlock.off:
        return 'Automatic trace routes are off.';
      case NetworkTraceBlock.meshCore:
        return 'Automatic trace routes are for Meshtastic nodes.';
      case NetworkTraceBlock.demo:
        return 'Demo mode sends nothing.';
      case NetworkTraceBlock.noSession:
        return 'No drive is recording.';
      case null:
        break;
    }
    return switch (decision) {
      ProbeWait(:final text) => text,
      ProbeTrace(:final target) => 'Tracing ${_name(target.node)}…',
      null => 'Starting…',
    };
  }

  RadioPreset? _presetOf(Session s) =>
      (s.loraPreset.isEmpty ? null : presetForId(s.loraPreset)) ??
      _radio.currentPreset;

  /// Start for [session] when it may: a Network session on Meshtastic,
  /// not in demo mode, with the setting on. Otherwise [blocked] says why.
  Future<void> start(Session session) async {
    await stop(notify: false);
    _session = session;
    if (!session.isNetwork) {
      _session = null;
      _blocked = NetworkTraceBlock.noSession;
    } else if (DemoMode.enabled) {
      _blocked = NetworkTraceBlock.demo;
    } else if (session.protocol != RadioProtocol.meshtastic.name) {
      _blocked = NetworkTraceBlock.meshCore;
    } else if (!enabled) {
      _blocked = NetworkTraceBlock.off;
    } else {
      _blocked = null;
      await _startService(session);
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _startService(Session session) async {
    final own = {..._own(), if (_radio.myNodeId != null) _radio.myNodeId!};
    final now = _now();
    // The map's earlier direct nodes resolve relays from the start.
    final events = await _db.networkEventsForMap(session.coverageMapId);
    final receptions = [
      for (final e in events) NetReception.fromEvent(e),
    ].nonNulls.toList();
    final paintable = LiveNetworkPaintable(
        seedDirect: directlyHeardNodes([
          for (final r in receptions)
            if (r.sessionId != session.id) r
        ], exclude: own),
        exclude: own);
    final planner = NetworkProbePlanner(
      startedAt: now,
      preset: _presetOf(session),
      quietWindowOverride: quietOverride,
      ownNodeNum: _radio.myNodeId,
    );
    final service = NetworkProbeService(
        planner: planner, link: _link, paintable: paintable, now: _now);
    // Resumed (app restart, setting changed): the last hour's traces count
    // towards the cap and cooldowns, and the last 5 min of this drive are
    // what was heard recently.
    for (final t in await _db.networkTraceRows(session.id)) {
      if (now.difference(t.timestamp) >= const Duration(hours: 1)) continue;
      final target = t.fromNodeNum;
      if (target == null) continue;
      planner.onTraceSent(target, t.timestamp);
      planner.onTraceFinished();
    }
    for (final r in receptions) {
      if (r.sessionId != session.id) continue;
      if (now.difference(r.time) > NetworkProbePlanner.heardWithin) continue;
      service.onReception(r);
    }
    if (_session?.id != session.id || _blocked != null) return;
    _service = service;
    _decSub = service.decisions.listen((_) {
      if (!_disposed) notifyListeners();
    });
    _resSub = service.results.listen((o) => _store(session, o));
    _recSub = _receptions.listen((r) {
      if (r.sessionId == session.id) service.onReception(r);
    });
    service.start();
    DiagLog.instance.log(
        'network',
        'auto trace on: quiet ${planner.quietWindow.inSeconds}s, '
            '${paintable.directNodes.length} direct node(s) from earlier drives');
  }

  /// Stop (session end, or the setting turned off).
  Future<void> stop({bool notify = true}) async {
    // Nothing to stop (every Base session): no awaits, no rebuilds.
    if (_service == null && _session == null) return;
    final service = _service;
    _service = null;
    await _recSub?.cancel();
    await _resSub?.cancel();
    await _decSub?.cancel();
    _recSub = _resSub = null;
    _decSub = null;
    if (service != null) await service.dispose();
    await _writes;
    _session = null;
    _blocked = NetworkTraceBlock.noSession;
    lastOutcome = null;
    lastText = null;
    if (notify && !_disposed) notifyListeners();
  }

  /// "Trace routes when it goes quiet" on or off, now and for later drives.
  Future<void> setEnabled(bool on) async {
    await _prefs.setBool(prefEnabled, on);
    await _restart();
  }

  /// The quiet window ([prefQuietSec]); null = automatic.
  Future<void> setQuietWindow(Duration? window) async {
    if (window == null) {
      await _prefs.remove(prefQuietSec);
    } else {
      await _prefs.setInt(prefQuietSec, window.inSeconds);
    }
    await _restart();
  }

  Future<void> _restart() async {
    final s = _session;
    if (s == null) {
      if (!_disposed) notifyListeners();
      return;
    }
    await start(s);
  }

  String _name(int n) {
    final node = _radio.nodes[n];
    if (node != null && node.longName.isNotEmpty) return node.longName;
    if (node != null && node.shortName.isNotEmpty) return node.shortName;
    return '!${(n & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0')}';
  }

  void _store(Session session, NetworkTraceOutcome o) {
    final r = o.result;
    final out = r.ok ? traceRouteOutLine(r, _name) : null;
    final back = r.ok ? traceRouteBackLine(r, _name) : null;
    lastOutcome = o;
    lastText = r.ok
        ? [out, if (back != null) back].join('\n')
        : networkTraceFailureText(r.failureReason, _name(o.target.node));
    String hex(int? n) => n == null ? '?' : '!${n.toRadixString(16)}';
    DiagLog.instance.log(
        'network',
        'auto trace ${hex(o.target.node)} (${o.target.kind.name}) '
            '${r.ok ? 'ok' : r.failureReason} path '
            '[${o.pathNodes.map(hex).join(' ')}]'
            '${o.targetHeardUsSnr == null ? '' : ' heard us ${o.targetHeardUsSnr} dB'}');
    final here = _position();
    _writes = _writes.then((_) async {
      final nodeRow = await _db.getNodeByMeshId(r.target) ??
          await _db
              .upsertNode(nodeId: r.target)
              .then((_) => _db.getNodeByMeshId(r.target));
      await _db.insertPacketEvent(PacketEventsCompanion.insert(
        sessionId: session.id,
        timestamp: o.sentAt,
        direction: PacketDirection.rx,
        sourceNodeId: nodeRow!.id,
        packetType: PacketType.traceroute,
        sourceKind: const Value(SourceKind.traceroute),
        fromNodeNum: Value(r.target),
        toNodeNum: Value(_radio.myNodeId),
        hopCount: Value(r.ok ? r.hopsBack : 0),
        uplinkHopCount: Value(r.ok ? r.hopsTowards : null),
        uplinkSnr: Value(o.targetHeardUsSnr),
        routeOut: Value(out),
        routeBack: Value(back),
        snrOutHops: Value(snrHopsText(r.snrTowards)),
        snrBackHops: Value(snrHopsText(r.snrBack)),
        traceError: Value(r.failureReason),
        rxLat: Value(here?.lat),
        rxLon: Value(here?.lon),
        rxAlt: Value(here?.alt),
        gpsAccuracy: Value(here?.accuracy),
      ));
    }).catchError((Object e) {
      print('NetworkTraceRunner: trace not saved: $e');
    });
    if (!_disposed) notifyListeners();
  }

  /// Wait for the trace rows being written (tests).
  @visibleForTesting
  Future<void> get writesDone => _writes;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop(notify: false));
    super.dispose();
  }
}

/// What a failed automatic trace says, in words.
String networkTraceFailureText(String? reason, String target) =>
    switch (reason) {
      'TIMEOUT' => 'No answer from $target (trace route timed out).',
      _ => traceFailureText(reason),
    };
