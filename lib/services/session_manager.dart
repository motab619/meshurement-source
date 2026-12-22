// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/database/app_database.dart';
import '../data/database/network_queries.dart';
import '../data/radio/mesh_radio.dart';
import '../data/radio/meshtastic/meshtastic_presets.dart';
import '../demo/demo_mode.dart';
import '../utils/constants.dart';
import 'active_probe_service.dart';
import 'airtime_model.dart';
import 'base_node.dart';
import 'base_ride_along_detector.dart';
import 'battery_hint.dart';
import 'gps_service.dart';
import 'out_of_range_monitor.dart';
import 'diag_log.dart';
import 'network/network_trace_runner.dart';
import 'network/survey_quiet.dart';
import 'network_track_recorder.dart';
import 'packet_processor.dart';
import 'radio_roles.dart';
import 'range_test_detector.dart';
import 'rig_math.dart';
import '../utils/platform_text.dart';

/// Why a session could not start (shown to the user as is).
class SessionStartError implements Exception {
  final String message;
  const SessionStartError(this.message);

  @override
  String toString() => message;
}

/// A MeshCore session with neither the base beacon nor pings on: the
/// mobile would hear nothing on a quiet test frequency. A [StateError] and
/// a [SessionStartError] (shown as is).
class SessionProbeOffError extends StateError implements SessionStartError {
  SessionProbeOffError()
      : super('A MeshCore session needs the base beacon or pings on: the '
            'base sends nothing by itself, so nothing else is ever heard '
            'on the test frequency. Turn pings on, or set a base beacon '
            'interval in Settings → Node Setup.');

  @override
  String toString() => message;
}

/// Manages session lifecycle. Sessions persist across app restarts.
class SessionManager {
  final AppDatabase _db;
  final MeshRadio _radio;
  final GpsService _gps;
  final PacketProcessor _packetProcessor;
  final RangeTestDetector _rangeTestDetector;
  final ActiveProbeService _activeProbeService;
  final OutOfRangeMonitor _outOfRangeMonitor;
  final SharedPreferences _prefs;
  final BaseRideAlongDetector? _rideAlong;

  /// Whether this device is the base logger right now (it then may not
  /// record a session: the two are one or the other on one device).
  final bool Function() _baseLoggerOn;


  /// A network session's GPS track and Bluetooth link gaps.
  final NetworkTrackRecorder _track;

  /// A network session's automatic trace routes (Phase 3); null = none
  /// (tests that don't need them).
  final NetworkTraceRunner? _networkTraces;

  final Random _random;

  Session? _activeSession;
  StreamSubscription<RadioChannelStats>? _statsSub;

  /// MeshCore sessions: trace outcomes fed to the beacon tracker and the
  /// out-of-range monitor, and base beacon changes from Radio Setup.
  StreamSubscription<PingSample>? _traceSub;
  StreamSubscription<({BeaconKind kind, int intervalSec})>? _beaconSub;
  int? _oorTimeoutSec;
  double? _maxAirUtilTx;
  double? _maxChannelUtil;
  final StreamController<Session?> _sessionController =
      StreamController<Session?>.broadcast();

  Session? get activeSession => _activeSession;

  /// A one-off note for the user after the last [startSession] succeeded
  /// (Android's battery hint, once ever), or null. The UI shows it, e.g.
  /// as a snack bar, right after the start.
  String? startNotice;

  /// Whether the session recording right now belongs to [coverageMapId]
  /// (such a map must not be deleted).
  bool isRecordingInto(int coverageMapId) =>
      _activeSession?.coverageMapId == coverageMapId;
  Stream<Session?> get sessionStream => _sessionController.stream;

  SessionManager({
    required AppDatabase db,
    required MeshRadio radio,
    required GpsService gps,
    required PacketProcessor packetProcessor,
    required RangeTestDetector rangeTestDetector,
    required ActiveProbeService activeProbeService,
    required OutOfRangeMonitor outOfRangeMonitor,
    required SharedPreferences prefs,
    BaseRideAlongDetector? rideAlong,
    bool Function()? baseLoggerOn,
    NetworkTrackRecorder? track,
    NetworkTraceRunner? networkTraces,
    Random? random,
  })  : _networkTraces = networkTraces,
        _track = track ??
            NetworkTrackRecorder(
                db: db, positions: gps.positionStream, radio: radio),
        _baseLoggerOn = baseLoggerOn ?? (() => false),
        _random = random ?? Random(),
        _db = db,
        _radio = radio,
        _gps = gps,
        _packetProcessor = packetProcessor,
        _rangeTestDetector = rangeTestDetector,
        _activeProbeService = activeProbeService,
        _outOfRangeMonitor = outOfRangeMonitor,
        _prefs = prefs,
        _rideAlong = rideAlong;

  /// Check for and resume an active session on app startup
  Future<void> initialize() async {
    final activeSessionId = _prefs.getInt(AppConstants.prefActiveSessionId);
    if (activeSessionId != null) {
      _activeSession = await _db.getSessionById(activeSessionId);
      if (_activeSession != null && _activeSession!.isActive) {
        _packetProcessor.activeSessionId = _activeSession!.id;
        _packetProcessor.networkSession = _activeSession!.isNetwork;
        await _startMonitoring(_activeSession!);
        _sessionController.add(_activeSession);
        // Don't prompt here (no context); just learn whether alerts work.
        unawaited(_outOfRangeMonitor.checkNotificationPermission());
      } else {
        // Session was ended or deleted externally
        await _prefs.remove(AppConstants.prefActiveSessionId);
        _activeSession = null;
        _sessionController.add(null);
      }
    }
  }

  /// Demo mode: make [session] the active one without touching the saved
  /// "active session" setting (so a real session is never disturbed).
  Future<void> attachDemo(Session session) async {
    _activeSession = session;
    _packetProcessor.activeSessionId = session.id;
    _packetProcessor.networkSession = session.isNetwork;
    await _startMonitoring(session, trackBeacons: false);
    _sessionController.add(session);
  }

  /// Seconds after which an unanswered probe of the session counts as lost
  /// (`ActiveProbeService.pingTimeoutSecFor` at the interval it will run
  /// at); null when no probe runs.
  int? _lostWindowSec(bool meshcore, int pingSec, int traceBeaconSec) {
    final interval = meshcore
        ? meshCoreProbeIntervalSec(
            pingIntervalSec: pingSec, beaconIntervalSec: traceBeaconSec)
        : pingSec;
    if (interval <= 0) return null;
    return ActiveProbeService.pingTimeoutSecFor(_radio.protocol, interval);
  }

  /// The ping interval that will actually be used for [requested] seconds
  /// with the connected radio's LoRa settings: never faster than the
  /// recommendation ([lowestPingIntervalSec]). Safe to call from the UI to preview.
  ///
  /// MeshCore: the floor is a trace exchange's airtime, not a DM ping's.
  int effectivePingIntervalSec(int requested) =>
      max(requested, lowestPingIntervalSec());

  /// The default ping interval: 30 s on every range setting (Andy,
  /// 2026-11-29; was the 2 % recommendation per radio, 60 s on Long Fast),
  /// raised only where the airtime floor is longer (relays).
  int recommendedPingIntervalSec() =>
      max(AppConstants.defaultPingIntervalSec, _airtimeFloorSec());

  /// The shortest ping interval the user may pick: the recommendation.
  /// Never faster (Andy 2026-11-30); slower is always allowed.
  int lowestPingIntervalSec() => recommendedPingIntervalSec();

  /// The airtime budget's floor (`AirtimeModel.lowestIntervalSecFor`),
  /// which only the relays' repeats push above the 30 s default.
  int _airtimeFloorSec() =>
      AirtimeModel.lowestIntervalSecFor(_radio.currentPreset,
          protocol: _radio.protocol,
          relaysAllowed: relaysAllowedFor(_prefs, _radio.protocol));

  /// What a new session pings at before flooring: the user's Settings
  /// choice, else the recommendation.
  int requestedPingIntervalSec() =>
      AppConstants.storedPingIntervalSec(_prefs) ??
      recommendedPingIntervalSec();

  /// With relays in the test mesh (Node Setup), each repeats the exchange:
  /// the floor counts them, at most [RadioRoles.maxRelayHops]; none with
  /// "Direct only" on (Meshtastic: the probe may not be relayed).
  int _effectiveIntervalSec(int requested, RadioProtocol protocol) => max(
      requested,
      AirtimeModel.minIntervalSecFor(_radio.currentPreset,
          protocol: protocol,
          relaysAllowed: relaysAllowedFor(_prefs, protocol)));

  /// Relays the probe may pass (the airtime floor's count): the test
  /// mesh's relays, at most [RadioRoles.maxRelayHops], or 0 with "Direct
  /// only" on a Meshtastic session.
  static int relaysAllowedFor(SharedPreferences prefs, RadioProtocol protocol) {
    final relays = RadioRoles.relayHopsIn(prefs);
    if (protocol == RadioProtocol.meshtastic &&
        relays > 0 &&
        AppConstants.probeDirectOnly(prefs)) {
      return 0;
    }
    return relays;
  }

  /// The trace probe interval of a MeshCore session: the base beacon (the
  /// mobile's trace schedule) and pings are one mechanism, so it runs at
  /// the smaller of the two intervals that are on; 0 when both are off.
  /// Both arguments are already floored ([effectivePingIntervalSec]).
  static int meshCoreProbeIntervalSec(
      {required int pingIntervalSec, required int beaconIntervalSec}) {
    final on = [pingIntervalSec, beaconIntervalSec].where((s) => s > 0);
    return on.isEmpty ? 0 : on.reduce(min);
  }

  /// Trace beacon interval Radio Setup recorded for the base (0 when off
  /// or not a trace beacon), floored for the connected radio.
  int _recordedTraceBeaconSec(RadioProtocol protocol) {
    final b = RadioRoles.beaconIn(_prefs);
    if (b == null || b.kind != BeaconKind.trace || b.intervalSec <= 0) {
      return 0;
    }
    return _effectiveIntervalSec(b.intervalSec, protocol);
  }

  /// Start a new recording session.
  ///
  /// Throws [SessionStartError] when the radio isn't usable or the app may
  /// not use location (a session without positions maps nothing). Starts
  /// GPS if it isn't running yet; a missing fix is not an error (check
  /// [GpsService.state] afterwards to warn).
  ///
  /// [baseMeshNodeId] is the base radio's mesh node number: the Radio Setup
  /// base, or the user's pick when there is none. The session stores it
  /// (the map is only the place), so pings, beacons and the out-of-range
  /// monitor follow the radio actually standing at the base. Null refuses.
  Future<Session> startSession({
    required int coverageMapId,
    required int? baseMeshNodeId,
    String name = '',
    int? remoteNodeId,
    String hwAntenna = '',
    String hwNodeModel = '',
    String hwNotes = '',
    int pingIntervalSec = 0,
    int? mobileRigId,
    int? baseRigId,
  }) async {
    // Never test on the public mesh.
    if (!_radio.isReady) {
      throw const SessionStartError('Node not connected over Bluetooth');
    }
    if (_radio.onPublicChannel) {
      throw const SessionStartError('Your node is on the public channel — run '
          'Settings → Node Setup first');
    }
    if (_baseLoggerOn()) {
      throw const SessionStartError('This device is the base logger. Stop '
          'the base logger first: one device either logs at the base or '
          'records a walk.');
    }
    if (baseMeshNodeId == null) {
      throw const SessionStartError('No base node set up. Run Settings → '
          'Node Setup, or pick the base node (the one that stays put).');
    }
    // A base that is the radio in hand would ping itself (the radio
    // answers locally, so every ping looks delivered) and never hear "the
    // base". Seen on the bench 2026-10-26.
    if (baseMeshNodeId == _radio.myNodeId) {
      throw const SessionStartError('The base node is the node you are '
          'connected to, so it would ping itself. Connect to the node you '
          'carry, or run Settings → Node Setup to choose the base.');
    }

    // MeshCore: the base beacon is our own trace schedule, and with it and
    // pings both off nothing would be heard at all.
    final meshcore = _radio.protocol == RadioProtocol.meshcore;
    final pingSec =
        pingIntervalSec > 0 ? effectivePingIntervalSec(pingIntervalSec) : 0;
    final traceBeaconSec =
        meshcore ? _recordedTraceBeaconSec(_radio.protocol) : 0;
    if (meshcore &&
        meshCoreProbeIntervalSec(
                pingIntervalSec: pingSec, beaconIntervalSec: traceBeaconSec) ==
            0) {
      throw SessionProbeOffError();
    }

    await _requireLocation();

    // Snapshot the rigs now so later profile edits don't change this session.
    final mobileRig = await _rigById(mobileRigId);
    final baseRig = await _rigById(baseRigId);

    // End any existing active session first
    if (_activeSession != null) {
      await endSession();
    }

    // The base's beacon, as Radio Setup left it (unknown: the first beacon
    // heard decides).
    final beacon = RadioRoles.beaconIn(_prefs);

    final baseNodeId = await _baseNodeRow(baseMeshNodeId);

    final sessionId = await _db.createSession(
      coverageMapId: coverageMapId,
      name: name,
      remoteNodeId: remoteNodeId,
      baseNodeId: baseNodeId,
      // Legacy hw* fields (kept for CSV/back-compat): fall back to the
      // mobile rig's details when not given explicitly.
      hwAntenna: hwAntenna.isNotEmpty
          ? hwAntenna
          : (mobileRig == null
              ? ''
              : [
                  mobileRig.antennaName,
                  if (mobileRig.antennaGainDbi != 0)
                    '${mobileRig.antennaGainDbi} dBi',
                ].where((e) => e.isNotEmpty).join(' ')),
      hwNodeModel:
          hwNodeModel.isNotEmpty ? hwNodeModel : (mobileRig?.radioModel ?? ''),
      hwNotes: hwNotes.isNotEmpty ? hwNotes : (mobileRig?.notes ?? ''),
      mobileRigId: mobileRig?.id,
      baseRigId: baseRig?.id,
      mobileRigJson: mobileRig?.encode(),
      baseRigJson: baseRig?.encode(),
      pingIntervalSec: pingSec,
      loraPreset: _radio.currentPreset?.id ?? '',
      radioSettings: _radio.radioSettings,
      // The base's TX power, when the app wrote or read it for this very
      // base (Node Setup, a remote change); most readings are its signal.
      baseTxPowerDbm: RadioRoles.baseTxPowerIn(_prefs, baseMeshNodeId),
      protocol: _radio.protocol.name,
      packetAirtimeMs: AirtimeModel.probeAirtimeMsFor(_radio.currentPreset,
          protocol: _radio.protocol),
      // MeshCore: always the trace beacon (every trace answer is a beacon
      // sample), at the base beacon interval (0 = only pings drive it).
      beaconKind:
          meshcore ? BeaconKind.trace.dbValue : (beacon?.kind.dbValue ?? ''),
      beaconIntervalSec: meshcore ? traceBeaconSec : (beacon?.intervalSec ?? 0),
      // Test mesh (schema v12): Meshtastic pings are the classic want_ack
      // ping (the hop probe comes with the base logger); MeshCore link
      // checks are traces, neither kind. The lost window is the probe's
      // reply timeout.
      probeKind: !meshcore && pingSec > 0 ? 'classic' : null,
      // The two-way probe's run id (random u16, never 0), shared with a
      // base logger's records of the same walk.
      runId: !meshcore && pingSec > 0 ? 1 + _random.nextInt(0xFFFE) : null,
      lostWindowSec: _lostWindowSec(meshcore, pingSec, traceBeaconSec),
      channelName: _radio.primaryChannelName,
      // Unused since 1.2.0 (everything is free); true so an older app
      // version reading this data shows all of it.
      recordedWithPro: true,
    );

    _activeSession = await _db.getSessionById(sessionId);
    _packetProcessor.activeSessionId = sessionId;
    _packetProcessor.networkSession = false;
    await _startMonitoring(_activeSession!);

    await _prefs.setInt(AppConstants.prefActiveSessionId, sessionId);
    _sessionController.add(_activeSession);

    // Out-of-range alerts need notifications: ask now (the first time),
    // with the user looking at the app, instead of cold at launch.
    unawaited(_outOfRangeMonitor.requestNotificationPermission());
    startNotice = DemoMode.enabled ? null : AndroidBatteryHint.takeOnce(_prefs);

    return _activeSession!;
  }

  /// Location may have been allowed in Settings since launch: retry, and
  /// refuse with the reason when it still can't be used.
  Future<void> _requireLocation() async {
    final gps = await _gps.ensureStarted();
    switch (gps.status) {
      case GpsStatus.denied:
        throw SessionStartError('Location permission is off, so '
            'nothing could be placed on the map. Allow it in '
            '${PlatformText.appPermission('Location')} '
            '("While Using the App"${PlatformText.isAndroid ? ', precise' : ''}), '
            'then try again.');
      case GpsStatus.off:
        throw SessionStartError(PlatformText.locationServicesOff);
      default:
        break;
    }
  }

  /// Start a Network Mode session (`docs/design/network-mode.md`): listen
  /// to the mesh the connected node is on and map who is heard where.
  ///
  /// Allowed on any channel, the public one included (D1: Base Mode's
  /// public-channel refusal does not apply). There is no base: no Range
  /// Test prompt, no out-of-range monitor, no pings, no base beacon, no
  /// stranger banner, no ride-along detector, no Live Activity. It sends
  /// nothing (phase 1–2; automatic trace routes are phase 3). GPS runs in
  /// background mode as in Base Mode.
  ///
  /// Records into the network map [coverageMapId] ("Continue a previous
  /// drive"), or into a new network map named [newMapName] when no id is
  /// given ("Start from scratch"; a dated name when that is empty too).
  /// Only the mobile's hardware profile; the base's stays empty.
  Future<Session> startNetworkSession({
    int? coverageMapId,
    String? newMapName,
    String name = '',
    int? mobileRigId,
  }) async {
    if (!_radio.isReady) {
      throw const SessionStartError('Node not connected over Bluetooth');
    }
    if (_baseLoggerOn()) {
      throw const SessionStartError('This device is the base logger. Stop '
          'the base logger first: one device either logs at the base or '
          'records a drive.');
    }
    if (coverageMapId != null) {
      final map = await _db.getCoverageMap(coverageMapId);
      if (map == null || !map.isNetwork) {
        throw const SessionStartError('Pick a network map, or start from '
            'scratch: a base map is for walks with your base node.');
      }
    }
    await _requireLocation();

    final mobileRig = await _rigById(mobileRigId);
    if (_activeSession != null) {
      await endSession();
    }

    final mapId = coverageMapId ??
        await _db.createCoverageMap(
          name: (newMapName ?? '').trim().isNotEmpty
              ? newMapName!.trim()
              : defaultNetworkMapName(DateTime.now()),
          kind: MapKind.network,
        );

    final sessionId = await _db.createSession(
      coverageMapId: mapId,
      name: name,
      mode: SessionMode.network,
      hwAntenna: mobileRig == null
          ? ''
          : [
              mobileRig.antennaName,
              if (mobileRig.antennaGainDbi != 0)
                '${mobileRig.antennaGainDbi} dBi',
            ].where((e) => e.isNotEmpty).join(' '),
      hwNodeModel: mobileRig?.radioModel ?? '',
      hwNotes: mobileRig?.notes ?? '',
      mobileRigId: mobileRig?.id,
      mobileRigJson: mobileRig?.encode(),
      loraPreset: _radio.currentPreset?.id ?? '',
      radioSettings: _radio.radioSettings,
      protocol: _radio.protocol.name,
      channelName: _radio.primaryChannelName,
      // Unused since 1.2.0 (everything is free); true so an older app
      // version reading this data shows all of it.
      recordedWithPro: true,
    );

    _activeSession = await _db.getSessionById(sessionId);
    _packetProcessor.activeSessionId = sessionId;
    _packetProcessor.networkSession = true;
    await _startMonitoring(_activeSession!);
    // A busy mesh makes a node with a buzzer beep all drive long.
    if (!DemoMode.enabled) unawaited(SurveyQuiet.silence(_prefs, _radio));

    await _prefs.setInt(AppConstants.prefActiveSessionId, sessionId);
    _sessionController.add(_activeSession);
    startNotice = DemoMode.enabled ? null : AndroidBatteryHint.takeOnce(_prefs);
    return _activeSession!;
  }

  /// "Drive 2026-11-20", the name of a network map started from scratch.
  static String defaultNetworkMapName(DateTime t) =>
      'Drive ${t.year}-${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';

  /// Local Nodes.id for the base [meshNodeId], adding the row (with what
  /// the radio knows of it) when the app has never recorded that node.
  Future<int> _baseNodeRow(int meshNodeId) async {
    final existing = await _db.getNodeByMeshId(meshNodeId);
    if (existing != null) return existing.id;
    final user = _radio.nodes[meshNodeId];
    await _db.upsertNode(
      nodeId: meshNodeId,
      longName: user?.longName ?? '',
      shortName: user?.shortName ?? '',
      hwModel: user?.hwModel ?? '',
    );
    return (await _db.getNodeByMeshId(meshNodeId))!.id;
  }

  Future<RigSpec?> _rigById(int? id) async {
    if (id == null) return null;
    final rig = await _db.getRigProfile(id);
    return rig == null ? null : RigSpec.fromProfile(rig);
  }

  /// End the current session
  Future<void> endSession() async {
    if (_activeSession == null) return;
    _endingSessionId = _activeSession!.id;
    try {
      await _endActiveSession();
    } finally {
      _endingSessionId = null;
    }
  }

  /// The session being ended by [endSession], while it runs.
  int? _endingSessionId;

  /// Whether session [id] is recording and not being ended.
  bool _recording(int id) => _activeSession?.id == id && _endingSessionId != id;

  Future<void> _endActiveSession() async {
    _activeProbeService.stop();
    await _traceSub?.cancel();
    _traceSub = null;
    await _beaconSub?.cancel();
    _beaconSub = null;
    DiagLog.instance.log('session', 'ended');
    if (_activeSession!.isNetwork && !DemoMode.enabled) {
      unawaited(SurveyQuiet.restore(_prefs, _radio));
    }
    _outOfRangeMonitor.stop();
    _rideAlong?.stop();
    await _networkTraces?.stop();
    await _track.stop();
    _gps.setBackgroundMode(false);
    await _statsSub?.cancel();
    _statsSub = null;
    await _db.endSession(_activeSession!.id);
    _packetProcessor.stopBeaconTracking();
    _packetProcessor.otherRadios.stop();
    _packetProcessor.activeSessionId = null;
    _packetProcessor.networkSession = false;
    await _packetProcessor.flushLastHeard();
    _rangeTestDetector.endSession();

    await _prefs.remove(AppConstants.prefActiveSessionId);
    _activeSession = null;
    _sessionController.add(null);
  }

  /// Keep the highest radio-reported airtime figures on the session row.
  void _trackRadioStats(Session session) {
    _statsSub?.cancel();
    _maxAirUtilTx = session.radioAirUtilTx;
    _maxChannelUtil = session.radioChannelUtil;
    void take(RadioChannelStats s) {
      final air = max(_maxAirUtilTx ?? 0, s.airUtilTxPercent);
      final chan = max(_maxChannelUtil ?? 0, s.channelUtilizationPercent);
      if (air == _maxAirUtilTx && chan == _maxChannelUtil) return;
      _maxAirUtilTx = air;
      _maxChannelUtil = chan;
      unawaited(_db
          .updateSessionRadioStats(session.id,
              airUtilTx: air, channelUtil: chan)
          .catchError((Object e) {
        print('SessionManager: radio stats not saved: $e');
      }));
    }

    final last = _radio.lastChannelStats;
    if (last != null &&
        DateTime.now().difference(last.measuredAt).inMinutes < 5) {
      take(last);
    }
    _statsSub = _radio.channelStats.listen(take);
  }

  /// Point the out-of-range monitor (and pings, if enabled) at the
  /// session's base radio (its map's, for sessions from before schema v8).
  Future<void> _startMonitoring(Session session,
      {bool trackBeacons = true}) async {
    DiagLog.instance.log(
        'session',
        'start #${session.id} map ${session.coverageMapId} '
            'ping ${session.pingIntervalSec}s');
    final baseMeshNodeId = await _db.baseMeshNodeIdForSession(session);
    DiagLog.instance.log('session', 'base ${diagNode(baseMeshNodeId)}');
    _gps.setBackgroundMode(true);
    _trackRadioStats(session);
    // A network session has no base: nothing to trust, watch, track or
    // ping (and no ride-along or stranger checks).
    if (session.isNetwork) {
      await _track.start(session.id);
      // Automatic trace routes (Meshtastic, not in demo mode; the runner
      // says why not otherwise). Not for a demo session attached here.
      if (trackBeacons) await _networkTraces?.start(session);
      return;
    }
    // Our base's beacons are recorded without asking.
    _rangeTestDetector.trust([_prefs.getInt(baseNodePrefKey)]);
    if (baseMeshNodeId == null) return;
    _rangeTestDetector.trust([baseMeshNodeId]);
    // Any other radio on the test channel gets a live banner.
    _packetProcessor.otherRadios.start(
        baseNodeId: baseMeshNodeId,
        ownNodes: RadioRoles.relaysIn(_prefs).map((r) => r.nodeNum));
    // The base put in the car and driven off with the phone: offer to trim.
    unawaited(_rideAlong?.start(session, baseMeshNodeId));

    // Pings may be slower than the saved setting (airtime floor), and the
    // monitor must tolerate at least 3 missed pings. The session's own
    // protocol decides the floor (on resume the radio may not be back yet).
    final protocol = session.protocol == RadioProtocol.meshcore.name
        ? RadioProtocol.meshcore
        : RadioProtocol.meshtastic;
    final trace = protocol == RadioProtocol.meshcore;
    final pingSec = session.pingIntervalSec > 0
        ? _effectiveIntervalSec(session.pingIntervalSec, protocol)
        : 0;
    // MeshCore: one trace schedule serves as both beacon and ping.
    final intervalSec = trace
        ? meshCoreProbeIntervalSec(
            pingIntervalSec: pingSec,
            beaconIntervalSec: session.beaconIntervalSec > 0
                ? _effectiveIntervalSec(session.beaconIntervalSec, protocol)
                : 0)
        : pingSec;
    if (trackBeacons) {
      // Kind none: unknown, decided by the first beacon heard.
      _packetProcessor.startBeaconTracking(
        baseNodeId: baseMeshNodeId,
        kind: trace ? BeaconKind.trace : BeaconKind.fromDb(session.beaconKind),
        intervalSec: trace ? intervalSec : session.beaconIntervalSec,
      );
    }
    if (trace) {
      _followTraces(session, baseMeshNodeId, trackBeacons: trackBeacons);
    }
    // A base logger may answer (two-way probe): its pongs stretch the ping
    // interval (`AirtimeModel.hopIntervalSecFor`), so the window allows
    // three misses at the stretched interval.
    _configureOutOfRange(baseMeshNodeId,
        protocol: protocol,
        intervalSec: !trace && session.runId != null && intervalSec > 0
            ? AirtimeModel.hopIntervalSecFor(
                MeshtasticPresets.fromId(session.loraPreset) ??
                    _radio.currentPreset,
                intervalSec)
            : intervalSec,
        beaconSec: trace ? 0 : session.beaconIntervalSec);

    if (intervalSec > 0) {
      final relays = RadioRoles.relayHopsIn(_prefs);
      _activeProbeService.start(
        sessionId: session.id,
        baseMeshNodeId: baseMeshNodeId,
        intervalSec: intervalSec,
        // Meshtastic: the two-way probe (a base logger's pongs), from
        // schema v12 sessions on.
        runId: trace ? null : session.runId,
        relayHops: trace ? 0 : relays,
        directOnly:
            !trace && relays > 0 && AppConstants.probeDirectOnly(_prefs),
      );
    }
  }

  void _configureOutOfRange(int baseMeshNodeId,
      {required RadioProtocol protocol,
      required int intervalSec,
      required int beaconSec}) {
    final timeoutSec = outOfRangeTimeoutSecFor(
      prefSec: AppConstants.outOfRangeTimeoutSec(_prefs),
      intervalSec: intervalSec,
      replySec: ActiveProbeService.pingTimeoutSecFor(protocol, intervalSec),
      beaconSec: beaconSec,
    );
    _oorTimeoutSec = timeoutSec;
    _outOfRangeMonitor.configure(
        baseNodeId: baseMeshNodeId, timeoutSec: timeoutSec);
  }

  /// The out-of-range window: the user's setting, but at least three
  /// missed probes. Three probes after the last answer go out at 1, 2 and
  /// 3 intervals, and the third can only be answered within its reply
  /// timeout after that, so the window is 3 × interval + the reply time
  /// (3 × interval alone fired before the third reply could land: two
  /// misses, not three). With pings off the base is only heard when it
  /// beacons, so the window spans two beacon intervals plus the
  /// firmware's jitter, or every telemetry gap would read as out of range.
  static int outOfRangeTimeoutSecFor({
    required int prefSec,
    required int intervalSec,
    required int replySec,
    required int beaconSec,
  }) =>
      [
        prefSec,
        if (intervalSec > 0) 3 * intervalSec + replySec,
        if (intervalSec == 0 && beaconSec > 0) 2 * beaconSec + 30,
      ].reduce(max);

  /// MeshCore: the radio consumes trace replies itself (they never reach
  /// the packet stream), so each trace outcome is fed here to the
  /// out-of-range monitor and the beacon tracker: an answer from the base
  /// is the base heard and a beacon sample, a timeout one beacon miss.
  /// Also follows base beacon changes made in Radio Setup mid-session.
  void _followTraces(Session session, int baseMeshNodeId,
      {required bool trackBeacons}) {
    _traceSub?.cancel();
    _traceSub = _activeProbeService.outcomes.listen((sample) {
      if (_activeSession?.id != session.id) return;
      final beacons = _packetProcessor.beacons;
      if (sample.status == AckStatus.received && sample.fromBase) {
        _outOfRangeMonitor.onPacketReceived(baseMeshNodeId);
        if (trackBeacons && beacons.active) {
          beacons.onBeacon(BeaconKind.trace, sample.answeredAt,
              lat: sample.latitude, lon: sample.longitude);
        }
      } else if (sample.status == AckStatus.timeout &&
          trackBeacons &&
          beacons.active) {
        beacons.onTraceTimeout(sample.answeredAt);
      }
    });
    _beaconSub?.cancel();
    _beaconSub = RadioRoles.beaconChanges.listen((b) {
      unawaited(_retuneTrace(session.id, baseMeshNodeId, b));
    });
  }

  /// The base beacon changed while a MeshCore session records: store the
  /// new interval on the session and move the trace probe to the new rule
  /// interval (stopping it when both beacon and pings are now off).
  Future<void> _retuneTrace(int sessionId, int baseMeshNodeId,
      ({BeaconKind kind, int intervalSec}) beacon) async {
    final session = _activeSession;
    if (session == null || !_recording(sessionId)) return;
    final beaconSec = beacon.kind == BeaconKind.trace && beacon.intervalSec > 0
        ? _effectiveIntervalSec(beacon.intervalSec, RadioProtocol.meshcore)
        : 0;
    await _db.updateSessionBeacon(sessionId,
        kind: BeaconKind.trace.dbValue, intervalSec: beaconSec);
    // The session may have ended meanwhile: leave the probe, tracker and
    // monitor as endSession left them.
    if (!_recording(sessionId)) return;
    final pingSec = session.pingIntervalSec > 0
        ? _effectiveIntervalSec(session.pingIntervalSec, RadioProtocol.meshcore)
        : 0;
    final probeSec = meshCoreProbeIntervalSec(
        pingIntervalSec: pingSec, beaconIntervalSec: beaconSec);
    DiagLog.instance.log('session',
        'trace beacon ${beaconSec}s, ping ${pingSec}s -> probe ${probeSec}s');
    if (probeSec == 0) {
      _activeProbeService.stop();
    } else if (_activeProbeService.isActive) {
      _activeProbeService.retune(probeSec);
    } else {
      _activeProbeService.start(
          sessionId: sessionId,
          baseMeshNodeId: baseMeshNodeId,
          intervalSec: probeSec);
    }
    _packetProcessor.beacons.retune(probeSec);
    final timeout = outOfRangeTimeoutSecFor(
      prefSec: AppConstants.outOfRangeTimeoutSec(_prefs),
      intervalSec: probeSec,
      replySec: ActiveProbeService.pingTimeoutSecFor(
          RadioProtocol.meshcore, probeSec),
      beaconSec: 0,
    );
    if (timeout != _oorTimeoutSec) {
      _configureOutOfRange(baseMeshNodeId,
          protocol: RadioProtocol.meshcore,
          intervalSec: probeSec,
          beaconSec: 0);
    }
    final updated = await _db.getSessionById(sessionId);
    // Never put an ended session back as the active one.
    if (updated == null || !_recording(sessionId)) return;
    _activeSession = updated;
    _sessionController.add(updated);
  }

  void dispose() {
    unawaited(_track.dispose());
    _traceSub?.cancel();
    _beaconSub?.cancel();
    _statsSub?.cancel();
    _sessionController.close();
  }
}
