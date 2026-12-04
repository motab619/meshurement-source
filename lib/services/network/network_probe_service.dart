// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import '../../data/radio/mesh_radio.dart';
import '../../data/radio/meshtastic/meshtastic_radio.dart';
import '../../data/radio/switchable_radio.dart';
import 'network_paintable.dart';
import 'network_probe_planner.dart';
import 'network_types.dart';

/// What Network Mode's automatic traceroute needs from the radio: send a
/// traceroute, and read channel utilisation. Only traceroutes: Network
/// Mode never sends NodeInfo want_response probes (§4 Q1).
abstract class NetworkTraceLink {
  /// Never throws; a failure is [TracerouteResult.failureReason].
  /// [channel] is our channel index to send it on.
  Future<TracerouteResult> traceroute(int target,
      {required int hopLimit, int channel = 0});

  /// The radio's latest channel report, null when it hasn't sent one.
  RadioChannelStats? get lastChannelStats;
}

/// [NetworkTraceLink] over the app's radio: `MeshtasticRadio.traceroute`
/// when the connected radio is Meshtastic (also inside a
/// `SwitchableRadio`), else `NOT_READY` (MeshCore has no traceroute to a
/// stranger).
class RadioTraceLink implements NetworkTraceLink {
  final MeshRadio radio;
  const RadioTraceLink(this.radio);

  @override
  Future<TracerouteResult> traceroute(int target,
      {required int hopLimit, int channel = 0}) {
    final m = radioAs<MeshtasticRadio>(radio);
    if (m == null) {
      return Future.value(TracerouteResult.failed(target, 'NOT_READY'));
    }
    return m.traceroute(target, hopLimit: hopLimit, channel: channel);
  }

  @override
  RadioChannelStats? get lastChannelStats => radio.lastChannelStats;
}

/// One automatic trace and its answer.
class NetworkTraceOutcome {
  final DateTime sentAt;
  final ProbeTarget target;
  final int hopLimit;
  final TracerouteResult result;

  const NetworkTraceOutcome({
    required this.sentAt,
    required this.target,
    required this.hopLimit,
    required this.result,
  });

  bool get ok => result.ok;

  /// The target answered and the request reached it with no relay.
  bool get reachedDirectly => result.ok && result.route.isEmpty;

  /// How well the first receiver heard us (`snrTowards[0]`): the target
  /// itself on a direct trace, else the first relay ([firstHopNode]).
  double? get firstHopSnr => result.ok && result.snrTowards.isNotEmpty
      ? result.snrTowards.first
      : null;

  /// Who [firstHopSnr] belongs to (null when the firmware didn't record
  /// the relay).
  int? get firstHopNode => !result.ok
      ? null
      : result.route.isEmpty
          ? result.target
          : result.route.first;

  /// How well a directly-heard target hears us: `snrTowards[0]` of a trace
  /// that reached it with no relay (the start of the uplink story the base
  /// logger completes). Null otherwise.
  double? get targetHeardUsSnr => reachedDirectly ? firstHopSnr : null;

  /// Relays out and back, for hop analysis. Never painted (handoff §3.2).
  List<int?> get pathNodes => [...result.route, ...result.routeBack];

  @override
  String toString() => 'NetworkTraceOutcome($target → $result)';
}

/// Runs [NetworkProbePlanner] on a timer against a [NetworkTraceLink].
/// Records nothing itself: answers go out on [results] (the caller stores
/// them) and every decision on [decisions] (the "next trace in …, because
/// …" line). Not run by the app since 2026-11-29 (Surveys ask nearby
/// nodes instead, docs/design/network-mode.md §7); kept for a quick way
/// back if broadcast traces disappoint on hardware.
class NetworkProbeService {
  final NetworkProbePlanner planner;
  final NetworkTraceLink link;
  final DateTime Function() _now;

  /// Decides which receptions paint (live; seed it with the map's earlier
  /// direct nodes).
  final LiveNetworkPaintable paintable;

  final _results = StreamController<NetworkTraceOutcome>.broadcast();
  final _decisions = StreamController<ProbeDecision>.broadcast();
  Timer? _timer;
  bool _running = false;
  ProbeDecision? _last;

  NetworkProbeService({
    required this.planner,
    required this.link,
    LiveNetworkPaintable? paintable,
    DateTime Function()? now,
  })  : paintable = paintable ??
            LiveNetworkPaintable(
                exclude: {if (planner.ownNodeNum != null) planner.ownNodeNum!}),
        _now = now ?? DateTime.now;

  Stream<NetworkTraceOutcome> get results => _results.stream;
  Stream<ProbeDecision> get decisions => _decisions.stream;

  /// The latest decision (null before [start]).
  ProbeDecision? get lastDecision => _last;
  bool get running => _running;

  void start() {
    if (_running) return;
    _running = true;
    _evaluate();
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> dispose() async {
    stop();
    await _results.close();
    await _decisions.close();
  }

  /// A packet heard (every reception; the planner keeps what it needs).
  /// Returns the node it paints for, or null.
  int? onReception(NetReception r) {
    final node = paintable.add(r);
    planner.onReception(r, paintsFor: node);
    // A reception can move the next look (sooner after a back-off, later
    // after silence was broken).
    if (_running && !planner.traceInFlight) _evaluate();
    return node;
  }

  void _evaluate() {
    _timer?.cancel();
    _timer = null;
    if (!_running) return;
    planner.onChannelStats(link.lastChannelStats);
    final now = _now();
    final d = planner.next(now);
    _last = d;
    if (!_decisions.isClosed) _decisions.add(d);
    switch (d) {
      case ProbeTrace():
        _trace(d, now);
      case ProbeWait(:final until):
        if (until != null) {
          final wait = until.difference(now);
          _timer = Timer(wait.isNegative ? Duration.zero : wait, _evaluate);
        }
    }
  }

  Future<void> _trace(ProbeTrace d, DateTime now) async {
    planner.onTraceSent(d.target.node, now);
    TracerouteResult result;
    try {
      result = await link.traceroute(d.target.node,
          hopLimit: d.hopLimit, channel: d.target.channel);
    } catch (e) {
      result = TracerouteResult.failed(d.target.node, 'SEND_FAILED');
    }
    planner.onTraceFinished();
    if (!_running) return;
    if (!_results.isClosed) {
      _results.add(NetworkTraceOutcome(
          sentAt: now, target: d.target, hopLimit: d.hopLimit, result: result));
    }
    _evaluate();
  }
}
