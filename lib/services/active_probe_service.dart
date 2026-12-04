// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;

import '../bench/bench_knobs.dart';
import '../data/database/app_database.dart';
import '../data/database/probe_queries.dart';
import '../data/radio/hop_probe.dart';
import '../data/radio/hop_probe_radio.dart';
import '../data/radio/mesh_radio.dart';
import '../data/radio/switchable_radio.dart' show radioAs;
import '../utils/constants.dart';
import 'airtime_model.dart';
import 'diag_log.dart';
import 'gps_service.dart';

/// Manages Tier 3 active probing: pings the base through the radio's
/// `ping` and records each outcome (the radio does the ACK matching).
///
/// Meshtastic sessions with a run id also speak the hop test's two-way
/// probe (`data/radio/hop_probe.dart`, requirements §5): a [ProbeModeDetector]
/// picks between the 0x13 HOP_PING (answered by a base logger's 0x14 pong
/// with how the base heard us) and the classic receipt ping. A hop probe is
/// recorded like a ping: a tx row before sending, a reply row (`ack`) when
/// the pong arrives inside the lost window, `timeout` when it doesn't. The
/// reply row's `rx_*`, `hop_count` and `relay_node` are the back leg (how
/// we heard the pong), its `uplink_*` / `base_*` / leg-time columns the out
/// leg as the pong reports it.
class ActiveProbeService {
  final AppDatabase _db;
  final MeshRadio _radio;
  final GpsService _gps;

  Timer? _pingTimer;
  int? _activeSessionId;
  int? _baseMeshNodeId;
  int _pingIntervalSec = AppConstants.defaultPingIntervalSec;
  int _channelIndex = 0; // private channel index

  final StreamController<PingSample> _outcomes =
      StreamController<PingSample>.broadcast();

  /// Each ping's result as it is known (for live charts).
  Stream<PingSample> get outcomes => _outcomes.stream;

  /// Pings this session that got an answer (any outcome) / were delivered.
  int pingsAnswered = 0;
  int pingsOk = 0;

  /// Pings the radio refused because of its duty-cycle / rate limit.
  int pingsThrottled = 0;

  /// Signal of the latest ACK from the base (base → you).
  double? lastAckSnr;
  int? lastAckRssi;
  DateTime? lastAckAt;

  /// How well the base heard our latest delivered ping (you → base), when
  /// the protocol reports it (MeshCore trace, a base logger's pong).
  double? lastUplinkSnr;

  // ─── Two-way probe (Meshtastic, requirements §5) ────────────────────

  /// Whether a base logger answers (hop), a bare base (classic), still
  /// finding out (detecting); null when the session has no two-way probe
  /// (MeshCore, no run id, demo, not pinging).
  final ValueNotifier<ProbeMode?> probeMode = ValueNotifier<ProbeMode?>(null);

  /// Set when the base logger stopped answering mid-session (a classic
  /// ping got the base's receipt after lost pongs); the Live map shows a
  /// banner until [dismissLoggerStopped] or a pong comes back.
  final ValueNotifier<DateTime?> loggerStoppedAt =
      ValueNotifier<DateTime?>(null);

  /// The probes' hop limit with relays and "Direct only" applied
  /// (requirements §3): hop probe, classic ping.
  int get hopProbeHopLimit =>
      _directOnly && _relayHops > 0 ? 0 : (_relayHops > 0 ? _relayHops : 1);
  int get classicHopLimit => _relayHops > 0 ? _relayHops : 1;

  /// "Direct only" is on for this session (and relays exist).
  bool get directOnly => _directOnly && _relayHops > 0;

  /// The lost window, overridden by tests (default [_pingTimeout]).
  @visibleForTesting
  Duration? lostWindowOverride;

  /// Builds each session's detector (tests shorten its retry interval).
  @visibleForTesting
  late ProbeModeDetector Function() detectorFactory = _defaultDetector;

  Duration? _benchHopRetry;

  /// Bench builds only (`--dart-define=BENCH=true`, the bench server's
  /// `probe.hopRetrySec`): the classic mode's HOP_PING retry interval, so a
  /// bench run sees a late logger picked up without waiting 5 minutes.
  /// Takes effect at the next session start; null = the detector's own.
  /// Throws anywhere else, so a store build can never shorten it.
  Duration? get benchHopRetryInterval => _benchHopRetry;
  set benchHopRetryInterval(Duration? d) {
    if (!BenchKnobs.allowed) {
      throw StateError('benchHopRetryInterval: bench builds only');
    }
    _benchHopRetry = d;
  }

  ProbeModeDetector _defaultDetector() => _benchHopRetry == null
      ? ProbeModeDetector()
      : ProbeModeDetector(hopRetryInterval: _benchHopRetry!);

  ProbeModeDetector? _detector;
  int? _runId;
  int _relayHops = 0;
  bool _directOnly = false;
  int? _nextSeq;
  final Map<int, _PendingHop> _pendingHops = {};

  /// Probes lost recently (seq → probe), so a late pong is still stored.
  final Map<int, _PendingHop> _lostHops = {};
  static const _lostHopsKept = 64;
  bool _checkInFlight = false;
  StreamSubscription<ReceivedPacket>? _pongSub;
  StreamSubscription<HopSendFailure>? _hopFailSub;

  /// In-flight pings awaiting their outcome: ping id → pending ping
  final Map<int, _PendingPing> _pendingPings = {};

  bool get isActive => _pingTimer != null;

  /// Mesh node number pings go (or last went) to; null before any start.
  int? get targetMeshNodeId => _baseMeshNodeId;

  /// Why pings are on hold (null while they go out). Set when the radio's
  /// primary channel is the public one: we never test there.
  final ValueNotifier<String?> blockedReason = ValueNotifier<String?>(null);

  static const publicChannelReason =
      'Pings paused: your node is on the public channel. Run Node Setup.';

  /// The NodeInfo / contact swap with the base still has to run (set at
  /// start and whenever the radio becomes ready again, e.g. after a
  /// relaunch or a reboot); done before the next ping.
  bool _needsKeyExchange = false;
  Future<void>? _keyExchange;

  /// Why the last ping could not even be sent (nothing recorded), logged
  /// once per reason so a stuck probe shows in diag.log.
  String? _lastUnsentReason;
  StreamSubscription<RadioConnectionState>? _stateSub;
  RadioConnectionState? _lastState;

  ActiveProbeService({
    required AppDatabase db,
    required MeshRadio radio,
    required GpsService gps,
    DateTime Function()? clock,
  })  : _db = db,
        _radio = radio,
        _gps = gps,
        _clock = clock ?? DateTime.now;

  /// The phone clock for [nextPingAt] (tests inject one).
  final DateTime Function() _clock;

  /// Start sending periodic pings to [baseMeshNodeId] (the mesh node
  /// number, not the local DB id).
  ///
  /// [runId] (Meshtastic) turns the two-way probe on: hop pings carry it
  /// and a base logger's pongs echo it. [relayHops] is the number of test
  /// relays the probes may pass ([RadioRoles.relayHopsIn]); [directOnly]
  /// sends hop probes with hop limit 0 (only when there are relays).
  void start({
    required int sessionId,
    required int baseMeshNodeId,
    int intervalSec = 60,
    int channelIndex = 0,
    int? runId,
    int relayHops = 0,
    bool directOnly = false,
  }) {
    _activeSessionId = sessionId;
    _baseMeshNodeId = baseMeshNodeId;
    pingsAnswered = 0;
    pingsOk = 0;
    pingsThrottled = 0;
    lastAckSnr = null;
    lastAckRssi = null;
    lastAckAt = null;
    lastUplinkSnr = null;
    _pingIntervalSec = max(intervalSec, _minIntervalSec);
    _classicIntervalSec = _pingIntervalSec;
    _channelIndex = channelIndex;
    _startTwoWay(runId: runId, relayHops: relayHops, directOnly: directOnly);

    // Swap NodeInfo (incl. public keys) with the base first: direct
    // messages are PKI-encrypted, and a base that doesn't know our key
    // rejects them with PKI_UNKNOWN_PUBKEY. Redo it whenever the radio
    // becomes ready again (a resumed session connects later; a rebooted
    // radio may have lost the base's key).
    _needsKeyExchange = true;
    blockedReason.value = null;
    unawaited(_ensureKeyExchange()); // logs its own failure
    _stateSub?.cancel();
    _lastState = _radio.state;
    _stateSub = _radio.connectionState.listen(_onConnectionState);

    _startTimer();
  }

  /// Seconds between pings right now.
  int get intervalSec => _pingIntervalSec;

  /// Change the ping interval of a running probe (MeshCore: the base
  /// beacon interval changed mid-session). Never below the physical floor.
  void retune(int intervalSec) {
    if (!isActive) return;
    _classicIntervalSec = max(intervalSec, _minIntervalSec);
    _applyInterval();
  }

  /// The interval asked for ([start] / [retune]), before the two-way
  /// stretch.
  int _classicIntervalSec = 60;

  /// Sets [_pingIntervalSec] from [_classicIntervalSec]: while a base
  /// logger answers (hop mode), its pong costs more air than an ACK, so
  /// the interval stretches by that much
  /// ([AirtimeModel.hopIntervalSecFor]); restarts the timer on a change.
  void _applyInterval() {
    final hop = probeMode.value == ProbeMode.hop &&
        _radio.protocol == RadioProtocol.meshtastic;
    final next = hop
        ? AirtimeModel.hopIntervalSecFor(
            _radio.currentPreset, _classicIntervalSec)
        : _classicIntervalSec;
    if (next == _pingIntervalSec) return;
    _pingIntervalSec = next;
    if (isActive) _startTimer();
  }

  void _onConnectionState(RadioConnectionState s) {
    final wasReady = _lastState == RadioConnectionState.ready;
    _lastState = s;
    if (s == RadioConnectionState.ready && !wasReady && isActive) {
      _needsKeyExchange = true;
      unawaited(_ensureKeyExchange());
    }
  }

  /// True (and [blockedReason] set) when sending now would transmit on the
  /// public channel.
  bool _blockedByPublicChannel() {
    if (!_radio.onPublicChannel) return false;
    if (blockedReason.value != publicChannelReason) {
      print('ActiveProbeService: radio on the public channel; '
          'not pinging or exchanging keys');
      blockedReason.value = publicChannelReason;
    }
    return true;
  }

  /// Run the pending key exchange once, if the radio can send and is not on
  /// the public channel. Concurrent callers share the same run.
  Future<void> _ensureKeyExchange() {
    final running = _keyExchange;
    if (running != null) return running;
    final base = _baseMeshNodeId;
    if (!_needsKeyExchange ||
        base == null ||
        _radio.isDemo ||
        !_radio.isReady ||
        _blockedByPublicChannel()) {
      return Future<void>.value();
    }
    _needsKeyExchange = false;
    final run = _radio.prepareToPing(base).catchError((Object e) {
      print('ActiveProbeService: NodeInfo exchange failed: $e');
      _needsKeyExchange = true; // try again before the next ping
    }).whenComplete(() => _keyExchange = null);
    return _keyExchange = run;
  }

  /// Safety floor only: SessionManager already applied the airtime budget.
  int get _minIntervalSec =>
      AirtimeModel.fastestIntervalSecFor(_radio.currentPreset,
          protocol: _radio.protocol);

  /// How long the radio waits for a reply. A MeshCore trace answers in
  /// well under a second, so it times out within one interval (5 s at
  /// least), which keeps one trace in flight at a time and makes every
  /// miss known before the next ping; Meshtastic DMs may be relayed and
  /// get the usual 30 s.
  Duration get _pingTimeout =>
      Duration(seconds: pingTimeoutSecFor(_radio.protocol, _pingIntervalSec));

  /// [_pingTimeout] in seconds for [protocol] at [intervalSec] (also sizes
  /// the out-of-range window in SessionManager).
  static int pingTimeoutSecFor(RadioProtocol protocol, int intervalSec) =>
      protocol == RadioProtocol.meshcore
          ? intervalSec.clamp(5, AppConstants.defaultAckTimeoutSec)
          : AppConstants.defaultAckTimeoutSec;

  /// When the next ping is due (phone clock), for the Live screen's
  /// countdown; null while no probe is running. [nextPing] tells when it
  /// changes (at every ping sent, a restart and the stop), so the
  /// countdown starts over at once rather than on the next live tick.
  DateTime? get nextPingAt => nextPing.value;
  final ValueNotifier<DateTime?> nextPing = ValueNotifier(null);

  void _startTimer() {
    _pingTimer?.cancel();
    final every = Duration(seconds: _pingIntervalSec);
    nextPing.value = _clock().add(every);
    _pingTimer = Timer.periodic(every, (_) {
      nextPing.value = _clock().add(every);
      _sendPing();
    });
  }

  void stop() {
    _pingTimer?.cancel();
    _pingTimer = null;
    nextPing.value = null;
    _stateSub?.cancel();
    _stateSub = null;
    _needsKeyExchange = false;
    blockedReason.value = null;
    // Timeout all remaining pending pings; their later outcomes are ignored
    for (final pending in _pendingPings.values) {
      _markTimedOut(pending.txEventId);
    }
    _pendingPings.clear();
    _stopTwoWay();
  }

  /// Mark a ping timed out in the background; a failed write is logged.
  void _markTimedOut(int txEventId) {
    unawaited(_db.timeoutPendingPing(txEventId).catchError((Object e) {
      print('ActiveProbeService: timeout not saved: $e');
    }));
  }

  /// Send one ping now instead of waiting for the timer.
  @visibleForTesting
  Future<void> pingNow() => _sendPing();

  Future<void> _sendPing() async {
    if (_activeSessionId == null || _baseMeshNodeId == null) return;
    // The radio's preset may have changed (e.g. after a reconnect): never
    // ping faster than its airtime allows.
    final minSec = _minIntervalSec;
    if (_pingIntervalSec < minSec) {
      _pingIntervalSec = minSec;
      _startTimer();
      return; // next tick (at the slower pace) sends
    }
    if (!_radio.isReady || _radio.myNodeId == null || _radio.isDemo) return;
    // Never test on the public channel, whatever radio is connected now
    // (resumed session, radio switched or restored mid-session).
    if (_blockedByPublicChannel()) return;
    blockedReason.value = null;
    if (_needsKeyExchange || _keyExchange != null) {
      await _ensureKeyExchange();
    }
    if (!isActive || !_radio.isReady || _radio.onPublicChannel) return;

    final detector = _detector;
    final hop = _hopRadio;
    if (detector == null || hop == null) {
      await _sendClassic();
      return;
    }
    var kind = detector.nextProbe(DateTime.now());
    // One opening hop probe: while it is out, the base is pinged as today.
    if (kind == ProbeKind.hop &&
        detector.mode == ProbeMode.detecting &&
        _pendingHops.isNotEmpty) {
      kind = ProbeKind.classic;
    }
    // One logger check at a time; meanwhile hop probes go on.
    if (kind == ProbeKind.classic &&
        detector.mode == ProbeMode.hop &&
        _checkInFlight) {
      kind = ProbeKind.hop;
    }
    if (kind == ProbeKind.hop) {
      await _sendHop(hop, detector);
      return;
    }
    final check = detector.mode == ProbeMode.hop;
    if (check) _checkInFlight = true;
    try {
      final outcome = await _sendClassic();
      if (outcome != null && _detector == detector) {
        _applyChange(detector.classicResult(
            receipt: outcome.status == PingStatus.received &&
                outcome.responder == _baseMeshNodeId));
      }
    } finally {
      if (check) _checkInFlight = false;
    }
  }

  /// One classic receipt ping; its outcome once recorded (null when it was
  /// never registered, e.g. refused before sending).
  Future<PingOutcome?> _sendClassic() async {
    final outcome = await _radio.ping(
      _baseMeshNodeId!,
      timeout: _pingTimeout,
      channel: _channelIndex,
      // Record and register the ping before it is transmitted, so even a
      // very fast ACK finds it in _pendingPings.
      beforeSend: (packetId) async {
        final position = _gps.lastPosition;
        final selfLocalId = await _localNodeId(_radio.myNodeId!);
        final sentAt = DateTime.now();
        final txEventId = await _db.insertPacketEvent(
          PacketEventsCompanion.insert(
            sessionId: _activeSessionId!,
            timestamp: sentAt,
            direction: PacketDirection.tx,
            sourceNodeId: selfLocalId,
            packetType: PacketType.ping,
            meshPacketId: Value(packetId),
            fromNodeNum: Value(_radio.myNodeId),
            toNodeNum: Value(_baseMeshNodeId),
            rxLat: Value(position?.latitude),
            rxLon: Value(position?.longitude),
            rxAlt: Value(position?.altitude),
            gpsAccuracy: Value(position?.accuracy),
          ),
        );
        _pendingPings[packetId] =
            _PendingPing(txEventId: txEventId, sentAt: sentAt);
        await _db.insertPingCorrelation(
          PingCorrelationsCompanion.insert(txEventId: txEventId),
        );
      },
    );
    final mine = _pendingPings.containsKey(outcome.pingId);
    await _onOutcome(outcome);
    return mine ? outcome : null;
  }

  /// Record how a ping ended. Ignores outcomes of pings from before the
  /// last [stop] (those were already marked timed out).
  Future<void> _onOutcome(PingOutcome outcome) async {
    final pending = _pendingPings.remove(outcome.pingId);
    if (pending == null &&
        _activeSessionId != null &&
        outcome.status == PingStatus.error) {
      // Refused before beforeSend: no row exists, so without this a probe
      // that never sends looks like a base that never answers (bench
      // 2026-11-16: MeshCore 'unknown node' for a reflashed base).
      if (outcome.errorReason != _lastUnsentReason) {
        _lastUnsentReason = outcome.errorReason;
        DiagLog.instance.log('ping', 'not sent: ${outcome.errorReason}');
      }
      return;
    }
    if (pending == null || _activeSessionId == null) return;
    _lastUnsentReason = null;

    // The send itself failed (nothing was transmitted).
    if (outcome.status == PingStatus.error && outcome.responder == null) {
      print('ActiveProbeService: ping failed: ${outcome.errorReason}');
      await _db.updatePingCorrelation(
        txEventId: pending.txEventId,
        ackEventId: null,
        roundTripMs: null,
        status: AckStatus.errorWithReason(outcome.errorReason ?? 'SEND_FAILED'),
      );
      return;
    }

    pingsAnswered++;

    if (outcome.status == PingStatus.timeout) {
      _markTimedOut(pending.txEventId);
      _emit(pending.sentAt, AckStatus.timeout);
      return;
    }

    final roundTripMs = outcome.roundTrip.inMilliseconds;
    // A relayed ACK still proves delivery, but its SNR/RSSI belong to the
    // relay's last hop, not the base link: keep the row with its real hop
    // count and relay byte (the back leg's path) and drop the signal. The
    // same for an implicit ACK (Meshtastic 2.8.2+ carries how we heard the
    // relay's rebroadcast): the relay's signal, never the base's.
    final relayed = outcome.hops > 0 || outcome.status == PingStatus.implicit;
    final double? snr = relayed ? null : outcome.snr;
    final int? rssi = relayed ? null : outcome.rssi;
    final fromBase = outcome.responder == _baseMeshNodeId && !relayed;

    final String status;
    switch (outcome.status) {
      case PingStatus.received:
        status = AckStatus.received;
        pingsOk++;
        if (snr != null) lastAckSnr = snr;
        if (rssi != null) lastAckRssi = rssi;
        if (outcome.uplinkSnr != null) lastUplinkSnr = outcome.uplinkSnr;
        lastAckAt = DateTime.now();
      case PingStatus.implicit:
        status = AckStatus.implicit;
      case PingStatus.throttled:
        status = AckStatus.throttled;
        pingsThrottled++;
      case PingStatus.error:
        status = outcome.errorReason == null
            ? AckStatus.error
            : AckStatus.errorWithReason(outcome.errorReason!);
      case PingStatus.timeout:
        status = AckStatus.timeout; // handled above
    }

    final position = _gps.lastPosition;
    final ackEventId = await _db.insertPacketEvent(
      PacketEventsCompanion.insert(
        sessionId: _activeSessionId!,
        timestamp: DateTime.now(),
        direction: PacketDirection.ack,
        sourceNodeId: await _localNodeId(outcome.responder!),
        packetType: PacketType.ack,
        sourceKind: const Value(SourceKind.ack),
        rxSnr: Value(snr),
        rxRssi: Value(rssi),
        // The relay's signal goes in its own columns (schema v13): the
        // last link, labelled "from <relay>", never the base's.
        relayRxSnr: Value(relayed ? outcome.snr : null),
        relayRxRssi: Value(relayed ? outcome.rssi : null),
        uplinkSnr: Value(outcome.uplinkSnr),
        hopCount: Value(outcome.hops),
        relayNode: Value(outcome.relayNode),
        fromNodeNum: Value(outcome.responder),
        toNodeNum: Value(_radio.myNodeId),
        meshPacketId: Value(outcome.replyPacketId),
        rxLat: Value(position?.latitude),
        rxLon: Value(position?.longitude),
        rxAlt: Value(position?.altitude),
        gpsAccuracy: Value(position?.accuracy),
      ),
    );

    _emit(
      pending.sentAt,
      status,
      snr: snr,
      rssi: rssi,
      fromBase: fromBase,
      latitude: position?.latitude,
      longitude: position?.longitude,
      hops: outcome.hops,
      uplinkSnr: outcome.uplinkSnr,
    );

    await _db.updatePingCorrelation(
      txEventId: pending.txEventId,
      ackEventId: ackEventId,
      roundTripMs: roundTripMs,
      status: status,
    );
  }

  // ─── Two-way probe ───────────────────────────────────

  HopProbeRadio? get _hopRadio => _radio.protocol == RadioProtocol.meshtastic
      ? radioAs<HopProbeRadio>(_radio)
      : null;

  Duration get _lostWindow => lostWindowOverride ?? _pingTimeout;

  void _startTwoWay(
      {required int? runId, required int relayHops, required bool directOnly}) {
    _stopTwoWay();
    _relayHops = max(relayHops, 0);
    _directOnly = directOnly;
    final hop = _hopRadio;
    if (hop == null) return;
    hop.classicPingHopLimit = classicHopLimit;
    if (runId == null || _radio.isDemo) return;
    _runId = runId;
    _nextSeq = null;
    _detector = detectorFactory();
    probeMode.value = ProbeMode.detecting;
    loggerStoppedAt.value = null;
    // The radio's streams survive reconnects (SwitchableRadio forwards them).
    _pongSub = _radio.packets.listen(_onPacket);
    _hopFailSub = hop.hopSendFailures.listen(_onHopFailure);
  }

  void _stopTwoWay() {
    _pongSub?.cancel();
    _pongSub = null;
    _hopFailSub?.cancel();
    _hopFailSub = null;
    for (final p in _pendingHops.values) {
      p.timer?.cancel();
      _markTimedOut(p.txEventId);
      if (!p.done.isCompleted) p.done.complete(_HopEnd.lost);
    }
    _pendingHops.clear();
    _lostHops.clear();
    _detector = null;
    _runId = null;
    _checkInFlight = false;
    probeMode.value = null;
    loggerStoppedAt.value = null;
    // Leave the shared radio as other users expect it.
    _hopRadio?.classicPingHopLimit = 1;
  }

  /// Close the "base logger stopped answering" banner.
  void dismissLoggerStopped() => loggerStoppedAt.value = null;

  void _applyChange(ProbeModeChange? change) {
    final detector = _detector;
    if (detector == null) return;
    probeMode.value = detector.mode;
    _applyInterval();
    switch (change) {
      case null:
        return;
      case ProbeModeChange.enteredHop:
        loggerStoppedAt.value = null;
        DiagLog.instance.log('probe', 'base logger answers: hop probe');
        final id = _activeSessionId;
        if (id != null) {
          unawaited(_db.setSessionProbeKind(id, 'hop').catchError((Object e) {
            print('ActiveProbeService: probe kind not saved: $e');
          }));
        }
      case ProbeModeChange.enteredClassic:
        DiagLog.instance.log('probe', 'no base logger: classic pings');
      case ProbeModeChange.loggerStopped:
        loggerStoppedAt.value = DateTime.now();
        DiagLog.instance
            .log('probe', 'base logger stopped answering: classic pings');
    }
  }

  Future<int> _takeSeq() async {
    var seq = _nextSeq;
    if (seq == null) {
      final id = _activeSessionId;
      final last = id == null ? null : await _db.maxProbeSeq(id);
      seq = last == null ? 1 : (last + 1) & 0xFFFF;
    }
    if (seq == 0) seq = 1;
    _nextSeq = (seq + 1) & 0xFFFF;
    return seq;
  }

  /// One hop probe: record it, send it, wait for its pong or the lost
  /// window, and tell [detector].
  Future<void> _sendHop(HopProbeRadio hop, ProbeModeDetector detector) async {
    final runId = _runId;
    final base = _baseMeshNodeId;
    final sessionId = _activeSessionId;
    if (runId == null || base == null || sessionId == null) return;
    final seq = await _takeSeq();
    final hopLimit = hopProbeHopLimit;
    final frame = HopPing(
      runId: runId,
      seq: seq,
      txPowerDbm: _radio.radioSettings?.txPowerDbm,
      role: hop.deviceRole,
    ).encode();
    _PendingHop? pending;
    try {
      await hop.sendHopFrame(
        base,
        frame,
        hopLimit: hopLimit,
        channel: _channelIndex,
        // Recorded and registered before it goes out, so a fast pong finds
        // it.
        beforeSend: (packetId) async {
          final position = _gps.lastPosition;
          final selfLocalId = await _localNodeId(_radio.myNodeId!);
          final sentAt = DateTime.now();
          final txEventId = await _db.insertPacketEvent(
            PacketEventsCompanion.insert(
              sessionId: sessionId,
              timestamp: sentAt,
              direction: PacketDirection.tx,
              sourceNodeId: selfLocalId,
              packetType: PacketType.ping,
              meshPacketId: Value(packetId),
              fromNodeNum: Value(_radio.myNodeId),
              toNodeNum: Value(base),
              seq: Value(seq),
              hopStart: Value(hopLimit),
              hopLimit: Value(hopLimit),
              rxLat: Value(position?.latitude),
              rxLon: Value(position?.longitude),
              rxAlt: Value(position?.altitude),
              gpsAccuracy: Value(position?.accuracy),
            ),
          );
          await _db.insertPingCorrelation(
            PingCorrelationsCompanion.insert(txEventId: txEventId),
          );
          pending = _PendingHop(
            seq: seq,
            txEventId: txEventId,
            sentAt: sentAt,
            packetId: packetId,
            hopLimit: hopLimit,
          );
          _pendingHops[seq] = pending!;
        },
      );
    } catch (e) {
      print('ActiveProbeService: hop probe not sent: $e');
      final p = pending;
      if (p != null) {
        _pendingHops.remove(seq);
        await _db.updatePingCorrelation(
          txEventId: p.txEventId,
          ackEventId: null,
          roundTripMs: null,
          status: AckStatus.errorWithReason('SEND_FAILED'),
        );
      }
      return;
    }
    final p = pending;
    if (p == null) return;
    detector.sent(ProbeKind.hop, p.sentAt);
    if (!p.done.isCompleted) {
      p.timer = Timer(_lostWindow, () => _onHopLost(p));
    }
    final end = await p.done.future;
    if (end != _HopEnd.refused && _detector == detector) {
      _applyChange(detector.hopResult(answered: end == _HopEnd.answered));
    }
  }

  void _onHopLost(_PendingHop p) {
    if (_pendingHops[p.seq] != p) return;
    _pendingHops.remove(p.seq);
    _lostHops[p.seq] = p;
    while (_lostHops.length > _lostHopsKept) {
      _lostHops.remove(_lostHops.keys.first);
    }
    pingsAnswered++; // a known outcome, as a timed-out ping
    _markTimedOut(p.txEventId);
    _emit(p.sentAt, AckStatus.timeout, hopProbe: true);
    if (!p.done.isCompleted) p.done.complete(_HopEnd.lost);
  }

  /// Our radio refused a hop probe (nothing went on air).
  void _onHopFailure(HopSendFailure f) {
    _PendingHop? p;
    for (final h in _pendingHops.values) {
      if (h.packetId == f.packetId) p = h;
    }
    if (p == null) return;
    _pendingHops.remove(p.seq);
    p.timer?.cancel();
    final throttled = AckStatus.throttleReasons.contains(f.reason);
    if (throttled) pingsThrottled++;
    final status =
        throttled ? AckStatus.throttled : AckStatus.errorWithReason(f.reason);
    DiagLog.instance.log('probe', 'hop probe refused: ${f.reason}');
    final done = p.done;
    unawaited(_db
        .updatePingCorrelation(
            txEventId: p.txEventId,
            ackEventId: null,
            roundTripMs: null,
            status: status)
        .catchError((Object e) {
      print('ActiveProbeService: refusal not saved: $e');
    }).whenComplete(() {
      if (!done.isCompleted) done.complete(_HopEnd.refused);
    }));
  }

  void _onPacket(ReceivedPacket packet) {
    if (packet.type != PacketType.hopPong) return;
    final base = _baseMeshNodeId;
    if (base == null ||
        packet.from != base ||
        packet.to != _radio.myNodeId ||
        _activeSessionId == null) {
      return;
    }
    final pong = HopPong.decode(packet.payload);
    if (pong == null || pong.runId != _runId) return;
    final at = DateTime.now();
    final pending = _pendingHops.remove(pong.seq);
    if (pending != null) {
      pending.timer?.cancel();
      unawaited(_recordPong(pending, pong, packet, at, late: false)
          .catchError((Object e) {
        print('ActiveProbeService: pong not saved: $e');
      }).whenComplete(() {
        if (!pending.done.isCompleted) pending.done.complete(_HopEnd.answered);
      }));
      return;
    }
    final lost = _lostHops.remove(pong.seq);
    if (lost != null) {
      // Late: stored (the back leg was heard), the probe stays lost.
      unawaited(_recordPong(lost, pong, packet, at, late: true)
          .catchError((Object e) {
        print('ActiveProbeService: late pong not saved: $e');
      }));
    }
  }

  /// Store [pong] (heard as [packet] at [at]) as the reply to [probe].
  Future<void> _recordPong(
      _PendingHop probe, HopPong pong, ReceivedPacket packet, DateTime at,
      {required bool late}) async {
    final legs = hopLegs(probe: probe.hopLimit, pong: pong, packet: packet);
    final baseRxAt = pong.baseRxMsOfDay == null
        ? null
        : hopTimeFromMsOfUtcDay(pong.baseRxMsOfDay!, probe.sentAt);
    final roundTripMs = at.difference(probe.sentAt).inMilliseconds;
    final role = pong.baseRole == null
        ? null
        : (_hopRadio?.deviceRoleName(pong.baseRole!) ?? '${pong.baseRole}');
    final position = _gps.lastPosition;
    final rowId = await _db.insertPacketEvent(
      PacketEventsCompanion.insert(
        sessionId: _activeSessionId!,
        timestamp: at,
        direction: late ? PacketDirection.rx : PacketDirection.ack,
        sourceNodeId: await _localNodeId(packet.from),
        packetType: late ? PacketType.hopPong : PacketType.ack,
        sourceKind: Value(late ? SourceKind.lateReply : SourceKind.ack),
        // Back leg: how we heard the pong. A relayed copy carries the
        // relay's signal, never stored as the base's (as for a classic
        // reply).
        rxSnr: Value(legs.backSnr),
        rxRssi: Value(legs.backRssi),
        // The relay's signal (the last link, relay → us) goes in its own
        // columns, read as "from <relay>".
        relayRxSnr: Value(legs.backRelayed ? packet.snr : null),
        relayRxRssi: Value(legs.backRelayed ? packet.rssi : null),
        hopCount: Value(legs.backHops ?? 0),
        hopStart: Value(packet.hopStart),
        hopLimit: Value(packet.hopLimit),
        relayNode: Value(packet.relayNode),
        // Out leg: how the base heard the probe, as the pong says.
        uplinkSnr: Value(legs.outSnr),
        uplinkRssi: Value(legs.outRssi),
        uplinkHopCount: Value(pong.hops),
        uplinkRelay: Value(pong.relayByte),
        baseRxAt: Value(baseRxAt),
        outLegMs: Value(baseRxAt?.difference(probe.sentAt).inMilliseconds),
        backLegMs: Value(
            baseRxAt == null ? null : at.difference(baseRxAt).inMilliseconds),
        baseProcessingMs: Value(pong.baseProcMs),
        baseTxPowerDbm: Value(pong.baseTxPowerDbm),
        baseDeviceRole: Value(role),
        seq: Value(pong.seq),
        fromNodeNum: Value(packet.from),
        toNodeNum: Value(packet.to),
        meshPacketId: Value(packet.packetId),
        channelIndex: Value(packet.channelIndex),
        rxLat: Value(position?.latitude),
        rxLon: Value(position?.longitude),
        rxAlt: Value(position?.altitude),
        gpsAccuracy: Value(position?.accuracy),
      ),
    );
    if (late) return;

    pingsAnswered++;
    pingsOk++;
    if (legs.backSnr != null) lastAckSnr = legs.backSnr;
    if (legs.backRssi != null) lastAckRssi = legs.backRssi;
    if (legs.outSnr != null) lastUplinkSnr = legs.outSnr;
    lastAckAt = at;
    _emit(
      probe.sentAt,
      AckStatus.received,
      snr: legs.backSnr,
      rssi: legs.backRssi,
      fromBase: !legs.backRelayed,
      latitude: position?.latitude,
      longitude: position?.longitude,
      hops: legs.backHops ?? 0,
      uplinkSnr: legs.outSnr,
      uplinkRssi: legs.outRssi,
      uplinkHops: pong.hops,
      uplinkRelay: pong.relayByte,
      relayByte: legs.backRelayed ? packet.relayNode : null,
      hopProbe: true,
    );
    await _db.updatePingCorrelation(
      txEventId: probe.txEventId,
      ackEventId: rowId,
      roundTripMs: roundTripMs,
      status: AckStatus.received,
    );
  }

  Future<int> _localNodeId(int meshNodeId) async {
    final existing = await _db.getNodeByMeshId(meshNodeId);
    if (existing != null) return existing.id;
    final node = _radio.nodes[meshNodeId];
    return _db.upsertNode(
      nodeId: meshNodeId,
      longName: node?.longName ?? '',
      shortName: node?.shortName ?? '',
      hwModel: node?.hwModel ?? '',
    );
  }

  void _emit(
    DateTime sentAt,
    String status, {
    double? snr,
    int? rssi,
    bool fromBase = false,
    double? latitude,
    double? longitude,
    int hops = 0,
    double? uplinkSnr,
    int? uplinkRssi,
    int? uplinkHops,
    int? uplinkRelay,
    int? relayByte,
    bool hopProbe = false,
  }) {
    if (_outcomes.isClosed) return;
    _outcomes.add(PingSample(
      sentAt: sentAt,
      answeredAt: DateTime.now(),
      status: status,
      snr: snr,
      rssi: rssi,
      fromBase: fromBase,
      latitude: latitude,
      longitude: longitude,
      hops: hops,
      uplinkSnr: uplinkSnr,
      uplinkRssi: uplinkRssi,
      uplinkHops: uplinkHops,
      uplinkRelay: uplinkRelay,
      relayByte: relayByte,
      hopProbe: hopProbe,
    ));
  }

  /// Push a sample as if a reply had just been recorded (Live map tests).
  @visibleForTesting
  void injectSample(PingSample s) {
    if (!_outcomes.isClosed) _outcomes.add(s);
  }

  void dispose() {
    stop();
    _outcomes.close();
    blockedReason.dispose();
    probeMode.dispose();
    loggerStoppedAt.dispose();
  }
}

/// How a hop probe ended.
enum _HopEnd { answered, lost, refused }

class _PendingHop {
  final int seq;
  final int txEventId;
  final DateTime sentAt;
  final int packetId;

  /// Hop limit the probe went out with (0 = Direct only).
  final int hopLimit;
  final done = Completer<_HopEnd>();
  Timer? timer;

  _PendingHop({
    required this.seq,
    required this.txEventId,
    required this.sentAt,
    required this.packetId,
    required this.hopLimit,
  });
}

/// Both legs of one answered hop probe, as stored: hops of each leg and
/// the signal of each leg that came direct (a relayed leg's signal is the
/// last relay's, never the base link's, so it is left out).
typedef HopLegs = ({
  int? backHops,
  bool backRelayed,
  double? backSnr,
  int? backRssi,
  bool outRelayed,
  double? outSnr,
  int? outRssi,
});

/// [HopLegs] of a [pong] heard as [packet], for a probe sent with hop limit
/// [probe].
///
/// Back hops: [hopsTravelled] of the pong. Out hops are the pong's; a probe sent with hop limit 0 cannot have been
/// relayed, so unknown reads as direct then.
HopLegs hopLegs(
    {required int probe,
    required HopPong pong,
    required ReceivedPacket packet}) {
  final backHops = hopsTravelled(packet);
  final backRelayed = (backHops ?? 0) > 0;
  final outHops = pong.hops ?? (probe == 0 ? 0 : null);
  final outRelayed = (outHops ?? 0) > 0;
  return (
    backHops: backHops,
    backRelayed: backRelayed,
    backSnr: backRelayed ? null : packet.snr,
    backRssi: backRelayed ? null : packet.rssi,
    outRelayed: outRelayed,
    outSnr: outRelayed ? null : pong.snrDb,
    outRssi: outRelayed ? null : pong.rssiDbm,
  );
}

class _PendingPing {
  final int txEventId;
  final DateTime sentAt;

  _PendingPing({required this.txEventId, required this.sentAt});
}

/// Result of one ping, for the live charts. [snr]/[rssi] are of the reply (base → you) when
/// the base itself answered.
class PingSample {
  final DateTime sentAt;
  final DateTime answeredAt;
  final String status;
  final double? snr;
  final int? rssi;
  final bool fromBase;

  /// Where the phone was when the reply arrived, so the Live map can drop
  /// a dot for it (replies never pass through PacketProcessor's stream).
  final double? latitude;
  final double? longitude;
  final int hops;

  /// How well the base heard the ping (you → base, dB), when the protocol
  /// reports it (MeshCore trace, a base logger's pong). Null otherwise, and
  /// for a relayed out leg (the relay's signal, not the base link's).
  final double? uplinkSnr;

  /// The out leg's RSSI, hops and last relay byte (a base logger's pong).
  final int? uplinkRssi;
  final int? uplinkHops;
  final int? uplinkRelay;

  /// The back leg's last relay byte when the reply was relayed.
  final int? relayByte;

  /// A hop probe (answered by a base logger's pong, or lost) rather than
  /// a classic receipt ping.
  final bool hopProbe;

  /// Both legs are known: a base logger's pong, or a MeshCore trace.
  bool get twoWay => uplinkSnr != null || uplinkRssi != null;

  const PingSample({
    required this.sentAt,
    required this.answeredAt,
    required this.status,
    this.snr,
    this.rssi,
    this.fromBase = false,
    this.latitude,
    this.longitude,
    this.hops = 0,
    this.uplinkSnr,
    this.uplinkRssi,
    this.uplinkHops,
    this.uplinkRelay,
    this.relayByte,
    this.hopProbe = false,
  });

  bool get hasGps => latitude != null && longitude != null;
}
