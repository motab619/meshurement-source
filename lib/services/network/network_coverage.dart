// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'network_density.dart' show usableFix;
import 'network_paintable.dart';
import 'network_types.dart';

/// Covered route % (`docs/design/network-mode.md` D4).
///
/// Route distance = the sum of steps between consecutive GPS fixes,
/// skipping fixes with accuracy worse than 50 m. A step is covered when its
/// midpoint (time and place) is within ±60 s and 250 m of a paintable
/// reception (the density window, §4 Q2). Unknown stretches are left out
/// of the percentage and reported on their own:
/// - radio offline: the step's mid time falls in a link-down span;
/// - no GPS: one or more fixes were skipped for accuracy between the
///   step's two fixes, or the fixes are more than [maxFixGap] apart while
///   the step is at least [gapMinMetres] long (the GPS distance filter
///   sends nothing while parked, so a long gap that went nowhere is a
///   stop, not a hole).
///
/// Stop receptions count here (D4 doesn't exclude them; a stop adds almost
/// no route anyway).
const maxFixGap = Duration(seconds: 60);
const gapMinMetres = 30.0;

enum RouteStepState {
  covered,
  uncovered,

  /// Unknown: the phone ↔ node Bluetooth link was down.
  radioOffline,

  /// Unknown: no usable GPS fix.
  noGps;

  bool get unknown => this == radioOffline || this == noGps;
}

/// A run of steps in one state, as a polyline (a map draws unknown ones
/// grey dashed).
class RouteSegment {
  final int sessionId;
  final RouteStepState state;
  final List<({double lat, double lon})> points;
  final double meters;
  final DateTime start, end;

  const RouteSegment({
    required this.sessionId,
    required this.state,
    required this.points,
    required this.meters,
    required this.start,
    required this.end,
  });
}

/// Covered route of one drive, or several combined ([combine]).
class RouteCoverage {
  final double coveredM, uncoveredM, radioOfflineM, noGpsM;
  final List<RouteSegment> segments;

  const RouteCoverage({
    this.coveredM = 0,
    this.uncoveredM = 0,
    this.radioOfflineM = 0,
    this.noGpsM = 0,
    this.segments = const [],
  });

  static const empty = RouteCoverage();

  double get knownM => coveredM + uncoveredM;
  double get unknownM => radioOfflineM + noGpsM;

  /// The whole route, unknown stretches included.
  double get totalM => knownM + unknownM;

  /// Covered share of the *known* route, 0..100; null with no known route.
  double? get coveredPercent => knownM > 0 ? coveredM / knownM * 100 : null;

  /// Shares of the *whole* route, 0..100 (0 with no route).
  double get radioOfflinePercent =>
      totalM > 0 ? radioOfflineM / totalM * 100 : 0;
  double get noGpsPercent => totalM > 0 ? noGpsM / totalM * 100 : 0;

  /// "68 % covered · 3 % radio offline · 1 % no GPS" (the unknown parts
  /// only when they round to at least 1 %); null with no known route.
  String? get label {
    final c = coveredPercent;
    if (c == null) return null;
    return [
      '${c.round()} % covered',
      if (radioOfflinePercent.round() >= 1)
        '${radioOfflinePercent.round()} % radio offline',
      if (noGpsPercent.round() >= 1) '${noGpsPercent.round()} % no GPS',
    ].join(' · ');
  }

  /// Several drives as one (the network map header).
  static RouteCoverage combine(Iterable<RouteCoverage> parts) {
    var c = 0.0, u = 0.0, r = 0.0, n = 0.0;
    final segs = <RouteSegment>[];
    for (final p in parts) {
      c += p.coveredM;
      u += p.uncoveredM;
      r += p.radioOfflineM;
      n += p.noGpsM;
      segs.addAll(p.segments);
    }
    return RouteCoverage(
        coveredM: c,
        uncoveredM: u,
        radioOfflineM: r,
        noGpsM: n,
        segments: segs);
  }
}

/// Covered route of one [drive]; [paintable] is the map's resolver.
RouteCoverage routeCoverage(NetworkDrive drive,
    {required NetworkPaintable paintable}) {
  final all = [...drive.track]..sort((a, b) => a.time.compareTo(b.time));
  final recs = [
    for (final p in paintedReceptions(drive.receptions, paintable))
      if (p.reception.hasPosition) p.reception,
  ]..sort((a, b) => a.time.compareTo(b.time));
  final down = [...drive.linkDown]..sort((a, b) => a.start.compareTo(b.start));

  var covered = 0.0, uncovered = 0.0, offline = 0.0, noGps = 0.0;
  final segments = <RouteSegment>[];
  RouteStepState? segState;
  var segPoints = <({double lat, double lon})>[];
  var segM = 0.0;
  DateTime? segStart, segEnd;
  void flush() {
    if (segState != null && segPoints.length >= 2) {
      segments.add(RouteSegment(
        sessionId: drive.sessionId,
        state: segState!,
        points: segPoints,
        meters: segM,
        start: segStart!,
        end: segEnd!,
      ));
    }
    segState = null;
    segPoints = [];
    segM = 0;
  }

  TrackFix? prev;
  var skipped = 0;
  var lo = 0, hi = 0;
  for (final f in all) {
    if (!usableFix(f)) {
      if (prev != null) skipped++;
      continue;
    }
    final p = prev;
    prev = f;
    if (p == null) continue;
    final m = geoDistanceM(p.lat, p.lon, f.lat, f.lon);
    final gap = f.time.difference(p.time);
    final midT = p.time.add(gap ~/ 2);
    final midLat = (p.lat + f.lat) / 2, midLon = (p.lon + f.lon) / 2;

    final RouteStepState state;
    if (down.any((s) => s.contains(midT))) {
      state = RouteStepState.radioOffline;
    } else if (skipped > 0 || (gap > maxFixGap && m >= gapMinMetres)) {
      state = RouteStepState.noGps;
    } else {
      final from = midT.subtract(networkWindow), to = midT.add(networkWindow);
      while (lo < recs.length && recs[lo].time.isBefore(from)) {
        lo++;
      }
      if (hi < lo) hi = lo;
      while (hi < recs.length && !recs[hi].time.isAfter(to)) {
        hi++;
      }
      var hit = false;
      for (var k = lo; k < hi && !hit; k++) {
        hit = geoDistanceM(midLat, midLon, recs[k].lat!, recs[k].lon!) <=
            networkWindowM;
      }
      state = hit ? RouteStepState.covered : RouteStepState.uncovered;
    }
    skipped = 0;

    switch (state) {
      case RouteStepState.covered:
        covered += m;
      case RouteStepState.uncovered:
        uncovered += m;
      case RouteStepState.radioOffline:
        offline += m;
      case RouteStepState.noGps:
        noGps += m;
    }
    if (segState != state) {
      flush();
      segState = state;
      segPoints = [(lat: p.lat, lon: p.lon)];
      segStart = p.time;
    }
    segPoints.add((lat: f.lat, lon: f.lon));
    segM += m;
    segEnd = f.time;
  }
  flush();
  return RouteCoverage(
    coveredM: covered,
    uncoveredM: uncovered,
    radioOfflineM: offline,
    noGpsM: noGps,
    segments: segments,
  );
}
