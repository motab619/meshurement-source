// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/foundation.dart';

import 'bench_mode.dart';

/// Whether the bench-only timing knobs may be set (the bench server's
/// `probe.hopRetrySec`, for one): only in a bench build
/// (`--dart-define=BENCH=true`), or in a unit test that turns
/// [debugAllowInTests] on. A store build compiles [BenchMode.build] to
/// false, so a knob's setter throws there and the field keeps its default.
class BenchKnobs {
  BenchKnobs._();

  static bool get allowed => BenchMode.build || debugAllowInTests;

  /// Tests of the bench server's commands (test/bench/).
  @visibleForTesting
  static bool debugAllowInTests = false;
}
