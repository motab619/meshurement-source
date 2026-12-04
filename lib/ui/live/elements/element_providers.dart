// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// What the Link test meter needs beyond the live foundation: the probe's
// schedule and the last pings' outcomes. Local to the living elements
// (package C); tests override both with values.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/network_queries.dart';
import '../../../data/radio/hop_probe.dart' show ProbeMode;
import '../../../providers.dart';
import '../../../services/active_probe_service.dart';
import '../../../services/base_logger_providers.dart';
import '../../../services/live/live_alert.dart';
import '../../../utils/constants.dart';
import 'meter_logic.dart';

/// The recording's probe schedule, or null while no probe runs (idle, a
/// Survey, both beacon and pings off on MeshCore).
///
/// The interval is `ActiveProbeService.intervalSec`, which already holds
/// the airtime floor, the hop-mode stretch and MeshCore's link-check
/// interval; [PingSchedule.nextAt] is `ActiveProbeService.nextPingAt`,
/// re-read the moment it moves (`ActiveProbeService.nextPing`), so after a
/// ping the countdown starts over at once, with no faster timer.
final linkPingScheduleProvider = Provider.autoDispose<PingSchedule?>((ref) {
  final recording =
      ref.watch(activeSessionProvider.select((s) => s.valueOrNull != null));
  if (!recording) return null;
  // Re-read when the next ping time moves (every ping sent: the countdown
  // starts over at once) and on a probe mode change (the hop stretch).
  ref.watch(probeModeProvider.select((m) => m == ProbeMode.hop));
  final probe = ref.watch(activeProbeServiceProvider);
  final next = probe.nextPing;
  void moved() => ref.invalidateSelf();
  next.addListener(moved);
  ref.onDispose(() => next.removeListener(moved));
  if (!probe.isActive) return null;
  return PingSchedule(
      intervalSec: probe.intervalSec, nextAt: probe.nextPingAt);
});

/// The last [pingStripLength] pings of the recording on air, oldest
/// first: answered or missed. Empty while idle.
final recentPingMarksProvider =
    NotifierProvider.autoDispose<RecentPingMarks, List<PingMark>>(
        RecentPingMarks.new);

class RecentPingMarks extends AutoDisposeNotifier<List<PingMark>> {
  @override
  List<PingMark> build() {
    final session = ref.watch(activeSessionProvider.select((s) {
      final v = s.valueOrNull;
      return v == null || v.isNetwork ? null : (v.id, v.coverageMapId);
    }));
    if (session == null) return const [];
    final live = <PingMark>[];
    var disposed = false;
    ref.onDispose(() => disposed = true);
    ref.listen<AsyncValue<PingSample>>(pingSampleProvider, (_, next) {
      final s = next.valueOrNull;
      if (s == null) return;
      final answered = pingAnswered(s.status);
      if (answered == null) return;
      final mark = PingMark(sentAt: s.sentAt, answered: answered);
      live.add(mark);
      state = addPingMark(state, mark);
    });
    unawaited(_seed(session.$1, session.$2, live, () => disposed));
    return const [];
  }

  /// A resumed recording: its stored pings, without the one still in
  /// flight (stored as a timeout until its reply or timeout lands).
  Future<void> _seed(int sessionId, int mapId, List<PingMark> live,
      bool Function() disposed) async {
    try {
      final rows =
          await ref.read(databaseProvider).watchPingsForMap(mapId).first;
      if (disposed()) return;
      final inFlight = DateTime.now()
          .subtract(const Duration(seconds: AppConstants.defaultAckTimeoutSec));
      final earliestLive = live.isEmpty ? null : live.first.sentAt;
      var marks = <PingMark>[];
      for (final r in rows) {
        if (r.tx.sessionId != sessionId) continue;
        final status = r.correlation.ackStatus;
        if (status == AckStatus.timeout && r.tx.timestamp.isAfter(inFlight)) {
          continue;
        }
        if (earliestLive != null &&
            !r.tx.timestamp
                .isBefore(earliestLive.subtract(const Duration(seconds: 1)))) {
          continue;
        }
        final answered = pingAnswered(status);
        if (answered == null) continue;
        marks = addPingMark(
            marks, PingMark(sentAt: r.tx.timestamp, answered: answered));
      }
      for (final m in live) {
        marks = addPingMark(marks, m);
      }
      state = marks;
    } catch (e) {
      debugPrint('RecentPingMarks: seed failed: $e');
    }
  }
}

/// Rebuilds [builder] every [period] with the live clock's time while
/// [active]; no timer at all while inactive. One ticker per widget,
/// cancelled on dispose.
class LiveTicker extends ConsumerStatefulWidget {
  const LiveTicker({
    super.key,
    required this.active,
    required this.builder,
    this.period = const Duration(seconds: 1),
    this.stopAt,
  });

  final bool active;

  /// Stop ticking at this time (after one last rebuild), e.g. the end of
  /// a highlight; null = tick while [active].
  final DateTime? stopAt;
  final Duration period;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  ConsumerState<LiveTicker> createState() => _LiveTickerState();
}

class _LiveTickerState extends ConsumerState<LiveTicker> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(LiveTicker old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active ||
        old.period != widget.period ||
        old.stopAt != widget.stopAt) {
      _timer?.cancel();
      _timer = null;
      _sync();
    }
  }

  DateTime _now() => ref.read(liveClockProvider)();

  bool _past(DateTime now) {
    final stop = widget.stopAt;
    return stop != null && !now.isBefore(stop);
  }

  void _sync() {
    if (!widget.active || _timer != null || _past(_now())) return;
    _timer = Timer.periodic(widget.period, (_) {
      if (!mounted) return;
      if (_past(_now())) {
        _timer?.cancel();
        _timer = null;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, ref.watch(liveClockProvider)());
}
