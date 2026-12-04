// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';

/// The parts of [secondNodeProvider] the live view reads, as a value that
/// only changes when one of them does (the second node notifies on every
/// packet it stores; this does not).
class SecondNodeStatus {
  /// The second node's radio; null when none is connected or wanted.
  final MeshRadio? radio;
  final RadioConnectionState state;

  /// Its recording session (only while the main node records a Survey).
  final Session? session;

  /// Its display or Bluetooth name; empty when none.
  final String name;

  const SecondNodeStatus({
    this.radio,
    this.state = RadioConnectionState.disconnected,
    this.session,
    this.name = '',
  });

  static const none = SecondNodeStatus();

  /// A second node was picked (it may still be connecting).
  bool get wanted => radio != null;
  bool get ready => state == RadioConnectionState.ready;
  bool get recording => session != null;

  @override
  bool operator ==(Object other) =>
      other is SecondNodeStatus &&
      identical(other.radio, radio) &&
      other.state == state &&
      other.session == session &&
      other.name == name;

  @override
  int get hashCode => Object.hash(radio, state, session, name);
}

/// [SecondNodeStatus] of the second node, live. Tests override this
/// instead of building a whole `SecondNode`.
final secondNodeStatusProvider = Provider<SecondNodeStatus>((ref) {
  return ref.watch(secondNodeProvider.select((s) => SecondNodeStatus(
        radio: s.radio,
        state: s.state,
        session: s.session,
        name: s.name,
      )));
});
