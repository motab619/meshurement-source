// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/services/network/network_paintable.dart';
import 'package:mesh_analyzer/services/network/network_probe_planner.dart';
import 'package:mesh_analyzer/services/network/network_probe_service.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';

import '../fakes/fake_mesh_radio.dart';
import 'net_fixtures.dart';

class FakeLink implements NetworkTraceLink {
  final calls = <(int, int, Duration)>[];
  final channels = <int>[];
  Duration delay = const Duration(seconds: 3);
  TracerouteResult Function(int target) answer = (t) => TracerouteResult(
      target: t,
      snrTowards: const [6.5],
      snrBack: const [4.0],
      roundTrip: const Duration(seconds: 3));
  bool throws = false;
  Duration Function() elapsed = () => Duration.zero;

  @override
  RadioChannelStats? lastChannelStats;

  @override
  Future<TracerouteResult> traceroute(int target,
      {required int hopLimit, int channel = 0}) async {
    calls.add((target, hopLimit, elapsed()));
    channels.add(channel);
    await Future<void>.delayed(delay);
    if (throws) throw StateError('boom');
    return answer(target);
  }
}

void main() {
  const a = 0xa1, b = 0xb2;

  late FakeLink link;
  late NetworkProbeService service;
  late List<NetworkTraceOutcome> results;
  late List<ProbeDecision> decisions;

  void setUpIn(FakeAsync async,
      {int? base, LiveNetworkPaintable? paintable, Duration? quiet}) {
    link = FakeLink()..elapsed = () => async.elapsed;
    service = NetworkProbeService(
      planner: NetworkProbePlanner(
          startedAt: t0, baseNodeNum: base, quietWindowOverride: quiet),
      link: link,
      paintable: paintable,
      now: () => t0.add(async.elapsed),
    );
    results = [];
    decisions = [];
    service.results.listen(results.add);
    service.decisions.listen(decisions.add);
  }

  test('traces the strongest direct node once the quiet window passes', () {
    fakeAsync((async) {
      setUpIn(async);
      service.start();
      async.elapse(const Duration(seconds: 10));
      expect(service.onReception(rx(10, a, snr: 7)), a);
      service.onReception(rx(10, b, snr: 2));
      async.elapse(const Duration(seconds: 59));
      expect(link.calls, isEmpty);
      async.elapse(const Duration(seconds: 2));
      expect(link.calls.single.$1, a);
      expect(link.calls.single.$2, 1, reason: 'hop limit 1');
      expect(link.calls.single.$3, const Duration(seconds: 70));
      async.elapse(const Duration(seconds: 5));
      expect(results, hasLength(1));
      final r = results.single;
      expect(r.target.node, a);
      expect(r.sentAt, sec(70));
      expect(r.reachedDirectly, isTrue);
      expect(r.targetHeardUsSnr, 6.5);
      expect(r.firstHopNode, a);
      service.stop();
    });
  });

  test('the trace goes out on the channel the target was heard on', () {
    fakeAsync((async) {
      setUpIn(async);
      service.start();
      service.onReception(NetReception(
          time: t0, fromNodeNum: a, snr: 4, channelIndex: 1, decoded: true));
      async.elapse(const Duration(seconds: 70));
      expect(link.calls.single.$1, a);
      expect(link.channels.single, 1);
      service.stop();
    });
  });

  test('a relayed trace exposes the first relay, not the target, as hearing us',
      () {
    fakeAsync((async) {
      setUpIn(async);
      link.answer = (t) => TracerouteResult(
          target: t,
          route: const [0x77],
          snrTowards: const [3.25, -4.0],
          routeBack: const [0x77],
          snrBack: const [1.0, 2.0],
          roundTrip: const Duration(seconds: 3));
      service.start();
      service.onReception(rx(0, a));
      async.elapse(const Duration(seconds: 70));
      final r = results.single;
      expect(r.reachedDirectly, isFalse);
      expect(r.targetHeardUsSnr, isNull);
      expect(r.firstHopSnr, 3.25);
      expect(r.firstHopNode, 0x77);
      expect(r.pathNodes, [0x77, 0x77]);
      service.stop();
    });
  });

  test('a failed or throwing trace is reported and still cools the target', () {
    fakeAsync((async) {
      setUpIn(async);
      link.throws = true;
      service.start();
      service.onReception(rx(0, a));
      async.elapse(const Duration(seconds: 70));
      expect(results.single.ok, isFalse);
      expect(results.single.result.failureReason, 'SEND_FAILED');
      // a is cooling, nobody else: back-off, no second trace in 10 min.
      async.elapse(const Duration(minutes: 9));
      expect(link.calls, hasLength(1));
      service.stop();
    });
  });

  test('no trace while the channel is busy; it goes when it clears', () {
    fakeAsync((async) {
      setUpIn(async);
      link.lastChannelStats = RadioChannelStats(
          airUtilTxPercent: 1, channelUtilizationPercent: 40, measuredAt: t0);
      service.start();
      service.onReception(rx(0, a));
      async.elapse(const Duration(seconds: 100));
      expect(link.calls, isEmpty);
      expect((service.lastDecision as ProbeWait).reason,
          ProbeWaitReason.channelBusy);
      link.lastChannelStats = RadioChannelStats(
          airUtilTxPercent: 1,
          channelUtilizationPercent: 10,
          measuredAt: sec(100));
      async.elapse(const Duration(seconds: 60));
      expect(link.calls, hasLength(1));
      service.stop();
    });
  });

  test('falls back to the map\'s base when nothing is heard', () {
    fakeAsync((async) {
      setUpIn(async, base: 0xba5e);
      service.start();
      async.elapse(const Duration(seconds: 61));
      expect(link.calls.single.$1, 0xba5e);
      service.stop();
    });
  });

  test('keeps backing off, never stops, with nothing to trace', () {
    fakeAsync((async) {
      setUpIn(async);
      service.start();
      async.elapse(const Duration(hours: 1));
      expect(link.calls, isEmpty);
      final waits = decisions.whereType<ProbeWait>().toList();
      expect(waits.last.reason, ProbeWaitReason.nothingEligible);
      expect(service.planner.currentWindow, const Duration(minutes: 5));
      // Still alive: a node turns up and gets traced a minute later.
      service.onReception(rx(3600, a));
      async.elapse(const Duration(seconds: 61));
      expect(link.calls.single.$1, a);
      service.stop();
    });
  });

  test('a relayed reception paints once its relay was heard directly', () {
    fakeAsync((async) {
      setUpIn(async, paintable: LiveNetworkPaintable(seedDirect: [a]));
      expect(service.onReception(rx(0, 0xdead, hops: 1, relay: a & 0xff)), a);
      expect(service.planner.lastPaintableAt, t0);
    });
  });

  test('stop cancels the timer and drops a late answer', () {
    fakeAsync((async) {
      setUpIn(async);
      service.start();
      service.onReception(rx(0, a));
      async.elapse(const Duration(seconds: 61));
      expect(link.calls, hasLength(1));
      service.stop();
      async.elapse(const Duration(minutes: 30));
      expect(results, isEmpty);
      expect(link.calls, hasLength(1));
      expect(service.running, isFalse);
    });
  });

  test('stops at 6 traces in an hour, resumes an hour after the first', () {
    fakeAsync((async) {
      setUpIn(async, quiet: const Duration(seconds: 30));
      link.delay = const Duration(seconds: 1);
      service.start();
      // A new, stronger node every 30 s, heard but not restarting the
      // silence timer (fed to the planner without a paint).
      for (var k = 0; k < 160; k++) {
        final now = async.elapsed.inMilliseconds / 1000;
        service.planner
            .onReception(rx(now, 1000 + k, snr: k.toDouble()), paintsFor: null);
        async.elapse(const Duration(seconds: 30));
      }
      final times = link.calls.map((c) => c.$3).toList();
      expect(times.length, greaterThan(6));
      expect(times[5] - times[0], lessThan(const Duration(minutes: 30)));
      for (var i = 0; i + 6 < times.length; i++) {
        expect(times[i + 6] - times[i],
            greaterThanOrEqualTo(const Duration(hours: 1)));
      }
      expect(decisions.whereType<ProbeWait>().map((w) => w.reason),
          contains(ProbeWaitReason.hourlyCap));
      service.stop();
    });
  });

  test('RadioTraceLink: no Meshtastic radio answers NOT_READY', () async {
    final radio = FakeMeshRadio(protocol: RadioProtocol.meshcore);
    radio.lastChannelStats = RadioChannelStats(
        airUtilTxPercent: 2, channelUtilizationPercent: 9, measuredAt: t0);
    final l = RadioTraceLink(radio);
    final r = await l.traceroute(5, hopLimit: 2);
    expect(r.failureReason, 'NOT_READY');
    expect(l.lastChannelStats!.channelUtilizationPercent, 9);
  });

  test('dispose closes the streams', () async {
    final s = NetworkProbeService(
        planner: NetworkProbePlanner(startedAt: t0), link: FakeLink());
    final done = Completer<void>();
    s.results.listen(null, onDone: done.complete);
    await s.dispose();
    await done.future;
  });
}
