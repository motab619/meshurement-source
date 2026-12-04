// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:mesh_analyzer/data/database/app_database.dart';

import 'package:mesh_analyzer/services/guided/plan_models.dart';
import 'package:mesh_analyzer/ui/screens/guided/result_screen.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/field_report_sheet.dart';
import 'package:mesh_analyzer/ui/widgets/guided/lead_bars.dart';
import 'package:mesh_analyzer/ui/widgets/guided/result_table.dart';

import '../field_report/fixtures.dart' show seedSession32;
import 'fakes.dart';

void main() {
  List<StepRecord> doneSteps() => [
        for (final s in sampleSteps(active: 7))
          StepRecord(
            id: s.id,
            step: s.step,
            status: StepStatus.done,
            startedAt: s.step.kind == StepKind.walk
                ? DateTime(2026, 10, 31, 12)
                : null,
            endedAt: s.step.kind == StepKind.walk
                ? DateTime(2026, 10, 31, 12, 12)
                : null,
          ),
      ];

  testWidgets('caption, verdict, table, lead bars, next step, data note, keys',
      (tester) async {
    final env = await GuidedEnv.create(
      runner: FakePlanRunner(
        plan: samplePlan(status: PlanStatus.done, currentStep: 6),
        steps: doneSteps(),
        analysis: sampleResult,
      ),
    );
    await tester.pumpWidget(env.app(ResultScreen(plan: env.runner.plan)));
    await settle(tester);

    expect(find.text('What you found out'), findsOneWidget);
    expect(find.text('ANTENNA TEST · 2 WALKS · 24 MIN'), findsOneWidget);
    expect(find.text(sampleResult.headline), findsOneWidget);
    expect(find.text(sampleResult.fairness), findsOneWidget);

    expect(find.byType(ResultTable), findsOneWidget);
    // Readout rows, one block per setup (no four-column table: its
    // captions overlapped on a phone).
    for (final h in ['REACH', 'MARGIN', 'PINGS']) {
      expect(find.text(h), findsNWidgets(2));
    }
    expect(find.text('farthest ping'), findsNWidgets(2));
    expect(find.text('610 m'), findsOneWidget);
    expect(find.text('800 m'), findsOneWidget);
    expect(find.text('+2.1 dB'), findsOneWidget);
    expect(find.text('47 / 51'), findsOneWidget);
    expect(find.text('92 % answered'), findsOneWidget);

    expect(find.byType(LeadBars), findsOneWidget);
    expect(find.text('WHERE EACH ONE LED · SHARED CELLS'), findsOneWidget);
    expect(find.text('22 %'), findsOneWidget);
    expect(find.text('78 %'), findsOneWidget);

    await scrollTo(tester, find.text('NEXT STEP'));
    expect(find.text('NEXT STEP'), findsOneWidget);
    expect(find.text(sampleResult.nextStep), findsOneWidget);
    await scrollTo(tester, find.text('DATA NOTE'));
    expect(find.text('DATA NOTE'), findsOneWidget);
    expect(find.text(sampleResult.dataNotes.single), findsOneWidget);
    // AI backend not configured in tests: no card.
    expect(find.text('READING IT · AI'), findsNothing);

    // Tester assessment C5: the two share keys say what they share, and
    // there is a key for the next test.
    expect(find.text('SHARE FIELD REPORT'), findsOneWidget);
    expect(find.text('SHARE AS TEXT'), findsOneWidget);
    expect(find.text('PLAN THE FOLLOW-UP'), findsOneWidget);
    expect(find.text('OPEN ON MAP'), findsOneWidget);
    expect(find.text('DONE'), findsOneWidget);
    expect(env.runner.calls, contains('result:1'));
    await unmount(tester);
    await env.close();
  });

  testWidgets('distances follow the Units setting', (tester) async {
    final env = await GuidedEnv.create(
      runner: FakePlanRunner(
          plan: samplePlan(status: PlanStatus.done), analysis: sampleResult),
    );
    await tester.pumpWidget(env.app(
        ResultScreen(plan: env.runner.plan, result: sampleResult),
        miles: true));
    await settle(tester);
    expect(find.text('610 m'), findsNothing);
    expect(find.text('0.4 mi'), findsOneWidget);
    expect(find.text('0.5 mi'), findsOneWidget);
    expect(find.textContaining('0.1 mi further'), findsOneWidget);
    await unmount(tester);
    await env.close();
  });

  testWidgets('a tie: every bar reads "tie", no orange row', (tester) async {
    final tie = PlanAnalysisResult(
      headline: 'Both settings held the whole route.',
      fairness: '',
      variants: sampleResult.variants,
      winner: null,
      nextStep: 'Keep Medium Fast.',
      thirdLabel: 'AIRTIME',
    );
    final env = await GuidedEnv.create(
      runner: FakePlanRunner(
          plan: samplePlan(status: PlanStatus.done), analysis: tie),
    );
    await tester
        .pumpWidget(env.app(ResultScreen(plan: env.runner.plan, result: tie)));
    await settle(tester);
    expect(find.text('tie'), findsNWidgets(2));
    expect(find.text('AIRTIME'), findsNWidgets(2));
    await scrollTo(tester, find.text('NEXT STEP'));
    expect(find.text('DATA NOTE'), findsNothing);
    await unmount(tester);
    await env.close();
  });

  testWidgets('finished without a stored result: says so, never "in a moment"',
      (tester) async {
    final env = await GuidedEnv.create(
      runner: FakePlanRunner(plan: samplePlan(status: PlanStatus.done)),
    );
    await tester.pumpWidget(env.app(ResultScreen(plan: env.runner.plan)));
    await settle(tester);
    expect(find.text('No result was saved for this test.'), findsOneWidget);
    expect(find.textContaining('in a moment'), findsNothing);
    expect(find.text('PLAN IT AGAIN'), findsOneWidget);
    // Nothing recorded: no picture, no map.
    expect(find.text('SHARE FIELD REPORT'), findsNothing);
    await unmount(tester);
    await env.close();
  });

  // Tester assessment A12: a stopped test used to open "The result is still
  // being worked out … in a moment" for ever.
  testWidgets('a stopped test says it was stopped, what was recorded, and '
      'offers Plan it again', (tester) async {
    final steps = [
      for (final s in sampleSteps(active: 4))
        StepRecord(
          id: s.id,
          step: s.step,
          status: s.status,
          sessionId: s.step.ordinal == 3 ? 7 : null,
        ),
    ];
    final env = await GuidedEnv.create(
      runner: FakePlanRunner(
          plan: samplePlan(status: PlanStatus.abandoned, currentStep: 4),
          steps: steps),
    );
    await tester.pumpWidget(env.app(ResultScreen(plan: env.runner.plan)));
    await settle(tester);
    expect(find.text('Test stopped'), findsOneWidget);
    expect(find.text('You stopped this test before it finished.'),
        findsOneWidget);
    expect(find.text('The walk you recorded is on the map.'), findsOneWidget);
    expect(find.textContaining('worked out'), findsNothing);
    expect(find.text('OPEN ON MAP'), findsOneWidget);
    expect(find.text('SHARE FIELD REPORT'), findsOneWidget);

    await tester.tap(find.text('PLAN IT AGAIN'));
    await settle(tester);
    // The Ask screen, with the stopped test's setups filled in.
    final field =
        tester.widget<TextField>(find.byKey(const ValueKey('ask-field')));
    expect(field.controller!.text, 'I want to compare antennas');
    await unmount(tester);
    await env.close();
  });

  testWidgets('a stopped test with nothing recorded says so', (tester) async {
    final env = await GuidedEnv.create(
      runner: FakePlanRunner(
          plan: samplePlan(status: PlanStatus.abandoned, currentStep: 1)),
    );
    await tester.pumpWidget(env.app(ResultScreen(plan: env.runner.plan)));
    await settle(tester);
    expect(find.text('Nothing was recorded, so there is no result.'),
        findsOneWidget);
    expect(find.text('OPEN ON MAP'), findsNothing);
    await unmount(tester);
    await env.close();
  });

  // Tester assessment A11: a reach test (one setup, one walk) got "Nothing
  // recorded to make a report from."
  testWidgets('Share as picture on a reach test opens the single-session '
      'report', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'Meshurement',
      packageName: 'x',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    final env = await GuidedEnv.create(maps: 0);
    final seeded = await tester.runAsync(() async {
      final s = await seedSession32(env.db);
      final planId = await env.db.insertTestPlan(TestPlansCompanion.insert(
        coverageMapId: s.mapId,
        title: 'Reach test',
        template: 'reach',
        intentJson: '{}',
        status: const Value('done'),
        createdAt: DateTime(2026, 10, 28),
      ));
      await env.db.insertTestSteps([
        TestStepsCompanion.insert(
          planId: planId,
          ordinal: 0,
          kind: 'walk',
          variant: const Value(0),
          title: 'Walk the route',
          instruction: '',
          status: const Value('done'),
          sessionId: Value(s.sessionId),
        ),
      ]);
      return (s, planId);
    });
    final (s, planId) = seeded!;
    final plan = PlanRecord(
      id: planId,
      coverageMapId: s.mapId,
      title: 'Reach test',
      intent: const PlanIntent(
          template: PlanTemplate.reach, variants: ['Current setup']),
      status: PlanStatus.done,
      currentStep: 1,
      remoteChanges: false,
      createdAt: DateTime(2026, 10, 28),
    );
    const reach = PlanAnalysisResult(
      headline: 'Your setup reached 1.2 km.',
      fairness: '',
      variants: [
        VariantResult(
          variant: 0,
          name: 'Current setup',
          sessionIds: [1],
          reach: Measure('1.2 km', 'farthest ping'),
          margin: Measure('+6 dB', 'median'),
          third: Measure('10 / 12', 'answered'),
          leadPct: 100,
        ),
      ],
      nextStep: 'Go further next time.',
      thirdLabel: 'PINGS',
    );
    env.runner.plan = plan;
    env.runner.analysis = reach;
    await tester.pumpWidget(env.app(ResultScreen(plan: plan, result: reach)));
    await settle(tester);
    await tester.tap(find.text('SHARE FIELD REPORT'));
    await settle(tester, 12);
    expect(find.byType(FieldReportSheet), findsOneWidget);
    expect(find.text('Nothing recorded to make a report from.'), findsNothing);
    expect(find.byKey(const ValueKey('field-report-preview')), findsOneWidget);
    await unmount(tester);
    await env.close();
  });

  test('share text carries the headline and the table', () {
    final text = resultTableText(sampleResult);
    expect(text, contains('SETUP · REACH · MARGIN · PINGS'));
    expect(text, contains('5.8 dBi fiberglass ★ · 800 m (farthest ping)'));
    expect(text, contains('Stock whip · 610 m'));
  });
}
