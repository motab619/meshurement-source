// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'network_types.dart';

/// Stops on a Network drive (`docs/design/network-mode.md` §4 Q3): moved
/// less than [stopRadiusM] in [stopMinDuration], judged by displacement
/// between fixes, not GPS speed (a parked phone's speed jitters 0.5–2 m/s).
///
/// Receptions during a stop still count for hue, popover and raw data; they
/// are left out of density and nodes per mile. The map shows a "stopped
/// N min" marker per stop.
const stopRadiusM = 30.0;
const stopMinDuration = Duration(minutes: 3);

/// One stop: from the first fix of the stay to the last one still within
/// [stopRadiusM] of it.
class NetworkStop {
  final int sessionId;
  final DateTime start, end;

  /// Mean position of the stop's fixes (the marker).
  final double lat, lon;

  const NetworkStop({
    required this.sessionId,
    required this.start,
    required this.end,
    required this.lat,
    required this.lon,
  });

  Duration get duration => end.difference(start);

  /// Whole minutes for "stopped N min" (at least 3).
  int get minutes => duration.inMinutes;

  /// [t] falls within the stop (both ends included).
  bool contains(DateTime t) => !t.isBefore(start) && !t.isAfter(end);

  @override
  String toString() => 'NetworkStop($start → $end, $minutes min)';
}

/// The stops of one drive's [track] (any order; one session).
///
/// From each fix, the stay is the run of following fixes all within
/// [radiusM] of it; it is a stop when that run reaches [minDuration] after
/// the fix (a gap with no fixes counts: the GPS distance filter sends none
/// while parked). Overlapping stays merge into one stop.
///
/// O(n·k) for n fixes and k fixes per stay (a few hundred at 1 Hz); a
/// stay that becomes a stop is skipped over, so a long stop costs one scan.
List<NetworkStop> findStops(List<TrackFix> track,
    {double radiusM = stopRadiusM, Duration minDuration = stopMinDuration}) {
  final fixes = [...track]..sort((a, b) => a.time.compareTo(b.time));
  final spans = <(int, int)>[]; // index ranges, inclusive
  var i = 0;
  while (i < fixes.length) {
    final a = fixes[i];
    var j = i;
    while (j + 1 < fixes.length &&
        geoDistanceM(a.lat, a.lon, fixes[j + 1].lat, fixes[j + 1].lon) <
            radiusM) {
      j++;
    }
    if (j > i && fixes[j].time.difference(a.time) >= minDuration) {
      spans.add((i, j));
      i = j + 1;
    } else {
      i++;
    }
  }
  // A stay that ended where the next began (the car crept a few metres)
  // is one stop.
  final merged = <(int, int)>[];
  for (final s in spans) {
    if (merged.isNotEmpty && s.$1 <= merged.last.$2 + 1) {
      final prev = merged.last;
      final gap = fixes[s.$1].time.difference(fixes[prev.$2].time);
      final far = geoDistanceM(fixes[prev.$2].lat, fixes[prev.$2].lon,
          fixes[s.$1].lat, fixes[s.$1].lon);
      if (gap < minDuration && far < radiusM) {
        merged[merged.length - 1] = (prev.$1, s.$2);
        continue;
      }
    }
    merged.add(s);
  }
  return [
    for (final (from, to) in merged)
      () {
        var lat = 0.0, lon = 0.0;
        for (var k = from; k <= to; k++) {
          lat += fixes[k].lat;
          lon += fixes[k].lon;
        }
        final n = to - from + 1;
        return NetworkStop(
          sessionId: fixes[from].sessionId,
          start: fixes[from].time,
          end: fixes[to].time,
          lat: lat / n,
          lon: lon / n,
        );
      }(),
  ];
}

/// Whether [t] is within one of [stops] (sorted by start, as [findStops]
/// returns them).
bool inStop(DateTime t, List<NetworkStop> stops) {
  var lo = 0, hi = stops.length - 1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    final s = stops[mid];
    if (t.isBefore(s.start)) {
      hi = mid - 1;
    } else if (t.isAfter(s.end)) {
      lo = mid + 1;
    } else {
      return true;
    }
  }
  return false;
}
