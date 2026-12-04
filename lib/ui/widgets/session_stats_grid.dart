// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../../services/gps_service.dart';
import '../../services/link_asymmetry.dart';
import '../../services/ping_tries.dart';
import '../../utils/constants.dart';
import '../protocol_text.dart';
import '../theme/app_theme.dart';
import 'beacon_status.dart';
import '../panel/panel.dart';
import '../panel_screens/start/start_kit.dart';

/// GPS accuracy at or under this is "good" (green); above it amber.
const gpsGoodAccuracyM = 10.0;

/// The colour of a GPS state (new-user walkthrough 2026-11-08): green with
/// a fix of ±10 m or better, amber with a looser fix, red with no fix.
/// Unknown / not asked yet are not a problem: [StatusColors.muted].
Color gpsStateColor(StatusColors status, GpsState gps) {
  switch (gps.status) {
    case GpsStatus.fix:
      final acc = gps.accuracy;
      return gps.approximate || acc == null || acc > gpsGoodAccuracyM
          ? status.warning
          : status.ok;
    case GpsStatus.searching:
    case GpsStatus.denied:
    case GpsStatus.off:
      return status.danger;
    case GpsStatus.unknown:
    case GpsStatus.notAsked:
      return status.muted;
  }
}

/// "12:34" or "1:02:03".
String formatElapsed(Duration d) {
  if (d.isNegative) d = Duration.zero;
  String two(int v) => v.toString().padLeft(2, '0');
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// Pings of one session that were on air: answered (by the base or a
/// relay) of sent. Throttled and NAKed pings never left the radio and
/// pending ones have no outcome yet; none of them count.
({int answered, int sent}) pingTally(Iterable<PingResult> pings,
    {DateTime? now, int timeoutSec = AppConstants.defaultAckTimeoutSec}) {
  final t = now ?? DateTime.now();
  var answered = 0, sent = 0;
  for (final p in pings) {
    final st = p.correlation.ackStatus;
    if (st == AckStatus.throttled || AckStatus.isError(st)) continue;
    if (_pingPending(p, t, timeoutSec)) continue;
    sent++;
    if (st == AckStatus.received || st == AckStatus.implicit) answered++;
  }
  return (answered: answered, sent: sent);
}

/// Still waiting for its reply: no outcome yet.
bool _pingPending(PingResult p, DateTime now, int timeoutSec) =>
    p.correlation.ackEventId == null &&
    p.correlation.ackStatus == AckStatus.timeout &&
    now.difference(p.tx.timestamp).inSeconds < timeoutSec;

/// First-try estimate of one session's finished pings ([PingTryStats]);
/// null for MeshCore or without round trips.
PingTryStats? sessionPingTries(Session session, Iterable<PingResult> pings,
    {DateTime? now, int timeoutSec = AppConstants.defaultAckTimeoutSec}) {
  final t = now ?? DateTime.now();
  return pingTryStatsForSession(session, [
    for (final p in pings)
      if (!_pingPending(p, t, timeoutSec)) p.correlation,
  ]);
}

/// Pings of one session, live. Not autoDispose, like `beaconStatsProvider`
/// (a drift watch cancelled from the widget-test zone hangs `db.close`).
final sessionPingsProvider =
    StreamProvider.family<List<PingResult>, ({int mapId, int sessionId})>(
        (ref, key) {
  return ref.watch(databaseProvider).watchPingsForMap(key.mapId).map((all) => [
        for (final p in all)
          if (p.tx.sessionId == key.sessionId) p
      ]);
});

/// Out vs back SNR of one session's replies that carry both legs (MeshCore
/// traces, a base logger's answers); null with too few.
final _sessionAsymmetryProvider =
    StreamProvider.family<LinkAsymmetry?, ({int mapId, int sessionId})>(
        (ref, key) {
  return ref.watch(databaseProvider).watchEventsForMap(key.mapId).map((all) =>
      linkAsymmetryFromEvents(all.where((e) => e.sessionId == key.sessionId)));
});

/// One cell: a panel [ReadoutTile] (label, value, optional bar) with the
/// small sub-label under it.
class SessionStatCell extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  final Color? valueColor;
  final Color? subColor;

  /// 0..1 fill under the value (a share heard / answered).
  final double? bar;

  /// Draw as a little display window (live values).
  final bool lcd;

  const SessionStatCell({
    super.key,
    required this.label,
    required this.value,
    this.sub,
    this.valueColor,
    this.subColor,
    this.bar,
    this.lcd = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value${sub == null ? '' : ', $sub'}',
      excludeSemantics: true,
      child: StatTile(
        tile: ReadoutTile(
          label: label,
          value: value,
          valueColor: valueColor,
          barColor: valueColor,
          bar: bar,
          lcd: lcd,
        ),
        caption: sub,
        captionColor: subColor,
      ),
    );
  }
}

/// The details sheet's 2×2 stat grid for a Link test (new-user walkthrough
/// 2026-11-08, #1; live view 1.1): Readings · Beacons / Round trips · GPS.
/// Totals only: airtime has its own section and the elapsed time is on
/// the Live screen's mode line (one home for each fact). A ping
/// (or link check) is a round trip: the reply needs both directions. On
/// MeshCore a line under the grid compares the two legs' SNR.
class SessionStatsGrid extends ConsumerStatefulWidget {
  final Session session;
  const SessionStatsGrid({super.key, required this.session});

  @override
  ConsumerState<SessionStatsGrid> createState() => _SessionStatsGridState();
}

class _SessionStatsGridState extends ConsumerState<SessionStatsGrid> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Elapsed time, and pending pings turning into results.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final status = context.status;
    final meshCore = sessionProtocol(session) == RadioProtocol.meshcore;

    // Readings.
    final count =
        ref.watch(sessionPacketCountProvider(session.id)).valueOrNull ?? 0;
    final readings = SessionStatCell(
      key: const ValueKey('stat-readings'),
      label: 'Readings',
      value: '$count',
      sub: 'recorded',
    );

    // Beacons heard of expected.
    final kind = BeaconKind.fromDb(session.beaconKind);
    final stats = ref.watch(beaconStatsProvider(session.id)).valueOrNull;
    final pct = stats == null ? null : beaconHeardPct(stats);
    final Widget beacons;
    if (stats == null || pct == null) {
      beacons = SessionStatCell(
        key: const ValueKey('stat-beacons'),
        label: kind == BeaconKind.trace ? 'Link checks' : 'Beacons',
        value: '—',
        sub: 'none expected yet',
      );
    } else {
      final expected = stats.heard + stats.missed;
      final approx = !stats.exact && kind != BeaconKind.trace;
      beacons = SessionStatCell(
        key: const ValueKey('stat-beacons'),
        label: kind == BeaconKind.trace ? 'Link checks' : 'Beacons',
        value: '${stats.heard}/${approx ? '~' : ''}$expected',
        valueColor: heardBandColor(status, pct),
        bar: pct / 100,
        sub: '$pct % ${kind == BeaconKind.trace ? 'answered' : 'heard'}',
      );
    }

    // Pings answered of sent (on air): round trips, both legs needed.
    final Widget pingsCell;
    PingTryStats? tries;
    const pingLabel = 'Round trips';
    if (session.pingIntervalSec <= 0) {
      pingsCell = SessionStatCell(
        key: const ValueKey('stat-pings'),
        label: pingLabel,
        value: '—',
        sub: meshCore ? 'link checks off' : 'pings off',
      );
    } else {
      final pings = ref
              .watch(sessionPingsProvider(
                  (mapId: session.coverageMapId, sessionId: session.id)))
              .valueOrNull ??
          const <PingResult>[];
      final tally = pingTally(pings);
      tries = sessionPingTries(session, pings);
      final p =
          tally.sent == 0 ? null : (100 * tally.answered / tally.sent).round();
      final cell = SessionStatCell(
        key: const ValueKey('stat-pings'),
        label: pingLabel,
        value: p == null ? '—' : '${tally.answered}/${tally.sent}',
        valueColor: p == null ? null : heardBandColor(status, p),
        bar: p == null ? null : p / 100,
        sub: p == null
            ? 'every ${AppConstants.formatSeconds(session.pingIntervalSec)}'
            : '$p % came back'
                // Meshtastic only: share answered on the first send.
                '${tries == null ? '' : '\n${tries.firstTryPct} % first try (est.)'}',
      );
      pingsCell = p != null && tries != null
          ? Tooltip(
              key: const ValueKey('stat-pings-first-try'),
              message: '${firstTryText(tries)}. $firstTryExplainer',
              child: cell,
            )
          : cell;
    }

    // MeshCore only: how the base heard us vs how we heard it.
    // Whenever both legs were measured (MeshCore traces, a base logger).
    final asymmetry = session.pingIntervalSec > 0
        ? ref
            .watch(_sessionAsymmetryProvider(
                (mapId: session.coverageMapId, sessionId: session.id)))
            .valueOrNull
        : null;

    // GPS.
    final gps = ref.watch(gpsStatusProvider).valueOrNull ??
        ref.read(gpsServiceProvider).state;
    final gpsCell = SessionStatCell(
      key: const ValueKey('stat-gps'),
      label: 'GPS',
      value: gps.status == GpsStatus.fix
          ? '±${(gps.accuracy ?? 0).round()} m'
          : 'No fix',
      valueColor: gpsStateColor(status, gps),
      sub: switch (gps.status) {
        GpsStatus.fix => gps.approximate ? 'approximate' : 'fix',
        GpsStatus.searching => 'searching',
        GpsStatus.denied => 'permission off',
        GpsStatus.off => 'location off',
        GpsStatus.unknown || GpsStatus.notAsked => 'checking',
      },
    );

    return Column(
      key: const ValueKey('session-stats-grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatTileGrid(
            columns: 2, tiles: [readings, beacons, pingsCell, gpsCell]),
        if (asymmetry != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              linkAsymmetryText(asymmetry,
                  noun: probeNoun(sessionProtocol(session), plural: true)),
              key: const ValueKey('stat-asymmetry'),
              style:
                  PanelText.body(context, color: PanelColors.of(context).muted),
            ),
          ),
      ],
    );
  }
}
