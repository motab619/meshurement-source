// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math';

import '../../data/radio/radio_preset.dart';
import '../../data/radio/radio_types.dart';
import '../airtime_model.dart';
import 'network_types.dart';

/// When Network Mode sent an automatic traceroute, and to whom. Not run
/// since 2026-11-29 (Surveys ask nearby nodes instead,
/// `RepeaterDiscoveryPlanner.meshtastic`); its quiet window, gap and
/// hourly cap still set those limits.
///
/// (`docs/design/network-mode.md` Phase 3, §4 Q1). No I/O: it is told about
/// receptions, traces and channel use, and answers [ProbeDecision]s.
///
/// Rules (all decided 2026-10-22):
/// - Silence timer from the last *paintable* reception; a trace is due once
///   the quiet window has passed since that, since the last trace and since
///   the last back-off.
/// - Quiet window: 60 s on LONG_FAST scaled by the preset's airtime
///   relative to LONG_FAST ([quietWindowFor]), user-overridable, never
///   below 30 s.
/// - Target: the strongest-SNR node heard directly (0 hops) in the last
///   5 min, unless traced in the last 10 min; else the map's base; else the
///   2nd or 3rd strongest outside that cooldown. Only receptions that are
///   [NetReception.traceable] count (2026-11-29, field drives: two of
///   fourteen traces went to a node heard only on a channel we can't read,
///   or with an unknown hop count); the trace goes out on the channel the
///   target was last heard on.
/// - Nothing eligible: back off, doubling the quiet window up to 5 min (or
///   the quiet window itself when that is longer); never stops.
/// - Hop limit 1. Skipped while the radio's channel utilisation is above
///   25 %. At least 5 min between traces and at most 6 in any hour (was
///   hop limit 2 and 30 an hour until 2026-11-26, after Meshtastic LLC's
///   airtime request).
/// - Never a NodeInfo want_response probe (reply storm): only traceroutes.
class NetworkProbePlanner {
  /// The quiet window on LONG_FAST.
  static const baseQuietWindow = Duration(seconds: 60);

  /// Never quieter than this (the official apps' client floor).
  static const minQuietWindow = Duration(seconds: 30);

  /// Back-off ceiling.
  static const maxBackoff = Duration(minutes: 5);

  /// A target must have been heard directly within this.
  static const heardWithin = Duration(minutes: 5);

  /// A node traced within this isn't traced again.
  static const targetCooldown = Duration(minutes: 10);

  static const hopLimit = 1;

  /// Never two traces closer together than this, whatever the quiet window.
  static const minTraceGap = Duration(minutes: 5);

  /// Above this channel utilisation (percent) no trace goes out.
  static const busyChannelPercent = AirtimeModel.channelPoliteLimitPercent;

  /// Channel stats older than this are ignored (the radio reports about
  /// once a minute; a radio that stopped reporting must not block traces
  /// for good).
  static const channelStatsMaxAge = Duration(minutes: 5);

  /// How long a busy channel holds the next look.
  static const busyRecheck = Duration(seconds: 60);

  static const maxTracesPerHour = 6;
  static const _hour = Duration(hours: 1);

  /// How many of the strongest nodes are candidates at all.
  static const _topN = 3;

  /// The quiet window for [preset]: [override] when set, else 60 s scaled
  /// by the preset's airtime relative to LONG_FAST; [minQuietWindow] floor
  /// either way. Unknown preset = LONG_FAST.
  static Duration quietWindowFor(RadioPreset? preset, {Duration? override}) {
    final Duration w;
    if (override != null) {
      w = override;
    } else {
      final ratio = AirtimeModel.pingAirtimeMsFor(preset) /
          AirtimeModel.pingAirtimeMs(AirtimeModel.defaultPreset);
      w = Duration(seconds: (baseQuietWindow.inSeconds * ratio).round());
    }
    return w < minQuietWindow ? minQuietWindow : w;
  }

  /// Our own node (never a target).
  final int? ownNodeNum;

  /// The map's base, when it has one: the first fallback target.
  final int? baseNodeNum;

  /// The un-backed-off quiet window ([quietWindowFor]).
  final Duration quietWindow;

  /// Silence counts from here until something paintable is heard.
  final DateTime startedAt;

  NetworkProbePlanner({
    required this.startedAt,
    RadioPreset? preset,
    Duration? quietWindowOverride,
    this.ownNodeNum,
    this.baseNodeNum,
  }) : quietWindow = quietWindowFor(preset, override: quietWindowOverride);

  DateTime? _lastPaintable;
  DateTime? _lastTrace;
  DateTime? _lastBackoff;
  Duration? _backoff;
  bool _inFlight = false;
  RadioChannelStats? _stats;
  final List<DateTime> _traceTimes = [];
  final Map<int, DateTime> _tracedAt = {};

  /// Direct receptions per node: (time, snr), pruned to [heardWithin].
  final Map<int, List<(DateTime, double?)>> _direct = {};

  /// The channel index each node's latest traceable reception came in on.
  final Map<int, int> _channel = {};

  /// The quiet window in force now (doubled while backing off).
  Duration get currentWindow => _backoff ?? quietWindow;

  DateTime? get lastPaintableAt => _lastPaintable;
  DateTime? get lastTraceAt => _lastTrace;
  bool get traceInFlight => _inFlight;

  /// Traces sent in the hour before [now].
  int tracesInLastHour(DateTime now) {
    _pruneTraces(now);
    return _traceTimes.length;
  }

  /// A reception. [paintsFor] is the node it paints for (null = it doesn't
  /// paint; see `network_paintable.dart`).
  void onReception(NetReception r, {int? paintsFor}) {
    if (r.traceable && r.fromNodeNum != ownNodeNum) {
      (_direct[r.fromNodeNum] ??= []).add((r.time, r.snr));
      _channel[r.fromNodeNum] = r.channelIndex ?? 0;
    }
    if (paintsFor != null) {
      if (_lastPaintable == null || r.time.isAfter(_lastPaintable!)) {
        _lastPaintable = r.time;
      }
      _backoff = null;
      _lastBackoff = null;
    }
  }

  /// The radio's latest channel report.
  void onChannelStats(RadioChannelStats? stats) {
    if (stats == null) return;
    if (_stats == null || !stats.measuredAt.isBefore(_stats!.measuredAt)) {
      _stats = stats;
    }
  }

  /// A trace to [target] went out at [at] (it counts towards the hourly
  /// cap and the target's cooldown whatever its answer).
  void onTraceSent(int target, DateTime at) {
    _inFlight = true;
    _lastTrace = at;
    _traceTimes.add(at);
    _tracedAt[target] = at;
    _backoff = null;
    _lastBackoff = null;
  }

  /// The trace's answer (or failure) came back.
  void onTraceFinished() => _inFlight = false;

  void _pruneTraces(DateTime now) {
    _traceTimes.removeWhere((t) => now.difference(t) >= _hour);
  }

  bool _cooling(int node, DateTime now) {
    final t = _tracedAt[node];
    return t != null && now.difference(t) < targetCooldown;
  }

  /// Nodes heard directly in the last [heardWithin], strongest first
  /// (best SNR in that time; unknown SNR last), with that SNR.
  List<(int, double?)> rankedDirect(DateTime now) {
    final out = <(int, double?)>[];
    _direct.removeWhere((node, list) {
      list.removeWhere((e) => now.difference(e.$1) > heardWithin);
      if (list.isEmpty) {
        _channel.remove(node);
        return true;
      }
      double? best;
      for (final e in list) {
        final s = e.$2;
        if (s != null && (best == null || s > best)) best = s;
      }
      out.add((node, best));
      return false;
    });
    out.sort((a, b) {
      final sa = a.$2 ?? double.negativeInfinity;
      final sb = b.$2 ?? double.negativeInfinity;
      final c = sb.compareTo(sa);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
    return out;
  }

  /// Who to trace at [now], or null when nobody is eligible.
  ProbeTarget? pickTarget(DateTime now) {
    final ranked = rankedDirect(now).take(_topN).toList();
    final order = <ProbeTarget>[
      if (ranked.isNotEmpty)
        ProbeTarget(ranked[0].$1, ProbeTargetKind.strongest, ranked[0].$2,
            channel: _channel[ranked[0].$1] ?? 0),
      if (baseNodeNum != null && baseNodeNum != ownNodeNum)
        ProbeTarget(baseNodeNum!, ProbeTargetKind.base, null,
            channel: _channel[baseNodeNum!] ?? 0),
      for (var i = 1; i < ranked.length; i++)
        ProbeTarget(ranked[i].$1, ProbeTargetKind.runnerUp, ranked[i].$2,
            rank: i + 1, channel: _channel[ranked[i].$1] ?? 0),
    ];
    for (final t in order) {
      if (!_cooling(t.node, now)) return t;
    }
    return null;
  }

  /// What to do at [now]. Backing off (nothing eligible) is recorded here,
  /// so asking twice at the same moment doesn't double twice.
  ProbeDecision next(DateTime now) {
    if (_inFlight) {
      return const ProbeWait(null, ProbeWaitReason.traceInFlight);
    }

    // Silence timer.
    var anchor = startedAt;
    var reason = ProbeWaitReason.quiet;
    for (final (t, why) in [
      (_lastPaintable, ProbeWaitReason.quiet),
      (_lastTrace, ProbeWaitReason.afterTrace),
      (_lastBackoff, ProbeWaitReason.backingOff),
    ]) {
      if (t != null && t.isAfter(anchor)) {
        anchor = t;
        reason = why;
      }
    }
    final due = anchor.add(currentWindow);
    if (now.isBefore(due)) return ProbeWait(due, reason, since: anchor);

    // Minimum gap between traces.
    final last = _lastTrace;
    if (last != null && now.isBefore(last.add(minTraceGap))) {
      return ProbeWait(last.add(minTraceGap), ProbeWaitReason.afterTrace,
          since: last);
    }

    // Hourly cap.
    _pruneTraces(now);
    if (_traceTimes.length >= maxTracesPerHour) {
      final oldest = _traceTimes.reduce((a, b) => a.isBefore(b) ? a : b);
      return ProbeWait(oldest.add(_hour), ProbeWaitReason.hourlyCap);
    }

    // Busy channel.
    final s = _stats;
    if (s != null &&
        now.difference(s.measuredAt) <= channelStatsMaxAge &&
        s.channelUtilizationPercent > busyChannelPercent) {
      return ProbeWait(now.add(busyRecheck), ProbeWaitReason.channelBusy,
          channelUtilPercent: s.channelUtilizationPercent);
    }

    final target = pickTarget(now);
    if (target == null) {
      final ceiling = quietWindow > maxBackoff ? quietWindow : maxBackoff;
      final doubled = currentWindow * 2;
      _backoff = doubled > ceiling ? ceiling : doubled;
      _lastBackoff = now;
      return ProbeWait(now.add(_backoff!), ProbeWaitReason.nothingEligible,
          since: now);
    }
    return ProbeTrace(target, hopLimit);
  }
}

/// Why a target was picked.
enum ProbeTargetKind {
  /// The strongest node heard directly in the last 5 min.
  strongest,

  /// The map's base (the strongest was cooling down or nothing was heard).
  base,

  /// The 2nd or 3rd strongest ([ProbeTarget.rank]).
  runnerUp,
}

class ProbeTarget {
  final int node;
  final ProbeTargetKind kind;

  /// Best SNR it was heard with in the last 5 min (null for the base when
  /// not heard, or no SNR reported).
  final double? snr;

  /// 1 = strongest, 2, 3; null for the base.
  final int? rank;

  /// Our channel index to send the trace on: the one the target was heard
  /// on (it can only answer a channel it holds). 0 when not known.
  final int channel;

  const ProbeTarget(this.node, this.kind, this.snr,
      {int? rank, this.channel = 0})
      : rank = rank ?? (kind == ProbeTargetKind.strongest ? 1 : null);

  @override
  String toString() =>
      'ProbeTarget(!${node.toRadixString(16)} ${kind.name} snr $snr)';
}

/// What the planner answers.
sealed class ProbeDecision {
  const ProbeDecision();
}

/// Trace [target] now, with [hopLimit].
class ProbeTrace extends ProbeDecision {
  final ProbeTarget target;
  final int hopLimit;
  const ProbeTrace(this.target, this.hopLimit);

  @override
  String toString() => 'ProbeTrace($target, hops $hopLimit)';
}

enum ProbeWaitReason {
  /// Something paintable was heard less than a quiet window ago (or the
  /// drive just started).
  quiet,

  /// A trace went out less than a quiet window ago.
  afterTrace,

  /// Nothing was eligible last time; the window is doubled.
  backingOff,

  /// Nothing eligible right now (this decision started a back-off).
  nothingEligible,

  /// [NetworkProbePlanner.maxTracesPerHour] traces in the last hour.
  hourlyCap,

  /// The radio reports channel utilisation above 25 %.
  channelBusy,

  /// A trace is out; the next look is when it finishes.
  traceInFlight,
}

/// Don't trace; look again at [until] (null = when the trace in flight
/// finishes).
class ProbeWait extends ProbeDecision {
  final DateTime? until;
  final ProbeWaitReason reason;

  /// When the timer being waited out started (quiet / after trace /
  /// back-off), for "heard something 40 s ago".
  final DateTime? since;

  /// For [ProbeWaitReason.channelBusy].
  final double? channelUtilPercent;

  const ProbeWait(this.until, this.reason,
      {this.since, this.channelUtilPercent});

  /// One sentence for the user.
  String get text => switch (reason) {
        ProbeWaitReason.quiet => 'Hearing the mesh: no trace needed yet.',
        ProbeWaitReason.afterTrace => 'Waiting a little after the last trace.',
        ProbeWaitReason.backingOff ||
        ProbeWaitReason.nothingEligible =>
          'No node heard directly to trace: trying less often.',
        ProbeWaitReason.hourlyCap =>
          'Traced ${NetworkProbePlanner.maxTracesPerHour} times this hour: '
              'pausing to keep the channel free.',
        ProbeWaitReason.channelBusy =>
          'Channel busy (${max(0, channelUtilPercent ?? 0).round()} %): '
              'not adding traffic.',
        ProbeWaitReason.traceInFlight => 'Waiting for the trace to answer.',
      };

  @override
  String toString() => 'ProbeWait(${reason.name} until $until)';
}
