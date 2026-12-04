// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../utils/link_margin.dart';
import '../../utils/signal_color_mapper.dart';
import 'panel_colors.dart';
import 'silkscreen.dart';

/// A segmented bar meter with a printed scale under it, drawn in the
/// LCD's colours (put it in [LcdReadout.child]).
///
/// [SMeter] takes a value 0..1; segments at or above [hotFrom] light in
/// the accent colour (the "over S9" part of a receiver's meter).
/// [SMeter.margin] takes a link margin in dB and colours each lit segment
/// by the app's margin ramp ([SignalColorMapper.fromMargin]).
class SMeter extends StatelessWidget {
  const SMeter({
    super.key,
    required double this.value,
    this.segments = 22,
    this.hotFrom = 4 / 6,
    this.scale = sScale,
    this.semanticLabel,
  })  : marginDb = null,
        minDb = 0,
        maxDb = 0,
        _byMargin = false;

  /// A link-margin meter from [minDb] to [maxDb] (default -10 to +30 dB),
  /// with the band edges of [MarginBand] on the scale. A null margin
  /// lights nothing.
  const SMeter.margin({
    super.key,
    required this.marginDb,
    this.minDb = -10,
    this.maxDb = 30,
    this.segments = 20,
    this.scale = marginScale,
    this.semanticLabel,
  })  : value = null,
        hotFrom = 2,
        _byMargin = true;

  /// The receiver-style scale: S1 … S9, then dB over S9.
  static const sScale = ['S1', '3', '5', '7', '9', '+10', '+20 dB'];

  /// The margin scale, evenly spaced from -10 to +30 dB.
  static const marginScale = ['-10', '0', '10', '20', '30+ dB'];

  final double? value;
  final double? marginDb;
  final double minDb, maxDb;
  final int segments;

  /// Fraction from which lit segments use the accent colour.
  final double hotFrom;

  /// Labels spread evenly under the bar, first at the left end, last at
  /// the right end.
  final List<String> scale;
  final String? semanticLabel;
  final bool _byMargin;

  double get _fraction {
    if (!_byMargin) return (value ?? 0).clamp(0.0, 1.0);
    final m = marginDb;
    if (m == null) return 0;
    return ((m - minDb) / (maxDb - minDb)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final lit = (_fraction * segments).round();
    Color segColour(int i) {
      if (i >= lit) return c.lcdSegmentOff;
      if (_byMargin) {
        final db = minDb + (maxDb - minDb) * (i + 0.5) / segments;
        final ramp = SignalColorMapper.fromMargin(db);
        // On the pale Bright LCD the ramp's yellow would vanish: darken.
        return dark ? ramp : Color.lerp(ramp, c.lcdText, 0.35)!;
      }
      return (i + 0.5) / segments >= hotFrom ? c.accent : c.lcdText;
    }

    final labelStyle = PanelText.silkscreen(context, color: c.lcdTextDim)
        .copyWith(fontSize: 9.5, letterSpacing: 0.8);
    final spoken = semanticLabel ??
        (_byMargin
            ? (marginDb == null
                ? 'No reading'
                : 'Link margin ${marginDb!.round()} dB, '
                    '${MarginBand.of(marginDb!).label}')
            : 'Signal ${(_fraction * 100).round()} percent');

    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 11,
            child: CustomPaint(
              painter: _SegmentsPainter(
                  [for (var i = 0; i < segments; i++) segColour(i)]),
            ),
          ),
          const SizedBox(height: 4),
          _ScaleRow(labels: scale, style: labelStyle),
        ],
      ),
    );
  }
}

class _SegmentsPainter extends CustomPainter {
  _SegmentsPainter(this.colours);
  final List<Color> colours;

  @override
  void paint(Canvas canvas, Size size) {
    final n = colours.length;
    if (n == 0) return;
    final gap = size.width < 200 ? 2.0 : 3.0;
    final w = (size.width - gap * (n - 1)) / n;
    for (var i = 0; i < n; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * (w + gap), 0, w, size.height),
        Paint()..color = colours[i],
      );
    }
  }

  @override
  bool shouldRepaint(_SegmentsPainter old) {
    if (old.colours.length != colours.length) return true;
    for (var i = 0; i < colours.length; i++) {
      if (old.colours[i] != colours[i]) return true;
    }
    return false;
  }
}

/// Labels at even fractions along the width: the first left-aligned, the
/// last right-aligned, the rest centred on their mark.
class _ScaleRow extends StatelessWidget {
  const _ScaleRow({required this.labels, required this.style});
  final List<String> labels;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      // Drop labels that would touch their neighbour (large text, narrow
      // window); the first and the last always stay.
      final scaler = MediaQuery.textScalerOf(context);
      final n0 = labels.length;
      final spans = <(double, double)>[];
      for (var i = 0; i < n0; i++) {
        final tw = (TextPainter(
          text: TextSpan(text: labels[i], style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 1,
        )..layout())
            .width;
        final f = n0 == 1 ? 0.0 : i / (n0 - 1);
        final left = w * f - tw * f;
        spans.add((left, left + tw));
      }
      const minGap = 6.0;
      final keep = List<bool>.filled(n0, false);
      var lastRight = double.negativeInfinity;
      final endLeft = spans.last.$1;
      for (var i = 0; i < n0; i++) {
        final isLast = i == n0 - 1;
        if (isLast ||
            (spans[i].$1 >= lastRight + minGap &&
                spans[i].$2 + minGap <= endLeft)) {
          keep[i] = true;
          lastRight = spans[i].$2;
        }
      }
      keep[0] = true;
      final shown = <String?>[
        for (var i = 0; i < n0; i++) keep[i] ? labels[i] : null,
      ];
      final n = labels.length;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          // Sizes the row to one line of the scale's text.
          Opacity(opacity: 0, child: Text('0', style: style)),
          for (var i = 0; i < n; i++)
            if (shown[i] != null)
              Positioned(
                left: n == 1 ? 0 : w * i / (n - 1),
                top: 0,
                child: FractionalTranslation(
                  translation: Offset(n == 1 ? 0 : -i / (n - 1), 0),
                  child: Text(shown[i]!, style: style, maxLines: 1),
                ),
              ),
        ],
      );
    });
  }
}
