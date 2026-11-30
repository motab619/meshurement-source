// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../../data/database/app_database.dart';
import '../../utils/constants.dart';
import '../../utils/link_margin.dart';
import '../link_asymmetry.dart';
import '../ping_path.dart';
import '../rig_comparison.dart' show median;

// Test mesh lines on a Field Report (requirements §6: "a 'Both directions'
// line and the via-relay share, last"). Built from the same pure functions
// the map detail and Compare use (`ping_path.dart`, `link_asymmetry.dart`),
// so the card and the app give the same numbers. No names: a shared image
// says "via relay", never which node.

/// Both legs of the base's direct answers: median link margin out
/// (you → base, measured by the base: MeshCore trace or base logger) and
/// back (base → you), and how they compare.
class ReportBothWays {
  /// Median out-leg margin (dB); null when no answer measured it (a side
  /// of a comparison next to one that did).
  final double? outMarginDb;

  /// Median back-leg margin (dB); null without a direct answer with signal.
  final double? backMarginDb;

  /// Uplink vs downlink SNR over answers that carry both (the app's
  /// "Out 2.1 dB weaker than back"); null below [linkAsymmetryMinCount].
  final LinkAsymmetry? asymmetry;

  const ReportBothWays({this.outMarginDb, this.backMarginDb, this.asymmetry});

  /// Which leg is the weak side, in words; null when not enough answers
  /// carried both legs.
  String? get weakSide {
    final a = asymmetry;
    if (a == null) return null;
    if (a.aboutTheSame) return 'about the same';
    return a.medianDeltaDb < 0
        ? 'out is the weak side'
        : 'back is the weak side';
  }

  /// Short form for a narrow comparison column.
  String? get weakSideShort {
    final a = asymmetry;
    if (a == null) return null;
    if (a.aboutTheSame) return 'same';
    return a.medianDeltaDb < 0 ? 'out weaker' : 'back weaker';
  }
}

/// Where the pings on air went: direct both ways, only through a relay, or
/// no contact (timeouts and relay-only receipts). Shares of the pings on
/// air, as whole percents adding up to 100.
class ReportPathShares {
  final int onAir, direct, viaRelay, lost;

  const ReportPathShares({
    required this.onAir,
    required this.direct,
    required this.viaRelay,
    required this.lost,
  });

  /// [direct, viaRelay, lost] as whole percents (largest remainder).
  List<int> get percents => wholePercents([direct, viaRelay, lost]);
}

/// The base's direct answers among [events]/[pings] of one or more
/// sessions: the medians of each leg's margin. [scaleOf] gives a session's
/// margin scale.
ReportBothWays? reportBothWays(
  Iterable<
          ({
            List<PacketEvent> events,
            Map<int, PingCorrelation> pings,
            MarginScale scale
          })>
      sessions, {
  bool evenWithoutOut = false,
}) {
  final outs = <double>[], backs = <double>[];
  final replies = <PacketEvent>[];
  for (final s in sessions) {
    final byId = {for (final e in s.events) e.id: e};
    for (final c in s.pings.values) {
      if (c.ackStatus != AckStatus.received || c.ackEventId == null) continue;
      final reply = byId[c.ackEventId!];
      if (reply == null) continue;
      replies.add(reply);
      if (outMarginDb(reply, s.scale) case final m?) outs.add(m);
      if (backMarginDb(reply, s.scale) case final m?) backs.add(m);
    }
  }
  if (outs.isEmpty && !evenWithoutOut) return null;
  if (outs.isEmpty && backs.isEmpty) return const ReportBothWays();
  return ReportBothWays(
    outMarginDb: outs.isEmpty ? null : median(outs),
    backMarginDb: backs.isEmpty ? null : median(backs),
    asymmetry: linkAsymmetryFromEvents(replies),
  );
}

/// Path shares over the pings of one or more sessions, each with the
/// relays it recorded. Null when no session had relays or no ping went on
/// air (unless [evenWithoutRelays]).
ReportPathShares? reportPathShares(
  Iterable<
          ({
            List<PacketEvent> events,
            Map<int, PingCorrelation> pings,
            List<SessionRelay> relays
          })>
      sessions, {
  bool evenWithoutRelays = false,
}) {
  var any = false;
  var onAir = 0, direct = 0, via = 0, lost = 0;
  for (final s in sessions) {
    if (s.relays.isNotEmpty) any = true;
    final byId = {for (final e in s.events) e.id: e};
    final shares = relayPathShares([
      for (final c in s.pings.values)
        if (byId.containsKey(c.txEventId))
          pingPathOf(
              c, c.ackEventId == null ? null : byId[c.ackEventId!], s.relays),
    ], s.relays);
    onAir += shares.onAir;
    direct += shares.direct;
    via += shares.viaAnyRelay;
    lost += shares.lost;
  }
  if (!any && !evenWithoutRelays) return null;
  // A comparison side with nothing on air still gets a (zero) row, so the
  // columns line up.
  if (onAir == 0 && !evenWithoutRelays) return null;
  return ReportPathShares(
      onAir: onAir, direct: direct, viaRelay: via, lost: lost);
}
