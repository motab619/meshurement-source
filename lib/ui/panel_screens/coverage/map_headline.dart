// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../../data/database/app_database.dart';
import '../../../data/radio/radio_types.dart' show RadioProtocol;
import '../../../utils/constants.dart';
import '../../panel/panel.dart';
import '../../protocol_text.dart';

/// The Link test map's headline, in the screen's one LCD: the median link
/// margin of the shown sessions' base → you readings (with the margin
/// meter), how many sessions are shown, readings, and round trips that
/// came back.
class MapHeadline extends StatelessWidget {
  const MapHeadline({
    super.key,
    required this.sessionsShown,
    required this.sessionsTotal,
    required this.readings,
    required this.margins,
    required this.pings,
    required this.isPending,
    required this.probeProtocol,
  });

  final int sessionsShown, sessionsTotal, readings;

  /// Link margins (dB) of the shown base → you readings.
  final List<double> margins;
  final List<PingResult> pings;
  final bool Function(PingResult) isPending;
  final RadioProtocol probeProtocol;

  @override
  Widget build(BuildContext context) {
    final sorted = [...margins]..sort();
    final median = sorted.isEmpty ? null : sorted[sorted.length ~/ 2];
    // Round trips on air (not pending, not throttled, not NAKed): how many
    // came back from the base.
    var onAir = 0, back = 0;
    for (final p in pings) {
      if (isPending(p)) continue;
      final st = p.correlation.ackStatus;
      if (st == AckStatus.throttled ||
          (AckStatus.isError(st) && !AckStatus.isNoReply(st))) {
        continue;
      }
      onAir++;
      if (st == AckStatus.received) back++;
    }
    String signed(double v) {
      final r = v.round();
      return r > 0 ? '+$r' : (r < 0 ? '−${-r}' : '0');
    }

    return LcdReadout(
      key: const ValueKey('map-headline'),
      big: median == null ? 'NO READINGS' : signed(median),
      bigUnit: median == null ? null : 'dB median margin',
      lines: [
        LcdLine('Sessions', '$sessionsShown of $sessionsTotal shown'),
        LcdLine('Readings', '$readings'),
        if (onAir > 0)
          LcdLine(probeNoun(probeProtocol, plural: true),
              '$back of $onAir came back'),
      ],
      child: median == null ? null : SMeter.margin(marginDb: median),
    );
  }
}
