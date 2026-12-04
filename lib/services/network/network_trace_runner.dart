// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/database/app_database.dart' show Session;
import '../../data/database/network_queries.dart';
import '../../data/radio/mesh_radio.dart';
import '../../data/radio/nearby_trace.dart';
import '../../data/radio/repeater_discovery.dart';
import '../../data/radio/switchable_radio.dart' show radioAs;
import '../../demo/demo_mode.dart';
import '../../ui/protocol_text.dart' show presetForId;
import '../diag_log.dart';
import '../trace_route_now.dart';
import 'network_probe_planner.dart';
import 'network_types.dart';
import 'repeater_discovery_planner.dart';

/// Why nearby nodes are not being asked for the session recording.
enum NetworkTraceBlock {
  /// No network session records.
  noSession,

  /// The setting for this node's protocol is off ("Ask nearby nodes when
  /// it goes quiet" on Meshtastic, "Ask nearby repeaters when it goes
  /// quiet" on MeshCore).
  off,

  /// A MeshCore node that can't send a discovery request (no trace route
  /// to a stranger on MeshCore either).
  meshCore,

  /// A Meshtastic node that can't send the zero-hop broadcast trace route.
  noNearbyTrace,

  /// Demo mode never transmits.
  demo,
}

/// A Survey's "who's near me?" for the session recording: when no node has
/// been heard directly for a while, one request that only nodes in direct
/// range hear and answer ([RepeaterDiscoveryPlanner] decides when).
/// - Meshtastic: a trace route to the broadcast address with hop limit 0
///   ([NearbyTrace], 2026-11-29; replaced the automatic trace route to the
///   strongest node, docs/design/network-mode.md "Asking nearby nodes"):
///   every node that hears it answers. Same quiet window, 5 min gap and
///   6 an hour as the traces it replaced.
/// - MeshCore: zero-hop node discovery ([RepeaterDiscovery],
///   docs/design/meshcore.md §11): repeaters in range answer.
/// The answers come in as direct packets from the answering nodes (type
/// `discover`, how they heard us in `uplink_snr`) and are recorded by
/// [PacketProcessor] like any other; nothing is stored here.
///
/// Only Network sessions, never in demo mode; started and stopped by
/// SessionManager (main node) and SecondNode. "Trace route now" (Base
/// Mode) is separate and unchanged.
class NetworkTraceRunner extends ChangeNotifier {
  /// "Ask nearby nodes when it goes quiet" (Meshtastic, on by default; was
  /// "Trace routes when it goes quiet" until 2026-11-29, same key).
  static const prefEnabled = 'network_auto_trace';

  /// "Ask nearby repeaters when it goes quiet" (MeshCore, on by default,
  /// Andy 2026-11-29).
  static const prefDiscovery = 'network_repeater_discovery';

  /// When this protocol's requests went out in the last hour (epoch ms),
  /// so a restart mid-drive keeps the gap and the hourly cap.
  static String prefSentTimes(RadioProtocol protocol) =>
      'network_ask_sent_${protocol.name}';

  /// How often the planner is asked.
  static const discoveryTick = Duration(seconds: 5);

  /// The setting for [protocol]'s automatic sending.
  static bool enabledFor(SharedPreferences prefs, RadioProtocol protocol) =>
      prefs.getBool(
          protocol == RadioProtocol.meshcore ? prefDiscovery : prefEnabled) ??
      true;

  /// The user's quiet window in seconds; unset = automatic (from the range
  /// setting). Meshtastic only.
  static const prefQuietSec = 'network_quiet_window_sec';

  final MeshRadio _radio;
  final SharedPreferences _prefs;
  final Stream<NetReception> _receptions;
  final ({double lat, double lon, double? alt, double? accuracy})? Function()
      _position;
  final DateTime Function() _now;
  final Set<int> Function() _own;

  NetworkTraceRunner({
    required MeshRadio radio,
    required SharedPreferences prefs,
    required Stream<NetReception> receptions,
    ({double lat, double lon, double? alt, double? accuracy})? Function()?
        position,
    DateTime Function()? clock,
    Set<int> Function()? own,
  })  : _radio = radio,
        _prefs = prefs,
        _receptions = receptions,
        _position = position ?? (() => null),
        _now = clock ?? DateTime.now,
        _own = own ?? (() => const {});

  Session? _session;
  StreamSubscription<NetReception>? _recSub;
  NetworkTraceBlock? _blocked = NetworkTraceBlock.noSession;

  /// The session requests are for (null when none records).
  Session? get session => _session;

  /// Whether requests run now.
  bool get running => _discoveryTimer != null;

  /// This node asks repeaters (MeshCore) rather than nearby Meshtastic
  /// nodes.
  bool get asksRepeaters => _radio.protocol == RadioProtocol.meshcore;

  RepeaterDiscoveryPlanner? _discovery;
  Timer? _discoveryTimer;
  DiscoveryDecision? _discoveryDecision;
  bool _asking = false;

  /// Requests sent in the last hour.
  int get requestsInLastHour => _discovery?.sentInLastHour(_now()) ?? 0;

  /// The same (the bench and older callers read this name).
  int get tracesInLastHour => requestsInLastHour;

  /// The hourly cap of this node's protocol.
  int get maxPerHour => asksRepeaters
      ? RepeaterDiscoveryPlanner.maxPerHour
      : NetworkProbePlanner.maxTracesPerHour;

  /// Why they don't (null while running).
  NetworkTraceBlock? get blocked => _blocked;

  bool get enabled => enabledFor(_prefs, _radio.protocol);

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

  /// One sentence on what the planner does now.
  String get decisionText {
    switch (_blocked) {
      case NetworkTraceBlock.off:
        return asksRepeaters
            ? 'Asking nearby repeaters is off.'
            : 'Asking nearby nodes is off.';
      case NetworkTraceBlock.meshCore:
        return 'This node can\'t ask repeaters to answer.';
      case NetworkTraceBlock.noNearbyTrace:
        return 'This node can\'t ask nearby nodes to answer.';
      case NetworkTraceBlock.demo:
        return 'Demo mode sends nothing.';
      case NetworkTraceBlock.noSession:
        return 'No drive is recording.';
      case null:
        break;
    }
    return switch (_discoveryDecision) {
      DiscoveryWait(:final text) => text,
      DiscoverNow() =>
        asksRepeaters ? 'Asking nearby repeaters…' : 'Asking nearby nodes…',
      null => 'Starting…',
    };
  }

  RadioPreset? _presetOf(Session s) =>
      (s.loraPreset.isEmpty ? null : presetForId(s.loraPreset)) ??
      _radio.currentPreset;

  /// Start for [session] when it may: a Network session, not in demo mode,
  /// with the setting on and a node that can ask. Otherwise [blocked] says
  /// why.
  Future<void> start(Session session) async {
    await stop(notify: false);
    _session = session;
    if (!session.isNetwork) {
      _session = null;
      _blocked = NetworkTraceBlock.noSession;
    } else if (DemoMode.enabled) {
      _blocked = NetworkTraceBlock.demo;
    } else if (session.protocol == RadioProtocol.meshcore.name) {
      if (radioAs<RepeaterDiscovery>(_radio) == null) {
        _blocked = NetworkTraceBlock.meshCore;
      } else if (!enabledFor(_prefs, RadioProtocol.meshcore)) {
        _blocked = NetworkTraceBlock.off;
      } else {
        _blocked = null;
        _startDiscovery(session, RadioProtocol.meshcore);
      }
    } else if (!enabledFor(_prefs, RadioProtocol.meshtastic)) {
      _blocked = NetworkTraceBlock.off;
    } else if (radioAs<NearbyTrace>(_radio) == null) {
      _blocked = NetworkTraceBlock.noNearbyTrace;
    } else {
      _blocked = null;
      _startDiscovery(session, RadioProtocol.meshtastic);
    }
    if (!_disposed) notifyListeners();
  }

  RadioProtocol? _askingProtocol;

  void _startDiscovery(Session session, RadioProtocol protocol) {
    final own = {..._own(), if (_radio.myNodeId != null) _radio.myNodeId!};
    final now = _now();
    final planner = protocol == RadioProtocol.meshcore
        ? RepeaterDiscoveryPlanner(startedAt: now, own: own)
        : RepeaterDiscoveryPlanner.meshtastic(
            startedAt: now,
            own: own,
            preset: _presetOf(session),
            quietWindowOverride: quietOverride,
          );
    // Requests of the last hour (app restart, setting changed) keep the
    // gap and the hourly cap.
    for (final ms in _prefs.getStringList(prefSentTimes(protocol)) ?? []) {
      final at = DateTime.fromMillisecondsSinceEpoch(int.tryParse(ms) ?? 0);
      final age = now.difference(at);
      if (!age.isNegative && age < const Duration(hours: 1)) {
        planner.onSentEarlier(at);
      }
    }
    _discovery = planner;
    _askingProtocol = protocol;
    _recSub = _receptions.listen((r) {
      if (r.sessionId == session.id) planner.onReception(r);
    });
    _discoveryTimer = Timer.periodic(discoveryTick, (_) => _tickDiscovery());
    DiagLog.instance.log(
        'discover',
        'on for #${session.id} (${protocol.name}, quiet '
            '${planner.quiet.inSeconds}s, '
            '${planner.sentInLastHour(now)} sent this hour)');
  }

  /// The radio's channel use, when it reported it recently enough to go by.
  double? _channelUtil(DateTime now) {
    final stats = _radio.lastChannelStats;
    if (stats == null) return null;
    final age = now.difference(stats.measuredAt);
    if (age > NetworkProbePlanner.channelStatsMaxAge) return null;
    return stats.channelUtilizationPercent;
  }

  Future<bool> _send(RadioProtocol protocol) async {
    if (protocol == RadioProtocol.meshcore) {
      final r = radioAs<RepeaterDiscovery>(_radio);
      return r != null && await r.discoverRepeaters();
    }
    final r = radioAs<NearbyTrace>(_radio);
    return r != null && await r.traceNearbyNodes();
  }

  Future<void> _tickDiscovery() async {
    final planner = _discovery;
    final protocol = _askingProtocol;
    if (planner == null || protocol == null || _asking) return;
    final here = _position();
    final now = _now();
    final d = planner.decide(
      now: now,
      lat: here?.lat,
      lon: here?.lon,
      channelUtilPercent: _channelUtil(now),
    );
    final changed = !_sameDecision(d, _discoveryDecision);
    _discoveryDecision = d;
    if (d is DiscoverNow && here != null) {
      _asking = true;
      try {
        bool sent;
        try {
          sent = await _send(protocol);
        } catch (e) {
          sent = false;
          DiagLog.instance.log('discover', 'send failed: $e');
        }
        // Counted even when refused, so a radio that says no isn't asked
        // every 5 s.
        planner.onSent(now, here.lat, here.lon);
        unawaited(_prefs.setStringList(prefSentTimes(protocol), [
          for (final t in planner.sentTimes(now)) '${t.millisecondsSinceEpoch}'
        ]));
        DiagLog.instance.log(
            'discover',
            '${protocol.name} ${sent ? 'asked' : 'not sent'}; '
                '${planner.sentInLastHour(now)} this hour');
      } finally {
        _asking = false;
      }
      if (!_disposed) notifyListeners();
      return;
    }
    if (changed && !_disposed) notifyListeners();
  }

  /// Run one planner tick now (tests).
  @visibleForTesting
  Future<void> tick() => _tickDiscovery();

  static bool _sameDecision(DiscoveryDecision a, DiscoveryDecision? b) =>
      switch ((a, b)) {
        (DiscoveryWait(text: final x), DiscoveryWait(text: final y)) => x == y,
        (DiscoverNow(), DiscoverNow()) => true,
        _ => false,
      };

  /// Stop (session end, or the setting turned off).
  Future<void> stop({bool notify = true}) async {
    // Nothing to stop (every Base session): no awaits, no rebuilds.
    if (_discoveryTimer == null && _session == null) return;
    _discoveryTimer?.cancel();
    _discoveryTimer = null;
    _discovery = null;
    _discoveryDecision = null;
    _askingProtocol = null;
    await _recSub?.cancel();
    _recSub = null;
    _session = null;
    _blocked = NetworkTraceBlock.noSession;
    if (notify && !_disposed) notifyListeners();
  }

  /// The automatic sending of this node's protocol on or off, now and for
  /// later drives.
  Future<void> setEnabled(bool on) => setEnabledFor(_radio.protocol, on);

  /// The setting of [protocol] (this node's or the other mesh's, from the
  /// start form before a second node records); restarts only when it is
  /// this node's.
  Future<void> setEnabledFor(RadioProtocol protocol, bool on) async {
    await _prefs.setBool(
        protocol == RadioProtocol.meshcore ? prefDiscovery : prefEnabled, on);
    if (protocol == _radio.protocol) {
      await _restart();
    } else if (!_disposed) {
      notifyListeners();
    }
  }

  /// "3 of 6 this hour" (Meshtastic) or "3 of 30 this hour" (MeshCore).
  String get hourCountText => '$requestsInLastHour of $maxPerHour this hour';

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
      'MAX_RETRANSMIT' =>
        'No answer from $target (your node sent the trace route 3 times).',
      _ => traceFailureText(reason),
    };
