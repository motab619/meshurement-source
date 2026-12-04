// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/database/network_queries.dart';
import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../../ui/widgets/beacon_status.dart' show baseBeaconExpiredHours;
import '../../ui/widgets/setup_mismatch_banner.dart'
    show setupMismatchMessage, StaleKeyBanner;
import '../../utils/constants.dart';
import '../base_logger_providers.dart';
import '../base_ride_along_detector.dart';
import '../gps_service.dart';
import '../other_radio_monitor.dart';
import '../stale_node_key.dart';
import 'live_mode.dart';
import 'live_reading.dart';
import 'second_node_status.dart';

// The Live screen's one alert slot (live view Step 0). Every condition is
// the one today's banners use (BaseStatusBar, SetupMismatchBanner,
// StaleKeyBanner, OtherRadioBanner, LoggerStoppedBanner, RideAlongBanner),
// read from the same providers; the widgets themselves are package B's.
//
// Priority (highest first); the slot shows the first active one:
//   red:     Bluetooth link lost while recording; GPS off / not allowed /
//            no fix for [gpsNoFixAlertAfter] while recording
//   amber:   base not heard, pings paused (public channel), base beacon
//            not arriving, base beacon timed out (Link test); second
//            node's link lost (Survey); settings differ; old key; another
//            node; base logger stopped; base moving with you
//   neutral: a long quiet spell on a Survey ([quietSpellAfter] with nothing
//            heard while the phone moved [quietSpellMinDistanceM])
//
// Mode: "settings differ", "old key" and "another node" are about the base
// and the mobile on the test channel, so they never show in a Survey
// (recording one, or idle with Survey chosen: audit bug 9). The rest show
// in the mode they belong to; base logger and ride-along whenever their
// provider has one.

enum LiveAlertLevel { red, amber, neutral }

/// Stable ids, one per condition.
enum LiveAlertId {
  bluetoothLinkLost,
  gpsLost,
  baseNotHeard,

  /// Pings (link checks) paused: the node is on the public channel.
  pingsPaused,

  /// The base answers but its beacon is not arriving ([BeaconTracker]).
  beaconAbsent,

  /// A Range Test beacon set up more than 8 hours ago has probably
  /// switched itself off.
  beaconTimedOut,
  secondNodeLinkLost,
  settingsDiffer,
  oldKey,
  anotherNode,
  baseLoggerStopped,
  baseMovingWithYou,
  quietSpell,
}

/// What a key on the alert does. The slot maps these to navigation or to
/// [performLiveAlertAction].
enum LiveAlertAction {
  /// Open Node Setup (`RadioSetupScreen`).
  openNodeSetup,

  /// Ride-along: end the session and drop the points since it began.
  stopAndTrim,

  /// Ride-along: end the session, keep everything.
  stopOnly,

  /// Ride-along: carry on (same as dismissing it).
  keepGoing,

  /// Close the alert ([LiveAlert.dismissible] ones only).
  dismiss,

  /// Connect to the main node again (the link is down, not reconnecting).
  retryConnect,

  /// Open the phone's location settings (GPS off or not allowed).
  openLocationSettings,

  /// Switch the base to the telemetry beacon (over Bluetooth to the base;
  /// `RadioProfileService.switchBaseToTelemetry`).
  switchBaseToTelemetry,
}

/// One alert for the slot.
class LiveAlert {
  final LiveAlertLevel level;
  final LiveAlertId id;

  /// Short title in source case, shown upper-cased by the panel kit
  /// ("Bluetooth link lost"). The level word (Warning / Caution) is the
  /// slot's to add.
  final String title;

  /// One plain sentence.
  final String text;

  /// Keys to offer, the main one first; empty = none.
  final List<LiveAlertAction> actions;

  /// When the condition began (link lost, base last heard, quiet since),
  /// for a timer like "BASE LOST 2:10"; null when not known or not timed.
  final DateTime? since;

  const LiveAlert({
    required this.level,
    required this.id,
    required this.title,
    required this.text,
    this.actions = const [],
    this.since,
  });

  /// The main action, or null.
  LiveAlertAction? get action => actions.firstOrNull;

  /// It can be closed (has [LiveAlertAction.dismiss] or keepGoing).
  bool get dismissible =>
      actions.contains(LiveAlertAction.dismiss) ||
      actions.contains(LiveAlertAction.keepGoing);

  @override
  bool operator ==(Object other) =>
      other is LiveAlert &&
      other.level == level &&
      other.id == id &&
      other.title == title &&
      other.text == text &&
      other.since == since &&
      other.actions.length == actions.length &&
      [for (var i = 0; i < actions.length; i++) other.actions[i] == actions[i]]
          .every((b) => b);

  @override
  int get hashCode => Object.hash(level, id, title, text, since);

  @override
  String toString() => 'LiveAlert(${level.name} ${id.name}: $title)';
}

// ─── Thresholds ────────────────────────────────────────

/// No GPS fix for this long while recording is a red alert (a fix takes a
/// few seconds after a start; less would flash at every start).
const gpsNoFixAlertAfter = Duration(seconds: 30);

/// Nothing heard for this long in a Survey (since the last reading, or the
/// start) is a quiet spell, when the phone has also moved
/// [quietSpellMinDistanceM]: standing still in a quiet place is not news.
const quietSpellAfter = Duration(minutes: 5);
const quietSpellMinDistanceM = 300.0;

/// How often time-based alerts and timers are re-evaluated while recording.
const liveTickInterval = Duration(seconds: 5);

// ─── Quiet spell ───────────────────────────────────────

/// Listening with nothing heard: since when, and how far the phone went
/// (path length, metres) since then. "listening 10:04 · 2.1 mi".
class QuietSpell {
  final DateTime since;
  final double distanceM;

  const QuietSpell({required this.since, this.distanceM = 0});

  Duration at(DateTime now) {
    final d = now.difference(since);
    return d.isNegative ? Duration.zero : d;
  }

  /// Long enough to be the neutral alert ([quietSpellAfter] and
  /// [quietSpellMinDistanceM]).
  bool isLong(DateTime now) =>
      at(now) >= quietSpellAfter && distanceM >= quietSpellMinDistanceM;

  @override
  bool operator ==(Object other) =>
      other is QuietSpell &&
      other.since == since &&
      other.distanceM == distanceM;

  @override
  int get hashCode => Object.hash(since, distanceM);
}

/// Pure tracker behind [quietSpellProvider]: restarts at every reading,
/// adds up the path the phone travels (steps under [minStepM] are GPS
/// jitter and wait until they add up).
class QuietSpellWatch {
  QuietSpellWatch(DateTime start, {this.minStepM = 10}) : _since = start;

  final double minStepM;
  DateTime _since;
  double _distance = 0;
  LatLng? _from;
  static const _d = Distance();

  QuietSpell get value => QuietSpell(since: _since, distanceM: _distance);

  /// Something was heard at [at]: the spell starts again from there.
  void heard(DateTime at) {
    if (at.isBefore(_since)) return;
    _since = at;
    _distance = 0;
  }

  /// The phone is at ([lat], [lon]). Returns whether the distance changed.
  bool moved(double lat, double lon) {
    final p = LatLng(lat, lon);
    final from = _from;
    if (from == null) {
      _from = p;
      return false;
    }
    final step = _d.as(LengthUnit.Meter, from, p);
    if (step < minStepM) return false;
    _distance += step;
    _from = p;
    return true;
  }
}

/// The time source of the live providers. Tests override it.
final liveClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Ticks every [liveTickInterval] while a session records (one value while
/// idle), so time-based alerts re-evaluate. Tests override it with
/// `Stream.value(...)`.
final liveTickProvider = StreamProvider.autoDispose<DateTime>((ref) {
  final now = ref.watch(liveClockProvider);
  final recording =
      ref.watch(activeSessionProvider.select((s) => s.valueOrNull != null));
  if (!recording) return Stream.value(now());
  return Stream<DateTime>.periodic(liveTickInterval, (_) => now());
});

/// The current quiet spell of a recording Survey, else null.
final quietSpellProvider =
    NotifierProvider<QuietSpellNotifier, QuietSpell?>(QuietSpellNotifier.new);

class QuietSpellNotifier extends Notifier<QuietSpell?> {
  @override
  QuietSpell? build() {
    final startedAt = ref.watch(activeSessionProvider.select(
        (s) => s.valueOrNull?.isNetwork == true ? s.value!.startedAt : null));
    if (startedAt == null) return null;
    final watch = QuietSpellWatch(startedAt);
    final newest = ref.read(liveReadingProvider);
    if (newest != null) watch.heard(newest.time);
    ref.listen<LiveReading?>(liveReadingProvider, (_, r) {
      if (r == null) return;
      watch.heard(r.time);
      state = watch.value;
    });
    final gps = ref.read(gpsServiceProvider);
    final last = gps.lastPosition;
    if (last != null) watch.moved(last.latitude, last.longitude);
    final sub = gps.positionStream.listen((p) {
      if (watch.moved(p.latitude, p.longitude)) state = watch.value;
    });
    ref.onDispose(sub.cancel);
    return watch.value;
  }
}

/// When the recording lost its GPS fix (status searching), else null.
final gpsNoFixSinceProvider =
    NotifierProvider<GpsNoFixSince, DateTime?>(GpsNoFixSince.new);

class GpsNoFixSince extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    final now = ref.watch(liveClockProvider);
    // Counted from the start of the recording, not from before it.
    ref.watch(activeSessionProvider.select((s) => s.valueOrNull?.id));
    DateTime? since;
    GpsStatus? status(AsyncValue<GpsState>? v) => v?.valueOrNull?.status;
    if (status(ref.read(gpsStatusProvider)) == GpsStatus.searching) {
      since = now();
    }
    ref.listen<AsyncValue<GpsState>>(gpsStatusProvider, (_, next) {
      final s = status(next);
      if (s == GpsStatus.searching) {
        state ??= now();
      } else {
        state = null;
      }
    });
    return since;
  }
}

/// The quiet spell the user closed (its start), so it stays closed until
/// something is heard again.
final quietSpellDismissedProvider = StateProvider<DateTime?>((ref) => null);

// ─── Rules ─────────────────────────────────────────────

/// Everything [liveAlertsFrom] decides from; one plain value, so the rules
/// are tested without Flutter.
class LiveAlertInputs {
  final DateTime now;

  /// A session records.
  final bool recording;

  /// The mode recorded, or chosen while idle.
  final StartMode mode;

  final RadioConnectionState? link;
  final RangeState? range;
  final GpsStatus? gps;

  /// Since when the recording has had no fix (status searching).
  final DateTime? gpsNoFixSince;

  /// When the base was last heard (Link test).
  final DateTime? lastHeardBase;

  /// The recording sends pings or link checks (its interval is above 0).
  final bool pinging;

  /// The main node speaks MeshCore (link checks, not pings).
  final bool meshCore;

  /// Why pings are paused (`ActiveProbeService.blockedReason`), else null.
  final String? pingsPausedReason;

  /// The base answers but its beacon is not arriving.
  final bool beaconAbsent;

  /// The beacon the recording was set up with.
  final BeaconKind beaconKind;

  /// [baseBeaconExpiredHours]: a Range Test beacon set up this many hours
  /// ago (past 8), else null.
  final int? beaconExpiredHours;

  final SecondNodeStatus second;

  /// [setupMismatchMessage]; null when the settings match.
  final String? settingsMismatch;

  final StaleNodeKey? staleKey;

  /// The user closed this old-key problem ([StaleKeyBanner.dismissedPrefKey]).
  final bool staleKeyDismissed;

  final OtherRadioAlert? anotherNode;
  final DateTime? loggerStoppedAt;
  final RideAlongEvent? rideAlong;
  final QuietSpell? quiet;

  /// The quiet spell the user closed (its start).
  final DateTime? quietDismissedSince;

  const LiveAlertInputs({
    required this.now,
    this.recording = false,
    this.mode = StartMode.linkTest,
    this.link,
    this.range,
    this.gps,
    this.gpsNoFixSince,
    this.lastHeardBase,
    this.pinging = false,
    this.meshCore = false,
    this.pingsPausedReason,
    this.beaconAbsent = false,
    this.beaconKind = BeaconKind.none,
    this.beaconExpiredHours,
    this.second = SecondNodeStatus.none,
    this.settingsMismatch,
    this.staleKey,
    this.staleKeyDismissed = false,
    this.anotherNode,
    this.loggerStoppedAt,
    this.rideAlong,
    this.quiet,
    this.quietDismissedSince,
  });
}

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String _points(int n) => n == 1 ? '1 point' : '$n points';

/// Every active alert, highest priority first (see the top of this file).
List<LiveAlert> liveAlertsFrom(LiveAlertInputs i) {
  final survey = i.mode == StartMode.survey;
  final linkUp = i.link == RadioConnectionState.ready;
  final out = <LiveAlert>[];

  // Red.
  if (i.recording &&
      (!linkUp || (!survey && i.range == RangeState.radioLost))) {
    final retry = i.link == RadioConnectionState.disconnected;
    out.add(LiveAlert(
      level: LiveAlertLevel.red,
      id: LiveAlertId.bluetoothLinkLost,
      title: 'Bluetooth link lost',
      text: retry
          ? 'Nothing is being recorded.'
          : 'Nothing is being recorded. Reconnecting to your node over '
              'Bluetooth.',
      actions: [if (retry) LiveAlertAction.retryConnect],
    ));
  }
  if (i.recording) {
    final gps = switch (i.gps) {
      GpsStatus.off => (
          'Location off',
          'Location Services are off, so readings are not placed on the '
              'map.',
          true,
          null,
        ),
      GpsStatus.denied => (
          'Location not allowed',
          'Meshurement may not use your location, so readings are not '
              'placed on the map.',
          true,
          null,
        ),
      GpsStatus.searching
          when i.gpsNoFixSince != null &&
              i.now.difference(i.gpsNoFixSince!) >= gpsNoFixAlertAfter =>
        (
          'No GPS fix',
          'Waiting for a GPS position; readings are not placed on the map '
              'until one arrives.',
          false,
          i.gpsNoFixSince,
        ),
      _ => null,
    };
    if (gps != null) {
      out.add(LiveAlert(
        level: LiveAlertLevel.red,
        id: LiveAlertId.gpsLost,
        title: gps.$1,
        text: gps.$2,
        actions: [if (gps.$3) LiveAlertAction.openLocationSettings],
        since: gps.$4,
      ));
    }
  }

  // Amber.
  if (i.recording && !survey && linkUp && i.range == RangeState.outOfRange) {
    final last = i.lastHeardBase;
    out.add(LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.baseNotHeard,
      title: 'Base not heard',
      text: last == null
          ? "Haven't heard the base node yet."
          : "Haven't heard the base node since ${_hhmm(last)}.",
      since: last,
    ));
  }
  if (i.recording && !survey && i.pinging && i.pingsPausedReason != null) {
    out.add(LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.pingsPaused,
      title: i.meshCore ? 'Link checks paused' : 'Pings paused',
      text: i.meshCore
          ? 'Your node is on the public mesh settings, so no link checks '
              'are sent until Node Setup puts it back on the test frequency.'
          : 'Your node is on the public channel, so no pings are sent '
              'until Node Setup puts it back on the test channel.',
      actions: const [LiveAlertAction.openNodeSetup],
    ));
  }
  if (i.recording && !survey && i.beaconAbsent) {
    // The pulled beacon is the mobile's own link check: nothing on the
    // base to switch.
    final trace = i.beaconKind == BeaconKind.trace;
    final canSwitch = !trace && i.beaconKind != BeaconKind.telemetry;
    out.add(LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.beaconAbsent,
      title: trace ? 'No link checks' : 'Beacon off',
      text: trace
          ? "The base is heard but isn't answering link checks (relaying "
              'off or another frequency), so gaps are not counted as dead '
              'zones.'
          : 'The base answers pings but its beacon is off, so gaps are not '
              'counted as dead zones.',
      actions: [
        if (canSwitch) LiveAlertAction.switchBaseToTelemetry,
        if (trace) LiveAlertAction.openNodeSetup,
      ],
    ));
  }
  if (i.recording && !survey && i.beaconExpiredHours != null) {
    out.add(LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.beaconTimedOut,
      title: 'Base beacon',
      text: 'The base was set up ${i.beaconExpiredHours} h ago and its test '
          'signal switches itself off after 8 hours: restart the base, or '
          'switch it to the telemetry beacon in Node Setup.',
      actions: const [LiveAlertAction.openNodeSetup],
    ));
  }
  if (i.recording && survey && i.second.wanted && !i.second.ready) {
    final name = i.second.name.isEmpty ? 'your second node' : i.second.name;
    out.add(LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.secondNodeLinkLost,
      title: 'Second node link lost',
      text: 'The Bluetooth link to $name is down, so its mesh is not being '
          'recorded.',
    ));
  }
  if (!survey) {
    if (i.settingsMismatch != null) {
      out.add(LiveAlert(
        level: LiveAlertLevel.amber,
        id: LiveAlertId.settingsDiffer,
        title: 'Settings differ',
        text: "Radio settings don't match: ${i.settingsMismatch}. They "
            "can't hear each other.",
        actions: const [LiveAlertAction.openNodeSetup],
      ));
    }
    if (i.staleKey != null && !i.staleKeyDismissed) {
      out.add(LiveAlert(
        level: LiveAlertLevel.amber,
        id: LiveAlertId.oldKey,
        title: 'Old key',
        text: i.staleKey!.message,
        actions: const [LiveAlertAction.openNodeSetup, LiveAlertAction.dismiss],
      ));
    }
    if (i.anotherNode != null) {
      out.add(LiveAlert(
        level: LiveAlertLevel.amber,
        id: LiveAlertId.anotherNode,
        title: 'Another node',
        text: i.anotherNode!.message,
        actions: const [LiveAlertAction.dismiss],
        since: i.anotherNode!.at,
      ));
    }
  }
  if (i.loggerStoppedAt != null) {
    out.add(LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.baseLoggerStopped,
      title: 'Base logger',
      text: 'The base logger stopped answering. The base node still '
          'replies, so pings now measure the round trip only. Check the '
          'device at the base (power, Bluetooth link to the base node).',
      actions: const [LiveAlertAction.dismiss],
      since: i.loggerStoppedAt,
    ));
  }
  if (i.rideAlong case final e?) {
    out.add(LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.baseMovingWithYou,
      title: 'Base moving with you',
      text: 'Looks like the base is riding with you since '
          '${_hhmm(e.startedAt)}. Stop the session and drop the '
          '${_points(e.samplesSince)} since then?',
      actions: const [
        LiveAlertAction.stopAndTrim,
        LiveAlertAction.stopOnly,
        LiveAlertAction.keepGoing,
      ],
      since: e.startedAt,
    ));
  }

  // Neutral.
  if (i.recording &&
      survey &&
      i.quiet != null &&
      i.quiet!.isLong(i.now) &&
      i.quietDismissedSince != i.quiet!.since) {
    out.add(LiveAlert(
      level: LiveAlertLevel.neutral,
      id: LiveAlertId.quietSpell,
      title: 'Quiet',
      text: 'Nothing heard since ${_hhmm(i.quiet!.since)}. Still listening.',
      actions: const [LiveAlertAction.dismiss],
      since: i.quiet!.since,
    ));
  }
  return out;
}

// ─── Providers ─────────────────────────────────────────

/// Every active alert, highest priority first (the details sheet's list).
final liveAlertsProvider = Provider.autoDispose<List<LiveAlert>>((ref) {
  final now =
      ref.watch(liveTickProvider).valueOrNull ?? ref.read(liveClockProvider)();
  final session = ref.watch(activeSessionProvider).valueOrNull;
  final mode = ref.watch(liveModeLineProvider).mode;
  final radio = ref.watch(meshRadioProvider);
  final link = ref.watch(meshLinkStateProvider).valueOrNull ?? radio.state;
  final roles = ref.watch(radioRolesProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  final stale = ref.watch(staleNodeKeyProvider);
  final raw = prefs.getString(StaleNodeKey.prefKey);
  final linkTest = session != null && !session.isNetwork;
  return liveAlertsFrom(LiveAlertInputs(
    now: now,
    recording: session != null,
    mode: mode,
    link: link,
    range: ref.watch(rangeStateProvider).valueOrNull,
    gps: ref.watch(gpsStatusProvider).valueOrNull?.status,
    gpsNoFixSince: ref.watch(gpsNoFixSinceProvider),
    lastHeardBase: session == null
        ? null
        : ref.read(outOfRangeMonitorProvider).lastHeardBase,
    pinging: (session?.pingIntervalSec ?? 0) > 0,
    meshCore: radio.protocol == RadioProtocol.meshcore,
    pingsPausedReason: linkTest
        ? ref.watch(pingBlockedReasonProvider).valueOrNull
        : null,
    beaconAbsent:
        linkTest && (ref.watch(beaconAbsentProvider).valueOrNull ?? false),
    beaconKind: BeaconKind.fromDb(session?.beaconKind),
    beaconExpiredHours: linkTest
        ? baseBeaconExpiredHours(roles.baseBeacon, roles.baseRestartedAt, now)
        : null,
    second: ref.watch(secondNodeStatusProvider),
    settingsMismatch:
        setupMismatchMessage(roles, radio, link == RadioConnectionState.ready),
    staleKey: stale,
    staleKeyDismissed:
        raw != null && prefs.getString(StaleKeyBanner.dismissedPrefKey) == raw,
    anotherNode: ref.watch(otherRadioAlertProvider).valueOrNull,
    loggerStoppedAt: ref.watch(loggerStoppedProvider),
    rideAlong: ref.watch(rideAlongPendingProvider).valueOrNull,
    quiet: ref.watch(quietSpellProvider),
    quietDismissedSince: ref.watch(quietSpellDismissedProvider),
  ));
});

/// The one alert the slot shows (highest priority), or null when all is
/// well.
final liveAlertProvider = Provider.autoDispose<LiveAlert?>(
    (ref) => ref.watch(liveAlertsProvider).firstOrNull);

// ─── Actions ───────────────────────────────────────────

/// `ref.read` of a `Ref` or a `WidgetRef`.
typedef LiveRead = T Function<T>(ProviderListenable<T> provider);

/// Close [alert] the way its banner did. Does nothing for an alert that
/// isn't [LiveAlert.dismissible].
Future<void> dismissLiveAlert(LiveRead read, LiveAlert alert) async {
  switch (alert.id) {
    case LiveAlertId.oldKey:
      final prefs = read(sharedPreferencesProvider);
      final raw = prefs.getString(StaleNodeKey.prefKey);
      if (raw == null) return;
      await prefs.setString(StaleKeyBanner.dismissedPrefKey, raw);
      StaleNodeKey.changes.value++;
    case LiveAlertId.anotherNode:
      read(packetProcessorProvider).otherRadios.dismiss();
    case LiveAlertId.baseLoggerStopped:
      read(activeProbeServiceProvider).dismissLoggerStopped();
    case LiveAlertId.baseMovingWithYou:
      read(baseRideAlongDetectorProvider).dismiss();
    case LiveAlertId.quietSpell:
      read(quietSpellDismissedProvider.notifier).state = alert.since;
    default:
      return;
  }
}

/// Ride-along: end the session and, with [trim], drop what was recorded
/// since the base started riding along (as the banner's "Stop & trim").
/// Returns the received points dropped (0 without [trim]).
Future<int> endRideAlongSession(LiveRead read, {required bool trim}) async {
  final event = read(rideAlongPendingProvider).valueOrNull;
  final sessions = read(sessionManagerProvider);
  final sessionId = sessions.activeSession?.id;
  await sessions.endSession();
  if (!trim || sessionId == null || event == null) return 0;
  final r =
      await read(databaseProvider).trimSessionAfter(sessionId, event.startedAt);
  return r.received;
}

/// Do what [action] of [alert] means when it needs no screen:
/// dismiss / keepGoing, stopAndTrim / stopOnly, retryConnect and
/// switchBaseToTelemetry (which throws when the base can't be reached).
/// Returns
/// false for the actions the caller must handle (openNodeSetup,
/// openLocationSettings: navigation).
Future<bool> performLiveAlertAction(
    LiveRead read, LiveAlert alert, LiveAlertAction action) async {
  switch (action) {
    case LiveAlertAction.dismiss:
    case LiveAlertAction.keepGoing:
      await dismissLiveAlert(read, alert);
      return true;
    case LiveAlertAction.stopAndTrim:
      await endRideAlongSession(read, trim: true);
      return true;
    case LiveAlertAction.stopOnly:
      await endRideAlongSession(read, trim: false);
      return true;
    case LiveAlertAction.retryConnect:
      final radio = read(meshRadioProvider);
      final d = radio.descriptor;
      if (d != null) await radio.connect(d);
      return true;
    case LiveAlertAction.switchBaseToTelemetry:
      await read(radioProfileServiceProvider).switchBaseToTelemetry();
      return true;
    case LiveAlertAction.openNodeSetup:
    case LiveAlertAction.openLocationSettings:
      return false;
  }
}
