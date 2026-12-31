// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

/// Settings-area helpers on top of the front-panel kit (lib/ui/panel/):
/// a scrolling page of panels, a panel section, rows with a mono readout
/// on the right, lamp toggles, a row of small selector keys, a slider row
/// and a procedure step log. The rows are real [ListTile] /
/// [SwitchListTile] / [Slider] widgets underneath, so accessibility,
/// 48 px targets, keys and the tests that read `enabled` keep working.
library;

import 'package:flutter/material.dart';

import '../../layout/window_class.dart';
import '../../panel/panel.dart';

/// A page of panels: the window background, 16 px side gutter on a phone,
/// 20 px between panels (24 on wide), centred column on wide windows.
class PanelPage extends StatelessWidget {
  const PanelPage({
    super.key,
    required this.children,
    this.controller,
    this.bottom,
  });

  final List<Widget> children;
  final ScrollController? controller;

  /// Pinned under the list (a primary key), outside the scroll.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final wide = WindowClass.of(context).isWide;
    final gap = wide ? 24.0 : 20.0;
    final list = ListView(
      controller: controller,
      padding: bottom == null
          ? clearOfSystemBar(context, const EdgeInsets.fromLTRB(16, 16, 16, 32))
          : const EdgeInsets.all(16),
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          children[i],
        ],
      ],
    );
    final body = WideColumn(child: list);
    if (bottom == null) return body;
    return Column(children: [
      Expanded(child: body),
      SafeArea(
        top: false,
        child: WideColumn(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: bottom!,
          ),
        ),
      ),
    ]);
  }
}

/// One silkscreened group: a [PanelSurface] whose header strip names the
/// group (left) and an optional status (right), with rows separated by
/// hairlines.
class PanelSection extends StatelessWidget {
  const PanelSection({
    super.key,
    required this.title,
    required this.children,
    this.right,
    this.footer,
    this.dividers = true,
  });

  final String title;
  final String? right;
  final String? footer;
  final List<Widget> children;

  /// Hairlines between the rows.
  final bool dividers;

  @override
  Widget build(BuildContext context) {
    final list = children;
    return PanelSurface(
      headerLeft: title,
      headerRight: right,
      footer: footer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < list.length; i++) ...[
            if (i > 0 && dividers) const PanelHairline(),
            list[i],
          ],
        ],
      ),
    );
  }
}

/// A hairline between rows, inset by the panel gutter.
class PanelHairline extends StatelessWidget {
  const PanelHairline({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: panelGutter),
        child: Container(height: 1, color: PanelColors.of(context).hairline),
      );
}

/// Content padded to the panel gutter.
class Gutter extends StatelessWidget {
  const Gutter(this.child, {super.key, this.vertical = 0});
  final Widget child;
  final double vertical;

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.symmetric(horizontal: panelGutter, vertical: vertical),
        child: child,
      );
}

/// A mono readout in the display colour ("SNR", "2.8.1", "ON").
class PanelReadout extends StatelessWidget {
  const PanelReadout(this.value,
      {super.key, this.color, this.size = 13, this.align = TextAlign.end});
  final String value;
  final Color? color;
  final double size;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Text(
      value,
      textAlign: align,
      style: PanelText.forNumber(
          PanelText.value(context, size: size, color: color ?? c.display)
              .copyWith(letterSpacing: 0.8),
          value),
    );
  }
}

/// Title style of a panel row: mono, bold, mixed case (the text is shown
/// as given so it reads like a label without shouting a sentence).
TextStyle panelRowTitle(BuildContext context, {Color? color}) =>
    PanelText.legend(context, size: 14, color: color)
        .copyWith(letterSpacing: 0.4);

/// A tappable panel row: optional icon, mono title, a sentence under it,
/// and the current value as a mono readout on the right (then a chevron
/// when it opens a screen). A [ListTile] underneath.
class PanelRow extends StatelessWidget {
  const PanelRow({
    super.key,
    required this.title,
    this.titleWidget,
    this.subtitle,
    this.subtitleWidget,
    this.icon,
    this.leading,
    this.value,
    this.valueColor,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.chevron = true,
    this.danger = false,
  });

  final String title;

  /// Replaces the title text (for a title with a tag).
  final Widget? titleWidget;
  final String? subtitle;
  final Widget? subtitleWidget;
  final IconData? icon;
  final Widget? leading;

  /// Mono readout on the right.
  final String? value;
  final Color? valueColor;

  /// Replaces the readout + chevron.
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;

  /// Show a chevron after the readout (when [onTap] opens something).
  final bool chevron;

  /// Draw the title in the danger colour (erase).
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final titleColor = danger && enabled ? c.danger : null;
    Widget? trail = trailing;
    if (trail == null && (value != null || (chevron && onTap != null))) {
      trail = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: PanelReadout(value!, color: valueColor),
            ),
          if (chevron && onTap != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: c.silkscreen, size: 22),
          ],
        ],
      );
    }
    return ListTile(
      enabled: enabled,
      contentPadding: const EdgeInsets.symmetric(horizontal: panelGutter),
      minVerticalPadding: 10,
      horizontalTitleGap: 12,
      leading: leading ??
          (icon == null
              ? null
              : Icon(icon,
                  size: 22,
                  color: danger && enabled ? c.danger : c.silkscreen)),
      title: titleWidget ??
          Text(title, style: panelRowTitle(context, color: titleColor)),
      subtitle: subtitleWidget ??
          (subtitle == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(subtitle!, style: PanelText.body(context)),
                )),
      trailing: trail,
      onTap: onTap,
    );
  }
}

/// A toggle drawn as a lamp (lit orange when on) beside a real [Switch]
/// ([SwitchListTile] underneath, for VoiceOver and tests).
class PanelSwitchRow extends StatelessWidget {
  const PanelSwitchRow({
    super.key,
    required this.title,
    this.titleWidget,
    this.subtitle,
    this.subtitleColor,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final Widget? titleWidget;
  final String? subtitle;
  final Color? subtitleColor;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: panelGutter),
      secondary: KeyLed(on: value),
      value: value,
      onChanged: onChanged,
      activeThumbColor: c.onAccent,
      activeTrackColor: c.accent,
      inactiveThumbColor: c.silkscreen,
      inactiveTrackColor: c.keyFace,
      trackOutlineColor: WidgetStatePropertyAll(c.keyEdge),
      title: titleWidget ?? Text(title, style: panelRowTitle(context)),
      subtitle: subtitle == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(subtitle!,
                  style: PanelText.body(context, color: subtitleColor)),
            ),
    );
  }
}

/// A control row: mono title with its value as a readout on the right, a
/// sentence, then the control (selector keys, a slider).
class PanelControlRow extends StatelessWidget {
  const PanelControlRow({
    super.key,
    required this.title,
    this.value,
    this.valueColor,
    this.subtitle,
    this.subtitleColor,
    required this.control,
  });

  final String title;
  final String? value;
  final Color? valueColor;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(panelGutter, 12, panelGutter, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(title, style: panelRowTitle(context))),
              if (value != null) ...[
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: PanelReadout(value!, color: valueColor, size: 14),
                ),
              ],
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!,
                style: PanelText.body(context, color: subtitleColor)),
          ],
          const SizedBox(height: 8),
          control,
        ],
      ),
    );
  }
}

/// A slider in the kit's colours (orange track, display-coloured label).
class PanelSlider extends StatelessWidget {
  const PanelSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    this.label,
    required this.onChanged,
  });

  final double value, min, max;
  final int? divisions;
  final String? label;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: c.accent,
        inactiveTrackColor: c.hairline,
        thumbColor: c.accent,
        overlayColor: c.accent.withValues(alpha: 0.15),
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: Colors.transparent,
        valueIndicatorColor: c.lcdBackground,
        valueIndicatorTextStyle:
            PanelText.value(context, size: 13, color: c.lcdText),
        trackHeight: 4,
      ),
      child: Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: label,
        onChanged: onChanged,
      ),
    );
  }
}

/// A row of small hard keys choosing one of [values]; the lit LED marks
/// the chosen one. Wraps on a narrow window.
class PanelSelector<T> extends StatelessWidget {
  const PanelSelector({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      final scaler = MediaQuery.textScalerOf(context);
      final each = (box.maxWidth - gap * (values.length - 1)) / values.length;
      final stack = each < scaler.scale(84);
      final keys = [
        for (final v in values)
          _SelectorKey(
            label: label(v),
            selected: v == selected,
            onPressed: onChanged == null ? null : () => onChanged!(v),
          ),
      ];
      if (stack) {
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final k in keys)
              SizedBox(
                  width: (box.maxWidth - gap) / 2 >= scaler.scale(84)
                      ? (box.maxWidth - gap) / 2
                      : box.maxWidth,
                  child: k),
          ],
        );
      }
      return Row(children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: gap),
          Expanded(child: keys[i]),
        ],
      ]);
    });
  }
}

class _SelectorKey extends StatelessWidget {
  const _SelectorKey({
    required this.label,
    required this.selected,
    required this.onPressed,
  });
  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.keyFaceSelected : c.keyFace,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
          side: BorderSide(color: selected ? c.accent : c.keyEdge, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(5),
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  KeyLed(on: selected),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label.toUpperCase(),
                        maxLines: 1,
                        style: PanelText.legend(context,
                                size: 12.5, color: selected ? c.legend : c.body)
                            .copyWith(letterSpacing: 1.2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small outlined text key in the kit's look, for row actions such as
/// "Forget" (a real [TextButton] underneath so tests and keys still work).
class PanelTextKey extends StatelessWidget {
  const PanelTextKey({
    super.key,
    required this.label,
    required this.onPressed,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final ink = color ?? c.accentInk;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: BorderSide(color: ink, width: 1.5),
        ),
        textStyle: PanelText.legend(context, size: 12, color: ink)
            .copyWith(letterSpacing: 1.2),
      ),
      child: Text(label),
    );
  }
}

/// Gives the Material controls in [child] the panel's look: filled
/// buttons as the orange primary key, outlined buttons as plain hard keys,
/// text buttons in orange ink, all with mono legends and 48 px targets;
/// switches, checkboxes and fields in the kit's colours. The widgets stay
/// what they are (tests find them by type and text).
class PanelControlsTheme extends StatelessWidget {
  const PanelControlsTheme({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = PanelColors.of(context);
    final legend =
        PanelText.legend(context, size: 13.5).copyWith(letterSpacing: 0.8);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(6));
    return Theme(
      data: theme.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: c.accent,
            foregroundColor: c.onAccent,
            disabledBackgroundColor: c.keyFace,
            disabledForegroundColor: c.muted,
            minimumSize: const Size(48, 52),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape:
                shape.copyWith(side: BorderSide(color: c.accentRim, width: 2)),
            textStyle: legend,
            elevation: 0,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            backgroundColor: c.keyFace,
            foregroundColor: c.legend,
            disabledForegroundColor: c.muted,
            minimumSize: const Size(48, 50),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            side: BorderSide(color: c.keyEdge, width: 2),
            shape: shape,
            textStyle: legend,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: c.accentInk,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            shape: shape,
            textStyle: legend.copyWith(fontSize: 12.5),
          ),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected) ? c.onAccent : c.silkscreen),
          trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.accent : c.keyFace),
          trackOutlineColor: WidgetStatePropertyAll(c.keyEdge),
        ),
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.accent : null),
          checkColor: WidgetStatePropertyAll(c.onAccent),
          side: BorderSide(color: c.keyEdge, width: 2),
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(
          color: c.accent,
          linearTrackColor: c.hairline,
        ),
        listTileTheme: theme.listTileTheme.copyWith(
          titleTextStyle: PanelText.legend(context, size: 13.5)
              .copyWith(letterSpacing: 0.3),
          subtitleTextStyle: PanelText.body(context),
          iconColor: c.silkscreen,
        ),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          labelStyle: PanelText.silkscreen(context)
              .copyWith(letterSpacing: 1.2, fontSize: 12),
          floatingLabelStyle: PanelText.silkscreen(context, color: c.accentInk)
              .copyWith(letterSpacing: 1.2, fontSize: 12),
          helperStyle:
              PanelText.body(context, color: c.muted).copyWith(fontSize: 12.5),
        ),
      ),
      child: child,
    );
  }
}

/// A hard key with a legend, a title shown as given (not upper-cased, so
/// it can stay a readable phrase), one sentence and an LED that lights
/// when [selected]. For choices that need their exact wording.
class HardKey extends StatelessWidget {
  const HardKey({
    super.key,
    required this.title,
    this.legend,
    this.description,
    this.selected = false,
    this.onPressed,
  });

  final String title;
  final String? legend;
  final String? description;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: [title, if (description != null) description!].join('. '),
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(color: c.keyShadow, offset: const Offset(0, 2))
            ],
          ),
          child: Material(
            color: selected ? c.keyFaceSelected : c.keyFace,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side:
                  BorderSide(color: selected ? c.accent : c.keyEdge, width: 2),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: onPressed,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 9, 10, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(
                            (legend ?? '').toUpperCase(),
                            style: PanelText.silkscreen(context,
                                    color: selected ? c.accentInk : null)
                                .copyWith(fontSize: 10, letterSpacing: 2),
                          ),
                        ),
                        KeyLed(on: selected),
                      ]),
                      const SizedBox(height: 4),
                      Text(title,
                          style: PanelText.legend(context, size: 15)
                              .copyWith(letterSpacing: 0.4)),
                      if (description != null) ...[
                        const SizedBox(height: 4),
                        Text(description!,
                            style: PanelText.body(context)
                                .copyWith(fontSize: 12.5)),
                      ],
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

/// Two [HardKey]s side by side with equal heights, stacked on a narrow
/// window or at large text.
class HardKeyRow extends StatelessWidget {
  const HardKeyRow({super.key, required this.keys, this.minKeyWidth = 140});
  final List<Widget> keys;
  final double minKeyWidth;

  @override
  Widget build(BuildContext context) {
    final min = MediaQuery.textScalerOf(context).scale(minKeyWidth);
    return LayoutBuilder(builder: (context, box) {
      const gap = 12.0;
      final each = (box.maxWidth - gap * (keys.length - 1)) / keys.length;
      if (each < min) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < keys.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              keys[i],
            ],
          ],
        );
      }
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
    });
  }
}

/// How one line of a [StepLog] stands.
enum StepLogState { done, current, failed }

/// One numbered line of a progress log, manual style: number, the step's
/// own sentence (shown as given), a dotted leader and a status word (OK,
/// a lit NOW, FAIL).
class StepLogRow extends StatelessWidget {
  const StepLogRow({
    super.key,
    required this.number,
    required this.text,
    required this.state,
    this.textKey,
  });

  final int number;
  final String text;
  final StepLogState state;

  /// Key for the sentence's [Text].
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final (word, colour) = switch (state) {
      StepLogState.done => ('OK', c.ok),
      StepLogState.current => ('NOW', c.accentInk),
      StepLogState.failed => ('FAIL', c.danger),
    };
    final mono = PanelText.legend(context, size: 12.5, color: colour)
        .copyWith(letterSpacing: 1.2);
    final textStyle = PanelText.body(context,
        color: state == StepLogState.current ? c.legend : null);
    final status = Row(mainAxisSize: MainAxisSize.min, children: [
      if (state == StepLogState.current) ...[
        KeyLed(on: true, color: c.accent),
        const SizedBox(width: 5),
      ],
      Text(word, style: mono),
    ]);
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            width: 26,
            child: Text('$number',
                style: mono.copyWith(
                    color: c.silkscreen, fontWeight: FontWeight.w400)),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              // On one line the leader runs from the text to the status
              // word; a wrapped sentence just takes the room.
              final w = (TextPainter(
                text: TextSpan(text: text, style: textStyle),
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
                maxLines: 1,
              )..layout())
                  .width;
              final sentence = Text(text, key: textKey, style: textStyle);
              if (w + 90 > box.maxWidth) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: sentence),
                    const SizedBox(width: 8),
                    status,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  sentence,
                  Expanded(
                    child: SizedBox(
                      height: 14,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: CustomPaint(painter: _Dots(c.hairline)),
                      ),
                    ),
                  ),
                  status,
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _Dots extends CustomPainter {
  _Dots(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = colour;
    for (var x = 1.0; x < size.width; x += 4) {
      canvas.drawCircle(Offset(x, size.height - 4), 0.9, p);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.colour != colour;
}

/// A table of what will be written: label left, mono value right, dotted
/// leader between ("CHANNEL ······ MESHTEST").
class ReadoutTable extends StatelessWidget {
  const ReadoutTable({super.key, required this.rows});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final label = PanelText.silkscreen(context)
        .copyWith(fontSize: 11, letterSpacing: 1.8);
    // Every value starts in one column (Andy 2026-11-30): the label column
    // is as wide as the longest label plus a short run of dots, at most
    // half the width.
    final scaler = MediaQuery.textScalerOf(context);
    final widths = [
      for (final (l, _) in rows)
        (TextPainter(
          text: TextSpan(text: l.toUpperCase(), style: label),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout())
            .width
            .ceilToDouble()
    ];
    final widest = widths.fold(0.0, (a, b) => a > b ? a : b);
    return LayoutBuilder(builder: (context, box) {
      final labelColumn = (widest + 36).clamp(0.0, box.maxWidth * 0.5);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Semantics(
                label: rows[i].$1,
                value: rows[i].$2,
                excludeSemantics: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: labelColumn,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          SizedBox(
                            width: widths[i].clamp(0.0, labelColumn),
                            child: Text(rows[i].$1.toUpperCase(),
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: label),
                          ),
                          Expanded(
                            child: SizedBox(
                              height: 14,
                              child: Padding(
                                padding:
                                    const EdgeInsets.only(left: 6, right: 8),
                                child: CustomPaint(painter: _Dots(c.hairline)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                        child: PanelReadout(rows[i].$2,
                            size: 13, align: TextAlign.start)),
                  ],
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// The kit's [PanelNote] look, with a key on its sentence's [Text] (tests
/// and callers that read the text by key) and an optional colour override.
class KeyedNote extends StatelessWidget {
  const KeyedNote({
    super.key,
    required this.text,
    this.textKey,
    this.kind = PanelNoteKind.note,
    this.title,
  });

  final String text;
  final Key? textKey;
  final PanelNoteKind kind;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final colour = kind == PanelNoteKind.warning ? c.danger : c.accentInk;
    final caption = title ??
        switch (kind) {
          PanelNoteKind.note => 'NOTE',
          PanelNoteKind.caution => 'CAUTION',
          PanelNoteKind.warning => 'WARNING',
        };
    final boxed = kind != PanelNoteKind.note;
    return MergeSemantics(
      child: Container(
        decoration: BoxDecoration(
          color: boxed ? colour.withValues(alpha: 0.07) : null,
          border: Border(
            left: BorderSide(color: colour, width: 3),
            top: boxed ? BorderSide(color: colour) : BorderSide.none,
            right: boxed ? BorderSide(color: colour) : BorderSide.none,
            bottom: boxed ? BorderSide(color: colour) : BorderSide.none,
          ),
        ),
        padding: EdgeInsets.fromLTRB(11, boxed ? 8 : 2, 10, boxed ? 9 : 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              caption.toUpperCase(),
              style: PanelText.silkscreen(context, color: colour).copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2),
            ),
            const SizedBox(height: 3),
            Text(text, key: textKey, style: PanelText.body(context)),
          ],
        ),
      ),
    );
  }
}

/// [ReadoutTile]s (or any cells) in equal columns: two on a phone, more
/// where there is room (each at least [minCell] wide, scaled with text).
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.minCell = 140});
  final List<Widget> children;
  final double minCell;

  @override
  Widget build(BuildContext context) {
    const gap = 10.0;
    final min = MediaQuery.textScalerOf(context).scale(minCell);
    return LayoutBuilder(builder: (context, box) {
      final cols = ((box.maxWidth + gap) / (min + gap)).floor().clamp(1, 4);
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final c in children) SizedBox(width: w, child: c)],
      );
    });
  }
}
