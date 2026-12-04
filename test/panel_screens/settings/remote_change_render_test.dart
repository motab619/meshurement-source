// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// "Change the base from here" as a front panel: ready, blocked, and DONE
// with "Start a session" as the primary key, where a commit the base
// didn't confirm turns OK once the base answered on the new setting.
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel_screens/settings/

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/guided/base_change_sequence.dart';
import 'package:mesh_analyzer/services/remote_base_change.dart';
import 'package:mesh_analyzer/ui/screens/remote_base_change_screen.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';

import '../../guided/fake_plan_environment.dart';
import '../../guided_ui/fakes.dart';
import 'render_harness.dart';

void main() {
  setUpAll(loadPanelFonts);

  late GuidedEnv g;
  late FakePlanEnvironment env;
  late RemoteBaseChange change;

  setUp(() async {
    g = await GuidedEnv.create(prefs: {guidedRiskSeenKey: true});
    env = FakePlanEnvironment(g.db)..remoteAdminMobileNode = 0x1001;
    change = RemoteBaseChange(env,
        sequence: BaseChangeSequence(
          env,
          settleDuration: const Duration(milliseconds: 10),
          listenDuration: const Duration(milliseconds: 60),
          rollbackListenDuration: const Duration(milliseconds: 40),
          pingEvery: const Duration(milliseconds: 5),
          tick: const Duration(milliseconds: 5),
        ));
  });

  tearDown(() async {
    await env.dispose();
    await g.close();
  });

  Future<GlobalKey> pump(WidgetTester tester, RenderCase rc) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = rc.size * 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(g.app(
      RepaintBoundary(
        key: key,
        child: Theme(
          data: rc.dark ? AppTheme.dark() : AppTheme.light(),
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(rc.scale)),
              child: const RemoteBaseChangeScreen(),
            ),
          ),
        ),
      ),
      overrides: [
        planEnvironmentProvider.overrideWithValue(env),
        remoteBaseChangeProvider.overrideWith((ref) => change),
        activePlanProvider.overrideWith((ref) => Stream.value(null)),
      ],
    ));
    await settle(tester);
    return key;
  }

  for (final rc in [
    const RenderCase('remote-ready', Size(390, 1000)),
    const RenderCase('remote-ready', Size(390, 1000), dark: false),
    const RenderCase('remote-ready', Size(320, 1000), scale: 1.3),
  ]) {
    testWidgets('ready ${rc.file}', (tester) async {
      final key = await pump(tester, rc);
      final error = tester.takeException();
      await writePng(tester, key, rc.file);
      expect(error, isNull);
      expect(find.byKey(const ValueKey('rbc-apply')), findsOneWidget);
      await unmount(tester);
    });
  }

  testWidgets('blocked', (tester) async {
    env.remoteAdminMobileNode = null;
    const rc = RenderCase('remote-blocked', Size(390, 700));
    final key = await pump(tester, rc);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('rbc-blocker')), findsOneWidget);
    await writePng(tester, key, rc.file);
    await unmount(tester);
  });

  for (final rc in [
    const RenderCase('remote-done', Size(390, 1500)),
    const RenderCase('remote-done', Size(390, 1500), dark: false),
    const RenderCase('remote-done', Size(1024, 1366)),
  ]) {
    testWidgets('done ${rc.file}', (tester) async {
      // The commit is never confirmed (twice), but the base answers on the
      // new setting: the warning row turns OK.
      env.remoteConfirms.addAll([false, false]);
      env.pingScript.add(PingStatus.received);
      final key = await pump(tester, rc);
      await tester.tap(find.byKey(const ValueKey('rbc-preset')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Long Fast').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('rbc-apply')));
      await settle(tester, 12);
      expect(tester.takeException(), isNull);
      expect(find.text('Both nodes are on Long Fast and the base answered.'),
          findsOneWidget);
      expect(find.textContaining('may not have saved'), findsNothing);
      expect(find.text('sent; the base answered on the new setting'),
          findsOneWidget);
      expect(find.byKey(const ValueKey('rbc-start-session')), findsOneWidget);
      await writePng(tester, key, rc.file);

      await tester.tap(find.byKey(const ValueKey('rbc-start-session')));
      await tester.pumpAndSettle();
      await unmount(tester);
    });
  }
}
