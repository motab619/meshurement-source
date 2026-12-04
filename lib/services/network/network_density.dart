// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math';

import 'network_grid.dart';
import 'network_paintable.dart';
import 'network_stops.dart';
import 'network_types.dart';

/// Node density (`docs/design/network-mode.md` §4 Q2, windowed): each
/// track point is credited with every paintable node heard within ±60 s
/// and 250 m of it (500 m until 2026-12-01); a 150 m cell's density is the union of its track
/// points' node sets, unioned across the map's drives. Stops (§4 Q3) are
/// left out on both sides: fixes during a stop are not credited and
/// receptions during a stop credit nobody. Fixes worse than 50 m accuracy
/// are skipped, as for covered route % (D4), so map and summary agree.
///
/// Cost: sorting, then one pass over each drive's fixes with a sliding
/// time window over its receptions: O(F log F + R log R + F·k) for F fixes,
/// R receptions and k positioned paintable receptions per 2 min (tens on a
/// busy mesh). A 4 h drive at 1 Hz (≈15,000 fixes) runs in milliseconds.

/// Density is only offered on a map whose busiest square holds at least
/// this many nodes (Andy, 2026-12-01): on a sparse mesh every square says
/// 1 and the layer only repeats the covered route.
/// Not const so widget tests with two-node fixtures can lower it.
int networkDensityMinNodes = 3;

/// Fixes with worse accuracy (m) are not used (D4).
const maxFixAccuracyM = 50.0;

/// One density cell.
class DensityCell {
  final CellKey key;

  /// Paintable nodes credited to the cell's track points.
  final Set<int> nodes;

  const DensityCell(this.key, this.nodes);
  int get count => nodes.length;
}

/// Density cells of a map.
class NetworkDensity {
  final NetworkGrid grid;
  final Map<CellKey, DensityCell> cells;

  const NetworkDensity(this.grid, this.cells);

  /// The highest cell count (0 when empty), for the colour scale.
  int get maxCount => cells.values.fold(0, (m, c) => max(m, c.count));

  /// Cells crediting [node] (tap-to-filter).
  List<DensityCell> cellsWith(int node) => [
        for (final c in cells.values)
          if (c.nodes.contains(node)) c
      ];
}

bool usableFix(TrackFix f) =>
    f.accuracyM == null || f.accuracyM! <= maxFixAccuracyM;

/// Density over [drives]. [paintable] is the map's resolver (its direct
/// set from every drive); [stopsBySession] the drives' stops (computed
/// when missing). Cells are on [grid] (150 m by default; origin = the
/// first usable fix when not given).
NetworkDensity networkDensity(
  List<NetworkDrive> drives, {
  required NetworkPaintable paintable,
  Map<int, List<NetworkStop>>? stopsBySession,
  NetworkGrid? grid,
}) {
  NetworkGrid? g = grid;
  final cells = <CellKey, DensityCell>{};
  for (final drive in drives) {
    final stops = stopsBySession?[drive.sessionId] ?? findStops(drive.track);
    final fixes = [
      for (final f in drive.track)
        if (usableFix(f) && !inStop(f.time, stops)) f,
    ]..sort((a, b) => a.time.compareTo(b.time));
    if (fixes.isEmpty) continue;
    g ??= NetworkGrid(fixes.first.lat, fixes.first.lon);
    final recs = [
      for (final p in paintedReceptions(drive.receptions, paintable))
        if (p.reception.hasPosition && !inStop(p.reception.time, stops)) p,
    ]..sort((a, b) => a.reception.time.compareTo(b.reception.time));
    if (recs.isEmpty) continue;
    final on = g;
    windowedMatches(fixes, recs, (f, p) {
      final key = on.cellOf(f.lat, f.lon);
      (cells[key] ??= DensityCell(key, <int>{})).nodes.add(p.node);
    });
  }
  return NetworkDensity(g ?? NetworkGrid(0, 0), cells);
}

/// Calls [onMatch] for every (fix, reception) pair within ±[window] and
/// [radiusM]. Both lists sorted by time. A sliding window over [recs]:
/// O(F + R + F·k).
void windowedMatches(
  List<TrackFix> fixes,
  List<PaintedReception> recs,
  void Function(TrackFix fix, PaintedReception rec) onMatch, {
  Duration window = networkWindow,
  double radiusM = networkWindowM,
}) {
  var lo = 0, hi = 0;
  for (final f in fixes) {
    final from = f.time.subtract(window), to = f.time.add(window);
    while (lo < recs.length && recs[lo].reception.time.isBefore(from)) {
      lo++;
    }
    if (hi < lo) hi = lo;
    while (hi < recs.length && !recs[hi].reception.time.isAfter(to)) {
      hi++;
    }
    for (var k = lo; k < hi; k++) {
      final r = recs[k].reception;
      if (geoDistanceM(f.lat, f.lon, r.lat!, r.lon!) <= radiusM) {
        onMatch(f, recs[k]);
      }
    }
  }
}
