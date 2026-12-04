// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';

import '../data/database/app_database.dart';
import '../data/radio/mesh_radio.dart';
import '../utils/constants.dart';
import 'radio_roles.dart';

/// Runs a Meshtastic trace route to the base ([MeshRadio] has none; the
/// app passes `MeshtasticRadio.traceroute`).
typedef TraceRouteCall = Future<TracerouteResult> Function(int target,
    {int? hopLimit});

/// One "Trace route now" and what it found.
class TraceRouteRun {
  final DateTime at;
  final TracerouteResult result;

  /// "You → Solar (6 dB) → Base (−2 dB)" and the way back ("Base → You
  /// (−1 dB)"; null when the answer carried none).
  final String? routeOut, routeBack;

  const TraceRouteRun(this.at, this.result, this.routeOut, this.routeBack);

  /// One line for the screen.
  String get text {
    if (!result.ok) return traceFailureText(result.failureReason);
    return [
      routeOut,
      if (routeBack != null) routeBack,
    ].join('\n');
  }
}

/// What a failed trace route says, in words.
String traceFailureText(String? reason) => switch (reason) {
      'TIMEOUT' => 'No answer from the base (trace route timed out).',
      'MAX_RETRANSMIT' =>
        'No answer from the base (your node sent the trace route 3 times).',
      'RATE_LIMITED' => 'Your node takes one trace route every 30 s.',
      'REFUSED' => 'Your node didn\'t send the trace route.',
      'LINK_LOST' => 'The Bluetooth link to your node dropped.',
      'NOT_READY' => 'Your node isn\'t connected.',
      'SEND_FAILED' => 'Your node didn\'t send the trace route.',
      'DEMO_RADIO' => 'Not in demo mode.',
      'UNREADABLE' => 'The answer couldn\'t be read.',
      'BAD_TARGET' => 'No base node to trace to.',
      null => 'Trace route failed.',
      _ => 'Trace route failed ($reason).',
    };

/// Whole dB with a real minus sign, for route lines: "6 dB", "−2 dB".
String _db(double v) {
  final r = v.round();
  return r < 0 ? '−${-r} dB' : '$r dB';
}

/// "You → Solar (6 dB) → Base (−2 dB)": the out path of [r] with the SNR
/// each receiver heard (the field-data spec's route text). [nameOf] names a node; an unrecorded hop is "?".
String traceRouteOutLine(TracerouteResult r, String Function(int) nameOf) =>
    _routeLine(
        ['You', for (final n in r.route) n == null ? '?' : nameOf(n),
          nameOf(r.target)],
        r.snrTowards);

/// "Base → Solar (3 dB) → You (−1 dB)": the way back, or null when the
/// answer carried none (firmware older than 2.3).
String? traceRouteBackLine(TracerouteResult r, String Function(int) nameOf) {
  if (!r.hasBack) return null;
  return _routeLine([
    nameOf(r.target),
    for (final n in r.routeBack) n == null ? '?' : nameOf(n),
    'You',
  ], r.snrBack);
}

String _routeLine(List<String> names, List<double?> snrs) => [
      for (var i = 0; i < names.length; i++)
        i == 0 || i - 1 >= snrs.length || snrs[i - 1] == null
            ? names[i]
            : '${names[i]} (${_db(snrs[i - 1]!)})',
    ].join(' → ');

/// Per-link SNRs as stored and exported: `;`-separated dB, `?` unknown
/// ("6.25;-2"); null for an empty list.
String? snrHopsText(List<double?> snrs) {
  if (snrs.isEmpty) return null;
  String one(double? v) {
    if (v == null) return '?';
    return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  }

  return snrs.map(one).join(';');
}

/// The trace route's hop limit for a test mesh with [relays] relays: one
/// hop per relay, at most [RadioRoles.maxRelayHops], at least 1.
int traceHopLimit(int relays) =>
    relays.clamp(1, RadioRoles.maxRelayHops).toInt();

/// "Trace route now" on the Live map (test mesh requirements §5): one
/// Meshtastic trace route from the mobile to the session's base, shown as
/// text and saved as a `traceroute` row. One at a time, at most one every
/// [minGap]; never on the public channel (Base Mode).
class TraceRouteNow extends ChangeNotifier {
  final AppDatabase _db;
  final MeshRadio _radio;
  final RadioRoles _roles;
  final TraceRouteCall _trace;
  final ({double lat, double lon, double? alt, double? accuracy})? Function()
      _position;
  final DateTime Function() _now;

  /// At most one trace route this often (each relay repeats it both ways).
  static const minGap = Duration(seconds: 30);

  TraceRouteNow({
    required AppDatabase db,
    required MeshRadio radio,
    required RadioRoles roles,
    required TraceRouteCall trace,
    ({double lat, double lon, double? alt, double? accuracy})? Function()?
        position,
    DateTime Function()? clock,
  })  : _db = db,
        _radio = radio,
        _roles = roles,
        _trace = trace,
        _position = position ?? (() => null),
        _now = clock ?? DateTime.now;

  bool _running = false;
  bool get running => _running;
  DateTime? _startedAt;

  /// The last trace route's outcome (this app run).
  TraceRouteRun? last;

  /// Why a trace route can't start now for [session], or null when it can.
  String? blocker(Session? session) {
    if (session == null || !session.isActive) {
      return 'Start a session first.';
    }
    if (session.protocol != RadioProtocol.meshtastic.name) {
      return 'Trace routes are for Meshtastic nodes.';
    }
    if (!_radio.isReady) return 'Connect to your node first.';
    if (_radio.onPublicChannel) {
      return 'Your node is on the public channel. Run Node Setup to put it '
          'on the test channel first.';
    }
    if (_running) return 'A trace route is running.';
    final wait = secondsToWait;
    if (wait > 0) return 'One trace route every 30 s: wait $wait s.';
    return null;
  }

  /// Seconds before the next trace route may start (0 = now).
  int get secondsToWait {
    final at = _startedAt;
    if (at == null) return 0;
    final left = minGap - _now().difference(at);
    return left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  }

  /// Trace the route to [session]'s base and save it; null when it could
  /// not start ([blocker] says why) or the session has no base.
  Future<TraceRouteRun?> run(Session session) async {
    if (blocker(session) != null) return null;
    final target = await _db.baseMeshNodeIdForSession(session);
    final baseRow = await _db.baseNodeIdForSession(session);
    if (target == null || baseRow == null) return null;
    if (blocker(session) != null) return null; // raced another tap
    _running = true;
    final at = _now();
    _startedAt = at;
    notifyListeners();
    try {
      final relays = _roles.relays;
      final result =
          await _trace(target, hopLimit: traceHopLimit(relays.length));
      final names = _namer(target, relays);
      final out = result.ok ? traceRouteOutLine(result, names) : null;
      final back = result.ok ? traceRouteBackLine(result, names) : null;
      final here = _position();
      await _db.insertPacketEvent(PacketEventsCompanion.insert(
        sessionId: session.id,
        timestamp: at,
        direction: PacketDirection.rx,
        sourceNodeId: baseRow,
        packetType: PacketType.traceroute,
        sourceKind: const Value(SourceKind.traceroute),
        fromNodeNum: Value(target),
        toNodeNum: Value(_radio.myNodeId),
        hopCount: Value(result.ok ? result.hopsBack : 0),
        uplinkHopCount: Value(result.ok ? result.hopsTowards : null),
        routeOut: Value(out),
        routeBack: Value(back),
        snrOutHops: Value(snrHopsText(result.snrTowards)),
        snrBackHops: Value(snrHopsText(result.snrBack)),
        traceError: Value(result.failureReason),
        rxLat: Value(here?.lat),
        rxLon: Value(here?.lon),
        rxAlt: Value(here?.alt),
        gpsAccuracy: Value(here?.accuracy),
      ));
      return last = TraceRouteRun(at, result, out, back);
    } finally {
      _running = false;
      notifyListeners();
    }
  }

  /// Names for route lines: the base, the relays by their names, any other
  /// node by its radio name, else its node id.
  String Function(int) _namer(int target, List<RelayNode> relays) {
    final byNum = {for (final r in relays) r.nodeNum: r.name};
    return (n) {
      if (n == target) return 'Base';
      if (byNum[n] case final name? when name.isNotEmpty) return name;
      final node = _radio.nodes[n];
      if (node != null && node.longName.isNotEmpty) return node.longName;
      if (node != null && node.shortName.isNotEmpty) return node.shortName;
      return '!${(n & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0')}';
    };
  }
}
