// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../../services/guided/plan_models.dart';
import '../../panel/panel.dart';

/// "WHERE EACH ONE LED · SHARED CELLS": one segmented meter per setup with
/// its share of the shared cells where it was stronger. The winner is
/// orange, the others cyan; with no winner every bar is full and reads
/// "tie".
class LeadBars extends StatelessWidget {
  const LeadBars({super.key, required this.result});

  final PlanAnalysisResult result;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final tie = result.winner == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Silkscreen('Where each one led · shared cells'),
        const SizedBox(height: 10),
        for (final v in result.variants)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(v.name,
                            style:
                                PanelText.body(context).copyWith(fontSize: 13),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        tie ? 'tie' : '${v.leadPct.round()} %',
                        textAlign: TextAlign.right,
                        style: PanelText.value(context, size: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 10,
                    child: CustomPaint(
                      painter: _Segments(
                        fraction: tie ? 1 : (v.leadPct / 100).clamp(0.0, 1.0),
                        on: result.winner == v.variant ? c.accent : c.display,
                        off: c.lcdSegmentOff,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Segments extends CustomPainter {
  _Segments({required this.fraction, required this.on, required this.off});
  final double fraction;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 20;
    const gap = 2.0;
    final w = (size.width - gap * (n - 1)) / n;
    final lit = (fraction * n).round();
    for (var i = 0; i < n; i++) {
      canvas.drawRect(Rect.fromLTWH(i * (w + gap), 0, w, size.height),
          Paint()..color = i < lit ? on : off);
    }
  }

  @override
  bool shouldRepaint(_Segments old) =>
      old.fraction != fraction || old.on != on || old.off != off;
}
