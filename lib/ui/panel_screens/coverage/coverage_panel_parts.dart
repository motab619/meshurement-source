// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

/// Small front-panel parts the Coverage screens need and the kit doesn't
/// have (yet): a compact LED key for layer and view switches, a key group
/// under a silkscreen label, a results sheet face, a framed panel row, a
/// grid of readout tiles and a manual-style "label ····· value" row.
library;

import 'package:flutter/material.dart';

import '../../panel/panel.dart';

/// A compact hard key with an LED: one short mono caps label, lit orange
/// LED and frame when [selected]. For switches between layers and views
/// (SIGNAL / PINGS, MARGIN / PATH), where a [PanelKey] with a sentence
/// would be too big. 48 px tall target.
class LedKey extends StatelessWidget {
  const LedKey({
    super.key,
    required this.label,
    this.sublabel,
    this.selected = false,
    this.onPressed,
    this.semanticLabel,
    this.caps = true,
  });

  /// Shown upper-cased unless [caps] is false (a name with its own case,
  /// such as a file format).
  final String label;
  final bool caps;

  /// Optional small second line in the normal case ("Base → you").
  final String? sublabel;
  final bool selected;
  final VoidCallback? onPressed;

  /// Read by VoiceOver; defaults to the label and sublabel.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final enabled = onPressed != null;
    final face = selected ? c.keyFaceSelected : c.keyFace;
    final edge = selected ? c.accent : c.keyEdge;
    final labelStyle = PanelText.legend(context,
        size: 13, color: enabled ? c.legend : c.muted);
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label:
          semanticLabel ?? [label, if (sublabel != null) sublabel!].join(', '),
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          margin: const EdgeInsets.only(bottom: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(color: c.keyShadow, offset: const Offset(0, 2)),
            ],
          ),
          child: Material(
            color: face,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: BorderSide(color: edge, width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      KeyLed(on: selected),
                      const SizedBox(width: 9),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(caps ? label.toUpperCase() : label,
                                style: caps
                                    ? labelStyle
                                    : labelStyle.copyWith(letterSpacing: 0.2),
                                softWrap: true),
                            if (sublabel != null)
                              Text(sublabel!,
                                  style: PanelText.body(context, color: c.muted)
                                      .copyWith(fontSize: 11.5, height: 1.2)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A silkscreen label and a row of [LedKey]s that wraps on narrow screens.
/// [expand] makes the keys share the width equally when they fit.
class LedKeyGroup extends StatelessWidget {
  const LedKeyGroup({
    super.key,
    this.label,
    required this.keys,
    this.expand = false,
    this.minKeyWidth = 120,
  });

  final String? label;
  final List<Widget> keys;
  final bool expand;
  final double minKeyWidth;

  @override
  Widget build(BuildContext context) {
    final row = LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      final minW = MediaQuery.textScalerOf(context).scale(minKeyWidth);
      final each = (box.maxWidth - gap * (keys.length - 1)) / keys.length;
      if (expand && each >= minW) {
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < keys.length; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(child: keys[i]),
              ],
            ],
          ),
        );
      }
      return Wrap(spacing: gap, runSpacing: gap, children: keys);
    });
    if (label == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Silkscreen(label!),
        const SizedBox(height: 8),
        row,
      ],
    );
  }
}

/// The face of a results sheet over a map: the panel colour, a frame on
/// top and a grip. [child] is usually a ListView.
class PanelSheetFace extends StatelessWidget {
  const PanelSheetFace({super.key, required this.child, this.docked = false});

  final Widget child;

  /// Docked beside the map (iPad): a frame on the left instead of a top
  /// edge with rounded corners.
  final bool docked;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.face,
        borderRadius: docked
            ? null
            : const BorderRadius.vertical(top: Radius.circular(12)),
        border: docked
            ? Border(left: BorderSide(color: c.edge, width: 2))
            : Border(top: BorderSide(color: c.edge, width: 2)),
      ),
      child: child,
    );
  }
}

/// The grip at the top of a draggable [PanelSheetFace]: three short
/// silkscreen bars, like the grip moulded into a radio's slide cover.
class PanelSheetGrip extends StatelessWidget {
  const PanelSheetGrip({super.key});

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 2; i++)
              Container(
                width: 36,
                height: 2,
                margin: const EdgeInsets.only(top: 3),
                color: c.hairline,
              ),
          ],
        ),
      ),
    );
  }
}

/// A framed row on the panel face (a session, a map): a slightly raised
/// key-face patch with a hairline frame. Not a [PanelSurface] (those
/// don't nest) and not a Material card.
class PanelRowFrame extends StatelessWidget {
  const PanelRowFrame({
    super.key,
    required this.child,
    this.onTap,
    this.highlight = false,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 8, 12),
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Orange frame (a picked row).
  final bool highlight;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Material(
      color: c.keyFace,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(
            color: highlight ? c.accent : c.hairline,
            width: highlight ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// [ReadoutTile]s in equal columns: 3 on a phone, 2 when narrow or at
/// large text, up to [maxColumns] when wide.
class ReadoutGrid extends StatelessWidget {
  const ReadoutGrid({
    super.key,
    required this.tiles,
    this.maxColumns = 4,
    this.minTileWidth = 96,
  });

  final List<Widget> tiles;
  final int maxColumns;
  final double minTileWidth;

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      final minW = MediaQuery.textScalerOf(context).scale(minTileWidth);
      var cols = ((box.maxWidth + gap) / (minW + gap)).floor();
      cols = cols.clamp(1, maxColumns).clamp(1, tiles.length);
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    });
  }
}

/// One line of a manual-style table: a label, leader dots and a value in
/// mono; [accent] draws the value in the accent ink (a value that
/// differs from the other side). [values] with two entries draws an A/B
/// pair (two right-aligned columns).
class LeaderRow extends StatelessWidget {
  const LeaderRow({
    super.key,
    required this.label,
    required this.values,
    this.accent = const [],
    this.valueFlex = 3,
  });

  final String label;
  final List<String> values;

  /// Per value: draw it in the accent ink.
  final List<bool> accent;
  final int valueFlex;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final labelStyle = PanelText.body(context).copyWith(fontSize: 13.5);
    TextStyle valueStyle(int i) => PanelText.forNumber(
        PanelText.value(context,
            size: values.length == 1 ? 14.5 : 13,
            color: i < accent.length && accent[i] ? c.accentInk : c.legend),
        values[i]);
    if (values.length == 1) {
      // Label left, value right (up to 55 % of the row), leader dots in
      // between on the last line.
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                fit: FlexFit.tight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(child: Text(label, style: labelStyle)),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: SizedBox(
                          height: 12,
                          width: double.infinity,
                          child: CustomPaint(
                              painter: LeaderDotsPainter(c.hairline)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * 0.55),
                child: Text(values.first,
                    textAlign: TextAlign.end, style: valueStyle(0)),
              ),
            ],
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline, width: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 4, child: Text(label, style: labelStyle)),
          for (var i = 0; i < values.length; i++)
            Expanded(
              flex: valueFlex,
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(values[i],
                    textAlign: TextAlign.end, style: valueStyle(i)),
              ),
            ),
        ],
      ),
    );
  }
}

/// The dotted leader of a [LeaderRow].
class LeaderDotsPainter extends CustomPainter {
  LeaderDotsPainter(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = colour;
    final y = size.height - 3;
    for (var x = 1.0; x < size.width - 1; x += 5) {
      canvas.drawCircle(Offset(x, y), 0.9, p);
    }
  }

  @override
  bool shouldRepaint(LeaderDotsPainter old) => old.colour != colour;
}

/// A heading inside a sheet: silkscreen label, optional trailing widget.
class PanelSectionHeading extends StatelessWidget {
  const PanelSectionHeading(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    if (trailing == null) return Silkscreen(text);
    return Row(
      children: [
        Expanded(child: Silkscreen(text)),
        const SizedBox(width: 8),
        trailing!,
      ],
    );
  }
}

/// A panel-styled bottom sheet body: a header strip (silkscreen left and
/// right) on the panel face, then [children] in the gutter.
class PanelSheetBody extends StatelessWidget {
  const PanelSheetBody({
    super.key,
    required this.title,
    this.right,
    required this.children,
  });

  final String title;
  final String? right;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(panelGutter, 0, panelGutter, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(title.toUpperCase(),
                    style: PanelText.legend(context, size: 15)),
                if (right != null)
                  Text(right!.toUpperCase(),
                      style: PanelText.silkscreen(context)),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
