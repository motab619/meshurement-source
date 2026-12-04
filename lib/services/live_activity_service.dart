// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database/app_database.dart';
import '../data/database/network_queries.dart';
import '../data/radio/mesh_radio.dart';
import '../ui/protocol_text.dart';
import '../utils/constants.dart';
import '../utils/signal_color_mapper.dart';
import 'active_probe_service.dart';
import 'diag_log.dart';
import 'live/live_alert.dart';
import 'live/live_reading.dart';
import 'live/nodes_heard.dart';
import 'live/second_node_status.dart';
import 'out_of_range_monitor.dart';
import 'packet_processor.dart';
import 'session_manager.dart';

// The Live Activity shows the same living element as the Live screen
// (live view 1.1, package G): the same reading ([liveReadingProvider] /
// [recentReadingsProvider]), the same node count ([NodesHeard.label]), the
// same quiet spell and the same alerts, pushed in by [bindLiveActivityFeed].
// It never counts nodes or picks "the last signal" on its own.
//
// What it shows (the widget extension draws it, `ios/MeshActivity/`):
// - Link test: a state word (BASE HEARD / BASE LOST / LINK LOST / GPS…),
//   the link margin as a meter with its band word ("GOOD +14"), "heard 8 s
//   ago" (a timer the system runs), and pings answered "9/10".
// - Survey: REC / LINK LOST, the last node heard and how ("Cedar Roof ·
//   via relay") with its age, "17 nodes (5 direct)", "listening 10:04"
//   before the first packet and in a quiet spell, and the second node's
//   mesh as a tag (its link loss is a state).
//
// Updates: a state change goes at once; a new reading or count while the
// state is steady at most every [LiveActivityService.minUpdateGap]; an
// unchanged state is re-sent every [LiveActivityService.keepAlive] so the
// lock screen doesn't grey out as stale. The timers run on the device.

/// What the live view knows, pushed into the service by
/// [bindLiveActivityFeed] (or by a test).
@immutable
class LiveActivityFeed {
  /// [recentReadingsProvider]: newest first.
  final List<LiveReading> readings;

  /// [nodesHeardProvider] of the recording (null while idle or loading).
  final NodesHeard? nodes;

  /// [quietSpellProvider] (Survey only).
  final QuietSpell? quiet;

  /// [liveAlertsProvider] has the GPS alert (off, not allowed, no fix).
  final bool gpsLost;

  /// [liveAlertsProvider] has the second node's link-lost alert.
  final bool secondLinkLost;

  /// The second node's mesh, when one was picked.
  final RadioProtocol? secondMesh;

  const LiveActivityFeed({
    this.readings = const [],
    this.nodes,
    this.quiet,
    this.gpsLost = false,
    this.secondLinkLost = false,
    this.secondMesh,
  });

  static const empty = LiveActivityFeed();
}

/// The state word of the activity (`phase` in the ContentState).
enum LiveActivityPhase {
  /// Link test: the base was heard and the monitor says in range.
  heard('heard', 'BASE HEARD'),

  /// Link test: nothing from the base yet.
  waiting('waiting', 'WAITING'),

  /// Link test: the out-of-range monitor says the base is not heard.
  baseLost('baseLost', 'BASE LOST'),

  /// The Bluetooth link to the main node is down (either mode).
  linkLost('linkLost', 'LINK LOST'),

  /// No GPS position while recording.
  gps('gps', 'GPS…'),

  /// Survey: recording and hearing nodes.
  rec('rec', 'REC'),

  /// Survey: nothing heard yet, or a quiet spell.
  listening('listening', 'LISTENING'),

  /// Survey: the second node's Bluetooth link is down.
  secondLost('secondLost', '2ND LOST');

  const LiveActivityPhase(this.wire, this.word);

  /// The value sent to the extension.
  final String wire;

  /// What the extension shows (kept here for tests and the docs; the
  /// Swift side has the same words).
  final String word;
}

/// Everything [LiveActivityService.encodeState] needs, so the payload is a
/// pure function (tests build these directly).
class LiveActivityInputs {
  final bool survey;
  final RadioConnectionState link;
  final RangeState range;

  /// [OutOfRangeMonitor.lastHeardBase] (Link test).
  final DateTime? lastHeardBase;
  final int pingsOk;
  final int pingsTotal;
  final LiveActivityFeed feed;
  final DateTime now;

  /// When the main node's Bluetooth link went down (null while it is up).
  final DateTime? linkLostSince;

  /// When the session started (the Survey's listening timer before the
  /// first packet).
  final DateTime? startedAt;

  /// The main node's mesh.
  final RadioProtocol mainMesh;

  const LiveActivityInputs({
    required this.survey,
    required this.link,
    required this.range,
    this.lastHeardBase,
    this.pingsOk = 0,
    this.pingsTotal = 0,
    this.feed = LiveActivityFeed.empty,
    required this.now,
    this.linkLostSince,
    this.startedAt,
    this.mainMesh = RadioProtocol.meshtastic,
  });
}

/// Mirrors the recording session into an iOS Live Activity (Dynamic Island
/// + lock screen, the CarPlay Dashboard and the Apple Watch Smart Stack)
/// via the `mesh_analyzer/live_activity` channel.
///
/// Runs while the app is backgrounded because a recording session keeps
/// background location on.
class LiveActivityService {
  static const _channel = MethodChannel('mesh_analyzer/live_activity');
  static const _poll = Duration(seconds: 5);

  /// A new reading or count while the state is steady goes out at most
  /// this often (Apple's driving-task rule; also ActivityKit's budget).
  static const minUpdateGap = Duration(seconds: 10);

  /// An unchanged state is re-sent this often, inside the bridge's 10 min
  /// stale date, so a long quiet spell doesn't grey the activity out.
  static const keepAlive = Duration(minutes: 5);

  /// A Survey reading older than this, with no quiet spell known, reads as
  /// listening (a quiet spell normally says so: [QuietSpell.isLong]).
  static const listeningAfter = quietSpellAfter;

  /// Whether this device can show a Live Activity at all: iPhone only
  /// (not iPad, not Android). True on iOS until [checkDeviceSupport] asks
  /// the native side, which `main` does before the app starts. When false
  /// the service never starts one and the app says nothing about it.
  static bool deviceSupported = defaultTargetPlatform == TargetPlatform.iOS;

  /// Asks iOS whether this is an iPhone with ActivityKit (16.2+).
  static Future<void> checkDeviceSupport() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      deviceSupported = false;
      return;
    }
    try {
      deviceSupported =
          await _channel.invokeMethod<bool>('supported') ?? deviceSupported;
    } catch (e) {
      print('LiveActivity: supported check failed: $e');
    }
  }

  final AppDatabase _db;
  final MeshRadio _radio;
  final SessionManager _sessions;
  final ActiveProbeService _probe;
  final OutOfRangeMonitor _monitor;
  final DateTime Function() _now;

  /// Pro turning on (bought from the session panel's "See Pro") starts the
  /// activity for the session already recording.
  final Stream<bool>? _proChanges;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _pollTimer;

  int? _sessionId;
  DateTime? _startedAt;

  /// A Survey (Network Mode): no base; nodes heard and the last node.
  bool _network = false;
  LiveActivityFeed _feed = LiveActivityFeed.empty;
  DateTime? _linkLostSince;
  Map<String, Object?>? _lastSent;
  DateTime? _lastSentAt;
  bool _running = false;
  bool _retryOnResume = false;

  /// Bumped on every session change, so a start that was overtaken while
  /// it awaited (session ended or replaced) can tell and back out.
  int _gen = 0;

  /// Whether this user may have a Live Activity (Pro,
  /// [ProFeature.liveActivity]). Checked when a session starts, so a lapse
  /// mid-session doesn't pull it.
  bool Function() allowed;
  StreamSubscription<bool>? _proSub;

  /// Why the Live Activity isn't showing for the current session (null when
  /// it is, or no session): "pro" (needs Pro), "disabled", "unsupported", "background" (iOS
  /// only starts one from a foreground app; retried on the next resume) or
  /// "error: …".
  final problem = ValueNotifier<String?>(null);

  /// The method channel call; replaceable in tests. Only iOS answers the
  /// channel: elsewhere (Android) a start reports "unsupported" without
  /// touching it, so nothing is retried and the session panel hides the row.
  @visibleForTesting
  Future<String?> Function(String method, [Object? args]) invoke =
      (method, [args]) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return method == 'start' ? 'unsupported' : null;
    }
    return _channel.invokeMethod<String>(method, args);
  };

  LiveActivityService({
    required AppDatabase db,
    required MeshRadio radio,
    required SessionManager sessions,
    // Kept for the provider's call; readings come from the feed now.
    PacketProcessor? packets,
    required ActiveProbeService probe,
    required OutOfRangeMonitor monitor,
    bool Function()? allowed,
    Stream<bool>? proChanges,
    DateTime Function()? clock,
  })  : allowed = allowed ?? (() => true),
        _proChanges = proChanges,
        _db = db,
        _radio = radio,
        _sessions = sessions,
        _probe = probe,
        _monitor = monitor,
        _now = clock ?? DateTime.now;

  /// Brings the feed up to date; set by [bindLiveActivityFeed], called on
  /// every poll. The live providers refresh when the app draws a frame,
  /// and a backgrounded app draws none, so without this the activity kept
  /// its last foreground reading until the app was opened again (device,
  /// 2026-12-03: the lock screen stayed on +75 for a minute and a half
  /// while replies came in).
  void Function()? refreshFeed;

  void _pollOnce() {
    try {
      refreshFeed?.call();
    } catch (e) {
      print('LiveActivity: refresh failed: $e');
    }
    _push();
  }

  /// What the feed last gave.
  @visibleForTesting
  LiveActivityFeed get currentFeed => _feed;

  /// The live view's values changed ([bindLiveActivityFeed]).
  void feed(LiveActivityFeed feed) {
    _feed = feed;
    _push();
  }

  /// Begin following sessions. Picks up a session already in progress.
  void start() {
    if (_subs.isNotEmpty) return;
    _subs.add(_sessions.sessionStream.listen(_onSession));
    _subs.add(_radio.connectionState.listen((_) => _push()));
    _subs.add(_monitor.stateStream.listen((_) => _push()));
    _proSub = _proChanges?.listen((pro) {
      if (pro && problem.value == 'pro') _onSession(_sessions.activeSession);
    });
    _onSession(_sessions.activeSession);
  }

  Future<void> _onSession(Session? session) async {
    if (session != null && session.id == _sessionId && _running) return;
    final gen = ++_gen;
    await _end();
    if (session == null || gen != _gen) return;
    // iPad / Android: no Live Activity, and nothing to say about it.
    if (!deviceSupported) return;
    if (!allowed()) {
      _sessionId = session.id;
      problem.value = 'pro';
      return;
    }

    _sessionId = session.id;
    _startedAt = session.startedAt;
    // A Survey (Network Mode): no base.
    final network = session.isNetwork;
    final baseId = network ? null : await _db.baseMeshNodeIdForSession(session);
    if (gen != _gen) return; // overtaken; the newer call cleaned up
    _network = network;

    final base = baseId == null ? null : _radio.nodes[baseId];
    final baseName = base?.longName.isNotEmpty == true
        ? base!.longName
        : baseId != null
            ? '!${baseId.toRadixString(16).padLeft(8, '0')}'
            : 'Base';
    final state = _state();
    String status;
    try {
      status = await invoke('start', {
            'sessionName': session.name.isNotEmpty
                ? session.name
                : network
                    ? 'Survey'
                    : 'Recording',
            'baseName': network ? '' : baseName,
            'mode': network ? 'network' : 'base',
            // Display names only: never "MEDIUM_FAST" on the lock screen.
            'preset': session.loraPreset.isEmpty
                ? ''
                : anyPresetDisplayName(session.loraPreset),
            'probeLabel':
                probeNounFor(session.protocol, plural: true, capital: true),
            ...state,
          }) ??
          'error: no reply';
    } catch (e) {
      status = 'error: $e';
    }
    if (gen != _gen) {
      // The session ended (or changed) while iOS was starting the
      // activity: don't leave an orphan on the lock screen.
      if (status == 'ok') {
        try {
          await invoke('end');
        } catch (e) {
          print('LiveActivity: end failed: $e');
        }
      }
      return;
    }
    _running = status == 'ok';
    problem.value = _running ? null : status;
    if (!_running) {
      DiagLog.instance.log('liveactivity', 'not started ($status)');
      _retryOnResume = status == 'background' || status.startsWith('error');
      return;
    }
    _retryOnResume = false;
    _lastSent = state;
    _lastSentAt = _now();
    _pollTimer = Timer.periodic(_poll, (_) => _pollOnce());
  }

  Map<String, Object?> _state() {
    final now = _now();
    if (_radio.state == RadioConnectionState.ready) {
      _linkLostSince = null;
    } else {
      _linkLostSince ??= now;
    }
    return encodeState(LiveActivityInputs(
      survey: _network,
      link: _radio.state,
      range: _monitor.state,
      lastHeardBase: _monitor.lastHeardBase,
      pingsOk: _probe.pingsOk,
      pingsTotal: _probe.pingsAnswered,
      feed: _feed,
      now: now,
      linkLostSince: _linkLostSince,
      startedAt: _startedAt,
      mainMesh: _radio.protocol,
    ));
  }

  /// The ContentState sent to the extension. Every key the previous
  /// extension read (`link`, `range`, `snr`, `rssi`, `margin`,
  /// `lastHeardMs`, `pingsOk`, `pingsTotal`, `nodes`) keeps its meaning,
  /// except `nodes`, which is now [NodesHeard.total] (was direct only).
  /// The rest are new and optional on the Swift side.
  static Map<String, Object?> encodeState(LiveActivityInputs i) {
    final link = switch (i.link) {
      RadioConnectionState.ready => 'connected',
      RadioConnectionState.disconnected => 'disconnected',
      _ => 'reconnecting',
    };
    final range = i.survey
        ? 'unknown'
        : switch (i.range) {
            RangeState.inRange => 'in',
            RangeState.outOfRange => 'out',
            RangeState.radioLost => 'radioLost',
            RangeState.unknown => 'unknown',
          };
    final linkDown = i.link != RadioConnectionState.ready ||
        (!i.survey && i.range == RangeState.radioLost);

    // The reading this mode shows: the base's newest in a Link test (a
    // stranger's packet is not the base), the newest of all in a Survey.
    final reading = i.survey
        ? i.feed.readings.firstOrNull
        : i.feed.readings.where((r) => r.fromBase).firstOrNull;
    final margin = reading?.marginDb;

    if (i.survey) {
      final quiet = i.feed.quiet;
      final listening = reading == null ||
          (quiet != null
              ? quiet.isLong(i.now)
              : reading.age(i.now) >= listeningAfter);
      final phase = linkDown
          ? LiveActivityPhase.linkLost
          : i.feed.gpsLost
              ? LiveActivityPhase.gps
              : i.feed.secondLinkLost
                  ? LiveActivityPhase.secondLost
                  : listening
                      ? LiveActivityPhase.listening
                      : LiveActivityPhase.rec;
      final since = switch (phase) {
        LiveActivityPhase.linkLost => i.linkLostSince,
        _ => listening ? (quiet?.since ?? reading?.time ?? i.startedAt) : null,
      };
      final nodes = i.feed.nodes ?? NodesHeard.none;
      final two = i.feed.secondMesh != null;
      return {
        'link': link,
        'range': range,
        'snr': reading?.snr,
        'rssi': reading?.rssi,
        'margin': margin,
        'lastHeardMs': reading?.time.millisecondsSinceEpoch,
        'pingsOk': 0,
        'pingsTotal': 0,
        'nodes': nodes.total,
        'phase': phase.wire,
        'sinceMs': since?.millisecondsSinceEpoch,
        'band': reading?.band?.label,
        'marginColor': _colour(margin),
        'lastName': reading?.nodeLabel,
        'lastHow': reading == null ? null : howHeard(reading),
        'lastMesh': two && reading != null ? meshTagOf(reading.protocol) : null,
        'nodesLabel': nodes.label,
        'nodesDirect': nodes.direct,
        'mainMesh': two ? meshTagOf(i.mainMesh) : null,
        'secondMesh': two ? meshTagOf(i.feed.secondMesh!) : null,
      };
    }

    final heardAt = _later(reading?.time, i.lastHeardBase);
    final phase = linkDown
        ? LiveActivityPhase.linkLost
        : i.feed.gpsLost
            ? LiveActivityPhase.gps
            : i.range == RangeState.outOfRange
                ? LiveActivityPhase.baseLost
                : heardAt == null
                    ? LiveActivityPhase.waiting
                    : LiveActivityPhase.heard;
    final since = switch (phase) {
      LiveActivityPhase.linkLost => i.linkLostSince,
      LiveActivityPhase.baseLost => heardAt,
      _ => null,
    };
    return {
      'link': link,
      'range': range,
      'snr': reading?.snr,
      'rssi': reading?.rssi,
      // Link margin on the session's preset, from the foundation reading;
      // older widget builds colour by it, else by SNR.
      'margin': margin,
      'lastHeardMs': heardAt?.millisecondsSinceEpoch,
      'pingsOk': i.pingsOk,
      'pingsTotal': i.pingsTotal,
      'phase': phase.wire,
      'sinceMs': since?.millisecondsSinceEpoch,
      'band': reading?.band?.label,
      'marginColor': _colour(margin),
    };
  }

  /// "direct", "via relay": how the reading reached the phone.
  static String howHeard(LiveReading r) => r.direct
      ? 'direct'
      : r.viaRelay
          ? 'via relay'
          : 'heard';

  /// "MESHTASTIC" / "MESHCORE": the mesh as a factual tag.
  static String meshTagOf(RadioProtocol p) => protocolLabel(p).toUpperCase();

  /// The margin colour the app uses (`SignalColorMapper.fromMargin`, so
  /// the colour-blind safe palette follows Settings), as ARGB.
  static int? _colour(double? margin) =>
      margin == null ? null : SignalColorMapper.fromMargin(margin).toARGB32();

  static DateTime? _later(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a.isAfter(b) ? a : b;
  }

  /// Whether [next] should be sent now, given what was sent last
  /// ([last], at [lastAt]): a state change at once; other changes no
  /// sooner than [minUpdateGap] after the last push; an unchanged state
  /// after [keepAlive].
  static bool shouldSend(Map<String, Object?> next, Map<String, Object?>? last,
      DateTime? lastAt, DateTime now) {
    if (last == null || lastAt == null) return true;
    final elapsed = now.difference(lastAt);
    if (_sameState(next, last)) return elapsed >= keepAlive;
    if (next['phase'] != last['phase'] ||
        next['link'] != last['link'] ||
        next['range'] != last['range']) {
      return true;
    }
    return elapsed >= minUpdateGap;
  }

  Future<void> _push() async {
    if (!_running) return;
    final state = _state();
    final now = _now();
    if (!shouldSend(state, _lastSent, _lastSentAt, now)) return;
    _lastSent = state;
    _lastSentAt = now;
    try {
      await invoke('update', state);
    } catch (e) {
      print('LiveActivity: update failed: $e');
    }
  }

  /// The app came to the foreground: a start that iOS refused while the
  /// app was in the background (or still launching) is tried again.
  void appResumed() {
    if (!_retryOnResume || _running) return;
    final session = _sessions.activeSession;
    if (session == null) return;
    _retryOnResume = false;
    DiagLog.instance.log('liveactivity', 'retrying start on resume');
    _onSession(session);
  }

  Future<void> _end() async {
    problem.value = null;
    _pollTimer?.cancel();
    _pollTimer = null;
    _network = false;
    _sessionId = null;
    _startedAt = null;
    _lastSent = null;
    _lastSentAt = null;
    _linkLostSince = null;
    if (_running) {
      _running = false;
      try {
        await invoke('end');
      } catch (e) {
        print('LiveActivity: end failed: $e');
      }
    }
  }

  static bool _sameState(Map<String, Object?> a, Map<String, Object?>? b) {
    if (b == null || a.length != b.length) return false;
    for (final key in a.keys) {
      if (a[key] != b[key]) return false;
    }
    return true;
  }

  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _proSub?.cancel();
    _proSub = null;
    await _end();
  }
}

/// Pushes the live view's values ([recentReadingsProvider],
/// [nodesHeardProvider], [quietSpellProvider], [liveAlertsProvider],
/// [secondNodeStatusProvider]) into [service], so the Live Activity and
/// the Live screen read the same things. Called once by
/// `liveActivityServiceProvider`; the listeners live as long as it does.
void bindLiveActivityFeed(Ref ref, LiveActivityService service) {
  var readings = const <LiveReading>[];
  NodesHeard? nodes;
  QuietSpell? quiet;
  var gpsLost = false;
  var secondLost = false;
  RadioProtocol? secondMesh;

  void push() => service.feed(LiveActivityFeed(
        readings: readings,
        nodes: nodes,
        quiet: quiet,
        gpsLost: gpsLost,
        secondLinkLost: secondLost,
        secondMesh: secondMesh,
      ));

  void guard(void Function() listen) {
    try {
      listen();
    } catch (e) {
      // A test container without one of the live providers' services:
      // the activity shows what the others give.
      print('LiveActivity: feed not bound: $e');
    }
  }

  void onError(Object e, StackTrace _) => print('LiveActivity: feed: $e');

  guard(() => ref.listen<List<LiveReading>>(recentReadingsProvider, (_, v) {
        readings = v;
        push();
      }, onError: onError, fireImmediately: true));
  guard(() => ref.listen<AsyncValue<NodesHeard?>>(nodesHeardProvider, (_, v) {
        if (v.isLoading && !v.hasValue) return;
        nodes = v.valueOrNull;
        push();
      }, onError: onError, fireImmediately: true));
  guard(() => ref.listen<QuietSpell?>(quietSpellProvider, (_, v) {
        quiet = v;
        push();
      }, onError: onError, fireImmediately: true));
  guard(() => ref.listen<List<LiveAlert>>(liveAlertsProvider, (_, v) {
        final g = v.any((a) => a.id == LiveAlertId.gpsLost);
        final s = v.any((a) => a.id == LiveAlertId.secondNodeLinkLost);
        if (g == gpsLost && s == secondLost) return;
        gpsLost = g;
        secondLost = s;
        push();
      }, onError: onError, fireImmediately: true));
  guard(() => ref.listen<SecondNodeStatus>(secondNodeStatusProvider, (_, v) {
        final mesh = v.wanted ? v.radio?.protocol : null;
        if (mesh == secondMesh) return;
        secondMesh = mesh;
        push();
      }, onError: onError, fireImmediately: true));

  // Reading a provider rebuilds it when it is out of date, which fires
  // the listeners above; no frame needed.
  service.refreshFeed = () {
    ref.read(recentReadingsProvider);
    ref.read(nodesHeardProvider);
    ref.read(quietSpellProvider);
    ref.read(liveAlertsProvider);
    ref.read(secondNodeStatusProvider);
  };
}
