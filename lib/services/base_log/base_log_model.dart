// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The base log's arithmetic, pure (test mesh requirements §4, phase T4):
// per-minute summaries, counter deltas and the unreadable share. No timers,
// no database.

import 'dart:math' as math;

const minute = Duration(minutes: 1);

/// The start of [t]'s UTC minute.
DateTime minuteOf(DateTime t) {
  final ms = t.toUtc().millisecondsSinceEpoch;
  return DateTime.fromMillisecondsSinceEpoch(ms - ms % 60000, isUtc: true);
}

double? median(List<num> xs) {
  if (xs.isEmpty) return null;
  final s = [for (final x in xs) x.toDouble()]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
}

/// Nearest-rank [p]th percentile.
double? percentile(List<num> xs, double p) {
  if (xs.isEmpty) return null;
  final s = [for (final x in xs) x.toDouble()]..sort();
  final rank = (p / 100 * s.length).ceil().clamp(1, s.length);
  return s[rank - 1];
}

/// One counter sample, as the summaries need it (a [RadioCounters] or a
/// stored row).
class CounterPoint {
  final DateTime at;
  final int? uptimeS;
  final int? packetsRx;
  final int? packetsRxBad;
  final int? rxDupe;
  final int? txRelay;
  final int? txRelayCanceled;
  final int? packetsTx;
  final int? txDropped;
  final int? onlineNodes;
  final int? noiseFloorDbm;

  const CounterPoint({
    required this.at,
    this.uptimeS,
    this.packetsRx,
    this.packetsRxBad,
    this.rxDupe,
    this.txRelay,
    this.txRelayCanceled,
    this.packetsTx,
    this.txDropped,
    this.onlineNodes,
    this.noiseFloorDbm,
  });
}

/// Changes in the node's counters between two samples; a counter is null
/// when either sample lacks it or it went down.
class CounterDeltas {
  final int spanS;
  final int? packetsRx;
  final int? packetsRxBad;
  final int? rxDupe;
  final int? txRelay;
  final int? txRelayCanceled;
  final int? packetsTx;
  final int? txDropped;

  const CounterDeltas({
    required this.spanS,
    this.packetsRx,
    this.packetsRxBad,
    this.rxDupe,
    this.txRelay,
    this.txRelayCanceled,
    this.packetsTx,
    this.txDropped,
  });
}

/// [b] − [a]; null without [a] or across a node restart (uptime went down).
CounterDeltas? counterDeltas(CounterPoint? a, CounterPoint b) {
  if (a == null) return null;
  if (a.uptimeS != null && b.uptimeS != null && b.uptimeS! < a.uptimeS!) {
    return null;
  }
  int? d(int? x, int? y) => x == null || y == null || y < x ? null : y - x;
  return CounterDeltas(
    spanS: (b.at.difference(a.at).inMilliseconds / 1000).round(),
    packetsRx: d(a.packetsRx, b.packetsRx),
    packetsRxBad: d(a.packetsRxBad, b.packetsRxBad),
    rxDupe: d(a.rxDupe, b.rxDupe),
    txRelay: d(a.txRelay, b.txRelay),
    txRelayCanceled: d(a.txRelayCanceled, b.txRelayCanceled),
    packetsTx: d(a.packetsTx, b.packetsTx),
    txDropped: d(a.txDropped, b.txDropped),
  );
}

/// Fewest packets the node must have received for [unreadableShare].
const unreadableMinRx = 30;

/// Above this share, a busy frequency reads as interference or another
/// group's nodes rather than congestion.
const unreadableInterference = 0.5;

/// Share (0..1) of what the node received that it couldn't read: 1 − (packets the app was handed + duplicates) ÷ packets
/// received, over two counter samples. Null with fewer than
/// [unreadableMinRx] received packets, or without the counters.
double? unreadableShare(CounterDeltas? d, int phonePackets) {
  final rx = d?.packetsRx;
  if (d == null || rx == null || rx < unreadableMinRx) return null;
  final readable = phonePackets + (d.rxDupe ?? 0);
  return (1 - readable / rx).clamp(0.0, 1.0).toDouble();
}

/// The two samples [unreadableShare] uses at [now]: the newest, within [span] of [now], and the oldest at
/// least [minSpan] older than it within [span] + [minSpan]. Null without
/// two such samples. [samples] oldest first.
(CounterPoint, CounterPoint)? counterWindow(
  List<CounterPoint> samples,
  DateTime now, {
  Duration span = const Duration(minutes: 15),
  Duration minSpan = const Duration(minutes: 3),
}) {
  if (samples.isEmpty) return null;
  final newest = samples.last;
  if (now.difference(newest.at) > span) return null;
  for (final c in samples) {
    if (c.at.isBefore(now.subtract(span + minSpan))) continue;
    if (newest.at.difference(c.at) >= minSpan) return (c, newest);
  }
  return null;
}

/// Unreadable share over a whole stretch (the merged report): first and
/// last counter sample (both from the same node run), packets heard
/// between them.
double? unreadableShareOver(
    List<CounterPoint> samples, int Function(DateTime from, DateTime to) heard,
    {Duration minSpan = const Duration(minutes: 3)}) {
  if (samples.length < 2) return null;
  // The longest stretch without a restart, ending at the last sample.
  var start = samples.length - 1;
  while (
      start > 0 && counterDeltas(samples[start - 1], samples[start]) != null) {
    start--;
  }
  final a = samples[start];
  final b = samples.last;
  if (b.at.difference(a.at) < minSpan) return null;
  return unreadableShare(counterDeltas(a, b), heard(a.at, b.at));
}

/// One packet as the minute summary counts it.
class MinutePacket {
  final DateTime at;
  final int from;
  final String type;
  final int? hops;
  final double? snr;
  final bool stranger;

  const MinutePacket({
    required this.at,
    required this.from,
    required this.type,
    this.hops,
    this.snr,
    this.stranger = false,
  });
}

/// A closed minute.
class MinuteSummary {
  final DateTime start;
  final int packets;
  final Map<String, int> types;
  final int distinctSenders;
  final int strangers;

  /// 0, 1, 2, 3, 4+, unknown.
  final List<int> hops;
  final double? relayedPct;
  final double? snrMedian;
  final double? snrP10;
  final double? channelUtilPct;
  final double? airUtilTxPct;
  final CounterDeltas? counters;
  final int? onlineNodes;
  final int? noiseFloorDbm;

  const MinuteSummary({
    required this.start,
    required this.packets,
    required this.types,
    required this.distinctSenders,
    required this.strangers,
    required this.hops,
    this.relayedPct,
    this.snrMedian,
    this.snrP10,
    this.channelUtilPct,
    this.airUtilTxPct,
    this.counters,
    this.onlineNodes,
    this.noiseFloorDbm,
  });
}

/// Builds minute summaries from packets and counter samples as they come.
class MinuteModel {
  DateTime? _start;
  int _packets = 0;
  final Map<String, int> _types = {};
  final Set<int> _senders = {};
  final Set<int> _strangers = {};
  final List<int> _hops = List.filled(6, 0);
  int _relayed = 0;
  final List<double> _snrs = [];

  /// Latest channel figures (DeviceMetrics, channel stats or counters).
  double? channelUtilPct;
  double? airUtilTxPct;

  final List<CounterPoint> _counters = [];
  CounterPoint? _lastCounterUsed;

  /// Counter samples kept (2 h), oldest first, for [counterWindow].
  List<CounterPoint> get counters => List.unmodifiable(_counters);

  /// Packets counted per closed minute, recent ones (2 h), for the
  /// unreadable share.
  final Map<DateTime, int> packetsByMinute = {};

  void setLoad(double? channelUtil, double? airUtilTx) {
    if (channelUtil != null) channelUtilPct = channelUtil;
    if (airUtilTx != null) airUtilTxPct = airUtilTx;
  }

  /// Take one packet; returns the minute it closed, if it starts a new one.
  MinuteSummary? add(MinutePacket p) {
    final m = minuteOf(p.at);
    MinuteSummary? closed;
    final s = _start;
    if (s != null && m.isAfter(s)) closed = _close(m);
    _start ??= m;
    _packets++;
    _types[p.type] = (_types[p.type] ?? 0) + 1;
    _senders.add(p.from);
    if (p.stranger) _strangers.add(p.from);
    final h = p.hops;
    if (h == null) {
      _hops[5]++;
    } else {
      _hops[math.min(4, h)]++;
      if (h > 0) _relayed++;
    }
    if (p.snr != null) _snrs.add(p.snr!);
    return closed;
  }

  void addCounters(CounterPoint c) {
    _counters.add(c);
    final keepFrom = c.at.subtract(const Duration(hours: 2));
    while (_counters.length > 2 && _counters[1].at.isBefore(keepFrom)) {
      _counters.removeAt(0);
    }
  }

  /// Close the minute in progress when the clock has passed it (call on a
  /// timer, so quiet minutes close too).
  MinuteSummary? tick(DateTime now) {
    final m = minuteOf(now);
    final s = _start;
    if (s != null && m.isAfter(s)) return _close(m);
    _start ??= m;
    return null;
  }

  /// Flush the minute in progress (stop): a partial minute.
  MinuteSummary? closeNow(DateTime now) =>
      _start == null ? null : _close(minuteOf(now).add(minute));

  MinuteSummary _close(DateTime nextStart) {
    final start = _start!;
    final end = start.add(minute);
    final known = _hops[0] + _hops[1] + _hops[2] + _hops[3] + _hops[4];
    CounterPoint? latest;
    for (final c in _counters.reversed) {
      if (c.at.isBefore(end)) {
        latest = c;
        break;
      }
    }
    CounterDeltas? deltas;
    if (latest != null && !identical(latest, _lastCounterUsed)) {
      deltas = counterDeltas(_lastCounterUsed, latest);
      _lastCounterUsed = latest;
    }
    final summary = MinuteSummary(
      start: start,
      packets: _packets,
      types: Map.of(_types),
      distinctSenders: _senders.length,
      strangers: _strangers.length,
      hops: List.of(_hops),
      relayedPct: known > 0 ? _relayed / known * 100 : null,
      snrMedian: median(_snrs),
      snrP10: percentile(_snrs, 10),
      channelUtilPct: channelUtilPct,
      airUtilTxPct: airUtilTxPct,
      counters: deltas,
      onlineNodes: latest?.onlineNodes,
      noiseFloorDbm: latest?.noiseFloorDbm,
    );
    packetsByMinute[start] = _packets;
    final keepFrom = start.subtract(const Duration(hours: 2));
    packetsByMinute.removeWhere((k, _) => k.isBefore(keepFrom));
    _start = nextStart;
    _packets = 0;
    _types.clear();
    _senders.clear();
    _strangers.clear();
    _hops.fillRange(0, 6, 0);
    _relayed = 0;
    _snrs.clear();
    return summary;
  }

  /// Packets in closed minutes from [from] to [to] (minutes starting at or after [from] and ending by the
  /// minute of [to]).
  int packetsBetween(DateTime from, DateTime to) {
    var n = 0;
    for (final e in packetsByMinute.entries) {
      if (!e.key.isBefore(from) && !e.key.isAfter(to)) n += e.value;
    }
    return n;
  }

  /// The unreadable share now, or null when the counters can't tell.
  double? unreadableNow(DateTime now) {
    final w = counterWindow(_counters, now);
    if (w == null) return null;
    return unreadableShare(
        counterDeltas(w.$1, w.$2), packetsBetween(w.$1.at, w.$2.at));
  }
}
