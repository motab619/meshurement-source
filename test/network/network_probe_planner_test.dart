// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/services/network/network_probe_planner.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';

import 'net_fixtures.dart';

typedef P = NetworkProbePlanner;

void main() {
  const a = 0xa1, b = 0xb2, c = 0xc3, d = 0xd4, base = 0xba5e, me = 0x1e;

  /// Feed a direct reception (direct packets always paint).
  void hear(P p, num s, int node, double snr) =>
      p.onReception(rx(s, node, snr: snr), paintsFor: node);

  ProbeWait wait(ProbeDecision d) => d as ProbeWait;
  ProbeTrace trace(ProbeDecision d) => d as ProbeTrace;

  /// Ask at [s] and, when it says trace, send it and finish it.
  ProbeDecision step(P p, num s) {
    final d = p.next(sec(s));
    if (d is ProbeTrace) {
      p.onTraceSent(d.target.node, sec(s));
      p.onTraceFinished();
    }
    return d;
  }

  group('quiet window', () {
    test('60 s on LONG_FAST, and when the preset is unknown', () {
      expect(P.quietWindowFor(MeshtasticPresets.longFast),
          const Duration(seconds: 60));
      expect(P.quietWindowFor(null), const Duration(seconds: 60));
    });

    test('scaled by airtime relative to LONG_FAST', () {
      final slow = P.quietWindowFor(MeshtasticPresets.longSlow);
      final moderate = P.quietWindowFor(MeshtasticPresets.longModerate);
      expect(slow.inSeconds, greaterThan(180));
      expect(moderate.inSeconds, greaterThan(60));
      expect(moderate, lessThan(slow));
    });

    test('never below 30 s on fast presets', () {
      expect(P.quietWindowFor(MeshtasticPresets.shortTurbo),
          const Duration(seconds: 30));
      expect(P.quietWindowFor(MeshtasticPresets.mediumFast),
          const Duration(seconds: 30));
    });

    test('the user override wins, still floored at 30 s', () {
      expect(
          P.quietWindowFor(MeshtasticPresets.longSlow,
              override: const Duration(seconds: 45)),
          const Duration(seconds: 45));
      expect(P.quietWindowFor(null, override: const Duration(seconds: 5)),
          const Duration(seconds: 30));
    });
  });

  group('silence timer', () {
    test('counts from the start, then from the last paintable reception', () {
      final p = P(startedAt: t0);
      expect(wait(p.next(sec(30))).until, sec(60));
      expect(wait(p.next(sec(30))).reason, ProbeWaitReason.quiet);
      hear(p, 40, a, 5);
      final w = wait(p.next(sec(60)));
      expect(w.until, sec(100));
      expect(w.since, sec(40));
      final go = trace(p.next(sec(100)));
      expect(go.target.node, a);
      expect(go.hopLimit, 1);
    });

    test('a reception that does not paint leaves the timer running', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 5);
      p.onReception(rx(50, 0xdead, hops: 1, relay: 0x77), paintsFor: null);
      expect(trace(p.next(sec(60))).target.node, a);
    });

    test('a relayed reception that paints restarts it', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 5);
      p.onReception(rx(50, 0xdead, hops: 1, relay: a), paintsFor: a);
      expect(wait(p.next(sec(60))).until, sec(110));
    });

    test('after a trace the next waits a quiet window from it', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 5);
      hear(p, 0, b, 3);
      expect(trace(step(p, 60)).target.node, a);
      final w = wait(p.next(sec(90)));
      expect(w.reason, ProbeWaitReason.afterTrace);
      expect(w.until, sec(120));
      // The quiet window has passed, but traces are 5 min apart.
      final gap = wait(p.next(sec(120)));
      expect(gap.reason, ProbeWaitReason.afterTrace);
      expect(gap.until, sec(360));
      p.onReception(rx(300, b, snr: 3), paintsFor: null); // still heard
      expect(trace(p.next(sec(360))).target.node, b);
    });

    test('in flight: no new decision until it finishes', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 5);
      final d = trace(p.next(sec(60)));
      p.onTraceSent(d.target.node, sec(60));
      final w = wait(p.next(sec(200)));
      expect(w.reason, ProbeWaitReason.traceInFlight);
      expect(w.until, isNull);
      expect(p.traceInFlight, isTrue);
      p.onTraceFinished();
      expect(p.next(sec(200)), isA<ProbeWait>(),
          reason: 'a was just traced: cooling, nobody else eligible');
    });

    test('user override sets the window', () {
      final p =
          P(startedAt: t0, quietWindowOverride: const Duration(seconds: 45));
      expect(wait(p.next(sec(0))).until, sec(45));
    });

    test('a slow preset waits longer', () {
      final p = P(startedAt: t0, preset: MeshtasticPresets.longSlow);
      hear(p, 0, a, 5);
      expect(p.quietWindow.inSeconds, greaterThan(180));
      expect(p.next(sec(60)), isA<ProbeWait>());
      final due = p.quietWindow.inSeconds;
      p.onReception(rx(due - 10, a, snr: 5), paintsFor: null);
      expect(p.next(sec(due - 1)), isA<ProbeWait>());
      expect(trace(p.next(sec(due))).target.node, a);
    });
  });

  group('target', () {
    test('strongest SNR heard directly in the last 5 min', () {
      final p = P(startedAt: t0);
      hear(p, 0, d, 12); // 5 min 1 s before the decision: too old
      hear(p, 280, a, 3);
      hear(p, 290, b, 8);
      hear(p, 295, c, 5);
      final go = trace(p.next(sec(361)));
      expect(go.target.node, b);
      expect(go.target.kind, ProbeTargetKind.strongest);
      expect(go.target.snr, 8);
      expect(go.target.rank, 1);
    });

    test('a node\'s best SNR in the window ranks it', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 9);
      hear(p, 10, a, -2);
      hear(p, 20, b, 4);
      expect(p.rankedDirect(sec(30)).map((e) => e.$1), [a, b]);
      expect(p.rankedDirect(sec(30)).first.$2, 9);
    });

    test('relayed-only nodes and our own node are never targets', () {
      final p = P(startedAt: t0, ownNodeNum: me);
      p.onReception(rx(0, a, hops: 1, relay: 0x77), paintsFor: null);
      p.onReception(rx(0, me, snr: 20), paintsFor: null);
      expect(p.pickTarget(sec(60)), isNull);
    });

    test('cooldown order: strongest, base, 2nd, 3rd; never the 4th', () {
      final p = P(startedAt: t0, baseNodeNum: base);
      final picks = <(int, ProbeTargetKind)>[];
      // The target choice alone, a trace a minute (the timers would
      // space them 5 min apart, longer than the 10 min cooldown covers).
      for (var s = 60; s <= 540; s += 60) {
        for (final (n, snr) in [(a, 9.0), (b, 6.0), (c, 3.0), (d, 1.0)]) {
          p.onReception(rx(s - 30, n, snr: snr), paintsFor: null);
        }
        final t = p.pickTarget(sec(s));
        if (t == null) continue;
        picks.add((t.node, t.kind));
        p.onTraceSent(t.node, sec(s));
        p.onTraceFinished();
      }
      expect(picks.take(4).toList(), [
        (a, ProbeTargetKind.strongest),
        (base, ProbeTargetKind.base),
        (b, ProbeTargetKind.runnerUp),
        (c, ProbeTargetKind.runnerUp),
      ]);
      expect(picks.map((e) => e.$1), isNot(contains(d)));
    });

    test('a node can be traced again 10 min after its last trace', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 5);
      expect(trace(step(p, 60)).target.node, a);
      hear(p, 600, a, 5); // heard again, so still recent
      expect(p.pickTarget(sec(659)), isNull);
      expect(p.pickTarget(sec(660))!.node, a);
    });

    test('the base is the fallback when nothing is heard directly', () {
      final p = P(startedAt: t0, baseNodeNum: base);
      final go = trace(p.next(sec(60)));
      expect(go.target.node, base);
      expect(go.target.kind, ProbeTargetKind.base);
      expect(go.target.rank, isNull);
    });

    test('a base that is also the strongest is traced as the strongest', () {
      final p = P(startedAt: t0, baseNodeNum: a);
      hear(p, 0, a, 9);
      hear(p, 0, b, 1);
      expect(trace(step(p, 60)).target.kind, ProbeTargetKind.strongest);
      p.onReception(rx(300, b, snr: 1), paintsFor: null); // still heard
      expect(trace(step(p, 360)).target.node, b);
    });
  });

  group('back-off', () {
    test('nothing eligible doubles the window up to 5 min, never stops', () {
      final p = P(startedAt: t0);
      final w1 = wait(p.next(sec(60)));
      expect(w1.reason, ProbeWaitReason.nothingEligible);
      expect(w1.until, sec(180)); // 120 s
      expect(wait(p.next(sec(100))).reason, ProbeWaitReason.backingOff);
      expect(wait(p.next(sec(180))).until, sec(180 + 240));
      expect(wait(p.next(sec(420))).until, sec(420 + 300), reason: 'capped');
      expect(wait(p.next(sec(720))).until, sec(720 + 300));
      expect(p.currentWindow, const Duration(minutes: 5));
    });

    test('asking twice at the same moment doubles once', () {
      final p = P(startedAt: t0);
      p.next(sec(60));
      p.next(sec(60));
      expect(p.currentWindow, const Duration(seconds: 120));
    });

    test('a paintable reception resets the window', () {
      final p = P(startedAt: t0);
      p.next(sec(60));
      p.next(sec(180));
      expect(p.currentWindow, const Duration(seconds: 240));
      hear(p, 200, a, 4);
      expect(p.currentWindow, const Duration(seconds: 60));
      expect(trace(p.next(sec(260))).target.node, a);
    });

    test('a slow preset\'s window above 5 min is the ceiling', () {
      final p =
          P(startedAt: t0, quietWindowOverride: const Duration(seconds: 400));
      expect(wait(p.next(sec(400))).until, sec(800));
      expect(p.currentWindow, const Duration(seconds: 400));
    });
  });

  group('channel utilisation', () {
    RadioChannelStats stats(double util, num s) => RadioChannelStats(
        airUtilTxPercent: 1,
        channelUtilizationPercent: util,
        measuredAt: sec(s));

    test('above 25 % skips and looks again in 60 s', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 5);
      p.onChannelStats(stats(31, 50));
      final w = wait(p.next(sec(60)));
      expect(w.reason, ProbeWaitReason.channelBusy);
      expect(w.until, sec(120));
      expect(w.channelUtilPercent, 31);
      expect(w.text, contains('31 %'));
      p.onChannelStats(stats(12, 110));
      expect(p.next(sec(120)), isA<ProbeTrace>());
    });

    test('exactly 25 % is not busy', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 5);
      p.onChannelStats(stats(25, 50));
      expect(p.next(sec(60)), isA<ProbeTrace>());
    });

    test('a report older than 5 min is ignored', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 5);
      p.onChannelStats(stats(60, -250));
      expect(p.next(sec(60)), isA<ProbeTrace>());
    });

    test('an older report never replaces a newer one', () {
      final p = P(startedAt: t0);
      hear(p, 0, a, 5);
      p.onChannelStats(stats(40, 55));
      p.onChannelStats(stats(5, 10));
      expect(wait(p.next(sec(60))).reason, ProbeWaitReason.channelBusy);
    });
  });

  group('hourly cap', () {
    test('at most 6 traces in any hour, 5 min apart', () {
      final p =
          P(startedAt: t0, quietWindowOverride: const Duration(seconds: 30));
      final sent = <DateTime>[];
      var node = 1000;
      for (var s = 30; s < 3600; s += 30) {
        // A new strongest node every time, dated at the last trace so the
        // silence timer isn't restarted.
        final heardAt = sent.isEmpty ? 0 : sent.last.difference(t0).inSeconds;
        p.onReception(rx(heardAt, node, snr: node.toDouble()), paintsFor: node);
        node++;
        final d = step(p, s);
        if (d is ProbeTrace) sent.add(sec(s));
      }
      expect(sent.length, 6);
      for (var i = 1; i < sent.length; i++) {
        expect(sent[i].difference(sent[i - 1]),
            greaterThanOrEqualTo(P.minTraceGap));
      }
      expect(p.tracesInLastHour(sec(1900)), 6);
      final w = wait(p.next(sec(1900)));
      expect(w.reason, ProbeWaitReason.hourlyCap);
      expect(w.until, sent.first.add(const Duration(hours: 1)));
      // An hour after the first, one more may go.
      p.onReception(rx(3600, node, snr: 10), paintsFor: null);
      expect(
          p.next(sent.first.add(const Duration(hours: 1))), isA<ProbeTrace>());
    });

    test('failed traces count too (the planner counts what was sent)', () {
      final p = P(startedAt: t0);
      for (var i = 0; i < 6; i++) {
        p.onTraceSent(i, sec(i * 300 - 1500));
        p.onTraceFinished();
      }
      hear(p, 0, 999, 5);
      expect(wait(p.next(sec(1000))).reason, ProbeWaitReason.hourlyCap);
    });
  });

  test('every wait has a sentence', () {
    for (final r in ProbeWaitReason.values) {
      expect(ProbeWait(null, r).text, isNotEmpty);
    }
  });

  test('NetReception direct flag follows hops', () {
    expect(NetReception(time: t0, fromNodeNum: 1).direct, isTrue);
    expect(NetReception(time: t0, fromNodeNum: 1, hops: 1).direct, isFalse);
  });

  group('traceable targets (field drives 2026-11-27/28)', () {
    NetReception heardAs(num s, int node, double snr,
            {int? hopStart,
            int? hopLimit,
            int? channel,
            bool? decoded}) =>
        NetReception(
            time: sec(s),
            fromNodeNum: node,
            snr: snr,
            hopStart: hopStart,
            hopLimit: hopLimit,
            channelIndex: channel,
            decoded: decoded);

    test('traceable: direct, hops known, on a channel we can read', () {
      expect(heardAs(0, a, 1, hopStart: 3, hopLimit: 3).traceable, isTrue);
      expect(heardAs(0, a, 1, hopStart: 0, hopLimit: 0).traceable, isTrue);
      expect(heardAs(0, a, 1, channel: 1, decoded: true).traceable, isTrue);
      // Session 24's NodeInfo: hop_start 0 with 2 hops left (firmware
      // getHopsAway: unknown), stored as 0 hops.
      expect(heardAs(0, a, 1, hopStart: 0, hopLimit: 2).traceable, isFalse);
      expect(heardAs(0, a, 1, hopStart: 2, hopLimit: 3).traceable, isFalse);
      // Session 23's packet on channel hash 250: our node couldn't read it.
      expect(heardAs(0, a, 1, channel: 250).traceable, isFalse);
      expect(heardAs(0, a, 1, channel: 0, decoded: false).traceable, isFalse);
      expect(
          NetReception(time: t0, fromNodeNum: a, hops: 1).traceable, isFalse);
    });

    test('a node heard only undecodable or with unknown hops is no target',
        () {
      final p = P(startedAt: t0);
      p.onReception(heardAs(0, a, 9, channel: 250), paintsFor: a);
      p.onReception(heardAs(0, b, 8, hopStart: 0, hopLimit: 2),
          paintsFor: b);
      p.onReception(heardAs(0, c, -12, hopStart: 3, hopLimit: 3),
          paintsFor: c);
      final t = trace(p.next(sec(60)));
      expect(t.target.node, c);
      expect(t.target.channel, 0);
    });

    test('the trace goes out on the channel the target was heard on', () {
      final p = P(startedAt: t0);
      p.onReception(heardAs(0, a, 5, channel: 2, decoded: true),
          paintsFor: a);
      expect(trace(p.next(sec(60))).target.channel, 2);
    });
  });
}
