// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'network_coverage.dart';
import 'network_density.dart';
import 'network_grid.dart';
import 'network_meshes.dart';
import 'network_paintable.dart';
import 'network_stops.dart';
import 'network_types.dart';

/// Network Mode's summary card numbers and tap-to-filter
/// (`docs/design/network-mode.md` Phase 4, D4, D6), per drive and for a
/// whole network map, from one [NetworkMapAnalysis.analyze] call.

/// Below this route length (m) nodes per mile/km is not given: a few
/// hundred metres make a meaningless rate.
const minRouteForRateM = 200.0;

/// The strongest paintable reading. The node's name is kept apart
/// ([NetworkSummary.strongestName]) so a shared card can leave it out
/// (D6: "Strongest: 9.5 dB SNR, direct").
class StrongestReading {
  final int node;
  final double snr;

  /// Heard from the node itself (0 hops); false = the node as a relay.
  final bool direct;
  final DateTime time;

  const StrongestReading(this.node, this.snr, this.direct, this.time);
}

/// Receptions by hop count (every reception, paintable or not).
class HopMix {
  /// Hop count → receptions; hops of 3 or more are under 3.
  final Map<int, int> counts;
  const HopMix(this.counts);

  int get total => counts.values.fold(0, (a, b) => a + b);
  int countFor(int hops) => counts[hops] ?? 0;

  /// Share (0..100) heard at [hops] (3 = 3 or more); 0 when empty.
  double percentFor(int hops) => total == 0 ? 0 : countFor(hops) / total * 100;

  static HopMix of(Iterable<NetReception> receptions) {
    final m = <int, int>{};
    for (final r in receptions) {
      final h = r.hops >= 3 ? 3 : (r.hops < 0 ? 0 : r.hops);
      m[h] = (m[h] ?? 0) + 1;
    }
    return HopMix(m);
  }
}

class NetworkSummary {
  final RouteCoverage coverage;

  /// Distinct nodes that painted (stops included).
  final int uniqueNodes;

  /// Distinct nodes that painted away from stops, per mile or km of route
  /// ([miles]); null under [minRouteForRateM].
  final double? nodesPerUnit;
  final bool miles;

  final StrongestReading? strongest;

  /// The strongest node's name when [names] knew it. Separate from
  /// [strongest] so the shared card can omit it.
  final String? strongestName;

  final HopMix hopMix;
  final Duration duration;
  final List<NetworkStop> stops;

  const NetworkSummary({
    required this.coverage,
    required this.uniqueNodes,
    required this.nodesPerUnit,
    required this.miles,
    required this.strongest,
    required this.strongestName,
    required this.hopMix,
    required this.duration,
    required this.stops,
  });

  /// Route length (m), unknown stretches included.
  double get routeM => coverage.totalM;

  String get unitLabel => miles ? 'mi' : 'km';
}

/// A node's share of a map (tap-to-filter): its real receptions (it sent
/// them, or relayed them as resolved by D2) and the density cells credited
/// with it.
class NetworkNodeFilter {
  final int node;
  final List<PaintedReception> receptions;
  final List<DensityCell> densityCells;

  const NetworkNodeFilter(this.node, this.receptions, this.densityCells);

  /// Keys of the cells on [grid] (e.g. the 50 m hue grid) holding one of
  /// its receptions.
  Set<CellKey> receptionCells(NetworkGrid grid) => {
        for (final p in receptions)
          if (p.reception.hasPosition)
            grid.cellOf(p.reception.lat!, p.reception.lon!),
      };
}

/// [painted] narrowed to [node].
List<PaintedReception> receptionsForNode(
        Iterable<PaintedReception> painted, int node) =>
    [
      for (final p in painted)
        if (p.node == node) p
    ];

/// Everything Network Mode's map, header and card need from a network map.
class NetworkMapAnalysis {
  final NetworkPaintable paintable;

  /// Paintable receptions of every drive, each with its node.
  final List<PaintedReception> painted;
  final Map<int, List<NetworkStop>> stopsBySession;
  final NetworkDensity density;
  final Map<int, NetworkSummary> perDrive;

  /// Every drive together (the map header).
  final NetworkSummary combined;

  const NetworkMapAnalysis({
    required this.paintable,
    required this.painted,
    required this.stopsBySession,
    required this.density,
    required this.perDrive,
    required this.combined,
  });

  /// [drives] are the map's sessions. [exclude]: our own node(s), never a
  /// paintable node. [miles]: nodes per mile, else per km. [names]: node
  /// number → name, for [NetworkSummary.strongestName]. [grid]: the density
  /// grid (150 m, origin = first fix, when not given).
  static NetworkMapAnalysis analyze(
    List<NetworkDrive> drives, {
    Set<int> exclude = const {},
    bool miles = false,
    Map<int, String> names = const {},
    NetworkGrid? grid,
  }) {
    final paintable = NetworkPaintable.fromReceptions(
        [for (final d in drives) ...d.receptions],
        exclude: exclude);
    final stops = {for (final d in drives) d.sessionId: findStops(d.track)};
    final coverage = {
      for (final d in drives)
        d.sessionId: routeCoverage(d, paintable: paintable),
    };
    final density = networkDensity(drives,
        paintable: paintable, stopsBySession: stops, grid: grid);

    final perDrive = <int, NetworkSummary>{};
    final allPainted = <PaintedReception>[];
    final allMoving = <PaintedReception>[];
    for (final d in drives) {
      final painted = paintedReceptions(d.receptions, paintable);
      final moving = [
        for (final p in painted)
          if (!inStop(p.reception.time, stops[d.sessionId]!)) p,
      ];
      allPainted.addAll(painted);
      allMoving.addAll(moving);
      perDrive[d.sessionId] = _summary(
        coverage: coverage[d.sessionId]!,
        painted: painted,
        moving: moving,
        receptions: d.receptions,
        duration: d.duration,
        stops: stops[d.sessionId]!,
        miles: miles,
        names: names,
      );
    }
    // The route once per group of drives recorded together (a two-node
    // Survey: one drive per mesh on the same phone track): covered when
    // either mesh heard something, its stops and time counted once.
    final groups = driveRouteGroups(drives);
    final routeCoverages = [
      for (final g in groups)
        g.length == 1
            ? coverage[g.first.sessionId]!
            : routeCoverage(mergedRouteDrive(g), paintable: paintable),
    ];
    final combined = _summary(
      coverage: RouteCoverage.combine(routeCoverages),
      painted: allPainted,
      moving: allMoving,
      receptions: [for (final d in drives) ...d.receptions],
      duration: groups.fold(Duration.zero, (sum, g) => sum + g.first.duration),
      stops: [for (final g in groups) ...stops[g.first.sessionId]!],
      miles: miles,
      names: names,
    );
    return NetworkMapAnalysis(
      paintable: paintable,
      painted: allPainted,
      stopsBySession: stops,
      density: density,
      perDrive: perDrive,
      combined: combined,
    );
  }

  /// Tap-to-filter: [node]'s receptions and density cells.
  NetworkNodeFilter filterFor(int node) => NetworkNodeFilter(
      node, receptionsForNode(painted, node), density.cellsWith(node));

  static NetworkSummary _summary({
    required RouteCoverage coverage,
    required List<PaintedReception> painted,
    required List<PaintedReception> moving,
    required List<NetReception> receptions,
    required Duration duration,
    required List<NetworkStop> stops,
    required bool miles,
    required Map<int, String> names,
  }) {
    StrongestReading? best;
    for (final p in painted) {
      final s = p.reception.snr;
      if (s != null && (best == null || s > best.snr)) {
        best = StrongestReading(p.node, s, p.direct, p.reception.time);
      }
    }
    final routeM = coverage.totalM;
    final movingNodes = {for (final p in moving) p.node};
    return NetworkSummary(
      coverage: coverage,
      uniqueNodes: {for (final p in painted) p.node}.length,
      nodesPerUnit: routeM < minRouteForRateM
          ? null
          : movingNodes.length / (routeM / (miles ? metresPerMile : 1000)),
      miles: miles,
      strongest: best,
      strongestName: best == null ? null : names[best.node],
      hopMix: HopMix.of(receptions),
      duration: duration,
      stops: stops,
    );
  }
}
