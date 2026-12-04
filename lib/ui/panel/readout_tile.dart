// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import 'panel_colors.dart';
import 'silkscreen.dart';

/// A small labelled value for a stats grid: silkscreen label above, mono
/// value, optional unit, optional thin bar (0..1) under it.
///
/// Don't put it under an IntrinsicHeight (its label measures itself).
/// [lcd] draws it as a little display window instead of a framed patch of
/// the face: use that for live values, the plain tile for totals.
class ReadoutTile extends StatelessWidget {
  const ReadoutTile({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.bar,
    this.barColor,
    this.valueColor,
    this.lcd = false,
  });

  final String label;
  final String value;
  final String? unit;

  /// 0..1; null = no bar.
  final double? bar;

  /// Bar fill; defaults to the display colour (or LCD text).
  final Color? barColor;

  /// Value colour override (e.g. [PanelColors.fix] for a value in trouble).
  final Color? valueColor;
  final bool lcd;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final labelColour = lcd ? c.lcdTextDim : c.silkscreen;
    final valueColour = valueColor ?? (lcd ? c.lcdText : c.legend);
    final unitColour = lcd ? c.lcdTextDim : c.silkscreen;
    return Semantics(
      label: label,
      value: [value, if (unit != null) unit!].join(' '),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
        decoration: BoxDecoration(
          color: lcd ? c.lcdBackground : c.keyFace,
          borderRadius: BorderRadius.circular(lcd ? 3 : 5),
          border: Border.all(color: lcd ? c.lcdEdge : c.hairline, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            UnbrokenText(label.toUpperCase(),
                style: PanelText.silkscreen(context, color: labelColour)
                    .copyWith(fontSize: 9.5, letterSpacing: 1.6)),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: value),
                if (unit != null)
                  TextSpan(
                    text: ' $unit',
                    style: PanelText.silkscreen(context, color: unitColour)
                        .copyWith(fontSize: 11, letterSpacing: 0.6),
                  ),
              ]),
              style: PanelText.forNumber(
                  PanelText.value(context, size: 20, color: valueColour),
                  value),
            ),
            if (bar != null) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(1),
                child: SizedBox(
                  height: 4,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: lcd ? c.lcdSegmentOff : c.hairline),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: bar!.clamp(0.0, 1.0),
                        child: ColoredBox(
                            color: barColor ?? (lcd ? c.lcdText : c.display)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
