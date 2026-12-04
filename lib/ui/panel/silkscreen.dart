// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import 'panel_colors.dart';

/// Text styles of the front-panel kit. Labels and values are B612 Mono;
/// sentences ([body]) stay in the app's normal UI font.
abstract final class PanelText {
  static const monoFamily = 'B612Mono';

  /// The proportional B612, for a value with a decimal point: B612 Mono
  /// gives the point a whole cell and "4.1" reads as "4. 1" (the same rule
  /// as the Field Report cards).
  static const decimalFamily = 'B612';

  /// [style] for showing [text] as a value: B612 when it has a decimal
  /// point, else unchanged.
  static TextStyle forNumber(TextStyle style, String text) =>
      text.contains('.') ? style.copyWith(fontFamily: decimalFamily) : style;

  /// Printed panel label: small, spaced, all caps (pass upper-case text).
  static TextStyle silkscreen(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: monoFamily,
        fontSize: 11,
        height: 1.25,
        letterSpacing: 2.4,
        fontWeight: FontWeight.w400,
        color: color ?? PanelColors.of(context).silkscreen,
      );

  /// A key or step label: mono, caps, the brightest ink.
  static TextStyle legend(BuildContext context,
          {double size = 14, Color? color}) =>
      TextStyle(
        fontFamily: monoFamily,
        fontSize: size,
        height: 1.2,
        letterSpacing: size >= 17 ? 1.5 : 1.0,
        fontWeight: FontWeight.w700,
        color: color ?? PanelColors.of(context).legend,
      );

  /// A measured value: mono, bold, tabular by nature.
  static TextStyle value(BuildContext context,
          {double size = 20, Color? color}) =>
      TextStyle(
        fontFamily: monoFamily,
        fontSize: size,
        height: 1.15,
        letterSpacing: 0.5,
        fontWeight: FontWeight.w700,
        color: color ?? PanelColors.of(context).legend,
      );

  /// A sentence in the normal UI font (key descriptions, step subtitles,
  /// notes). Never all caps.
  static TextStyle body(BuildContext context, {Color? color}) {
    final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    return base.copyWith(
      fontSize: 13,
      height: 1.4,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
      color: color ?? PanelColors.of(context).body,
    );
  }
}

/// A printed label on the panel face ("MODE") with a hairline running to
/// the right edge, like a section rule silkscreened on a front panel.
class Silkscreen extends StatelessWidget {
  const Silkscreen(this.text, {super.key, this.hairline = true, this.color});

  /// Shown upper-cased.
  final String text;

  /// Draw the trailing hairline.
  final bool hairline;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final label = Text(
      text.toUpperCase(),
      style: PanelText.silkscreen(context, color: color),
    );
    if (!hairline) return label;
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.8),
            child: label,
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: c.hairline)),
        ],
      ),
    );
  }
}

/// A small boxed tag ("PRO", "NEW") in the display colour.
class PanelTag extends StatelessWidget {
  const PanelTag(this.text, {super.key, this.color});

  final String text;

  /// Defaults to [PanelColors.display].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? PanelColors.of(context).display;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(border: Border.all(color: c, width: 1.2)),
      child: Text(
        text.toUpperCase(),
        style: PanelText.silkscreen(context, color: c).copyWith(
          fontSize: 10,
          letterSpacing: 2,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Text that wraps between words but never inside one: when its longest
/// word is wider than the space, the whole text is scaled down until that
/// word fits ("SURVE / Y" never happens at large text sizes on a phone).
class UnbrokenText extends StatelessWidget {
  const UnbrokenText(this.text,
      {super.key, required this.style, this.maxWidth});

  final String text;
  final TextStyle style;

  /// The width it has, when the caller knows it. Without it the text
  /// measures itself with a [LayoutBuilder], which can't sit under an
  /// [IntrinsicHeight].
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    if (maxWidth != null) return _build(context, maxWidth!);
    return LayoutBuilder(
        builder: (context, box) => _build(context, box.maxWidth));
  }

  Widget _build(BuildContext context, double room) {
    final scaler = MediaQuery.textScalerOf(context);
    var widest = 0.0;
    for (final word in text.split(RegExp(r'\s+'))) {
      final w = (TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout())
          .width;
      if (w > widest) widest = w;
    }
    if (!room.isFinite || widest <= room) return Text(text, style: style);
    final shrink = room / widest;
    return Text(text,
        style: style.copyWith(
          fontSize: (style.fontSize ?? 14) * shrink * 0.98,
          letterSpacing: (style.letterSpacing ?? 0) * shrink,
        ));
  }
}
