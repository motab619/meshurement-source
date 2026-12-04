// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../../services/guided/plan_models.dart';
import '../../panel/panel.dart';
import 'guided_styles.dart';

/// Who does a step, for the mono line under each card.
enum StepWho { you, automatic, walk }

StepWho whoDoes(StepKind kind) => switch (kind) {
      StepKind.walk => StepWho.walk,
      StepKind.preflight ||
      StepKind.changeRadios ||
      StepKind.settle ||
      StepKind.analyze =>
        StepWho.automatic,
      StepKind.swapHardware ||
      StepKind.switchRadio ||
      StepKind.goTo =>
        StepWho.you,
    };

/// The short panel label of a step kind ("SWAP", "WALK").
String stepKindLabel(StepKind kind) => switch (kind) {
      StepKind.preflight => 'Setup check',
      StepKind.swapHardware => 'Swap',
      StepKind.switchRadio => 'Switch node',
      StepKind.goTo => 'Go to',
      StepKind.walk => 'Walk',
      StepKind.changeRadios => 'Change',
      StepKind.settle => 'Settle',
      StepKind.analyze => 'Compare',
    };

/// Who does a pending step, as the status word at the end of its leader.
String whoWord(StepWho who) => switch (who) {
      StepWho.you => 'You',
      StepWho.automatic => 'Auto',
      StepWho.walk => 'Rec',
    };

/// The plan as an operating-manual PROCEDURE: numbered steps, a dotted
/// leader to a status word (who does it; NOW for the current step, DONE
/// for finished ones), then the step in a sentence with the variant names
/// as dashed-underline tappable values, and a one-line summary.
class StepTrack extends StatelessWidget {
  const StepTrack({
    super.key,
    required this.steps,
    required this.variants,
    this.onVariantTap,
    this.onMinutesTap,
  });

  final List<StepRecord> steps;
  final List<String> variants;

  /// Tapping a variant name in a title or summary (rename).
  final void Function(int variant)? onVariantTap;

  /// Tapping the "12 min" value of a walk step (change the route length).
  final VoidCallback? onMinutesTap;

  @override
  Widget build(BuildContext context) {
    return ProcedureList(
      padded: false,
      steps: [
        for (final s in steps) _stop(context, s),
      ],
    );
  }

  ProcedureStep _stop(BuildContext context, StepRecord record) {
    final c = PanelColors.of(context);
    final lit = record.status == StepStatus.active;
    final done = record.status == StepStatus.done;
    final skipped = record.status == StepStatus.skipped;
    final who = whoDoes(record.step.kind);
    final (status, kind) = lit
        ? ('Now', ProcedureStatus.fix)
        : done
            ? ('Done', ProcedureStatus.ok)
            : skipped
                ? ('Skipped', ProcedureStatus.wait)
                : (whoWord(who), ProcedureStatus.info);
    final body = PanelText.body(context, color: c.legend)
        .copyWith(fontSize: 14, fontWeight: FontWeight.w700);
    final soft = PanelText.body(context);
    return ProcedureStep(
      key: ValueKey('plan-step-${record.step.ordinal}'),
      number: '${record.step.ordinal + 1}',
      label: stepKindLabel(record.step.kind),
      status: status,
      statusKind: kind,
      action: Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(_withValues(context, record, record.step.title, body)),
            if (record.step.summary.isNotEmpty)
              Text.rich(
                  _withValues(context, record, record.step.summary, soft)),
          ],
        ),
      ),
    );
  }

  /// [text] with every variant name (and, on walk steps, the minutes) as a
  /// tappable value.
  TextSpan _withValues(
      BuildContext context, StepRecord record, String text, TextStyle style) {
    final spans = <TextSpan>[];
    var rest = text;
    while (rest.isNotEmpty) {
      var bestAt = -1;
      var bestLen = 0;
      int? bestVariant;
      for (var i = 0; i < variants.length; i++) {
        final v = variants[i];
        if (v.isEmpty) continue;
        final at = rest.indexOf(v);
        if (at >= 0 &&
            (bestAt < 0 ||
                at < bestAt ||
                (at == bestAt && v.length > bestLen))) {
          bestAt = at;
          bestLen = v.length;
          bestVariant = i;
        }
      }
      if (record.step.kind == StepKind.walk) {
        final m = RegExp(r'\d+ min').firstMatch(rest);
        if (m != null && (bestAt < 0 || m.start < bestAt)) {
          spans.add(TextSpan(text: rest.substring(0, m.start)));
          spans
              .add(variantValueSpan(context, m.group(0)!, onTap: onMinutesTap));
          rest = rest.substring(m.end);
          continue;
        }
      }
      if (bestAt < 0) {
        spans.add(TextSpan(text: rest));
        break;
      }
      spans.add(TextSpan(text: rest.substring(0, bestAt)));
      final v = bestVariant!;
      spans.add(variantValueSpan(context, variants[v],
          onTap: onVariantTap == null ? null : () => onVariantTap!(v)));
      rest = rest.substring(bestAt + bestLen);
    }
    return TextSpan(style: style, children: spans);
  }
}

/// The segmented progress strip at the top of the Run screen, drawn like
/// a meter: done steps cyan, the current one orange, the rest unlit.
class StepProgressStrip extends StatelessWidget {
  const StepProgressStrip({
    super.key,
    required this.count,
    required this.current,
  });

  final int count;

  /// 0-based ordinal of the current step.
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Semantics(
      label: 'Step ${current + 1} of $count',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              child: Container(
                height: 8,
                color: i < current
                    ? c.ok
                    : i == current
                        ? c.accent
                        : c.lcdSegmentOff,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
