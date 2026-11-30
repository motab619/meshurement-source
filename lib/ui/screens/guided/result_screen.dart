// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../providers.dart';
import '../../../services/guided/plan_models.dart';
import '../../widgets/guided/guided_styles.dart';
import '../../widgets/guided/lead_bars.dart';
import '../../widgets/guided/plan_ai_card.dart';
import '../../widgets/guided/result_table.dart';
import '../../widgets/guided/tests_section.dart';
import '../coverage_map_detail_screen.dart';
import 'guided_test_flow.dart';
import 'plan_copy.dart';
import '../../../utils/user_errors.dart';
import '../../../utils/app_info.dart';
import '../../layout/window_class.dart';

/// Screen 4: "What you found out". Caption, verdict with a 3 px orange
/// rule, the table, lead bars, NEXT STEP, DATA NOTE(s), the AI card, and
/// Share / Open on map / Done.
class ResultScreen extends ConsumerStatefulWidget {
  const ResultScreen({super.key, required this.plan, this.result});

  final PlanRecord plan;

  /// Skips the lookup when the caller already has it (tests, demo).
  final PlanAnalysisResult? result;

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  PlanAnalysisResult? _result;
  List<StepRecord> _steps = const [];
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _result = widget.result;
    _load();
  }

  Future<void> _load() async {
    final runner = ref.read(guidedRunnerProvider);
    try {
      _result ??= await runner.result(widget.plan.id);
      _steps = await runner.steps(widget.plan.id);
    } catch (e) {
      _error = userMessage(e, doing: 'reading the result');
    }
    if (mounted) setState(() => _loaded = true);
  }

  /// Walks recorded and the minutes they took (planned minutes when a
  /// walk has no times).
  (int, int) get _walksAndMinutes {
    var walks = 0, minutes = 0;
    for (final s in _steps) {
      if (s.step.kind != StepKind.walk || s.status != StepStatus.done) continue;
      walks++;
      final a = s.startedAt, b = s.endedAt;
      minutes += a != null && b != null
          ? (b.difference(a).inSeconds / 60).round()
          : PlanCopy.stepMinutes(s.step, widget.plan.intent);
    }
    return (walks, minutes);
  }

  String _shareText(PlanAnalysisResult r) {
    final b = StringBuffer()
      ..writeln('${widget.plan.title} · ${AppInfo.displayName} guided test')
      ..writeln()
      ..writeln(r.headline)
      ..writeln(r.fairness)
      ..writeln()
      ..writeln(resultTableText(r))
      ..writeln()
      ..writeln('Next step: ${r.nextStep}');
    for (final n in r.dataNotes) {
      b.writeln('Note: $n');
    }
    return b.toString().trimRight();
  }

  /// The Share key, so the share sheet has an anchor (an iPad shows it as
  /// a popover pointing at the key, and fails without one).
  final _shareKey = GlobalKey();

  Future<void> _share(PlanAnalysisResult r) {
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    return Share.share(_shareText(r),
        subject: widget.plan.title,
        sharePositionOrigin: box == null
            ? const Rect.fromLTWH(0, 0, 1, 1)
            : box.localToGlobal(Offset.zero) & box.size);
  }

  /// The test's field report: the comparison card when two or more
  /// setups were walked, the single-session card for one walk (a reach
  /// test, or a comparison with a walk skipped). Tester assessment A11: a
  /// reach test used to get "Nothing recorded to make a report from."
  Future<void> _fieldReport() => showTestFieldReport(context, ref, widget.plan);

  /// Sessions this test recorded: the result's, else the steps' (a
  /// stopped test has no result).
  Set<int> get _sessionIds => {
        for (final v in _result?.variants ?? const <VariantResult>[])
          ...v.sessionIds,
        for (final s in _steps)
          if (s.sessionId != null) s.sessionId!,
      };

  bool get _stopped => widget.plan.status == PlanStatus.abandoned;

  /// "Plan it again" / "Plan the follow-up": the Ask screen with this
  /// test's setups filled in.
  Future<void> _planAgain() => GuidedTestFlow.open(context,
      mapId: widget.plan.coverageMapId, prefill: widget.plan.intent);

  Future<void> _openMap() async {
    final map = await ref
        .read(databaseProvider)
        .getCoverageMap(widget.plan.coverageMapId);
    if (map == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CoverageMapDetailScreen(
        map: map,
        showOnlySessions: _sessionIds.isEmpty ? null : _sessionIds,
      ),
    ));
  }

  void _done() => Navigator.of(context).popUntil((route) => route.isFirst);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final r = _result;
    final (walks, minutes) = _walksAndMinutes;
    return Scaffold(
      appBar: AppBar(
          title: Text(
              _stopped && r == null ? 'Test stopped' : 'What you found out')),
      body: WideColumn(
        child: Column(
          children: [
            Expanded(
              child: !_loaded
                  ? const Center(child: CircularProgressIndicator())
                  : r == null
                      ? _NoResult(
                          stopped: _stopped,
                          walks: _sessionIds.length,
                          error: _error,
                        )
                      : ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text(
                              '${widget.plan.title.toUpperCase()} · $walks '
                              '${walks == 1 ? 'WALK' : 'WALKS'} · $minutes MIN',
                              style: context.guidedCaption,
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.only(left: 12),
                              decoration: BoxDecoration(
                                border: Border(
                                  left: BorderSide(
                                      color: scheme.primary, width: 3),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.headline,
                                      style: context.guidedTitle
                                          .copyWith(fontSize: 21)),
                                  if (r.fairness.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(r.fairness, style: context.guidedFine),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            ResultTable(result: r),
                            // One setup has nobody to lead: no bars.
                            if (r.variants.length > 1) ...[
                              const SizedBox(height: 18),
                              LeadBars(result: r),
                            ],
                            const SizedBox(height: 10),
                            GuidedCard(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 12, 14, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('NEXT STEP',
                                      style: context.guidedCaption),
                                  const SizedBox(height: 4),
                                  Text(r.nextStep,
                                      style: theme.textTheme.bodyMedium),
                                ],
                              ),
                            ),
                            for (final note in r.dataNotes) ...[
                              const SizedBox(height: 14),
                              GuidedCard(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 12, 14, 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('DATA NOTE',
                                        style: context.guidedCaption),
                                    const SizedBox(height: 4),
                                    Text(note,
                                        style: context.guidedSoft
                                            .copyWith(fontSize: 14)),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            PlanAiCard(
                              planId: widget.plan.id,
                              digest: r.digest,
                              question: widget.plan.intent.question,
                            ),
                          ],
                        ),
            ),
            if (!_loaded)
              const SizedBox.shrink()
            else if (r != null)
              GuidedFooter(children: [
                Row(children: [
                  Expanded(
                    child: GuidedGhostKey('Share as picture',
                        key: const ValueKey('result-field-report'),
                        onPressed: _fieldReport),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GuidedGhostKey('Share as text',
                        key: _shareKey, onPressed: () => _share(r)),
                  ),
                ]),
                Row(children: [
                  Expanded(
                    child: GuidedGhostKey('Open on map', onPressed: _openMap),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GuidedGhostKey('Plan the follow-up',
                        key: const ValueKey('result-plan-again'),
                        onPressed: _planAgain),
                  ),
                ]),
                GuidedKey('Done', onPressed: _done),
              ])
            else
              GuidedFooter(children: [
                if (_sessionIds.isNotEmpty)
                  Row(children: [
                    Expanded(
                      child: GuidedGhostKey('Share as picture',
                          key: const ValueKey('result-field-report'),
                          onPressed: _fieldReport),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GuidedGhostKey('Open on map', onPressed: _openMap),
                    ),
                  ]),
                GuidedKey('Plan it again',
                    key: const ValueKey('result-plan-again'),
                    onPressed: _planAgain),
                GuidedGhostKey('Done', onPressed: _done),
              ]),
          ],
        ),
      ),
    );
  }
}

/// No stored result: a stopped test (tester assessment A12: it used to say
/// "still being worked out" for ever), or a finished one whose result was
/// not saved. Says what happened, what was recorded and what to do next.
class _NoResult extends StatelessWidget {
  const _NoResult({required this.stopped, required this.walks, this.error});

  final bool stopped;
  final int walks;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final recorded = walks == 0
        ? 'Nothing was recorded, so there is no result.'
        : walks == 1
            ? 'The walk you recorded is on the map.'
            : 'The $walks walks you recorded are on the map.';
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          error ??
              (stopped
                  ? 'You stopped this test before it finished.'
                  : 'No result was saved for this test.'),
          key: const ValueKey('result-none'),
          style: context.guidedTitle.copyWith(fontSize: 21),
        ),
        const SizedBox(height: 10),
        Text(recorded, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 10),
        Text('Plan it again to run it from the start with the same setups.',
            style: context.guidedSoft),
      ],
    );
  }
}
