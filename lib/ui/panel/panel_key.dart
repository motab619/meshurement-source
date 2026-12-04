// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import 'lamp.dart';
import 'panel_colors.dart';
import 'silkscreen.dart';

/// The press mechanics every kit key shares: a hard shadow line under the
/// key that it travels down onto while pressed, keyboard focus, a 48 px
/// minimum target and button semantics.
class _KeyCap extends StatefulWidget {
  const _KeyCap({
    required this.onPressed,
    required this.face,
    required this.border,
    required this.child,
    required this.semanticLabel,
    this.selected,
    this.dashed = false,
    this.radius = 6,
    this.shadow = true,
  });

  final VoidCallback? onPressed;
  final Color face;
  final Color border;
  final Widget child;
  final String semanticLabel;
  final bool? selected;
  final bool dashed;
  final double radius;
  final bool shadow;

  @override
  State<_KeyCap> createState() => _KeyCapState();
}

class _KeyCapState extends State<_KeyCap> {
  bool _down = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final enabled = widget.onPressed != null;
    const travel = 2.0;
    final drop = widget.shadow && !_down ? travel : 0.0;
    final shape = BorderRadius.circular(widget.radius);
    final focusRing = _focused ? c.accentInk : null;

    Widget cap = AnimatedContainer(
      duration: const Duration(milliseconds: 60),
      constraints: const BoxConstraints(minHeight: 48),
      margin:
          EdgeInsets.only(top: widget.shadow ? travel - drop : 0, bottom: drop),
      decoration: BoxDecoration(
        color: widget.face,
        borderRadius: shape,
        border: widget.dashed
            ? null
            : Border.all(color: focusRing ?? widget.border, width: 2),
        boxShadow: drop > 0
            ? [BoxShadow(color: c.keyShadow, offset: Offset(0, drop))]
            : null,
      ),
      child: widget.dashed
          ? CustomPaint(
              painter: _DashedBorder(focusRing ?? widget.border, widget.radius),
              child: widget.child,
            )
          : widget.child,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: FocusableActionDetector(
          enabled: enabled,
          onShowFocusHighlight: (v) => setState(() => _focused = v),
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) => widget.onPressed?.call()),
          },
          mouseCursor:
              enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled ? (_) => setState(() => _down = true) : null,
            onTapCancel: enabled ? () => setState(() => _down = false) : null,
            onTapUp: enabled ? (_) => setState(() => _down = false) : null,
            onTap: widget.onPressed,
            child: cap,
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder(this.colour, this.radius);
  final Color colour;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.75);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final PathMetric m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.colour != colour || old.radius != radius;
}

/// A hard key: a small legend ("F1"), a title ("SURVEY"), an optional one
/// sentence under it in the normal UI font, and an LED in the corner that
/// lights orange when [selected]. Use a row of them for a choice between
/// modes; the LED, not a checkmark, says which one is on.
class PanelKey extends StatelessWidget {
  const PanelKey({
    super.key,
    required this.title,
    this.legend,
    this.description,
    this.selected = false,
    this.onPressed,
    this.trailing,
  });

  /// Shown upper-cased, mono, bold.
  final String title;

  /// Small key legend above the title ("F1").
  final String? legend;

  /// One plain sentence; carries the meaning, so keep it.
  final String? description;
  final bool selected;

  /// Null = disabled (dimmed, not focusable).
  final VoidCallback? onPressed;

  /// Optional widget under the description (a [PanelTag]).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return _KeyCap(
      onPressed: onPressed,
      selected: selected,
      face: selected ? c.keyFaceSelected : c.keyFace,
      border: selected ? c.accent : c.keyEdge,
      semanticLabel: [title, if (description != null) description!].join('. '),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    (legend ?? '').toUpperCase(),
                    style: PanelText.silkscreen(context,
                            color: selected ? c.accentInk : null)
                        .copyWith(fontSize: 10, letterSpacing: 2),
                  ),
                ),
                KeyLed(on: selected),
              ],
            ),
            const SizedBox(height: 4),
            UnbrokenText(
              title.toUpperCase(),
              style: PanelText.legend(context, size: 18),
              maxWidth: _KeyWidth.of(context) == null
                  ? null
                  : _KeyWidth.of(context)! - _keyInsetX,
            ),
            if (description != null) ...[
              const SizedBox(height: 6),
              Text(description!,
                  style: PanelText.body(context).copyWith(fontSize: 12.5)),
            ],
            if (trailing != null) ...[
              const SizedBox(height: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Horizontal space a [PanelKey] takes around its title: padding 12 + 10
/// and the 2 px frame each side.
const _keyInsetX = 26.0;

/// The width [PanelKeyRow] gives each key, so a title can fit itself
/// without a LayoutBuilder (the row sizes keys with IntrinsicHeight).
class _KeyWidth extends InheritedWidget {
  const _KeyWidth({required this.width, required super.child});
  final double width;

  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_KeyWidth>()?.width;

  @override
  bool updateShouldNotify(_KeyWidth old) => old.width != width;
}

/// A secondary key with a dashed frame: an extra function, a way into a
/// Pro feature, "more". One line: legend, title, optional trailing tag.
class PanelKeySecondary extends StatelessWidget {
  const PanelKeySecondary({
    super.key,
    required this.title,
    this.legend,
    this.tag,
    this.centered = false,
    this.onPressed,
  });

  final String title;
  final String? legend;

  /// Centres the text, for a key that sits under a centred primary key.
  final bool centered;

  /// Trailing tag text ("PRO"), drawn as a [PanelTag].
  final String? tag;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final style = PanelText.legend(context, size: 13, color: c.body)
        .copyWith(fontWeight: FontWeight.w400, letterSpacing: 1.4);
    return _KeyCap(
      onPressed: onPressed,
      face: Colors.transparent,
      border: c.keyEdge,
      dashed: true,
      shadow: false,
      semanticLabel: [title, if (tag != null) tag!].join(', '),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  if (legend != null)
                    TextSpan(
                        text: '${legend!.toUpperCase()}  ',
                        style: style.copyWith(color: c.silkscreen)),
                  TextSpan(text: title.toUpperCase()),
                ]),
                style: style,
                textAlign: centered ? TextAlign.center : TextAlign.start,
              ),
            ),
            if (tag != null) ...[
              const SizedBox(width: 10),
              PanelTag(tag!),
            ],
          ],
        ),
      ),
    );
  }
}

/// The look of a [RecKey].
enum RecKeyKind {
  /// Orange: start recording, the one primary action on a panel.
  rec,

  /// A plain key face: a primary action that isn't recording.
  neutral,

  /// Red: stop / end.
  danger,
}

/// The big primary key at the bottom of a panel ("● REC  START DRIVE").
/// One per screen. [RecKeyKind.rec] shows a record dot, [RecKeyKind.danger]
/// a stop square; [legend] ("REC", "STOP") comes before the label.
class RecKey extends StatelessWidget {
  const RecKey({
    super.key,
    required this.label,
    this.legend,
    this.kind = RecKeyKind.rec,
    this.onPressed,
    this.showSymbol = true,
  });

  final String label;
  final String? legend;
  final RecKeyKind kind;
  final VoidCallback? onPressed;

  /// The record dot / stop square before the text.
  final bool showSymbol;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final (face, rim, ink) = switch (kind) {
      RecKeyKind.rec => (c.accent, c.accentRim, c.onAccent),
      RecKeyKind.neutral => (c.keyFace, c.keyEdge, c.legend),
      RecKeyKind.danger => (
          c.danger,
          c.onDanger.withValues(alpha: 0.5),
          c.onDanger
        ),
    };
    final style = PanelText.legend(context, size: 17, color: ink)
        .copyWith(letterSpacing: 3.5);
    final symbol = switch (kind) {
      RecKeyKind.rec => Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(shape: BoxShape.circle, color: ink)),
      RecKeyKind.danger => Container(width: 12, height: 12, color: ink),
      RecKeyKind.neutral => null,
    };
    return _KeyCap(
      onPressed: onPressed,
      face: face,
      border: rim,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showSymbol && symbol != null) ...[
              symbol,
              const SizedBox(width: 14),
            ],
            Flexible(
              child: Text.rich(
                TextSpan(children: [
                  if (legend != null)
                    TextSpan(text: '${legend!.toUpperCase()}  '),
                  TextSpan(text: label.toUpperCase()),
                ]),
                style: style,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small outlined panel button for an inline fix ("SWITCH TO PUBLIC
/// MESH"): orange frame and text, 48 px tall target.
class PanelButton extends StatelessWidget {
  const PanelButton({
    super.key,
    required this.label,
    this.onPressed,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Frame and text colour; defaults to [PanelColors.accentInk].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final ink = color ?? c.accentInk;
    return _KeyCap(
      onPressed: onPressed,
      face: Colors.transparent,
      border: Colors.transparent,
      shadow: false,
      semanticLabel: label,
      radius: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: ink, width: 1.5),
          ),
          // Centred in the minimum height (a short label sat at the top),
          // as wide as the label.
          child: Align(
            widthFactor: 1,
            child: Text(
              label.toUpperCase(),
              style: PanelText.legend(context, size: 11.5, color: ink)
                  .copyWith(letterSpacing: 1.5),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two or three [PanelKey]s of equal height side by side, stacked one per
/// row when each would be narrower than [minKeyWidth] (scaled with the
/// text size): a 320 px phone at large text gets full-width keys.
class PanelKeyRow extends StatelessWidget {
  const PanelKeyRow({
    super.key,
    required this.keys,
    this.minKeyWidth = 140,
    this.gap = 12,
  });

  final List<Widget> keys;
  final double minKeyWidth;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final minWidth = MediaQuery.textScalerOf(context).scale(minKeyWidth);
    return LayoutBuilder(builder: (context, box) {
      final each = (box.maxWidth - gap * (keys.length - 1)) / keys.length;
      if (each < minWidth) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < keys.length; i++) ...[
              if (i > 0) SizedBox(height: gap * 0.75),
              _KeyWidth(width: box.maxWidth, child: keys[i]),
            ],
          ],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < keys.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(child: _KeyWidth(width: each, child: keys[i])),
            ],
          ],
        ),
      );
    });
  }
}
