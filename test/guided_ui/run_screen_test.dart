// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/guided/plan_models.dart';
import 'package:mesh_analyzer/ui/screens/guided/result_screen.dart';
import 'package:mesh_analyzer/ui/screens/guided/run_screen.dart';
import 'package:mesh_analyzer/ui/widgets/guided/go_to_compass.dart';
import 'package:mesh_analyzer/ui/widgets/guided/walk_map.dart';
import 'package:mesh_analyzer/utils/constants.dart' show RangeState;

import '../layout/window_sizes.dart';
import 'package:mesh_analyzer/ui/panel/panel.dart' show RecKey;

import 'fakes.dart';

Future<GuidedEnv> pumpRun(WidgetTester tester, PlanProgress p,
    {Map<String, Object>? prefs,
    RadioConnectionState link = RadioConnectionState.ready,
    RangeState? range}) async {
  final env = await GuidedEnv.create(prefs: prefs);
  env.runner.emit(p);
  await tester.pumpWidget(
      env.app(const RunScreen(planId: 1), link: link, range: range));
  await settle(tester);
  return env;
}

/// The panel key whose legend is [label] (keys show their label in caps).
RecKey keyNamed(WidgetTester tester, String label) =>
    tester.widget<RecKey>(find.ancestor(
        of: find.text(label.toUpperCase()), matching: find.byType(RecKey)));

void main() {
  group('chrome', () {
    testWidgets('title, clock, STEP n OF N, strip, Pause and I\'m stuck',
        (tester) async {
      final env = await pumpRun(tester, progressAt(1));
      expect(find.text('Antenna test'), findsOneWidget);
      expect(find.byKey(const ValueKey('run-clock')), findsOneWidget);
      expect(find.text('STEP 2 OF 7'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text("I'm stuck"), findsOneWidget);
      await unmount(tester);
      await env.close();
    });

    testWidgets('Pause calls pause and leaves the screen', (tester) async {
      final env = await pumpRun(tester, progressAt(1));
      await tester.tap(find.text('Pause'));
      await settle(tester);
      expect(env.runner.calls, contains('pause:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets("I'm stuck: Skip calls skipStep; Stop confirms then abandons",
        (tester) async {
      final env = await pumpRun(tester, progressAt(1));
      await tester.tap(find.text("I'm stuck"));
      await tester.pumpAndSettle();
      expect(find.text('Skip this step'), findsOneWidget);
      // Not a walk: no redo.
      expect(find.text('Walk this one again'), findsNothing);
      await tester.tap(find.text('Skip this step'));
      await settle(tester);
      expect(env.runner.calls, contains('skipStep:1'));

      await tester.tap(find.text("I'm stuck"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop the test'));
      await tester.pumpAndSettle();
      expect(find.text('Stop the test?'), findsOneWidget);
      await tester.tap(find.text('Keep going'));
      await tester.pumpAndSettle();
      expect(env.runner.calls, isNot(contains('abandon:1')));

      await tester.tap(find.text("I'm stuck"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop the test'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop'));
      await settle(tester);
      expect(env.runner.calls, contains('abandon:1'));
      await unmount(tester);
      await env.close();
    });
  });

  group('preflight', () {
    testWidgets('all green: "All good. Starting…" and no key to tap',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(0, preflight: const [
            CheckRow(
                label: 'Mobile node connected',
                detail: 'MeshTest Mobile · T1000-E',
                status: CheckStatus.ok),
            CheckRow(label: 'GPS', detail: '±4 m', status: CheckStatus.ok),
          ]));
      expect(find.text('Checking your setup'), findsOneWidget);
      expect(find.text('Mobile node connected'), findsOneWidget);
      expect(find.text('MeshTest Mobile · T1000-E'), findsOneWidget);
      // B7: the runner moves on by itself; nothing to tap.
      expect(find.text('All good. Starting…'), findsOneWidget);
      expect(find.text('CONTINUE'), findsNothing);
      expect(keyNamed(tester, 'STARTING…').onPressed, isNull);
      await unmount(tester);
      await env.close();
    });

    testWidgets('GPS refused: the row opens Settings', (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(0, preflight: const [
            CheckRow(
                label: 'GPS',
                detail: 'Location is off for this app.',
                status: CheckStatus.fail,
                fix: PreflightFix.openAppSettings),
          ]));
      expect(find.text('OPEN SETTINGS'), findsOneWidget);
      await unmount(tester);
      await env.close();
    });

    testWidgets("I'm stuck on a red setup check: help, no Skip",
        (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(0, preflight: const [
            CheckRow(
                label: 'Mobile node connected',
                detail: 'Not connected',
                status: CheckStatus.fail,
                fix: PreflightFix.connectRadio),
          ]));
      await tester.tap(find.text("I'm stuck"));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stuck-help')), findsOneWidget);
      expect(find.textContaining('Each row marked Fix'), findsOneWidget);
      expect(find.text('Skip this step'), findsNothing);
      expect(find.text('Stop the test'), findsOneWidget);
      await unmount(tester);
      await env.close();
    });

    testWidgets('a row with a fix shows its key; remote fix offers the walk',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(0, preflight: const [
            CheckRow(label: 'Base node known', status: CheckStatus.ok),
            CheckRow(
                label: 'Remote changes',
                detail: 'Not enabled on the base',
                status: CheckStatus.warn,
                fix: PreflightFix.enableRemoteAtBase),
            CheckRow(
                label: 'Base location',
                status: CheckStatus.fail,
                fix: PreflightFix.walkToBaseInstead),
          ]));
      expect(find.text('ENABLE AT THE BASE'), findsOneWidget);
      expect(find.textContaining('Remote changes need one Bluetooth'),
          findsOneWidget);
      expect(find.text('WALK TO THE BASE FOR CHANGES INSTEAD'), findsOneWidget);
      await tester.tap(find.text('WALK TO IT INSTEAD'));
      await settle(tester);
      expect(env.runner.calls, contains('useBluetoothPath:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets('a row marked Check does not hold the plan back',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(0, preflight: const [
            CheckRow(label: 'Base node known', status: CheckStatus.ok),
            CheckRow(
                label: 'Base settings saved',
                detail: 'No backup of the base yet',
                status: CheckStatus.warn,
                fix: PreflightFix.openRadioSetup),
          ]));
      expect(find.text('CHECK AGAIN'), findsNothing);
      expect(find.textContaining('you can continue'), findsOneWidget);
      await tester.tap(find.text('CONTINUE'));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets('a plain problem: Check again rechecks', (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(0, preflight: const [
            CheckRow(
                label: 'GPS',
                detail: 'getting a fix…',
                status: CheckStatus.busy),
          ]));
      await tester.tap(find.text('CHECK AGAIN'));
      await settle(tester);
      expect(env.runner.calls, contains('recheck:1'));
      await unmount(tester);
      await env.close();
    });
  });

  group('swapHardware', () {
    testWidgets('variant in the title, the saved-as card, Done completes',
        (tester) async {
      final env = await pumpRun(tester, progressAt(1));
      expect(find.textContaining('Put the'), findsWidgets);
      expect(find.text('THIS WALK WILL BE SAVED AS'), findsOneWidget);
      expect(find.textContaining('Antenna test · 1 of 2 · '), findsOneWidget);
      expect(
          find.text('Hardware profile "Stock whip" · mobile'), findsOneWidget);
      await tester.tap(find.text("DONE, IT'S ON"));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });
  });

  group('goTo', () {
    testWidgets('compass distance and caption; I\'m here always tappable',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(2,
              goTo: const GoToState(
                  target: demoLatLng,
                  distanceM: 112,
                  bearingDeg: 32,
                  arrived: false)));
      expect(find.text('Go to the start point'), findsOneWidget);
      expect(find.byType(GoToCompass), findsOneWidget);
      expect(find.textContaining('112'), findsOneWidget);
      expect(find.text('TO THE START PIN'), findsOneWidget);
      expect(find.textContaining('lights up within 15 m'), findsOneWidget);
      await tester.tap(find.text("I'M HERE"));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets('no base location yet: the key sets it here', (tester) async {
      final env = await pumpRun(
          tester,
          progressWithStep(
              const PlanStep(
                  ordinal: 2,
                  kind: StepKind.goTo,
                  title: 'Stand next to the base',
                  instruction: 'x',
                  summary: 'y',
                  params: {'target': 'base'}),
              goTo: const GoToState(
                  setsBaseLocation: true, arrived: true, accuracyM: 4)));
      // B6: no empty compass; the GPS instead.
      expect(find.byType(GoToCompass), findsNothing);
      expect(find.text('GPS ±4 m'), findsOneWidget);
      expect(find.text('SET BASE LOCATION HERE'), findsOneWidget);
      expect(find.textContaining('no base location yet'), findsOneWidget);
      await unmount(tester);
      await env.close();
    });

    testWidgets('no base location and no GPS yet: the key waits',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressWithStep(
              const PlanStep(
                  ordinal: 2,
                  kind: StepKind.goTo,
                  title: 'Stand next to the base',
                  instruction: 'x',
                  summary: 'y',
                  params: {'target': 'base'}),
              goTo: const GoToState(
                  setsBaseLocation: true, waitingForGps: true)));
      expect(find.text('WAITING FOR GPS…'), findsWidgets);
      expect(keyNamed(tester, 'WAITING FOR GPS…').onPressed, isNull);
      await unmount(tester);
      await env.close();
    });

    test('distance formatting', () {
      expect(formatGoToDistance(null), '—');
      expect(formatGoToDistance(38.4), '38 m');
      expect(formatGoToDistance(1840), '1.8 km');
    });
  });

  group('walk', () {
    const walk = WalkState(
      sessionId: 5,
      elapsedSec: 7 * 60 + 40,
      plannedSec: 12 * 60,
      routeMatchPct: 72,
      pingsSent: 29,
      pingsAnswered: 27,
      baseHeard: true,
      lastSnr: 7.5,
      ghostRoute: [LatLng(33.6798, -116.2372), LatLng(33.6805, -116.2365)],
      track: [LatLng(33.6798, -116.2372), LatLng(33.6801, -116.2370)],
      canFinish: false,
    );

    testWidgets('band, HUD, map and legend; Done walking waits for canFinish',
        (tester) async {
      final env = await pumpRun(tester, progressAt(5, walk: walk));
      expect(find.byKey(const ValueKey('walk-lcd-heard')), findsOneWidget);
      expect(find.textContaining('+7.5 DB'), findsOneWidget);
      expect(find.text('ELAPSED'), findsOneWidget);
      expect(find.text('07:40'), findsOneWidget);
      expect(find.text('12:00'), findsOneWidget);
      expect(find.text('72 %'), findsOneWidget);
      expect(find.text('27/29'), findsOneWidget);
      expect(find.byType(WalkMap), findsOneWidget);
      expect(find.text('this walk'), findsOneWidget);
      expect(find.text('walk 1 (follow it)'), findsOneWidget);
      // Drag from the HUD, not the map (the map eats the gesture).
      await tester.drag(find.byType(WalkHud), const Offset(0, -400));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const ValueKey('walk-hint'))).data,
          contains('Follow the dashed line'));
      expect(keyNamed(tester, 'DONE WALKING').onPressed, isNull);
      expect(find.text('Finish anyway'), findsOneWidget);

      await tester.tap(find.text('Finish anyway'));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });

    // Field test: "I can't see real time signal strength", and the green
    // "Base heard" band stayed green after the base was lost.
    testWidgets('the display shows the live margin and goes to LOST',
        (tester) async {
      var env = await pumpRun(tester, progressAt(5, walk: walk));
      // Live margin: SNR +7.5 on the sample preset, a figure in dB.
      expect(find.textContaining('dB margin'), findsOneWidget);
      expect(find.text('NO REPLY'), findsNothing);
      await unmount(tester);
      await env.close();

      // The monitor says out of range: LOST, no margin, meter dark.
      env = await pumpRun(tester, progressAt(5, walk: walk),
          range: RangeState.outOfRange);
      expect(find.byKey(const ValueKey('walk-lcd-lost')), findsOneWidget);
      expect(find.text('NO REPLY'), findsOneWidget);
      expect(find.textContaining('dB margin'), findsNothing);
      await unmount(tester);
      await env.close();

      // No verdict yet but the last answer is old: LOST too.
      env = await pumpRun(
          tester,
          progressAt(5,
              walk: WalkState(
                  sessionId: 5,
                  plannedSec: 720,
                  baseHeard: true,
                  lastSnr: 7.5,
                  baseLastHeardAt: DateTime.now()
                      .subtract(const Duration(minutes: 3)))));
      expect(find.byKey(const ValueKey('walk-lcd-lost')), findsOneWidget);
      expect(find.textContaining('LAST HEARD 3 MIN AGO'), findsOneWidget);
      await unmount(tester);
      await env.close();

      // Bluetooth link down: its own state.
      env = await pumpRun(tester, progressAt(5, walk: walk),
          range: RangeState.radioLost);
      expect(find.byKey(const ValueKey('walk-lcd-linkLost')), findsOneWidget);
      await unmount(tester);
      await env.close();
    });

    test('lamp rules', () {
      final now = DateTime(2026, 11, 27, 12);
      expect(
          walkBaseLamp(
              range: RangeState.inRange,
              everHeard: true,
              lastHeard: now.subtract(const Duration(minutes: 5)),
              now: now),
          WalkBaseLamp.heard,
          reason: 'the monitor decides when it knows');
      expect(
          walkBaseLamp(
              range: null,
              everHeard: true,
              lastHeard: now.subtract(const Duration(seconds: 30)),
              now: now),
          WalkBaseLamp.heard);
      expect(
          walkBaseLamp(
              range: RangeState.unknown,
              everHeard: true,
              lastHeard: now.subtract(const Duration(seconds: 91)),
              now: now),
          WalkBaseLamp.lost);
      expect(
          walkBaseLamp(
              range: null, everHeard: false, lastHeard: null, now: now),
          WalkBaseLamp.waiting);
      expect(
          walkBaseLamp(
              range: RangeState.outOfRange,
              everHeard: false,
              lastHeard: null,
              now: now),
          WalkBaseLamp.waiting);
    });

    testWidgets('a drag on the map pauses following; it comes back',
        (tester) async {
      // TestFlight 2026-11-10: the walk map stopped following for good.
      final env = await pumpRun(tester, progressAt(5, walk: walk));
      final follow = find.byKey(const ValueKey('walk-map-follow'));
      expect(follow, findsNothing);
      // The display and readouts sit above the map now: bring it in.
      await tester.ensureVisible(find.byType(WalkMap));
      await tester.pump();
      await tester.drag(find.byType(WalkMap), const Offset(0, -120));
      await tester.pump();
      expect(follow, findsOneWidget);
      // Under the footer at the test's screen size: press it directly.
      tester.widget<IconButton>(follow).onPressed!();
      await tester.pump();
      expect(follow, findsNothing);
      // And by itself after a while.
      await tester.drag(find.byType(WalkMap), const Offset(0, -120));
      await tester.pump();
      expect(follow, findsOneWidget);
      await tester.pump(WalkMap.resumeFollowAfter + const Duration(seconds: 1));
      expect(follow, findsNothing);
      await unmount(tester);
      await env.close();
    });

    testWidgets('canFinish lights the key; first pass has no ghost legend',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(3,
              walk: const WalkState(
                  plannedSec: 720,
                  elapsedSec: 60,
                  baseHeard: false,
                  pingsSent: 3,
                  pingsAnswered: 1,
                  canFinish: true)));
      expect(find.byKey(const ValueKey('walk-lcd-waiting')), findsOneWidget);
      expect(find.text('—'), findsOneWidget, reason: 'no route match yet');
      expect(find.text('walk 1 (follow it)'), findsNothing);
      expect(find.text('Finish anyway'), findsNothing);
      expect(keyNamed(tester, 'DONE WALKING').onPressed, isNotNull);
      await tester.tap(find.text('DONE WALKING'));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets('thin walk: Keep it or walk again', (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(3,
              walk: const WalkState(plannedSec: 720, elapsedSec: 90),
              note: 'thin walk: 90 s and 4 pings'));
      expect(find.text('Keep it or walk this one again?'), findsOneWidget);
      expect(find.text('thin walk: 90 s and 4 pings'), findsOneWidget);
      await tester.tap(find.text('WALK THIS ONE AGAIN'));
      await settle(tester);
      expect(env.runner.calls, contains('redoStep:1'));
      await tester.tap(find.text('KEEP IT'));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets('every walk shows its title and instruction', (tester) async {
      final env = await pumpRun(tester, progressAt(5, walk: walk));
      expect(find.text('Walk the same route'), findsOneWidget);
      expect(find.byKey(const ValueKey('walk-instruction')), findsOneWidget);
      await unmount(tester);
      await env.close();
    });

    testWidgets('a walk that did not start: the reason and Try again',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressAt(3,
              walk: const WalkState(
                  plannedSec: 720, startError: 'Node not connected')));
      expect(find.byKey(const ValueKey('walk-not-started')), findsOneWidget);
      expect(find.text('Node not connected'), findsOneWidget);
      expect(find.text('DONE WALKING'), findsNothing);
      expect(find.text('Finish anyway'), findsNothing);
      await tester.tap(find.text('TRY AGAIN'));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets('phone size: a walk that did not start fits, help too',
        (tester) async {
      await setWindow(tester, phone);
      final env = await pumpRun(
          tester,
          progressAt(3,
              walk: const WalkState(
                  plannedSec: 720,
                  startError: 'Location is off for this app. Turn it on in '
                      'Settings.')));
      expect(tester.takeException(), isNull);
      expect(find.text('TRY AGAIN'), findsOneWidget);
      await tester.tap(find.text("I'm stuck"));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining("The walk didn't start"), findsOneWidget);
      await unmount(tester);
      await env.close();
    });

    testWidgets('reach walk: the hint follows the base being lost',
        (tester) async {
      final plan = samplePlan(
          status: PlanStatus.running,
          template: PlanTemplate.reach,
          variants: ['Current setup']);
      final env = await pumpRun(
          tester,
          progressAt(3,
              plan: plan,
              walk: const WalkState(
                  sessionId: 5, plannedSec: 720, baseLost: true)));
      await tester.drag(find.byType(WalkHud), const Offset(0, -400));
      await tester.pump();
      expect(find.textContaining('Base lost. Head back'), findsOneWidget);
      await unmount(tester);
      await env.close();
    });

    testWidgets('Pause during a walk asks first', (tester) async {
      final env = await pumpRun(tester, progressAt(5, walk: walk));
      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      expect(find.text('Pause this walk?'), findsOneWidget);
      await tester.tap(find.text('Keep walking'));
      await tester.pumpAndSettle();
      expect(env.runner.calls, isNot(contains('pause:1')));
      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pause anyway'));
      await settle(tester);
      expect(env.runner.calls, contains('pause:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets("I'm stuck on a walk offers Walk this one again",
        (tester) async {
      final env = await pumpRun(tester, progressAt(3, walk: walk));
      await tester.tap(find.text("I'm stuck"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Walk this one again'));
      await settle(tester);
      expect(env.runner.calls, contains('redoStep:1'));
      await unmount(tester);
      await env.close();
    });
  });

  group('changeRadios', () {
    PlanStep change(int ordinal) => PlanStep(
          ordinal: ordinal,
          kind: StepKind.changeRadios,
          variant: 1,
          title: 'Switch both nodes to Long Fast',
          instruction: 'Base first, then yours.',
          summary: 'Base first, then yours · checks the base is heard',
          params: const {'preset': 'LONG_FAST'},
        );
    const rows = [
      CheckRow(label: "Saving the base's settings", status: CheckStatus.ok),
      CheckRow(label: 'Base: switching to Long Fast', status: CheckStatus.busy),
    ];
    final rangePlan = samplePlan(
        status: PlanStatus.running,
        template: PlanTemplate.rangeSettings,
        variants: ['MEDIUM_FAST', 'LONG_FAST']);

    testWidgets('ready, remote, first time: the risk sheet gates the change',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressWithStep(change(2),
              plan: samplePlan(
                  status: PlanStatus.running,
                  remote: true,
                  template: PlanTemplate.rangeSettings,
                  variants: ['Medium Fast', 'Long Fast']),
              change: const ChangeState(
                  phase: ChangePhase.ready,
                  rows: rows,
                  remote: true,
                  baseDistanceM: 38,
                  targetName: 'Long Fast')));
      expect(find.textContaining('Switch both nodes to'), findsOneWidget);
      expect(find.textContaining('The app explains it before it starts'),
          findsOneWidget);
      await tester.tap(find.text('CHANGE BOTH NODES'));
      // A busy dot blinks forever: pumpAndSettle would never return.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Changing the base from here'), findsOneWidget);
      expect(find.text('CAUTION · WHAT CAN GO WRONG'), findsOneWidget);
      expect(find.textContaining('The base is 38 m away'), findsOneWidget);
      expect(find.text('WHAT THE APP DOES TO KEEP YOU SAFE'), findsOneWidget);
      expect(keyNamed(tester, 'CHANGE BASE FROM HERE').onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('risk-check')));
      await tester.pump();
      expect(keyNamed(tester, 'CHANGE BASE FROM HERE').onPressed, isNotNull);
      await tester.tap(find.text('CHANGE BASE FROM HERE'));
      await tester.pump();
      await settle(tester);

      expect(env.prefs.getBool(guidedRiskSeenKey), isTrue);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets('"I\'ll walk to it instead" takes the Bluetooth path',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressWithStep(change(2),
              plan: rangePlan,
              change: const ChangeState(
                  phase: ChangePhase.ready,
                  remote: true,
                  baseDistanceM: 340,
                  targetName: 'Long Fast')));
      await tester.tap(find.text('CHANGE BOTH NODES'));
      await tester.pumpAndSettle();
      await tester.tap(find.text("I'LL WALK TO IT INSTEAD"));
      await settle(tester);
      expect(env.runner.calls, contains('useBluetoothPath:1'));
      expect(env.runner.calls, isNot(contains('completeStep:1')));
      expect(env.prefs.getBool(guidedRiskSeenKey), isNull);
      await unmount(tester);
      await env.close();
    });

    testWidgets('seen before: the reminder line with ⓘ, no sheet on the key',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressWithStep(change(2),
              plan: rangePlan,
              change: const ChangeState(
                  phase: ChangePhase.ready,
                  remote: true,
                  baseDistanceM: 38,
                  targetName: 'Long Fast')),
          prefs: {guidedRiskSeenKey: true});
      expect(
          find.text('Changing the base from here has a risk'), findsOneWidget);
      expect(find.byTooltip('What can go wrong?'), findsOneWidget);
      await tester.tap(find.text('CHANGE BOTH NODES'));
      await settle(tester);
      expect(find.text('Changing the base from here'), findsNothing);
      expect(env.runner.calls, contains('completeStep:1'));

      await tester.tap(find.byTooltip('What can go wrong?'));
      await tester.pumpAndSettle();
      expect(find.text('Changing the base from here'), findsOneWidget);
      await unmount(tester);
      await env.close();
    });

    testWidgets('Bluetooth path: no sheet, no reminder', (tester) async {
      final env = await pumpRun(
          tester,
          progressWithStep(change(2),
              plan: rangePlan,
              change: const ChangeState(
                  phase: ChangePhase.ready,
                  remote: false,
                  targetName: 'Long Fast')));
      expect(find.textContaining('over Bluetooth'), findsOneWidget);
      await tester.tap(find.text('CHANGE BOTH NODES'));
      await settle(tester);
      expect(find.text('Changing the base from here'), findsNothing);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets('working, done and failed phases', (tester) async {
      final env = await pumpRun(
          tester,
          progressWithStep(change(2),
              plan: rangePlan,
              change: const ChangeState(
                  phase: ChangePhase.changingBase,
                  rows: rows,
                  remote: true,
                  targetName: 'Long Fast')));
      expect(keyNamed(tester, 'WORKING…').onPressed, isNull);
      expect(find.text("Saving the base's settings"), findsOneWidget);

      env.runner.emit(progressWithStep(change(2),
          plan: rangePlan,
          change: const ChangeState(
              phase: ChangePhase.done, remote: true, targetName: 'Long Fast')));
      await settle(tester);
      expect(find.textContaining('the base answered'), findsOneWidget);
      await tester.tap(find.text('CONTINUE'));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));

      env.runner.emit(progressWithStep(change(2),
          plan: rangePlan,
          change: const ChangeState(
              phase: ChangePhase.failed,
              remote: true,
              targetName: 'Long Fast',
              failure: "The base didn't take the change.",
              baseChanged: false)));
      await settle(tester);
      expect(find.text("The base didn't take the change."), findsOneWidget);
      expect(find.text('TRY AGAIN'), findsOneWidget);
      await tester.tap(find.text('WALK TO IT INSTEAD'));
      await settle(tester);
      expect(env.runner.calls, contains('useBluetoothPath:1'));
      // B3: the key pauses, so it says Pause.
      expect(find.text('Stop'), findsNothing);
      await tester.tap(find.text('Pause').first);
      await settle(tester);
      expect(env.runner.calls, contains('pause:1'));
      await unmount(tester);
      await env.close();
    });

    testWidgets('TX power on the mobile: the step\'s own words, my node only',
        (tester) async {
      const step = PlanStep(
        ordinal: 2,
        kind: StepKind.changeRadios,
        variant: 0,
        title: 'Set the mobile node to 10 dBm',
        instruction:
            'Only your node changes. It restarts and the app reconnects.',
        summary: 'Your node only · over Bluetooth, restarts',
        params: {'txPower': 10, 'side': 'mobile'},
      );
      final plan = samplePlan(
          status: PlanStatus.running,
          template: PlanTemplate.txPower,
          variants: ['10', '27']);
      final env = await pumpRun(
          tester,
          progressWithStep(step,
              plan: plan,
              change: const ChangeState(
                  phase: ChangePhase.ready,
                  remote: false,
                  targetName: '10 dBm')));
      expect(find.textContaining('Set the mobile node to'), findsOneWidget);
      expect(find.textContaining('Only your node changes'), findsOneWidget);
      expect(find.textContaining('both nodes'), findsNothing);
      expect(find.textContaining('Bluetooth'), findsNothing);
      await tester.tap(find.text('CHANGE MY NODE'));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));

      env.runner.emit(progressWithStep(step,
          plan: plan,
          change: const ChangeState(
              phase: ChangePhase.failed,
              remote: false,
              targetName: '10 dBm',
              failure: "Your node didn't take the change.",
              baseChanged: false)));
      await settle(tester);
      expect(find.text('WALK TO IT INSTEAD'), findsNothing);
      expect(find.textContaining('The base did not take'), findsNothing);
      await unmount(tester);
      await env.close();
    });

    testWidgets('already on the setting: nothing to change, Continue',
        (tester) async {
      final env = await pumpRun(
          tester,
          progressWithStep(change(2),
              plan: rangePlan,
              change: const ChangeState(
                  phase: ChangePhase.done,
                  remote: false,
                  targetName: 'Long Fast',
                  alreadyOn: true)));
      expect(find.textContaining('already on'), findsOneWidget);
      await tester.tap(find.text('CONTINUE'));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });
  });

  group('settle, analyze, done', () {
    testWidgets('settle shows the countdown', (tester) async {
      final env = await pumpRun(
          tester,
          progressWithStep(
              const PlanStep(
                  ordinal: 2,
                  kind: StepKind.settle,
                  title: 'Letting the nodes settle',
                  instruction: '',
                  summary: '20 s',
                  params: {'seconds': 20}),
              settleRemainingSec: 17));
      expect(find.text('Letting the nodes settle'), findsOneWidget);
      // By key: the run clock in the corner can also read 17:xx.
      final countdown =
          tester.widget<Text>(find.byKey(const ValueKey('settle-countdown')));
      expect(countdown.textSpan!.toPlainText(), startsWith('17'));
      await unmount(tester);
      await env.close();
    });

    testWidgets(
        'analyze lists the walks, then a finished plan opens the result',
        (tester) async {
      final env = await pumpRun(tester, progressAt(6, analyzing: true));
      env.runner.analysis = sampleResult;
      expect(find.text('Comparing'), findsOneWidget);
      expect(find.text('Walk the route'), findsOneWidget);
      expect(find.text('Walk the same route'), findsOneWidget);
      expect(find.text('Working out the result…'), findsOneWidget);

      env.runner.emit(progressAt(6,
          plan: samplePlan(status: PlanStatus.done, currentStep: 6)));
      await settle(tester);
      expect(find.byType(ResultScreen), findsOneWidget);
      expect(find.text('What you found out'), findsOneWidget);
      await unmount(tester);
      await env.close();
    });
  });

  group('switchRadio', () {
    testWidgets('not connected: Connect key; connected: Continue',
        (tester) async {
      const step = PlanStep(
          ordinal: 4,
          kind: StepKind.switchRadio,
          variant: 1,
          title: 'Connect the other node',
          instruction: 'Pick the second node in the list.',
          summary: 'The other node',
          params: {'name': 'T1000-E'});
      var env = await pumpRun(tester, progressWithStep(step),
          link: RadioConnectionState.disconnected);
      expect(find.text('CONNECT THE OTHER NODE'), findsWidgets);
      expect(find.text('No node connected'), findsOneWidget);
      expect(find.text('CONTINUE'), findsNothing);
      await unmount(tester);
      await env.close();

      // Connected to the base: red, no Continue (A4).
      env = await pumpRun(tester, progressWithStep(step),
          prefs: {'base_node_num': 1});
      expect(find.text('This is your base node'), findsOneWidget);
      expect(find.text('CONTINUE'), findsNothing);
      await unmount(tester);
      await env.close();

      env = await pumpRun(tester, progressWithStep(step),
          prefs: {'mobile_node_num': 1});
      expect(find.text('Connected: fake'), findsOneWidget);
      await tester.tap(find.text('CONTINUE'));
      await settle(tester);
      expect(env.runner.calls, contains('completeStep:1'));
      await unmount(tester);
      await env.close();
    });
  });
}
