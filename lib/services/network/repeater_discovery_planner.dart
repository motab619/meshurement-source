// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../airtime_model.dart';
import '../../data/radio/radio_preset.dart';
import 'network_probe_planner.dart';
import 'network_types.dart';

/// What the planner decided.
sealed class DiscoveryDecision {
  const DiscoveryDecision();
}

/// Not now; [text] says why, in one sentence.
final class DiscoveryWait extends DiscoveryDecision {
  final String text;
  const DiscoveryWait(this.text);
}

/// Ask the repeaters in range now.
final class DiscoverNow extends DiscoveryDecision {
  const DiscoverNow();
}

/// When a MeshCore Survey asks the repeaters within direct range to answer
/// (zero-hop node discovery, docs/design/meshcore.md §11; Andy 2026-11-29:
/// on by default, an option). Pure: the runner feeds it receptions and
/// asks it every few seconds.
///
/// Only where the mesh tells us nothing (passive listening maps nothing on
/// a quiet mesh) and lightly, since every repeater answers at most 4
/// requests in 2 minutes, shared with every other wardriver near it:
/// - quiet: no node heard directly (0 hops, not our own) for [quietFor],
///   counted from the start of the drive too;
/// - at least [minGap] and [minMoveM] metres since the last request (a
///   stop, or a crawl in traffic, asks once);
/// - at most [maxPerHour] in any hour;
/// - none while the channel is more than
///   [AirtimeModel.channelPoliteLimitPercent] busy, and none without a GPS
///   fix (an answer with no position maps nothing).
///
/// The same rules time a Meshtastic Survey's zero-hop broadcast trace
/// route ([RepeaterDiscoveryPlanner.meshtastic], 2026-11-29, replacing the
/// targeted automatic trace): its quiet window, gap and hourly cap are the
/// old automatic traces' (`NetworkProbePlanner.quietWindowFor`,
/// `minTraceGap`, `maxTracesPerHour`: 5 min apart, 6 an hour), so the
/// requests sent never outnumber the traces they replace. Stale channel
/// figures are the caller's to drop.
class RepeaterDiscoveryPlanner {
  /// MeshCore's limits (the defaults).
  static const quietFor = Duration(minutes: 2);
  static const minGap = Duration(seconds: 60);
  static const minMoveM = 250.0;
  static const maxPerHour = 30;

  /// No node heard directly for this long before asking.
  final Duration quiet;

  /// At least this long between two requests.
  final Duration gap;

  /// At least this far (m) from where the last request got no answer.
  final double moveM;

  /// At most this many requests in any hour.
  final int hourCap;

  final Set<int> _own;
  DateTime _lastDirect;
  DateTime? _lastSent;
  double? _sentLat, _sentLon;
  final List<DateTime> _sent = [];

  RepeaterDiscoveryPlanner({
    required DateTime startedAt,
    Set<int> own = const {},
    this.quiet = quietFor,
    this.gap = minGap,
    this.moveM = minMoveM,
    this.hourCap = maxPerHour,
  })  : _own = own,
        _lastDirect = startedAt;

  /// A Meshtastic Survey's nearby-nodes trace: quiet for the drive's quiet
  /// window ([NetworkProbePlanner.quietWindowFor] of [preset], or the
  /// user's [quietWindowOverride]), then at most
  /// [NetworkProbePlanner.maxTracesPerHour] an hour,
  /// [NetworkProbePlanner.minTraceGap] apart and [minMoveM] from the last.
  factory RepeaterDiscoveryPlanner.meshtastic({
    required DateTime startedAt,
    Set<int> own = const {},
    RadioPreset? preset,
    Duration? quietWindowOverride,
  }) =>
      RepeaterDiscoveryPlanner(
        startedAt: startedAt,
        own: own,
        quiet: NetworkProbePlanner.quietWindowFor(preset,
            override: quietWindowOverride),
        gap: NetworkProbePlanner.minTraceGap,
        hourCap: NetworkProbePlanner.maxTracesPerHour,
      );

  /// When a node was last heard directly (or the drive started).
  DateTime get lastDirect => _lastDirect;

  /// Requests in the hour before [now].
  int sentInLastHour(DateTime now) =>
      _sent.where((t) => now.difference(t) < const Duration(hours: 1)).length;

  void onReception(NetReception r) {
    if (r.hops != 0 || r.fromNodeNum == 0 || _own.contains(r.fromNodeNum)) {
      return;
    }
    _heardAny = true;
    if (r.time.isAfter(_lastDirect)) _lastDirect = r.time;
  }

  void onSent(DateTime at, double lat, double lon) {
    _lastSent = at;
    _sentLat = lat;
    _sentLon = lon;
    _sent
      ..add(at)
      ..removeWhere((t) => at.difference(t) >= const Duration(hours: 1));
  }

  /// A request sent before this planner existed (the app restarted, or a
  /// setting changed mid-drive): counts towards the gap and the hourly
  /// cap; where it was sent is not known, so it sets no distance.
  void onSentEarlier(DateTime at) {
    if (_lastSent == null || at.isAfter(_lastSent!)) {
      _lastSent = at;
      _sentLat = _sentLon = null;
    }
    _sent.add(at);
  }

  /// The send times of the last hour before [now] (to keep across a
  /// restart).
  List<DateTime> sentTimes(DateTime now) => [
        for (final t in _sent)
          if (now.difference(t) < const Duration(hours: 1)) t
      ];

  DiscoveryDecision decide({
    required DateTime now,
    double? lat,
    double? lon,
    double? channelUtilPercent,
  }) {
    if (lat == null || lon == null) {
      return const DiscoveryWait('Waiting for a GPS fix.');
    }
    final busy = channelUtilPercent;
    if (busy != null && busy > AirtimeModel.channelPoliteLimitPercent) {
      return DiscoveryWait('The channel is ${busy.round()} % busy: '
          'not asking.');
    }
    final silent = now.difference(_lastDirect);
    if (silent < quiet) {
      return DiscoveryWait(!_heardAny
          ? 'Listening first (${_secs(silent)} of ${_secs(quiet)}).'
          : 'Heard a node directly ${_secs(silent)} ago: no need to ask.');
    }
    if (sentInLastHour(now) >= hourCap) {
      return DiscoveryWait('Asked $hourCap times this hour: waiting.');
    }
    final last = _lastSent;
    if (last != null) {
      final since = now.difference(last);
      if (since < gap) {
        return DiscoveryWait('Asked ${_secs(since)} ago: waiting.');
      }
      final sentLat = _sentLat, sentLon = _sentLon;
      if (sentLat != null &&
          sentLon != null &&
          geoDistanceM(sentLat, sentLon, lat, lon) < moveM) {
        return DiscoveryWait('No answer here: asking again after '
            '${moveM.round()} m.');
      }
    }
    return const DiscoverNow();
  }

  /// A node was heard directly this drive ("listening first" until then).
  bool _heardAny = false;

  static String _secs(Duration d) {
    final s = d.inSeconds;
    return s < 120 ? '$s s' : '${(s / 60).round()} min';
  }
}
