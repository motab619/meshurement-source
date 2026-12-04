// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/portnums.pbenum.dart' as pb;

import '../radio_types.dart';

/// The [NeighborReport] in a NEIGHBORINFO_APP [payload] sent by [from], or
/// null for any other port, an unreadable payload or a report that names
/// nobody.
///
/// Firmware v2.8.2 (`NeighborInfoModule.cpp`): `collectNeighborInfo` lists
/// up to 10 nodes the sender heard directly, each with the SNR it heard
/// them at, and leaves `last_rx_time` unset over the air (so it is not
/// read here); `handleReceivedProtobuf` ignores a "dummy" report of one
/// neighbour with node 0 and SNR 0, and so do we. The payload's `node_id`
/// is the reporter; relays forward it unchanged, so a report whose
/// `node_id` is set and differs from the packet's sender is not trusted.
NeighborReport? neighborReportFrom(int from, int portNum, List<int> payload) {
  if (portNum != pb.PortNum.NEIGHBORINFO_APP.value || payload.isEmpty) {
    return null;
  }
  final pb.NeighborInfo info;
  try {
    info = pb.NeighborInfo.fromBuffer(payload);
  } catch (_) {
    return null;
  }
  if (info.nodeId != 0 && info.nodeId != from) return null;
  final seen = <int>{};
  final neighbors = <ReportedNeighbor>[
    for (final n in info.neighbors)
      if (n.nodeId != 0 &&
          n.nodeId != from &&
          n.nodeId != 0xFFFFFFFF &&
          n.snr.isFinite &&
          seen.add(n.nodeId))
        ReportedNeighbor(nodeNum: n.nodeId, snr: n.snr),
  ];
  if (neighbors.isEmpty) return null;
  return NeighborReport(reporter: from, neighbors: neighbors);
}
