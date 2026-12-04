// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../../../services/units.dart';

final _metres = RegExp(r'(?<![\d.])(\d[\d,]*) m(?![a-zA-Z²])');

/// [text] with every whole-metre distance the guided analysis writes
/// ("610 m", "190 m further") in the person's units (Settings → Display →
/// Units): "2,000 ft" / "0.4 mi" in miles, "1.2 km" from 1,000 m. The
/// analysis itself stays in metres (stored results and the AI digest are
/// unchanged); only what the Result screen shows is converted.
String localiseDistances(String text, {required bool miles}) =>
    text.replaceAllMapped(_metres, (m) {
      final v = double.tryParse(m.group(1)!.replaceAll(',', ''));
      if (v == null) return m.group(0)!;
      if (!miles && v < 1000) return m.group(0)!;
      return formatDistance(v, miles: miles);
    });
