// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

/// Small front-panel parts for the Survey map screens that the kit
/// (`lib/ui/panel/`) doesn't have: a key that floats on a map, a mini
/// signal meter for a list row, an on/off switch key, a row of choice
/// keys, a readout row and the panel's list row.
library;

import 'package:flutter/material.dart';

import '../../../utils/link_margin.dart';
import '../../panel/panel.dart';

/// A small panel key floating over a map (legend, chips, the zoom key):
/// the panel face, its frame, a hard shadow, at least 48 px tall when
/// tappable. [child] is its content (use [MapKeyLabel] for text).
class MapKey extends StatelessWidget {
  const MapKey({
    super.key,
    required this.child,
    this.onTap,
    this.tooltip,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    this.minSize = 48,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? tooltip;
  final EdgeInsets padding;

  /// Minimum width and height (a tap target).
  final double minSize;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    Widget body = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minSize, minWidth: minSize),
      child: Padding(
        padding: padding,
        child: Center(widthFactor: 1, heightFactor: 1, child: child),
      ),
    );
    if (onTap != null) {
      body = InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: body,
      );
    }
    body = Material(
      color: Colors.transparent,
      child: DecoratedBox(
        decoration: mapKeyDecoration(c),
        child: body,
      ),
    );
    if (tooltip != null) body = Tooltip(message: tooltip!, child: body);
    return body;
  }
}

/// The frame of a [MapKey] (also for a panel that floats on a map).
BoxDecoration mapKeyDecoration(PanelColors c) => BoxDecoration(
      color: c.face.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: c.keyEdge, width: 1.5),
      boxShadow: [
        BoxShadow(color: c.keyShadow, offset: const Offset(0, 2)),
      ],
    );

/// Mono caps label of a [MapKey].
class MapKeyLabel extends StatelessWidget {
  const MapKeyLabel(this.text, {super.key, this.color, this.size = 12});
  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: PanelText.legend(context, size: size, color: color)
            .copyWith(letterSpacing: 1.2),
      );
}

/// A small signal meter for a list row: a little LCD window with a
/// margin S-meter (no scale) and the reading beside it ("+13.0 dB").
/// [marginDb] colours the segments; [reading] is the text shown.
class MiniMeter extends StatelessWidget {
  const MiniMeter({
    super.key,
    required this.marginDb,
    required this.reading,
    this.width = 92,
  });

  final double? marginDb;
  final String reading;
  final double width;

  /// The margin of an SNR reading with no preset known (the map's rule).
  static double? marginOfSnr(double? snr) =>
      snr == null ? null : MarginScale.fallback.marginDb(snr: snr);

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: width,
          padding: const EdgeInsets.fromLTRB(5, 5, 5, 1),
          decoration: BoxDecoration(
            color: c.lcdBackground,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: c.lcdEdge, width: 1.5),
          ),
          child: LcdScope(
            child: SMeter.margin(
                marginDb: marginDb, segments: 10, scale: const []),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(reading,
              maxLines: 1,
              style: PanelText.forNumber(
                  PanelText.value(context, size: 15, color: c.legend),
                  reading)),
        ),
      ],
    );
  }
}

/// An on/off switch as a key with an LED: a mono caps [title], an
/// optional sentence under it and the key on the right. The whole row is
/// the tap target. Null [onChanged] = disabled.
class PanelSwitchRow extends StatelessWidget {
  const PanelSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final enabled = onChanged != null;
    return Semantics(
      toggled: value,
      enabled: enabled,
      button: true,
      label: [title, if (subtitle != null) subtitle!].join('. '),
      excludeSemantics: true,
      child: InkWell(
        onTap: enabled ? () => onChanged!(!value) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      UnbrokenText(title.toUpperCase(),
                          style: PanelText.legend(context,
                              size: 14, color: enabled ? c.legend : c.muted)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(subtitle!,
                            style: PanelText.body(context,
                                color: enabled ? c.body : c.muted)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _SwitchKey(on: value && enabled, enabled: enabled),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchKey extends StatelessWidget {
  const _SwitchKey({required this.on, required this.enabled});
  final bool on, enabled;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Container(
        width: 62,
        height: 34,
        decoration: BoxDecoration(
          color: on ? c.keyFaceSelected : c.keyFace,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: on ? c.accent : c.keyEdge, width: 1.5),
          boxShadow: [
            BoxShadow(color: c.keyShadow, offset: const Offset(0, 2))
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            KeyLed(on: on),
            const Spacer(),
            Text(on ? 'ON' : 'OFF',
                style: PanelText.legend(context,
                    size: 11, color: on ? c.accentInk : c.silkscreen)),
          ],
        ),
      ),
    );
  }
}

/// A row of small choice keys with LEDs (format, style): the lit key is
/// the one chosen. Wraps onto more lines when narrow.
class PanelChoiceKeys<T> extends StatelessWidget {
  const PanelChoiceKeys({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.keyOf,
    this.tagOf,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;
  final Key? Function(T)? keyOf;

  /// A small tag after the label ("PRO"), or null.
  final String? Function(T)? tagOf;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          Semantics(
            key: keyOf?.call(v),
            selected: v == selected,
            button: true,
            label: [label(v), if (tagOf?.call(v) case final t?) t].join(', '),
            excludeSemantics: true,
            child: InkWell(
              onTap: () => onSelected(v),
              borderRadius: BorderRadius.circular(5),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: v == selected ? c.keyFaceSelected : c.keyFace,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                      color: v == selected ? c.accent : c.keyEdge, width: 1.5),
                  boxShadow: [
                    BoxShadow(color: c.keyShadow, offset: const Offset(0, 2))
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    KeyLed(on: v == selected),
                    const SizedBox(width: 8),
                    Text(label(v).toUpperCase(),
                        style: PanelText.legend(context, size: 13)),
                    if (tagOf?.call(v) case final t?) ...[
                      const SizedBox(width: 6),
                      PanelTag(t),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A label / value line on the panel face: silkscreen label in a fixed
/// column, the value in the normal font (it may be a sentence), an
/// optional trailing icon. Tappable when [onTap] is set.
class ReadoutRow extends StatelessWidget {
  const ReadoutRow({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.trailing,
    this.labelWidth = 92,
    this.mono = false,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
  final Widget? trailing;
  final double labelWidth;

  /// The value as a mono readout instead of a sentence.
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final labelText = Text(label.toUpperCase(),
        style: PanelText.silkscreen(context)
            .copyWith(fontSize: 10.5, letterSpacing: 1.6));
    final valueText = Text(value,
        style: mono
            ? PanelText.value(context, size: 15)
            : PanelText.body(context, color: c.legend)
                .copyWith(fontSize: 15, height: 1.3));
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: onTap == null ? 0 : 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: LayoutBuilder(builder: (context, box) {
          // Narrow (or large text): the label above the value.
          final scaled = MediaQuery.textScalerOf(context).scale(labelWidth);
          final stacked = box.maxWidth < scaled * 2.6;
          final value = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: valueText),
              if (trailing != null) ...[const SizedBox(width: 6), trailing!],
            ],
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [labelText, const SizedBox(height: 2), value],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(width: scaled, child: labelText),
              const SizedBox(width: 8),
              Expanded(child: value),
            ],
          );
        }),
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}

/// A hairline between rows of a panel list.
class PanelRule extends StatelessWidget {
  const PanelRule({super.key});

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: PanelColors.of(context).hairline);
}

/// Tiles in a grid: [columns] per row (2 below 330 px, else 3 unless
/// fewer are given), equal widths, 8 px apart.
class ReadoutGrid extends StatelessWidget {
  const ReadoutGrid({super.key, required this.tiles, this.maxColumns = 3});

  final List<Widget> tiles;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      final scale = MediaQuery.textScalerOf(context).scale(1);
      var cols = box.maxWidth / scale < 330 ? 2 : maxColumns;
      if (cols > tiles.length) cols = tiles.length;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    });
  }
}
