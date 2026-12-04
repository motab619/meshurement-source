// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'mesh_radio.dart';

/// A radio that can ask every node within direct range to answer
/// (Meshtastic zero-hop trace route to the broadcast address,
/// docs/design/network-mode.md "Asking nearby nodes"). Reach it with
/// `radioAs<NearbyTrace>(radio)`; MeshCore's counterpart is
/// `RepeaterDiscovery`.
///
/// The answers are not returned here: each one is an ordinary received
/// packet from the answering node, heard directly, so it arrives on
/// [MeshRadio.packets] (type `discover`, with how that node heard us in
/// `uplinkSnr`) and is recorded and mapped like any other.
abstract interface class NearbyTrace implements MeshRadio {
  /// Sends one trace route request to everyone with no hops left (never
  /// relayed, no want_ack). True when the radio accepted it.
  Future<bool> traceNearbyNodes();
}
