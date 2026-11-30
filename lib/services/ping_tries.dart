// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math';

import '../data/database/app_database.dart' show PingCorrelation, Session;
import '../data/radio/meshtastic/meshtastic_presets.dart';
import '../data/radio/radio_preset.dart';
import '../data/radio/radio_types.dart' show RadioProtocol;
import '../utils/constants.dart';
import 'airtime_model.dart';

/// How many times a Meshtastic node sends one ping (a want_ack DM) before
/// it gives up with a local MAX_RETRANSMIT NAK: the original and two
/// retransmissions (firmware `NUM_RELIABLE_RETX = 3`, and the pending
/// packet starts at `numRetransmissions - 1`).
const maxPingTries = 3;

/// Retransmission timing constants from firmware
/// `RadioInterface::getRetransmissionMsec` at 0 % channel utilisation
/// (CWmin 3, CWmax 8, CWsize = CWmin): 2^3 + 2·8 + 2^5 = 56 slots.
const _retransmitSlots = 56;
const _retransmitFixedMs = 4500.0;

/// Slot length in symbols (firmware ≤ 2.7: NUM_SYM_CAD 2 → 2.5 symbols;
/// 2.8 uses 4.5). The shorter one makes the interval a lower bound.
const _slotSymbols = 2.5;
const _slotExtraMs = 7.6;

/// Shortest time (ms) between two sends of the same ping on [preset]:
/// `2 × packet airtime + 56 slots + 4500 ms`, a lower bound (a busy
/// channel or 2.8's longer slot only stretch it). LONG_FAST when the
/// preset is unknown, like the rest of the app.
double retransmitIntervalMs(RadioPreset? preset) {
  final p = preset ?? AirtimeModel.defaultPreset;
  final symbolMs = AirtimeModel.paramsFor(p).symbolMs;
  final slotMs = max(2.25, _slotSymbols) * symbolMs + _slotExtraMs;
  return 2 * AirtimeModel.pingAirtimeMs(p) +
      _retransmitSlots * slotMs +
      _retransmitFixedMs;
}

/// How much of the computed interval a reply must exceed to count as the
/// next send. Our ping airtime runs a little above the firmware's, so the
/// real interval can be shorter than computed (LONG_MODERATE: third-try
/// replies were recorded from 21.0 s, the computed 2 x 10.5 s; field data
/// 2026-11-19). First-try replies stay well under this (LONG_FAST 1-5 s of
/// 6.1 s, LONG_MODERATE 3-7 s of 8.9 s).
const retransmitIntervalMargin = 0.85;

/// Which send of a ping its reply answered, from the round trip:
/// `1 + floor(roundTrip / (interval x margin))`, clamped to
/// 1..[maxPingTries].
int estimateTries(int roundTripMs, double intervalMs) {
  if (intervalMs <= 0 || roundTripMs <= 0) return 1;
  final step = intervalMs * retransmitIntervalMargin;
  return (1 + (roundTripMs / step).floor()).clamp(1, maxPingTries);
}

/// First-try estimate over a set of Meshtastic pings (none for MeshCore:
/// a link check is sent once, so its answered share is already a
/// single-try rate).
///
/// Counts only pings whose sends are known: answered pings with a round
/// trip, and pings that got no reply (all [maxPingTries] sends). NAKed and
/// throttled pings never went on air; answered rows without a round trip
/// (older recordings) can't be placed and are left out.
class PingTryStats {
  /// Pings that went on air and could be classified.
  final int onAir;

  /// Of [onAir]: answered (by the base or a relay).
  final int answered;

  /// Of [answered]: answered on the first send (estimated).
  final int firstTry;

  /// Sends in total: each answered ping's estimated tries, no-reply pings
  /// [maxPingTries] each.
  final int transmissions;

  const PingTryStats({
    required this.onAir,
    required this.answered,
    required this.firstTry,
    required this.transmissions,
  });

  /// 0..1: answered on the first send, of all pings on air.
  double get firstTryRate => onAir == 0 ? 0 : firstTry / onAir;

  /// Average sends per ping on air (1..[maxPingTries]).
  double get avgTries => onAir == 0 ? 0 : transmissions / onAir;

  /// [firstTryRate] as a whole percent.
  int get firstTryPct => (100 * firstTryRate).round();

  /// From pings' stored outcome and round trip. Null for MeshCore, or when
  /// no answered ping has a round trip (nothing to estimate from).
  static PingTryStats? of(
    Iterable<({String status, int? roundTripMs})> pings, {
    RadioProtocol protocol = RadioProtocol.meshtastic,
    RadioPreset? preset,
  }) {
    if (protocol == RadioProtocol.meshcore) return null;
    final interval = retransmitIntervalMs(preset);
    var onAir = 0, answered = 0, first = 0, sends = 0;
    for (final p in pings) {
      final st = p.status;
      if (st == AckStatus.received || st == AckStatus.implicit) {
        final rt = p.roundTripMs;
        if (rt == null) continue;
        final tries = estimateTries(rt, interval);
        onAir++;
        answered++;
        sends += tries;
        if (tries == 1) first++;
      } else if (AckStatus.isNoReply(st)) {
        onAir++;
        sends += maxPingTries;
      }
      // Throttled and NAKed pings were never on air.
    }
    if (answered == 0) return null;
    return PingTryStats(
        onAir: onAir,
        answered: answered,
        firstTry: first,
        transmissions: sends);
  }

  /// Sum of several sessions' stats (nulls skipped); null when all are.
  static PingTryStats? combine(Iterable<PingTryStats?> parts) {
    PingTryStats? total;
    for (final s in parts.nonNulls) {
      total = total == null
          ? s
          : PingTryStats(
              onAir: total.onAir + s.onAir,
              answered: total.answered + s.answered,
              firstTry: total.firstTry + s.firstTry,
              transmissions: total.transmissions + s.transmissions);
    }
    return total;
  }
}

/// [PingTryStats.of] for one recorded session's ping correlations, using
/// the session's protocol and range setting.
PingTryStats? pingTryStatsForSession(
        Session session, Iterable<PingCorrelation> correlations) =>
    PingTryStats.of(
      [
        for (final c in correlations)
          (status: c.ackStatus, roundTripMs: c.roundTripMs),
      ],
      protocol: session.protocol == RadioProtocol.meshcore.name
          ? RadioProtocol.meshcore
          : RadioProtocol.meshtastic,
      preset: MeshtasticPresets.fromId(session.loraPreset),
    );

/// "First try: 62 % (estimated)".
String firstTryText(PingTryStats s) =>
    'First try: ${s.firstTryPct} % (estimated)';

/// Plain-words explanation of [firstTryText].
const firstTryExplainer = 'Your node sends each ping up to $maxPingTries '
    'times. "First try" is the share answered on the first send, estimated '
    'from how long the reply took.';

/// Average sends per ping at or above which the airtime readouts say the
/// pings are being retried.
const retriedAvgTries = 1.5;

/// "pings are being retried: about 2.1 sends each", or null under
/// [retriedAvgTries].
String? retriedNote(PingTryStats? s) =>
    s == null || s.avgTries < retriedAvgTries
        ? null
        : 'pings are being retried: about ${s.avgTries.toStringAsFixed(1)} '
            'sends each';
