// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart' show sharedPreferencesProvider;
import '../utils/signal_color_mapper.dart';

/// Settings → Display → "Color-blind safe colors" (off by default):
/// the signal ramp every map, legend, S-meter and Field Report uses,
/// persisted in `signal_colours_cvd`
/// ([SignalColorMapper.prefColourBlindSafe]). Building or setting it also
/// sets [SignalColorMapper.colourBlindSafe], the switch every caller
/// reads.
final signalColoursCvdProvider =
    NotifierProvider<SignalColoursCvdNotifier, bool>(
        SignalColoursCvdNotifier.new);

class SignalColoursCvdNotifier extends Notifier<bool> {
  @override
  bool build() {
    final on = ref
            .watch(sharedPreferencesProvider)
            .getBool(SignalColorMapper.prefColourBlindSafe) ??
        false;
    SignalColorMapper.colourBlindSafe = on;
    return on;
  }

  void set(bool on) {
    SignalColorMapper.colourBlindSafe = on;
    state = on;
    unawaited(ref
        .read(sharedPreferencesProvider)
        .setBool(SignalColorMapper.prefColourBlindSafe, on));
  }
}
