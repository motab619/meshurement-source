// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'cove_terrain.dart';
import 'grid_elevation.dart';

// A small, deterministic radio link model for the demo's test mesh and
// Network Mode data (demo mode only; NOT generated, edit freely).
//
// The La Quinta Cove base sessions come from tool/demo_site/gen_cove.py,
// which needs a terrain/OSM download cache that wasn't at hand when the
// relay and network demo data were added (2026-11-20). So these extra
// sessions are derived at seed time from the generated drive and the
// bundled 30 m terrain grid (`cove_terrain.dart`, the same USGS 3DEP
// ground the generator used), with a simpler budget than the generator's:
//
//   path loss  free space to 100 m, then log-distance with exponent [n]
//              (3.6 for a car on the desert floor, as the generator; 3.0
//              between two raised antennas), plus street clutter growing
//              0.004 dB/m past 300 m up to 12 dB for links that end in the
//              car;
//   terrain    single worst knife edge along the ground profile between
//              the two antennas (ITU-R P.526 J(v), 4/3 earth bulge);
//   noise      -174 dBm/Hz + 10 log10(bandwidth) + 6 dB noise figure;
//   SNR        reported SNR saturates near +12 dB, quarter-dB steps.
//
// Shadowing is tied to the place (a ~50 m cell hashed to a fixed draw), so
// the same corner reads the same on every drive; per-packet fading comes
// from seeded Random streams. Everything is a pure function of the inputs.

/// Bundled terrain of the cove (the generator's grid).
final GridElevationSource coveGround = GridElevationSource(
  north: coveTerrainNorth,
  west: coveTerrainWest,
  stepDeg: coveTerrainStepDeg,
  rows: coveTerrainRows,
  cols: coveTerrainCols,
  base64Data: coveTerrainB64,
  label: 'USGS 3DEP (bundled, demo)',
);

const _mPerDegLat = 111132.0;
const _earthKR = 8.5e6; // 4/3 earth radius, m

/// A radio end of a link: where, antenna height above ground, antenna gain
/// (dBi) and losses (cable, car body, small-tracker efficiency, dB).
class DemoEnd {
  final LatLng at;
  final double heightM;
  final double gainDbi;
  final double lossDb;

  /// Ends in a car or on the street (clutter applies to the link).
  final bool street;

  const DemoEnd(this.at, this.heightM,
      {this.gainDbi = 2, this.lossDb = 0, this.street = false});
}

/// Distance in metres between two nearby points (flat earth, fine at a few
/// km).
double demoDistanceM(LatLng a, LatLng b) {
  final dy = (b.latitude - a.latitude) * _mPerDegLat;
  final dx = (b.longitude - a.longitude) *
      _mPerDegLat *
      math.cos(a.latitude * math.pi / 180);
  return math.sqrt(dx * dx + dy * dy);
}

/// Knife-edge diffraction loss J(v), dB (0 below v = -0.78).
double knifeEdgeDb(double v) => v <= -0.78
    ? 0
    : 6.9 + 20 * math.log(math.sqrt((v - 0.1) * (v - 0.1) + 1) + v - 0.1) / math.ln10;

/// The model, for one band.
class DemoLinkModel {
  /// MHz; US slot of the demo's preset.
  final double freqMHz;

  /// Receiver bandwidth, kHz (noise).
  final double bwKHz;

  const DemoLinkModel({this.freqMHz = 906.875, this.bwKHz = 250});

  double get _lambdaM => 299.792458 / freqMHz;

  /// Noise floor at the receiver, dBm.
  double get noiseDbm =>
      -174 + 10 * math.log(bwKHz * 1000) / math.ln10 + 6.0;

  /// Path loss between [a] and [b], dB (no antennas).
  double pathLossDb(DemoEnd a, DemoEnd b) {
    final d = math.max(demoDistanceM(a.at, b.at), 1.0);
    final street = a.street || b.street;
    final n = street ? 3.6 : 3.0;
    final fs = 20 * math.log(4 * math.pi * math.min(d, 100) / _lambdaM) /
        math.ln10;
    var pl = fs + (d > 100 ? 10 * n * math.log(d / 100) / math.ln10 : 0);
    if (street) pl += math.min(math.max(d - 300, 0) * 0.004, 12.0);
    return pl + knifeEdgeDb(_worstEdge(a, b, d));
  }

  double _worstEdge(DemoEnd a, DemoEnd b, double d) {
    final za = coveGround.elevationAt(a.at) + a.heightM;
    final zb = coveGround.elevationAt(b.at) + b.heightM;
    var worst = -9.0;
    const steps = 40;
    for (var i = 1; i < steps; i++) {
      final f = i / steps;
      final d1 = d * f, d2 = d - d1;
      final p = LatLng(a.at.latitude + (b.at.latitude - a.at.latitude) * f,
          a.at.longitude + (b.at.longitude - a.at.longitude) * f);
      final h = coveGround.elevationAt(p) +
          d1 * d2 / (2 * _earthKR) -
          (za + (zb - za) * f);
      final v = h * math.sqrt(2 * d / (_lambdaM * d1 * d2));
      if (v > worst) worst = v;
    }
    return worst;
  }

  /// Received power at [rx] from [tx] sending [txDbm], dBm (no fading).
  double rxDbm(DemoEnd tx, DemoEnd rx, double txDbm) =>
      txDbm +
      tx.gainDbi -
      tx.lossDb +
      rx.gainDbi -
      rx.lossDb -
      pathLossDb(tx, rx);
}

/// LoRa's reported SNR for a received power: saturating near +12 dB and in
/// quarter-dB steps, like a radio reports it.
double reportedSnr(double rxDbm, double noiseDbm, {double jitter = 0}) {
  var snr = rxDbm - noiseDbm;
  const ceiling = 11.5;
  if (snr > ceiling) snr = ceiling + math.min(1.5, (snr - ceiling) * 0.05) + jitter;
  return (snr * 4).round() / 4;
}

/// Reported RSSI for a received power (dBm, whole, clamped to what radios
/// report).
int reportedRssi(double rxDbm) => rxDbm.round().clamp(-128, -25);

/// A normal draw (Box-Muller) from [rng].
double gauss(math.Random rng, [double sigma = 1]) {
  final u1 = math.max(rng.nextDouble(), 1e-12);
  final u2 = rng.nextDouble();
  return sigma * math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
}

/// Shadowing tied to the place: the same ~50 m cell always gives the same
/// draw for the same [salt] (normal, [sigma] dB).
double placeShadowDb(LatLng p, int salt, double sigma) {
  final cy = (p.latitude / 0.00045).floor();
  final cx = (p.longitude / 0.00054).floor();
  var h = (cy * 73856093) ^ (cx * 19349663) ^ (salt * 83492791);
  h &= 0x7fffffff;
  return gauss(math.Random(h), sigma);
}
