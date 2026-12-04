// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'mesh_radio.dart';

/// A radio whose buzzer can be switched off and put back (Meshtastic
/// `device.buzzer_mode`). Reach it with `radioAs<BuzzerControl>(radio)`.
abstract interface class BuzzerControl implements MeshRadio {
  /// Turns the node's buzzer off. Returns a token for [restoreBuzzer]
  /// (the setting it had), or null when it was already off or the node's
  /// settings are not known: nothing was written then.
  Future<String?> silenceBuzzer();

  /// Puts the buzzer setting [token] names back.
  Future<void> restoreBuzzer(String token);
}
