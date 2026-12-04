// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The living elements' pure rules: how a reading ages on the meter, the
// ping schedule's line, the answered / missed strip, the highlight window.

import 'dart:math' as math;

import '../../../services/live/live_reading.dart';
import '../../../utils/constants.dart';
import 'live_words.dart';

// ─── Decay ─────────────────────────────────────────────

/// How old the meter's reading looks. Visual only: the needle stays at the
/// measured value, it only dims (never drifts toward a value nobody
/// measured).
enum MeterFreshness {
  /// Within one probe interval (and a reply's slack): the link as it is.
  fresh,

  /// One or two intervals without a newer reading: dimmed.
  aging,

  /// Past three intervals (the out-of-range rule's three misses): a ghost.
  old,
}

/// Slack after an interval before a reading counts as aging: the reply to
/// the next ping takes a moment.
const meterFreshSlack = Duration(seconds: 10);

/// [MeterFreshness] of a reading [age] old when one is expected every
/// [intervalSec] seconds (60 when unknown).
MeterFreshness meterFreshness(Duration age, {int? intervalSec}) {
  final i = Duration(seconds: math.max(intervalSec ?? 60, 5));
  if (age <= i + meterFreshSlack) return MeterFreshness.fresh;
  if (age <= i * 3 + meterFreshSlack) return MeterFreshness.aging;
  return MeterFreshness.old;
}

/// Opacity of the value, the lit segments and the needle.
double meterOpacity(MeterFreshness f) => switch (f) {
      MeterFreshness.fresh => 1.0,
      MeterFreshness.aging => 0.6,
      MeterFreshness.old => 0.42,
    };

// ─── Schedule ──────────────────────────────────────────

/// When the probe sends next. [intervalSec] is the effective interval
/// (`ActiveProbeService.intervalSec`: the floor, the hop-mode stretch and
/// MeshCore's beacon / link-check interval already applied). [nextAt] is
/// the next send time when the probe says it; null when it doesn't (the
/// line then gives the interval, never an invented countdown).
class PingSchedule {
  final int intervalSec;
  final DateTime? nextAt;

  const PingSchedule({required this.intervalSec, this.nextAt});

  /// Time left to [nextAt] at [now]; null without [nextAt].
  Duration? countdown(DateTime now) {
    final n = nextAt;
    if (n == null) return null;
    final d = n.difference(now);
    return d.isNegative ? Duration.zero : d;
  }

  /// "next 0:13", else "every 60 s" / "every 2 min".
  String text(DateTime now) {
    final left = countdown(now);
    if (left != null) return 'next ${clockText(left)}';
    return 'every ${intervalText(intervalSec)}';
  }

  /// "next ping in 13 seconds" / "a ping every 60 seconds".
  String spoken(DateTime now, {String noun = 'ping'}) {
    final left = countdown(now);
    if (left != null) return 'next $noun in ${spokenDuration(left)}';
    return 'a $noun every ${spokenDuration(Duration(seconds: intervalSec))}';
  }

  @override
  bool operator ==(Object other) =>
      other is PingSchedule &&
      other.intervalSec == intervalSec &&
      other.nextAt == nextAt;

  @override
  int get hashCode => Object.hash(intervalSec, nextAt);
}

/// "60 s", "2 min", "1:30" (minutes).
String intervalText(int sec) {
  if (sec < 120) return '$sec s';
  if (sec % 60 == 0) return '${sec ~/ 60} min';
  return '${clockText(Duration(seconds: sec))} min';
}

// ─── Answered / missed strip ───────────────────────────

/// One ping (or link check) on air and how it ended.
class PingMark {
  final DateTime sentAt;
  final bool answered;

  const PingMark({required this.sentAt, required this.answered});

  @override
  bool operator ==(Object other) =>
      other is PingMark && other.sentAt == sentAt && other.answered == answered;

  @override
  int get hashCode => Object.hash(sentAt, answered);
}

/// How many pings the strip shows.
const pingStripLength = 10;

/// Whether a ping with outcome [status] was answered (true), went on air
/// without an answer (false: a timeout, a no-reply NAK, or only a relay's
/// receipt), or never went on air (null: NAKed, throttled; not on the
/// strip).
bool? pingAnswered(String status) {
  if (status == AckStatus.received) return true;
  if (status == AckStatus.implicit || AckStatus.isNoReply(status)) {
    return false;
  }
  return null;
}

/// [marks] plus [mark], oldest first, the last [pingStripLength] kept.
List<PingMark> addPingMark(List<PingMark> marks, PingMark mark) {
  final out = [...marks, mark]..sort((a, b) => a.sentAt.compareTo(b.sentAt));
  return out.length <= pingStripLength
      ? out
      : out.sublist(out.length - pingStripLength);
}

/// The MISS lamp: the latest ping on the strip got no reply.
bool missLampOn(List<PingMark> marks) =>
    marks.isNotEmpty && !marks.last.answered;

// ─── Highlight ─────────────────────────────────────────

/// How long a new reading is highlighted on the Survey element.
const readingHighlightFor = Duration(seconds: 3);

/// How long the logbook's newest row stays highlighted.
const logbookHighlightFor = Duration(seconds: 5);

/// Whether [r] is new enough at [now] to be highlighted for [window].
bool isHighlighted(LiveReading? r, DateTime now,
        {Duration window = readingHighlightFor}) =>
    r != null && r.age(now) < window;

/// From this age a Survey's last reading reads as a quiet spell
/// ("Last heard 6:12 ago · 1.8 mi since").
const surveyQuietAfter = Duration(minutes: 2);
