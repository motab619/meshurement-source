// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:drift/drift.dart' show Value;

import '../data/database/app_database.dart';
import '../data/radio/mesh_radio.dart';
import '../utils/constants.dart';
import 'diag_log.dart';
import 'ping_path.dart' show resolveRelay;
import 'radio_roles.dart';

/// Keeps `session_relays` (schema v13) for the recording session: which
/// relays of the test mesh it started with, which of them were heard, and
/// where each stood (test mesh requirements §3, R2.4).
///
/// - A Meshtastic session starts with Node Setup's relays
///   ([RadioRoles.relays]) and their last known positions.
/// - A relay counts as heard when a packet comes from it, or when a packet
///   came through it (its node number ends in the packet's relay byte, and
///   no other relay's does).
/// - A relay with its own GPS places itself: a position report heard from
///   it updates the relay ([RelayPositionSource.nodeGps]); "I'm at this
///   relay" ([pinHere]) drops a pin from the phone's fix instead.
///
/// Watches the database for the active session, so SessionManager needs no
/// change; started once in `app.dart`.
class SessionRelayTracker {
  final AppDatabase _db;
  final MeshRadio _radio;
  final RadioRoles _roles;
  final DateTime Function() _now;

  SessionRelayTracker({
    required AppDatabase db,
    required MeshRadio radio,
    required RadioRoles roles,
    DateTime Function()? clock,
  })  : _db = db,
        _radio = radio,
        _roles = roles,
        _now = clock ?? DateTime.now;

  final List<StreamSubscription<dynamic>> _subs = [];

  /// The recording session, and its relays as recorded.
  int? _sessionId;
  List<SessionRelay> _relays = const [];

  /// Relays already marked heard this session (saves a write per packet).
  final Set<int> _heard = {};

  int? get sessionId => _sessionId;
  List<SessionRelay> get relays => _relays;

  bool get isRunning => _subs.isNotEmpty;

  void start() {
    if (isRunning) return;
    _subs
      ..add(_db.watchActiveSession().listen(_onSession))
      ..add(_radio.packets.listen(_onPacket));
  }

  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  /// Serialises the async handlers, so a packet never races the session's
  /// first write.
  Future<void> _queue = Future.value();
  Future<void> _run(Future<void> Function() job) {
    final next = _queue.then((_) => job()).catchError((Object e) {
      DiagLog.instance.log('relays', 'session relays not saved: $e');
    });
    _queue = next;
    return next;
  }

  /// Done with every write queued so far (tests).
  Future<void> get idle => _queue;

  void _onSession(Session? s) {
    if (s?.id == _sessionId) return;
    unawaited(_run(() => _begin(s)));
  }

  Future<void> _begin(Session? s) async {
    _sessionId = s?.id;
    _heard.clear();
    _relays = const [];
    if (s == null) return;
    // Relays are a Meshtastic test mesh (MeshCore repeaters are set up in
    // the MeshCore app; their paths show without a relay list).
    if (s.protocol == RadioProtocol.meshtastic.name) {
      final relays = _roles.relays;
      if (relays.isNotEmpty) {
        await _db.recordSessionRelays([
          for (final r in relays)
            SessionRelaysCompanion.insert(
              sessionId: s.id,
              nodeNum: r.nodeNum,
              name: Value(r.name.isNotEmpty ? r.name : r.label),
              lat: Value(r.lat),
              lon: Value(r.lon),
              positionSource: Value(r.positionSource?.dbValue),
              positionAt: Value(r.positionAt),
            ),
        ]);
      }
    }
    _relays = await _db.getSessionRelays(s.id);
    _heard.addAll([
      for (final r in _relays)
        if (r.firstHeardAt != null) r.nodeNum,
    ]);
  }

  void _onPacket(ReceivedPacket p) {
    if (_sessionId == null || _relays.isEmpty) return;
    final now = _now();
    if (p.isStale(now)) return; // replayed: not heard now
    SessionRelay? heard;
    for (final r in _relays) {
      if (r.nodeNum == p.from) heard = r;
    }
    if (heard == null && p.hopsKnown && p.hops > 0) {
      heard = resolveRelay(p.relayNode, _relays);
    }
    final from = heard;
    if (from != null && !_heard.contains(from.nodeNum)) {
      _heard.add(from.nodeNum);
      final sid = _sessionId!;
      unawaited(_run(() => _db.markSessionRelayHeard(sid, from.nodeNum, now)));
    }
    // A relay's own position report: it places itself.
    if (p.type == PacketType.position) {
      final relay = _roles.relayOfNode(p.from);
      final node = _radio.nodes[p.from];
      if (relay != null && node != null && node.hasPosition) {
        unawaited(_run(() => _place(relay.nodeNum, node.latitude!,
            node.longitude!, RelayPositionSource.nodeGps, now)));
      }
    }
  }

  /// "I'm at this relay": relay [nodeNum] stands at the phone's fix
  /// ([lat], [lon]).
  Future<void> pinHere(int nodeNum, double lat, double lon) =>
      _run(() => _place(nodeNum, lat, lon, RelayPositionSource.pin, _now()));

  Future<void> _place(int nodeNum, double lat, double lon,
      RelayPositionSource source, DateTime at) async {
    final relay = _roles.relayOfNode(nodeNum);
    if (relay != null &&
        relay.lat == lat &&
        relay.lon == lon &&
        relay.positionSource == source) {
      return; // the same report again
    }
    if (relay != null) {
      await _roles.setRelayPosition(nodeNum,
          lat: lat, lon: lon, source: source, at: at);
    }
    final sid = _sessionId;
    if (sid == null || !_relays.any((r) => r.nodeNum == nodeNum)) return;
    await _db.setSessionRelayPosition([sid], nodeNum,
        lat: lat, lon: lon, source: source.dbValue, at: at);
    _relays = await _db.getSessionRelays(sid);
  }
}
