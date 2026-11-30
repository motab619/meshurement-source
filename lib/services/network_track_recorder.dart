// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../data/database/app_database.dart';
import '../data/database/network_queries.dart';
import '../data/radio/mesh_radio.dart';

/// While a Network Mode session records: writes the phone's GPS track
/// (`track_points`, thinned) and the spans when the phone's Bluetooth link
/// to its node was down (`session_link_gaps`). Started and stopped by
/// SessionManager; Base sessions don't use it.
class NetworkTrackRecorder {
  /// A fix is kept when the phone moved at least this far from the last
  /// kept one...
  static const minMoveM = 10.0;

  /// ...or this long passed since it, whichever comes first.
  static const maxGap = Duration(seconds: 15);

  final AppDatabase _db;
  final Stream<Position> _positions;
  final MeshRadio _radio;
  final DateTime Function() _now;

  NetworkTrackRecorder({
    required AppDatabase db,
    required Stream<Position> positions,
    required MeshRadio radio,
    DateTime Function()? clock,
  })  : _db = db,
        _positions = positions,
        _radio = radio,
        _now = clock ?? DateTime.now;

  int? _sessionId;
  StreamSubscription<Position>? _posSub;
  StreamSubscription<RadioConnectionState>? _linkSub;
  Position? _lastKept;
  DateTime? _lastKeptAt;
  Future<void> _writes = Future.value();

  int? get sessionId => _sessionId;
  bool get active => _sessionId != null;

  /// Start recording for [sessionId]. A gap left open by an app that
  /// stopped mid-session is closed now first (what happened meanwhile is
  /// unknown), then one opens if the link is down.
  Future<void> start(int sessionId) async {
    await stop();
    _sessionId = sessionId;
    await _db.closeLinkGaps(sessionId, _now());
    if (!_radio.isReady) await _db.openLinkGap(sessionId, _now());
    _posSub = _positions.listen(_onPosition);
    _linkSub = _radio.connectionState.listen(_onLink);
  }

  /// Stop, closing an open link gap at the session's end.
  Future<void> stop() async {
    final id = _sessionId;
    // Not recording (every Base session): nothing to wait for.
    if (id == null) return;
    _sessionId = null;
    await _posSub?.cancel();
    await _linkSub?.cancel();
    _posSub = null;
    _linkSub = null;
    _lastKept = null;
    _lastKeptAt = null;
    await _writes;
    await _db.closeLinkGaps(id, _now());
  }

  void _onPosition(Position p) {
    final id = _sessionId;
    if (id == null) return;
    final at = _now();
    final last = _lastKept;
    if (last != null) {
      final moved = const Distance().as(
          LengthUnit.Meter,
          LatLng(last.latitude, last.longitude),
          LatLng(p.latitude, p.longitude));
      if (moved < minMoveM && at.difference(_lastKeptAt!) < maxGap) return;
    }
    _lastKept = p;
    _lastKeptAt = at;
    _queue(() => _db.insertTrackPoint(
        sessionId: id,
        at: at,
        lat: p.latitude,
        lon: p.longitude,
        accuracyM: p.accuracy > 0 ? p.accuracy : null));
  }

  void _onLink(RadioConnectionState s) {
    final id = _sessionId;
    if (id == null) return;
    final at = _now();
    _queue(() => s == RadioConnectionState.ready
        ? _db.closeLinkGaps(id, at)
        : _db.openLinkGap(id, at));
  }

  /// Writes in order, a failure logged and not stopping the next.
  void _queue(Future<void> Function() write) {
    _writes = _writes.then((_) => write()).catchError((Object e) {
      print('NetworkTrackRecorder: not saved: $e');
    });
  }

  Future<void> dispose() => stop();
}
