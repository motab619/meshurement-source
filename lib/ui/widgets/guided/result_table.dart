// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../../services/guided/plan_models.dart';
import '../../panel/panel.dart';
import '../../panel_screens/guided/guided_units.dart';
import 'check_list.dart' show LeaderDots;

/// The comparison as readout rows, one block per setup:
///
///     SETUP 2 · 5.8 DBI FIBERGLASS              ● BEST
///     REACH ··························· 800 m
///                                  farthest ping
///     MARGIN ·························· +4.0 dB
///                             margin above floor
///
/// Each value has its caption under it on its own line, so a long caption
/// never runs into the next column (the old four-column table overlapped
/// "farthest ping" and "margin above floor" on a phone). Distances follow
/// [miles] (the Units setting). The winner's block is lit orange.
class ResultTable extends StatelessWidget {
  const ResultTable({super.key, required this.result, this.miles = false});

  final PlanAnalysisResult result;
  final bool miles;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, v) in result.variants.indexed) ...[
          if (i > 0) const SizedBox(height: 16),
          _SetupBlock(
            number: i + 1,
            variant: v,
            winner: result.winner == v.variant,
            thirdLabel: result.thirdLabel,
            miles: miles,
            colours: c,
          ),
        ],
      ],
    );
  }
}

class _SetupBlock extends StatelessWidget {
  const _SetupBlock({
    required this.number,
    required this.variant,
    required this.winner,
    required this.thirdLabel,
    required this.miles,
    required this.colours,
  });

  final int number;
  final VariantResult variant;
  final bool winner;
  final String thirdLabel;
  final bool miles;
  final PanelColors colours;

  @override
  Widget build(BuildContext context) {
    final c = colours;
    final name = PanelText.body(context, color: winner ? c.accentInk : c.legend)
        .copyWith(fontSize: 15, fontWeight: FontWeight.w700);
    return Container(
      key: ValueKey('result-setup-${variant.variant}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: winner ? c.keyFaceSelected : c.keyFace.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
            color: winner ? c.accent : c.hairline, width: winner ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('SETUP $number  ',
                  style: PanelText.silkscreen(context).copyWith(
                      fontSize: 10.5, letterSpacing: 1.6, height: 1.6)),
              Expanded(child: Text(variant.name, style: name)),
              if (winner) ...[
                const SizedBox(width: 8),
                const Lamp(label: 'Best', on: true, semanticValue: 'winner'),
              ],
            ],
          ),
          const SizedBox(height: 6),
          _ReadoutRow(
              label: 'Reach',
              measure: Measure(
                  localiseDistances(variant.reach.value, miles: miles),
                  variant.reach.caption)),
          _ReadoutRow(label: 'Margin', measure: variant.margin),
          _ReadoutRow(label: thirdLabel, measure: variant.third),
        ],
      ),
    );
  }
}

/// LABEL ········ VALUE, the caption right-aligned under the value.
class _ReadoutRow extends StatelessWidget {
  const _ReadoutRow({required this.label, required this.measure});

  final String label;
  final Measure measure;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final valueStyle =
        PanelText.forNumber(PanelText.value(context, size: 17), measure.value);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(label.toUpperCase(),
                    style: PanelText.legend(context,
                            size: 12.5, color: c.silkscreen)
                        .copyWith(letterSpacing: 1.4)),
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: SizedBox(height: 14, child: LeaderDots()),
                  ),
                ),
                Text(measure.value, style: valueStyle),
              ],
            ),
            if (measure.caption.isNotEmpty)
              Text(measure.caption,
                  textAlign: TextAlign.right,
                  style: PanelText.body(context, color: c.muted)
                      .copyWith(fontSize: 12, height: 1.25)),
          ],
        ),
      ),
    );
  }
}

/// The table as plain text for sharing: one line per setup.
String resultTableText(PlanAnalysisResult r) {
  final b = StringBuffer();
  b.writeln('SETUP · REACH · MARGIN · ${r.thirdLabel.toUpperCase()}');
  for (final v in r.variants) {
    final win = r.winner == v.variant ? ' ★' : '';
    b.writeln('${v.name}$win · ${v.reach.value} (${v.reach.caption}) · '
        '${v.margin.value} (${v.margin.caption}) · '
        '${v.third.value} (${v.third.caption})');
  }
  return b.toString().trimRight();
}
