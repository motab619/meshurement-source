// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'coverage_interpolation.dart' show InterpolationParams;
import 'network_paint.dart';

/// Metres per degree of latitude (and of longitude at the equator).
const _metresPerDegree = 111320.0;

/// One node in a Network Mode cell (the popover's row).
class NodeInCell {
  final int nodeNum;

  /// Best SNR of a reading that paints for this node here (its own direct
  /// packets, or packets it relayed); null when it was only heard through
  /// relays here (its own signal never reached us in this cell).
  final double? bestSnr;

  /// Best link margin of those readings (dB).
  final double? bestMarginDb;

  /// Fewest hops one of its transmissions took to reach us here: 0 when we
  /// heard it directly (its own packet, or one it relayed).
  final int minHops;
  final DateTime lastHeard;

  /// Readings in the cell that involve the node.
  final int count;

  const NodeInCell({
    required this.nodeNum,
    required this.bestSnr,
    required this.bestMarginDb,
    required this.minHops,
    required this.lastHeard,
    required this.count,
  });
}

/// One 50 m cell of a network map: the best painted link margin, and every
/// node heard in it.
class NetworkCell {
  final int row;
  final int col;
  final double south, west, north, east;

  /// Best link margin (dB) of the readings that paint here; null when they
  /// carried no signal (drawn grey).
  final double? bestMarginDb;

  /// Nodes heard here, best SNR first (nodes heard only through relays
  /// last).
  final List<NodeInCell> nodes;

  /// Sessions with a painted reading in the cell.
  final Set<int> sessionIds;

  /// The mesh of these readings (`sessions.protocol`); null when the
  /// caller didn't say (one mesh). A square heard on both meshes is two
  /// cells with the same [row] / [col], one per mesh.
  final String? protocol;

  /// Nothing here could be put on a node: every packet heard in the square
  /// came through a relay we can't name (its relay byte matches no node
  /// heard directly, or several). [bestMarginDb] is then that relay's
  /// signal as it reached us, and [nodes] are the senders, by hops. Drawn
  /// hollow: a signal reached you here.
  final bool viaRelayOnly;

  const NetworkCell({
    required this.row,
    required this.col,
    required this.south,
    required this.west,
    required this.north,
    required this.east,
    required this.bestMarginDb,
    required this.nodes,
    required this.sessionIds,
    this.protocol,
    this.viaRelayOnly = false,
  });

  /// The square's key: the same for both meshes' cells of one square.
  (int, int) get key => (row, col);

  double get centerLat => (south + north) / 2;
  double get centerLon => (west + east) / 2;

  bool contains(double lat, double lon) =>
      lat >= south && lat < north && lon >= west && lon < east;

  /// Nodes heard directly here (a reading measuring their own link).
  int get directNodeCount => nodes.where((n) => n.minHops == 0).length;
}

/// The grid cells are drawn on: [cellMeters] squares in an equirectangular
/// grid anchored at 0°/0°, scaled for [refLat] (whole degrees, so the cells
/// of a drive stay put as it grows).
class NetworkGrid {
  final double cellMeters;
  final double refLat;
  late final double dLat = cellMeters / _metresPerDegree;
  late final double dLon =
      cellMeters / (_metresPerDegree * math.cos(refLat * math.pi / 180));

  NetworkGrid({
    this.cellMeters = InterpolationParams.cellMeters,
    required double refLat,
  }) : refLat = refLat.roundToDouble().clamp(-80.0, 80.0);

  (int, int) cellOf(double lat, double lon) =>
      ((lat / dLat).floor(), (lon / dLon).floor());
}

/// Aggregate receptions ([classifyReceptions]) per [NetworkGrid] cell and
/// mesh ([NetworkReception.mesh]: one cell per mesh heard in a square, each
/// tagged with its [NetworkCell.protocol]).
///
/// Where at least one reading paints, the cell's colour is the best painted
/// link margin. Its node rows hold every node involved in a reading there:
/// the painted node (best SNR, hops 0, last heard) and, for a relayed
/// packet, its originator (hops as carried, no SNR: the signal was the
/// relay's). Readings that don't paint add their originator's row to it.
///
/// Where nothing paints but a relayed packet was heard (Andy, 2026-11-28:
/// "some indication I'm picking up a signal is important"), the square is a
/// [NetworkCell.viaRelayOnly] cell: the best signal of those transmissions
/// ([NetworkReception.heardMarginDb]) and their senders' rows.
List<NetworkCell> aggregateNetworkCells(
  Iterable<NetworkReception> receptions, {
  NetworkGrid? grid,
}) {
  final all = receptions.toList();
  if (all.isEmpty) return const [];
  final g = grid ?? NetworkGrid(refLat: all.first.lat);

  final painted = <(String, int, int), _CellAcc>{};
  for (final r in all) {
    if (!r.paints) continue;
    final (row, col) = g.cellOf(r.lat, r.lon);
    (painted[(r.mesh, row, col)] ??= _CellAcc()).addPaint(r);
  }
  final relayed = <(String, int, int), _CellAcc>{};
  for (final r in all) {
    final (row, col) = g.cellOf(r.lat, r.lon);
    final key = (r.mesh, row, col);
    final acc = painted[key];
    if (acc != null) {
      acc.addOrigin(r);
    } else if (!r.paints && r.hops > 0) {
      (relayed[key] ??= _CellAcc()).addRelayedOnly(r);
    }
  }

  return [
    for (final MapEntry(key: (mesh, row, col), value: acc) in painted.entries)
      NetworkCell(
        row: row,
        col: col,
        south: row * g.dLat,
        north: (row + 1) * g.dLat,
        west: col * g.dLon,
        east: (col + 1) * g.dLon,
        bestMarginDb: acc.bestMargin,
        nodes: acc.rows(),
        sessionIds: acc.sessions,
        protocol: mesh.isEmpty ? null : mesh,
      ),
    for (final MapEntry(key: (mesh, row, col), value: acc) in relayed.entries)
      NetworkCell(
        row: row,
        col: col,
        south: row * g.dLat,
        north: (row + 1) * g.dLat,
        west: col * g.dLon,
        east: (col + 1) * g.dLon,
        bestMarginDb: acc.bestMargin,
        nodes: acc.rows(),
        sessionIds: acc.sessions,
        protocol: mesh.isEmpty ? null : mesh,
        viaRelayOnly: true,
      ),
  ];
}

/// The cell of [cells] that holds [lat]/[lon], or null (the first one, on
/// a square heard on both meshes: see [cellsAt]).
NetworkCell? cellAt(Iterable<NetworkCell> cells, double lat, double lon) {
  for (final c in cells) {
    if (c.contains(lat, lon)) return c;
  }
  return null;
}

/// Every cell of [cells] that holds [lat]/[lon]: one per mesh heard there.
List<NetworkCell> cellsAt(
        Iterable<NetworkCell> cells, double lat, double lon) =>
    [
      for (final c in cells)
        if (c.contains(lat, lon)) c
    ];

/// Distinct nodes that painted at least one cell, per mesh and added up.
int paintedNodeCount(Iterable<NetworkReception> receptions) => {
      for (final r in receptions)
        if (r.paintsFor != null) (r.mesh, r.paintsFor!)
    }.length;

class _NodeAcc {
  double? bestSnr;
  double? bestMargin;
  int minHops = 1 << 30;
  DateTime? last;
  int count = 0;
  final Set<int> events = {};

  void seen(NetworkReception r, int hops) {
    if (events.add(r.eventId)) count++;
    if (hops < minHops) minHops = hops;
    if (last == null || r.at.isAfter(last!)) last = r.at;
  }
}

class _CellAcc {
  double? bestMargin;
  final Set<int> sessions = {};
  final Map<int, _NodeAcc> nodes = {};
  final Set<int> originsAdded = {};

  void addPaint(NetworkReception r) {
    sessions.add(r.sessionId);
    final m = r.marginDb;
    if (m != null && (bestMargin == null || m > bestMargin!)) bestMargin = m;
    final n = nodes[r.paintsFor!] ??= _NodeAcc();
    // The painted node was heard directly: its own packet, or a relayed
    // one it transmitted.
    n.seen(r, 0);
    final s = r.snr;
    if (s != null && (n.bestSnr == null || s > n.bestSnr!)) n.bestSnr = s;
    if (m != null && (n.bestMargin == null || m > n.bestMargin!)) {
      n.bestMargin = m;
    }
  }

  /// A relayed reading no node can be painted for: the signal is the
  /// unnamed relay's, the row is the sender's.
  void addRelayedOnly(NetworkReception r) {
    sessions.add(r.sessionId);
    final m = r.heardMarginDb;
    if (m != null && (bestMargin == null || m > bestMargin!)) bestMargin = m;
    addOrigin(r);
  }

  /// The originator of a relayed reading (painted or not): heard here
  /// through [NetworkReception.hops] hops, no signal of its own.
  void addOrigin(NetworkReception r) {
    if (r.hops == 0) return; // a direct one is its own painted row
    if (!originsAdded.add(r.eventId)) return;
    (nodes[r.originNum] ??= _NodeAcc()).seen(r, r.hops);
  }

  List<NodeInCell> rows() {
    final out = [
      for (final MapEntry(key: num, value: n) in nodes.entries)
        NodeInCell(
          nodeNum: num,
          bestSnr: n.bestSnr,
          bestMarginDb: n.bestMargin,
          minHops: n.minHops,
          lastHeard: n.last!,
          count: n.count,
        ),
    ];
    out.sort((a, b) {
      final sa = a.bestSnr, sb = b.bestSnr;
      if (sa != null && sb != null && sa != sb) return sb.compareTo(sa);
      if ((sa == null) != (sb == null)) return sa == null ? 1 : -1;
      if (a.minHops != b.minHops) return a.minHops.compareTo(b.minHops);
      return b.lastHeard.compareTo(a.lastHeard);
    });
    return out;
  }
}
