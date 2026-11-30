// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import '../field_report/private_route.dart' show RoutePoint, reportRotation;
import 'network_coverage.dart';
import 'network_summary.dart';
import 'network_types.dart';

/// The shared card of a Network Mode drive (`docs/design/network-mode.md`
/// D6): both KPIs, unique nodes, hop mix, duration, the hardware and the
/// coverage route, with no node positions and no coordinates. Pure Dart;
/// the card widget draws it.

/// "Hide start and end": how much of each end of a drive's route is left
/// out of the image (D6, about 500 m).
const hideRouteEndsM = 500.0;

/// One stretch of the route in one state, as the card draws it: metres
/// from the first fix, turned by the map's fixed angle.
class CardRoutePiece {
  final RouteStepState state;
  final List<RoutePoint> points;
  const CardRoutePiece(this.state, this.points);
}

/// The coverage route made safe to post: no coordinates (metres from the
/// first fix), turned by a fixed angle so the shape can't be laid over a
/// street map, and, with [endsHidden], without the first and last
/// [hideRouteEndsM] of each drive (where it started and ended, usually
/// home). Only the image changes: the numbers on the card and everything
/// stored are the whole drive's.
class NetworkCardRoute {
  final List<CardRoutePiece> pieces;

  /// The ends were left out.
  final bool endsHidden;

  /// Drives too short to draw anything of once their ends are hidden.
  final int drivesHidden;

  const NetworkCardRoute({
    required this.pieces,
    required this.endsHidden,
    required this.drivesHidden,
  });

  static const empty =
      NetworkCardRoute(pieces: [], endsHidden: false, drivesHidden: 0);

  bool get isEmpty => pieces.isEmpty;

  Iterable<RoutePoint> get extent sync* {
    for (final p in pieces) {
      yield* p.points;
    }
  }

  /// [segments]: the covered-route segments of one drive or several
  /// ([RouteCoverage.segments]). [hideEndsM] 0 draws whole drives.
  /// [rotation] (radians) defaults to the fixed angle of the earliest
  /// drive, the same every time the map is shared.
  factory NetworkCardRoute.of(
    Iterable<RouteSegment> segments, {
    double hideEndsM = hideRouteEndsM,
    double? rotation,
  }) {
    final bySession = <int, List<RouteSegment>>{};
    for (final s in segments) {
      if (s.points.length < 2) continue;
      (bySession[s.sessionId] ??= []).add(s);
    }
    if (bySession.isEmpty) return empty;
    for (final list in bySession.values) {
      list.sort((a, b) => a.start.compareTo(b.start));
    }
    final sessions = bySession.keys.toList()
      ..sort((a, b) =>
          bySession[a]!.first.start.compareTo(bySession[b]!.first.start));
    final origin = bySession[sessions.first]!.first.points.first;
    final a = rotation ?? reportRotation(sessions.reduce(math.min));
    final c = math.cos(a), s = math.sin(a);
    final mPerLon = 111319.49 * math.cos(origin.lat * math.pi / 180);
    RoutePoint project(double lat, double lon) {
      final x = (lon - origin.lon) * mPerLon;
      final y = (lat - origin.lat) * 111132.92;
      return RoutePoint(x * c - y * s, x * s + y * c);
    }

    final pieces = <CardRoutePiece>[];
    var hidden = 0;
    for (final id in sessions) {
      final segs = bySession[id]!;
      var total = 0.0;
      for (final seg in segs) {
        total += _length(seg.points);
      }
      final from = hideEndsM, to = total - hideEndsM;
      if (hideEndsM > 0 && to <= from) {
        hidden++;
        continue;
      }
      var along = 0.0;
      for (final seg in segs) {
        var piece = <RoutePoint>[];
        void flush() {
          if (piece.length >= 2) pieces.add(CardRoutePiece(seg.state, piece));
          piece = [];
        }

        for (var i = 1; i < seg.points.length; i++) {
          final p = seg.points[i - 1], q = seg.points[i];
          final step = geoDistanceM(p.lat, p.lon, q.lat, q.lon);
          final d0 = along, d1 = along + step;
          along = d1;
          if (hideEndsM <= 0) {
            if (piece.isEmpty) piece.add(project(p.lat, p.lon));
            piece.add(project(q.lat, q.lon));
            continue;
          }
          final lo = math.max(d0, from), hi = math.min(d1, to);
          if (hi <= lo || step <= 0) {
            flush();
            continue;
          }
          RoutePoint atDistance(double d) {
            final t = (d - d0) / step;
            return project(
                p.lat + (q.lat - p.lat) * t, p.lon + (q.lon - p.lon) * t);
          }

          if (piece.isEmpty) piece.add(atDistance(lo));
          piece.add(atDistance(hi));
          if (hi < d1) flush();
        }
        flush();
      }
    }
    return NetworkCardRoute(
      pieces: pieces,
      endsHidden: hideEndsM > 0,
      drivesHidden: hidden,
    );
  }

  static double _length(List<({double lat, double lon})> points) {
    var m = 0.0;
    for (var i = 1; i < points.length; i++) {
      m += geoDistanceM(
          points[i - 1].lat, points[i - 1].lon, points[i].lat, points[i].lon);
    }
    return m;
  }
}

/// What the card shows besides the route.
class NetworkCardData {
  /// One drive's summary, or the map's ([drives] > 1).
  final NetworkSummary summary;
  final int drives;

  /// Nodes heard directly / only through a relay.
  final ({int direct, int viaRelay})? nodeCounts;

  /// Hardware profile names (the user's rig).
  final List<String> hardware;

  /// Range setting names of the drives, distinct ("Long Fast").
  final List<String> presets;

  /// "Meshtastic" / "MeshCore", when every drive agrees; else empty.
  final String protocolLabel;

  /// When the (first) drive started.
  final DateTime startedAt;

  /// The best-connected node: how many different relays its packets came
  /// through (2+), and its name when it has one.
  final int? bestConnectedRelays;
  final String? bestConnectedName;

  const NetworkCardData({
    required this.summary,
    required this.drives,
    required this.startedAt,
    this.nodeCounts,
    this.hardware = const [],
    this.presets = const [],
    this.protocolLabel = '',
    this.bestConnectedRelays,
    this.bestConnectedName,
  });

  /// "through 5 relays", or "AYBS · through 5 relays" with [showName];
  /// null when no node came through two. Never a node number.
  String? bestConnectedLine({required bool showName}) {
    final n = bestConnectedRelays;
    if (n == null || n < 2) return null;
    final name = bestConnectedName;
    final reading = 'through $n relays';
    return showName && name != null && name.isNotEmpty && !name.startsWith('!')
        ? '$name · $reading'
        : reading;
  }

  /// "9.5 dB SNR, direct" (D6: no name), or "Hilltop · 9.5 dB SNR, direct"
  /// with [showName]; null when nothing painted. A node without a name is
  /// never shown by its number.
  String? strongestLine({required bool showName}) {
    final b = summary.strongest;
    if (b == null) return null;
    final reading = '${b.snr.toStringAsFixed(1)} dB SNR, '
        '${b.direct ? 'direct' : 'as a relay'}';
    final name = summary.strongestName;
    return showName && name != null && name.isNotEmpty && !name.startsWith('!')
        ? '$name · $reading'
        : reading;
  }
}
