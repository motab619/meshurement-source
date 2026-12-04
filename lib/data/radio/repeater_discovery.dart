// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'mesh_radio.dart';

/// A radio that can ask the repeaters within direct range to answer
/// (MeshCore zero-hop node discovery, docs/design/meshcore.md §11). Reach
/// it with `radioAs<RepeaterDiscovery>(radio)`.
///
/// The answers are not returned here: each one is an ordinary received
/// frame, a zero-hop packet from that repeater, so it arrives on
/// [MeshRadio.packets] and is recorded and mapped like any other.
abstract interface class RepeaterDiscovery implements MeshRadio {
  /// Sends one zero-hop discovery request (never forwarded, never a
  /// flood). True when the radio accepted it.
  Future<bool> discoverRepeaters();
}
