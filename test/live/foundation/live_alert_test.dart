// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/base_ride_along_detector.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/live/live_alert.dart';
import 'package:mesh_analyzer/services/live/live_mode.dart';
import 'package:mesh_analyzer/services/live/second_node_status.dart';
import 'package:mesh_analyzer/services/other_radio_monitor.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/stale_node_key.dart';
import 'package:mesh_analyzer/ui/widgets/beacon_status.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import '../../fakes/fake_mesh_radio.dart';

void main() {
  final now = DateTime(2026, 11, 27, 14, 30);

  List<LiveAlertId> ids(LiveAlertInputs i) =>
      [for (final a in liveAlertsFrom(i)) a.id];

  LiveAlertInputs rec({
    StartMode mode = StartMode.linkTest,
    RadioConnectionState link = RadioConnectionState.ready,
    RangeState? range = RangeState.inRange,
    GpsStatus gps = GpsStatus.fix,
    DateTime? noFix,
    SecondNodeStatus second = SecondNodeStatus.none,
    String? mismatch,
    StaleNodeKey? stale,
    bool staleDismissed = false,
    OtherRadioAlert? other,
    DateTime? logger,
    RideAlongEvent? ride,
    QuietSpell? quiet,
    DateTime? quietDismissed,
    bool recording = true,
    DateTime? lastHeardBase,
  }) =>
      LiveAlertInputs(
        now: now,
        recording: recording,
        mode: mode,
        link: link,
        range: range,
        gps: gps,
        gpsNoFixSince: noFix,
        second: second,
        settingsMismatch: mismatch,
        staleKey: stale,
        staleKeyDismissed: staleDismissed,
        anotherNode: other,
        loggerStoppedAt: logger,
        rideAlong: ride,
        quiet: quiet,
        quietDismissedSince: quietDismissed,
        lastHeardBase: lastHeardBase,
      );

  const stale =
      StaleNodeKey(changed: 0x61, holder: 0x29, holderRole: RadioRole.base);
  final other = OtherRadioAlert(
      nodeId: 0x22,
      name: 'Spare',
      reason: OtherRadioReason.answered,
      hops: 0,
      at: now);

  test('all well: nothing', () {
    expect(ids(rec()), isEmpty);
    expect(ids(rec(recording: false)), isEmpty);
  });

  test('priority: red before amber before neutral', () {
    final all = liveAlertsFrom(rec(
      link: RadioConnectionState.reconnecting,
      gps: GpsStatus.denied,
      mismatch: 'Base is on Long Fast, mobile on Medium Fast',
      stale: stale,
      other: other,
      logger: now,
      ride: RideAlongEvent(startedAt: now, samplesSince: 4),
    ));
    expect([
      for (final a in all) a.id
    ], [
      LiveAlertId.bluetoothLinkLost,
      LiveAlertId.gpsLost,
      LiveAlertId.settingsDiffer,
      LiveAlertId.oldKey,
      LiveAlertId.anotherNode,
      LiveAlertId.baseLoggerStopped,
      LiveAlertId.baseMovingWithYou,
    ]);
    expect({for (final a in all) a.level},
        {LiveAlertLevel.red, LiveAlertLevel.amber});
    expect(all.first.text, contains('Reconnecting'));
    expect(all.first.actions, isEmpty, reason: 'it reconnects by itself');
    final ride = all.last;
    expect(ride.actions.first, LiveAlertAction.stopAndTrim);
    expect(ride.text, contains('4 points'));
    expect(ride.dismissible, isTrue);
  });

  test('link down while idle is not an alert; disconnected offers retry', () {
    expect(ids(rec(recording: false, link: RadioConnectionState.disconnected)),
        isEmpty);
    final a = liveAlertsFrom(rec(link: RadioConnectionState.disconnected));
    expect(a.single.action, LiveAlertAction.retryConnect);
    expect(
        ids(rec(range: RangeState.radioLost)), [LiveAlertId.bluetoothLinkLost]);
  });

  test('GPS: searching only after a while', () {
    expect(
        ids(rec(
            gps: GpsStatus.searching,
            noFix: now.subtract(const Duration(seconds: 10)))),
        isEmpty);
    final a = liveAlertsFrom(rec(
        gps: GpsStatus.searching,
        noFix: now.subtract(const Duration(seconds: 31))));
    expect(a.single.title, 'No GPS fix');
    expect(liveAlertsFrom(rec(gps: GpsStatus.off)).single.action,
        LiveAlertAction.openLocationSettings);
  });

  test('base not heard: Link test only, with the time it was last heard', () {
    final a = liveAlertsFrom(rec(
        range: RangeState.outOfRange,
        lastHeardBase: DateTime(2026, 11, 27, 14, 2)));
    expect(a.single.id, LiveAlertId.baseNotHeard);
    expect(a.single.text, "Haven't heard the base node since 14:02.");
    expect(a.single.level, LiveAlertLevel.amber);
    expect(ids(rec(mode: StartMode.survey, range: RangeState.outOfRange)),
        isEmpty);
  });

  test('Survey: no base-and-mobile alerts; second node lost; quiet spell', () {
    expect(
        ids(rec(
            mode: StartMode.survey, mismatch: 'x', stale: stale, other: other)),
        isEmpty,
        reason: 'audit bug 9: they belong to the test channel');
    // Idle with Survey chosen: not shown either.
    expect(ids(rec(recording: false, mode: StartMode.survey, mismatch: 'x')),
        isEmpty);
    // Idle with Link test chosen: shown, as today.
    expect(ids(rec(recording: false, mismatch: 'x')),
        [LiveAlertId.settingsDiffer]);

    final second = SecondNodeStatus(
        radio: FakeMeshRadio(protocol: RadioProtocol.meshcore),
        state: RadioConnectionState.reconnecting,
        name: 'Heltec 9C');
    final lost = liveAlertsFrom(rec(mode: StartMode.survey, second: second));
    expect(lost.single.id, LiveAlertId.secondNodeLinkLost);
    expect(lost.single.text, contains('Heltec 9C'));

    final quiet = QuietSpell(
        since: now.subtract(const Duration(minutes: 6)), distanceM: 400);
    final q = liveAlertsFrom(rec(mode: StartMode.survey, quiet: quiet));
    expect(q.single.level, LiveAlertLevel.neutral);
    expect(q.single.since, quiet.since);
    // Standing still, or not long enough: no alert.
    expect(
        ids(rec(
            mode: StartMode.survey,
            quiet: QuietSpell(since: quiet.since, distanceM: 50))),
        isEmpty);
    expect(
        ids(rec(
            mode: StartMode.survey,
            quiet: QuietSpell(
                since: now.subtract(const Duration(minutes: 2)),
                distanceM: 900))),
        isEmpty);
    // Closed: stays closed for that spell.
    expect(
        ids(rec(
            mode: StartMode.survey, quiet: quiet, quietDismissed: quiet.since)),
        isEmpty);
    // Never in a Link test.
    expect(ids(rec(quiet: quiet)), isEmpty);
  });

  group('statuses that were only in the details sheet', () {
    LiveAlertInputs link({
      StartMode mode = StartMode.linkTest,
      bool recording = true,
      bool pinging = true,
      bool meshCore = false,
      String? paused,
      bool absent = false,
      BeaconKind kind = BeaconKind.rangeTest,
      int? expiredHours,
      RangeState range = RangeState.inRange,
    }) =>
        LiveAlertInputs(
          now: now,
          recording: recording,
          mode: mode,
          link: RadioConnectionState.ready,
          range: range,
          gps: GpsStatus.fix,
          pinging: pinging,
          meshCore: meshCore,
          pingsPausedReason: paused,
          beaconAbsent: absent,
          beaconKind: kind,
          beaconExpiredHours: expiredHours,
        );

    test('pings paused on the public channel: amber, opens Node Setup', () {
      final a = liveAlertsFrom(link(paused: 'public')).single;
      expect(a.id, LiveAlertId.pingsPaused);
      expect(a.level, LiveAlertLevel.amber);
      expect(a.title, 'Pings paused');
      expect(a.text,
          'Your node is on the public channel, so no pings are sent until '
          'Node Setup puts it back on the test channel.');
      expect(a.action, LiveAlertAction.openNodeSetup);
      final mc = liveAlertsFrom(link(paused: 'public', meshCore: true)).single;
      expect(mc.title, 'Link checks paused');
      expect(mc.text, contains('public mesh settings'));
      // A passive session sends nothing to pause; idle and Survey: none.
      expect(ids(link(paused: 'public', pinging: false)), isEmpty);
      expect(ids(link(paused: 'public', recording: false)), isEmpty);
      expect(ids(link(paused: 'public', mode: StartMode.survey)), isEmpty);
    });

    test('beacon absent: switch offered unless already telemetry or pulled',
        () {
      final a = liveAlertsFrom(link(absent: true)).single;
      expect(a.id, LiveAlertId.beaconAbsent);
      expect(a.title, 'Beacon off');
      expect(a.text, contains('gaps are not counted as dead zones'));
      expect(a.actions, [LiveAlertAction.switchBaseToTelemetry]);
      expect(
          liveAlertsFrom(link(absent: true, kind: BeaconKind.telemetry))
              .single
              .actions,
          isEmpty);
      final trace =
          liveAlertsFrom(link(absent: true, kind: BeaconKind.trace)).single;
      expect(trace.title, 'No link checks');
      expect(trace.actions, [LiveAlertAction.openNodeSetup]);
      expect(ids(link(absent: true, mode: StartMode.survey)), isEmpty);
    });

    test('Range Test beacon past 8 hours', () {
      final a = liveAlertsFrom(link(expiredHours: 9)).single;
      expect(a.id, LiveAlertId.beaconTimedOut);
      expect(a.text, startsWith('The base was set up 9 h ago'));
      expect(a.action, LiveAlertAction.openNodeSetup);
    });

    test('priority: after base not heard, before the setup alerts', () {
      expect(
          ids(LiveAlertInputs(
            now: now,
            recording: true,
            link: RadioConnectionState.ready,
            range: RangeState.outOfRange,
            gps: GpsStatus.fix,
            pinging: true,
            pingsPausedReason: 'public',
            beaconAbsent: true,
            beaconKind: BeaconKind.rangeTest,
            beaconExpiredHours: 10,
            settingsMismatch: 'x',
          )),
          [
            LiveAlertId.baseNotHeard,
            LiveAlertId.pingsPaused,
            LiveAlertId.beaconAbsent,
            LiveAlertId.beaconTimedOut,
            LiveAlertId.settingsDiffer,
          ]);
    });

    test('baseBeaconExpiredHours: Range Test only, from 8 hours', () {
      final set = now.subtract(const Duration(hours: 9, minutes: 5));
      final rt = (kind: BeaconKind.rangeTest, intervalSec: 60, since: set);
      expect(baseBeaconExpiredHours(rt, null, now), 9);
      expect(
          baseBeaconExpiredHours(
              rt, now.subtract(const Duration(hours: 2)), now),
          isNull,
          reason: 'restarted since');
      expect(
          baseBeaconExpiredHours(
              (kind: BeaconKind.telemetry, intervalSec: 60, since: set),
              null,
              now),
          isNull);
      expect(baseBeaconAgeWarning(rt, null, now), contains('set up 9 h ago'));
    });
  });

  test('a dismissed old key stays away', () {
    expect(ids(rec(stale: stale, staleDismissed: true)), isEmpty);
  });

  group('QuietSpellWatch', () {
    test('adds up the path, ignores jitter, restarts when heard', () {
      final w = QuietSpellWatch(now);
      expect(w.moved(33.0, -116.0), isFalse);
      // About 1 m: jitter.
      expect(w.moved(33.00001, -116.0), isFalse);
      // About 111 m north, twice.
      expect(w.moved(33.001, -116.0), isTrue);
      expect(w.moved(33.002, -116.0), isTrue);
      expect(w.value.distanceM, closeTo(222, 3));
      final later = now.add(const Duration(minutes: 1));
      w.heard(later);
      expect(w.value.since, later);
      expect(w.value.distanceM, 0);
      // An older reading never moves the start back.
      w.heard(now);
      expect(w.value.since, later);
    });

    test('isLong needs both time and distance', () {
      final q = QuietSpell(since: now, distanceM: quietSpellMinDistanceM);
      expect(q.isLong(now.add(quietSpellAfter)), isTrue);
      expect(q.isLong(now.add(const Duration(minutes: 4))), isFalse);
    });
  });
}
