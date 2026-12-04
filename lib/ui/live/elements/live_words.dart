// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Wording shared by the living elements and the logbook (pure Dart).

import '../../../data/radio/mesh_radio.dart';
import '../../../services/live/live_reading.dart';
import '../../../utils/link_margin.dart';

/// "4:07" (minutes:seconds), "1:04:07" from an hour.
String clockText(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$ss';
  return '$m:$ss';
}

/// An age for a display: "8 s" under a minute, else [clockText] ("6:12").
String agoText(Duration d) {
  if (d.isNegative) d = Duration.zero;
  if (d.inSeconds < 60) return '${d.inSeconds} s';
  return clockText(d);
}

/// An age for VoiceOver: "8 seconds", "6 minutes", "1 hour 5 minutes".
String spokenDuration(Duration d) {
  if (d.isNegative) d = Duration.zero;
  String n(int v, String unit) => '$v $unit${v == 1 ? '' : 's'}';
  if (d.inSeconds < 60) return n(d.inSeconds, 'second');
  if (d.inMinutes < 60) return n(d.inMinutes, 'minute');
  final m = d.inMinutes % 60;
  return m == 0
      ? n(d.inHours, 'hour')
      : '${n(d.inHours, 'hour')} ${n(m, 'minute')}';
}

/// "+14" / "-3" (whole dB, sign always shown).
String marginNumber(double db) {
  final r = db.round();
  return r >= 0 ? '+$r' : '-${r.abs()}';
}

/// "+14 dB".
String marginDbText(double db) => '${marginNumber(db)} dB';

/// The band word for a readout: "GOOD", "BELOW LIMIT".
String bandWord(MarginBand b) => b.label.toUpperCase();

/// "good, plus 14 decibels" for VoiceOver.
String spokenMargin(double db) {
  final r = db.round();
  final band = MarginBand.of(db).label.toLowerCase();
  return '$band, ${r >= 0 ? 'plus' : 'minus'} ${r.abs()} decibels';
}

/// "MT" / "MC": the small factual mesh tag on a row.
String meshShortTag(RadioProtocol p) =>
    p == RadioProtocol.meshcore ? 'MC' : 'MT';

/// How a reading reached the phone: "direct", "via Solar" (the relay is
/// known by rule D2), "via relay", or '' when the hops are unknown.
String pathText(LiveReading r) {
  if (r.direct) return 'direct';
  if (r.viaRelay) {
    final relay = r.relayLabel;
    return relay == null || relay.isEmpty ? 'via relay' : 'via $relay';
  }
  return '';
}

/// "15:42" (24 h, local), the logbook's time column.
String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
