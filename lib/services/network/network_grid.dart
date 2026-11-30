// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math';

/// A cell's column and row in a [NetworkGrid].
typedef CellKey = (int col, int row);

/// Square cells of [cellMeters] on a local flat projection around an
/// origin (equirectangular: fine over a drive's few tens of km). The same
/// origin gives the same cells, so pass the map's (e.g. its first fix) to
/// keep cells stable when drives are added.
class NetworkGrid {
  final double originLat, originLon, cellMeters;
  final double _mPerDegLat, _mPerDegLon;

  /// Density cells (§4 Q2).
  static const densityCellMeters = 150.0;

  NetworkGrid(this.originLat, this.originLon,
      {this.cellMeters = densityCellMeters})
      : _mPerDegLat = 111132.92,
        _mPerDegLon = 111319.49 * cos(originLat * pi / 180);

  CellKey cellOf(double lat, double lon) => (
        ((lon - originLon) * _mPerDegLon / cellMeters).floor(),
        ((lat - originLat) * _mPerDegLat / cellMeters).floor(),
      );

  /// South-west and north-east corners of [key].
  ({double south, double west, double north, double east}) boundsOf(
      CellKey key) {
    final west = originLon + key.$1 * cellMeters / _mPerDegLon;
    final south = originLat + key.$2 * cellMeters / _mPerDegLat;
    return (
      south: south,
      west: west,
      north: south + cellMeters / _mPerDegLat,
      east: west + cellMeters / _mPerDegLon,
    );
  }

  ({double lat, double lon}) centerOf(CellKey key) {
    final b = boundsOf(key);
    return (lat: (b.south + b.north) / 2, lon: (b.west + b.east) / 2);
  }
}
