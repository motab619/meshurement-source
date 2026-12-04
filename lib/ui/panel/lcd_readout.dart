// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import 'lamp.dart';
import 'panel_colors.dart';
import 'silkscreen.dart';

/// One small line of an [LcdReadout]: a dim label and its value
/// ("NODE  MESHTEST MOBILE").
@immutable
class LcdLine {
  const LcdLine(this.label, this.value);
  final String label;
  final String value;
}

/// The display window: an optional big line (frequency, a headline
/// figure), any number of small label/value lines, optional [lamps] down
/// the right side and an optional [child] under it (an [SMeter]).
///
/// Everything inside is B612 Mono in the LCD's colours; text is shown
/// upper-cased. The big line scales down rather than wrap, like a real
/// display with a fixed digit count. Never a seven-segment font.
class LcdReadout extends StatelessWidget {
  const LcdReadout({
    super.key,
    this.big,
    this.bigUnit,
    this.lines = const [],
    this.lamps = const [],
    this.child,
    this.semanticLabel,
  });

  /// The big line's value ("906.875") and its smaller unit ("MHz").
  final String? big, bigUnit;
  final List<LcdLine> lines;
  final List<Lamp> lamps;
  final Widget? child;

  /// What VoiceOver reads for the whole display; defaults to its text.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final small = PanelText.silkscreen(context, color: c.lcdTextDim)
        .copyWith(fontSize: 12, letterSpacing: 1.4, height: 1.35);
    final valueStyle = small.copyWith(color: c.lcdText);
    final bigStyle = PanelText.value(context, size: 28, color: c.lcdText)
        .copyWith(letterSpacing: 1.5);
    final spoken = semanticLabel ??
        [
          if (big != null) '$big ${bigUnit ?? ''}'.trim(),
          for (final l in lines) '${l.label} ${l.value}',
        ].join(', ');

    final lineColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${l.label.toUpperCase()}  '),
                TextSpan(text: l.value.toUpperCase(), style: valueStyle),
              ]),
              style: small,
            ),
          ),
      ],
    );

    return Semantics(
      container: true,
      label: spoken,
      child: LcdScope(
        child: Container(
          decoration: BoxDecoration(
            color: c.lcdEdge,
            borderRadius: BorderRadius.circular(5),
          ),
          padding: const EdgeInsets.all(2),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              // Darker towards the top edge: the window's bezel shades the
              // display a little, which reads as glass set into the panel.
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(c.lcdBackground, c.lcdEdge, 0.45)!,
                  c.lcdBackground,
                ],
                stops: const [0, 0.18],
              ),
            ),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (big != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: big),
                          if (bigUnit != null)
                            TextSpan(
                              text: ' $bigUnit',
                              style: bigStyle.copyWith(
                                  fontSize: 18, fontWeight: FontWeight.w400),
                            ),
                        ]),
                        style: PanelText.forNumber(bigStyle, big!),
                        maxLines: 1,
                      ),
                    ),
                  if (lines.isNotEmpty || lamps.isNotEmpty)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: lineColumn),
                        if (lamps.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final lamp in lamps)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: lamp,
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  if (child != null) ...[
                    const SizedBox(height: 10),
                    child!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
