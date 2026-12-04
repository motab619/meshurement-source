// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:ui';

import 'package:shared_preferences/shared_preferences.dart';

/// Maps SNR or RSSI values to colors on the green→yellow→red scale, or,
/// with Settings → Display → "Color-blind safe colors" on, on a
/// blue→yellow→orange scale that stays readable with red-green colour
/// blindness ([colourBlindSafe]).
class SignalColorMapper {
  SignalColorMapper._();

  /// Preference (bool, default off): use the colour-blind safe ramp for
  /// every signal colour (map dots and cells, legends, S-meter, Field
  /// Report cards, KML styles). Written by `SignalColoursCvdNotifier`
  /// (`lib/services/signal_colours_setting.dart`).
  static const prefColourBlindSafe = 'signal_colours_cvd';

  static bool _colourBlindSafe = false;
  static bool _known = false;

  /// Whether the colour-blind safe ramp is in use. Read once from
  /// [prefColourBlindSafe]: by [load] when the app calls it at start, else
  /// the first time a colour is asked for (from the app's SharedPreferences
  /// instance, which arrives a moment later; until then the default ramp).
  static bool get colourBlindSafe {
    if (!_known) _loadLazily();
    return _colourBlindSafe;
  }

  /// Turn the colour-blind safe ramp on or off for every caller (the
  /// setting does this; it is not saved here).
  static set colourBlindSafe(bool on) {
    _known = true;
    _colourBlindSafe = on;
  }

  /// Read [prefColourBlindSafe] from [prefs] now.
  static void load(SharedPreferences prefs) =>
      colourBlindSafe = prefs.getBool(prefColourBlindSafe) ?? false;

  static bool _loading = false;
  static void _loadLazily() {
    if (_loading) return;
    _loading = true;
    unawaited(SharedPreferences.getInstance().then<void>((prefs) {
      if (!_known) load(prefs);
    }, onError: (Object _) {}));
  }

  /// SNR decode limit used when the preset is unknown: LONG_FAST (SF11),
  /// the default preset.
  static const defaultSnrFloorDb = -17.5;

  /// Link margin (dB above the preset's decode limit) at which the ramp is
  /// fully green; 0 dB is red, half of it yellow.
  static const fullMarginDb = 20.0;

  /// Map SNR (dB) to a color by link margin: how far it is above
  /// [floorDb], the decode limit of the preset it was received on
  /// (`RadioPreset.snrFloorDb`). The same SNR means different things on
  /// different presets: -10 dB is comfortable on LONG_FAST and lost on
  /// SHORT_FAST. Red = no margin, yellow = 10 dB of margin, green = 20+.
  static Color fromSnr(double snr, {double floorDb = defaultSnrFloorDb}) =>
      fromMargin(snr - floorDb);

  /// Map a link margin (dB above the decode limit) to a color.
  static Color fromMargin(double marginDb) =>
      _gradientColor(marginDb / fullMarginDb);

  /// Map RSSI (dBm) to a color.
  /// Typical range: -140 (very weak) to -50 (very strong). At the edge of
  /// range RSSI stops falling at the receiver's noise floor (about -105
  /// dBm on a T1000-E) while SNR keeps dropping, so SNR is the better
  /// colour there.
  static Color fromRssi(int rssi) {
    final clamped = rssi.clamp(-140, -30);
    final normalized = (clamped + 140.0) / 110.0;
    return _gradientColor(normalized);
  }

  /// Green (1.0) → Yellow (0.5) → Red (0.0); the colour-blind safe ramp
  /// when [colourBlindSafe] is on.
  static Color _gradientColor(double normalized) {
    final t = normalized.clamp(0.0, 1.0);
    if (colourBlindSafe) return _cvdColor(t);
    if (t > 0.5) {
      // Green to Yellow
      final localT = (t - 0.5) * 2.0;
      return Color.lerp(
        const Color(0xFFF1C40F), // Yellow
        const Color(0xFF27AE60), // Green
        localT,
      )!;
    } else {
      // Yellow to Red
      final localT = t * 2.0;
      return Color.lerp(
        const Color(0xFFC0392B), // Red
        const Color(0xFFF1C40F), // Yellow
        localT,
      )!;
    }
  }

  /// The colour-blind safe ramp, worst (0) to best (1): the Okabe–Ito
  /// palette's vermillion, orange, yellow, sky blue and blue (M. Okabe and
  /// K. Ito, "Color Universal Design (CUD): How to make figures and
  /// presentations that are friendly to colorblind people", 2008,
  /// jfly.uni-koeln.de/color/; also Wong, "Points of view: Color
  /// blindness", Nature Methods 8:441, 2011). It runs along the
  /// blue–yellow axis that deuteranopia and protanopia keep, dark at both
  /// ends and light in the middle, so the order still reads in lightness
  /// alone; the dark ends hold up on the Bright map and the bright middle
  /// on the Night map. The four band swatches (`MarginBand.colourMarginDb`:
  /// −5, 5, 15, 20 dB) land on vermillion, orange, sky blue and blue.
  static const cvdStops = [
    Color(0xFFD55E00), // vermillion: below the limit
    Color(0xFFE69F00), // orange: weak
    Color(0xFFF0E442), // yellow: 10 dB
    Color(0xFF56B4E9), // sky blue: good
    Color(0xFF0072B2), // blue: strong
  ];

  static Color _cvdColor(double t) {
    final scaled = t * (cvdStops.length - 1);
    final i = scaled.floor().clamp(0, cvdStops.length - 2);
    return Color.lerp(cvdStops[i], cvdStops[i + 1], scaled - i)!;
  }

  /// Color for "no data" areas
  static const Color noData = Color(0xFFBBBBBB);

  /// Color for "out of range" indicator (the default ramp's red; [bad]
  /// follows the colour-blind option).
  static const Color outOfRange = Color(0xFFC0392B);

  /// Color for "in range" indicator (the default ramp's green; [good]
  /// follows the colour-blind option).
  static const Color inRange = Color(0xFF27AE60);

  /// The default ramp's yellow.
  static const Color defaultCaution = Color(0xFFF1C40F);

  /// Yes/no colours outside the ramp (answered / missed, direct / lost,
  /// strong / weak in a legend), following [colourBlindSafe]: off, exactly
  /// the default green, red and yellow; on, the safe ramp's blue,
  /// vermillion and yellow.
  static Color get good => colourBlindSafe ? cvdStops.last : inRange;
  static Color get bad => colourBlindSafe ? cvdStops.first : outOfRange;

  /// Not known either way (a relay nobody matched).
  static Color get unknown => colourBlindSafe ? cvdStops[2] : defaultCaution;
}
