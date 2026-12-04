// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Pumps the guided test screens (Ask, Plan, Run in each step kind, Result,
// the risk sheet) in the front-panel look: phone dark and light, a 320 px
// phone at text 1.3 and an iPad, failing on any exception or overflow.
// With PANEL_RENDER_DIR=<dir> it also writes each case as a PNG (taller
// than the screen, so a whole scrolling page is in one picture):
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel_screens/guided/guided_render_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:mesh_analyzer/services/guided/plan_models.dart';
import 'package:mesh_analyzer/ui/screens/guided/ask_screen.dart';
import 'package:mesh_analyzer/ui/screens/guided/plan_screen.dart';
import 'package:mesh_analyzer/ui/screens/guided/result_screen.dart';
import 'package:mesh_analyzer/ui/screens/guided/run_screen.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/ui/widgets/guided/risk_sheet.dart';
import 'package:mesh_analyzer/utils/constants.dart' show RangeState;

import '../../guided_ui/fakes.dart';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

/// One screen in one state.
class _Case {
  const _Case(this.name, this.build,
      {this.progress, this.range, this.pro = true, this.miles = false});
  final String name;
  final Widget Function() build;
  final PlanProgress? progress;
  final RangeState? range;
  final bool pro;
  final bool miles;
}

const _walk = WalkState(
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
);

final _cases = <_Case>[
  _Case('ask', () => const AskScreen(), pro: false),
  _Case('plan', () => PlanScreen(plan: samplePlan())),
  _Case('run-preflight', () => const RunScreen(planId: 1),
      progress: progressAt(0, preflight: const [
        CheckRow(
            label: 'Mobile node connected',
            detail: 'MeshTest Mobile · T1000-E',
            status: CheckStatus.ok),
        CheckRow(
            label: 'Base location',
            detail: 'Not set on this map yet',
            status: CheckStatus.warn,
            fix: PreflightFix.setBaseLocation),
        CheckRow(
            label: 'Location for this app',
            detail: 'Off. The walks need GPS.',
            status: CheckStatus.fail,
            fix: PreflightFix.openAppSettings),
        CheckRow(label: 'Private channel', status: CheckStatus.busy),
      ])),
  _Case('run-swap', () => const RunScreen(planId: 1), progress: progressAt(1)),
  _Case('run-goto', () => const RunScreen(planId: 1),
      progress: progressAt(2,
          goTo: const GoToState(
              target: LatLng(33.68, -116.237),
              distanceM: 112,
              bearingDeg: 32,
              arrived: false))),
  _Case('run-walk-heard', () => const RunScreen(planId: 1),
      progress: progressAt(5, walk: _walk), range: RangeState.inRange),
  _Case('run-walk-lost', () => const RunScreen(planId: 1),
      progress: progressAt(5, walk: _walk), range: RangeState.outOfRange),
  _Case('run-change', () => const RunScreen(planId: 1),
      progress: progressWithStep(
          const PlanStep(
              ordinal: 4,
              kind: StepKind.changeRadios,
              variant: 1,
              title: '',
              instruction: '',
              summary: 'Base first, then your node'),
          plan: samplePlan(
              status: PlanStatus.running,
              template: PlanTemplate.rangeSettings,
              variants: ['LONG_FAST', 'MEDIUM_FAST']),
          change: const ChangeState(
              phase: ChangePhase.ready,
              remote: true,
              baseDistanceM: 380,
              targetName: 'Medium Fast'))),
  _Case('run-settle', () => const RunScreen(planId: 1),
      progress: progressWithStep(
          const PlanStep(
              ordinal: 2,
              kind: StepKind.settle,
              title: 'Letting the nodes settle',
              instruction: '',
              summary: '20 s'),
          settleRemainingSec: 17)),
  _Case('result',
      () => ResultScreen(
          plan: samplePlan(status: PlanStatus.done), result: sampleResult),
      miles: true),
  _Case(
      'risk-sheet',
      () => const Scaffold(
          body: SingleChildScrollView(
              child: RiskSheet(targetName: 'Medium Fast', baseDistanceM: 380)))),
];

void main() {
  final dir = Platform.environment['PANEL_RENDER_DIR'];

  setUpAll(() async {
    await _font('B612', [
      'B612-Regular.ttf',
      'B612-Italic.ttf',
      'B612-Bold.ttf',
      'B612-BoldItalic.ttf',
    ]);
    await _font('B612Mono', ['B612Mono-Regular.ttf', 'B612Mono-Bold.ttf']);
  });

  // (size name, window, dark, text scale, PNG height)
  final variants = <(String, Size, bool, double, double)>[
    ('phone-dark', const Size(390, 844), true, 1.0, 2000),
    ('phone-light', const Size(390, 844), false, 1.0, 2000),
    ('narrow-dark-x1.3', const Size(320, 640), true, 1.3, 2600),
    ('ipad-light', const Size(1024, 1366), false, 1.0, 1366),
  ];

  for (final c in _cases) {
    for (final (vName, size, dark, scale, pngHeight) in variants) {
      final name = '${c.name}-$vName';
      testWidgets(name, (tester) async {
        final env = await GuidedEnv.create();
        final p = c.progress;
        if (p != null) env.runner.emit(p);
        env.runner.analysis = sampleResult;
        final theme = dark ? AppTheme.dark() : AppTheme.light();
        Widget app() => RepaintBoundary(
              key: const ValueKey('shot'),
              child: env.app(c.build(),
                  pro: c.pro,
                  range: c.range,
                  miles: c.miles,
                  theme: theme,
                  textScale: scale),
            );

        // The real window: nothing may throw or overflow.
        tester.view.devicePixelRatio = 2;
        tester.view.physicalSize = size * 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(app());
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$name threw');

        if (dir != null) {
          // A tall window so the whole page is in the picture.
          tester.view.physicalSize = Size(size.width, pngHeight) * 2;
          await tester.pump();
          await settle(tester);
          expect(tester.takeException(), isNull);
          final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(const ValueKey('shot')));
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            final bytes =
                await image.toByteData(format: ui.ImageByteFormat.png);
            Directory(dir).createSync(recursive: true);
            File('$dir/$name.png')
                .writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        }
        await unmount(tester);
        await env.close();
      });
    }
  }
}
