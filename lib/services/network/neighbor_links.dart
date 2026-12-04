// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../../data/database/app_database.dart';

/// One link a node reported in a Meshtastic Neighbor Info packet:
/// [reporter] hears [neighbor] at [snr] dB (the reporter's measurement).
class ReportedLink {
  final int reporter;
  final int neighbor;
  final double? snr;

  /// When the newest report of this link was heard.
  final DateTime at;

  const ReportedLink(
      {required this.reporter,
      required this.neighbor,
      required this.snr,
      required this.at});
}

/// Which nodes hear which, from the Neighbor Info reports heard on a
/// Survey map (`neighbor_reports`, schema v18). Each reporter–neighbour
/// pair once, with its newest SNR. Other nodes' own measurements: never a
/// reception, a sample or a node heard by us.
class NeighborLinks {
  /// Every link, strongest first within each reporter.
  final List<ReportedLink> links;

  const NeighborLinks._(this.links);

  static const empty = NeighborLinks._([]);

  factory NeighborLinks.fromRows(Iterable<NeighborReportRow> rows) {
    final newest = <(int, int), ReportedLink>{};
    for (final r in rows) {
      final key = (r.reporterNum, r.neighborNum);
      final had = newest[key];
      if (had == null || !r.timestamp.isBefore(had.at)) {
        newest[key] = ReportedLink(
            reporter: r.reporterNum,
            neighbor: r.neighborNum,
            snr: r.snr,
            at: r.timestamp);
      }
    }
    final links = newest.values.toList()
      ..sort((a, b) {
        final c = a.reporter.compareTo(b.reporter);
        return c != 0 ? c : _bySnr(a, b);
      });
    return NeighborLinks._(links);
  }

  bool get isEmpty => links.isEmpty;

  /// The nodes [node] says it hears, strongest first.
  List<ReportedLink> hears(int node) => [
        for (final l in links)
          if (l.reporter == node) l
      ];

  /// The nodes that say they hear [node], strongest first.
  List<ReportedLink> heardBy(int node) => [
        for (final l in links)
          if (l.neighbor == node) l
      ]..sort(_bySnr);

  /// Every node named in a report, as reporter or neighbour.
  Set<int> get nodes => {
        for (final l in links) ...[l.reporter, l.neighbor],
      };

  /// The one node named in a report whose number ends in [relayByte]
  /// (Meshtastic `relay_node`), leaving out [exclude] (our own nodes);
  /// null when none or more than one does. A relay we only knew by that
  /// byte is probably this node: it is on the mesh and on the air.
  int? nodeForRelayByte(int relayByte, {Set<int> exclude = const {}}) {
    int? found;
    for (final n in nodes) {
      if (exclude.contains(n) || n & 0xFF != relayByte) continue;
      if (found != null) return null;
      found = n;
    }
    return found;
  }

  static int _bySnr(ReportedLink a, ReportedLink b) =>
      (b.snr ?? double.negativeInfinity)
          .compareTo(a.snr ?? double.negativeInfinity);
}

/// "+6 dB", "−3 dB" (a whole dB: the nodes report quarter-dB steps).
String neighborSnrLabel(double? snr) {
  if (snr == null) return '–';
  final v = snr.round();
  return '${v > 0 ? '+' : v < 0 ? '−' : ''}${v.abs()} dB';
}

/// "Ridge (+6 dB), Valley (−3 dB)": [links] named by [nameOf] ([other]
/// picks the node at the far end of each link).
String neighborListText(List<ReportedLink> links,
        {required String Function(int node) nameOf,
        required int Function(ReportedLink l) other}) =>
    [for (final l in links) '${nameOf(other(l))} (${neighborSnrLabel(l.snr)})']
        .join(', ');
