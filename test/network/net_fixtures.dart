// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math';

import 'package:mesh_analyzer/services/network/network_types.dart';

/// Shared test data for the Network Mode services.

final t0 = DateTime.utc(2026, 11, 20, 10);
const lat0 = 33.70, lon0 = -116.30;

/// Degrees of longitude per metre east at [lat0].
final double degLonPerM = 1 / (111319.49 * cos(lat0 * pi / 180));
const double degLatPerM = 1 / 111132.92;

/// A position [east] / [north] metres from (lat0, lon0).
({double lat, double lon}) at(double east, [double north = 0]) =>
    (lat: lat0 + north * degLatPerM, lon: lon0 + east * degLonPerM);

DateTime sec(num s) => t0.add(Duration(milliseconds: (s * 1000).round()));

/// A fix [east] m east of the origin at [s] seconds.
TrackFix fixAt(num s, double east,
    {double north = 0, double? acc = 5, int session = 1}) {
  final p = at(east, north);
  return TrackFix(
      sessionId: session, time: sec(s), lat: p.lat, lon: p.lon, accuracyM: acc);
}

/// A straight drive east at [speed] m/s, one fix every [every] s, from
/// [fromS] to [toS] seconds, starting at [startEast] m.
List<TrackFix> straightDrive(
    {required num fromS,
    required num toS,
    double speed = 15,
    num every = 1,
    double startEast = 0,
    int session = 1}) {
  final out = <TrackFix>[];
  for (num s = fromS; s <= toS; s += every) {
    out.add(fixAt(s, startEast + (s - fromS) * speed, session: session));
  }
  return out;
}

/// A reception at [s] seconds, heard [east] m east of the origin.
NetReception rx(num s, int from,
    {double? east = 0,
    double north = 0,
    int hops = 0,
    int? relay,
    double? snr = 5,
    int session = 1}) {
  final p = east == null ? null : at(east, north);
  return NetReception(
    sessionId: session,
    time: sec(s),
    fromNodeNum: from,
    hops: hops,
    relayNode: relay ?? (hops == 0 ? from & 0xff : null),
    snr: snr,
    lat: p?.lat,
    lon: p?.lon,
    accuracyM: 5,
  );
}
