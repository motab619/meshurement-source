// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import 'panel_colors.dart';
import 'silkscreen.dart';

/// Marks the subtree of an [LcdReadout], so a [Lamp] or text inside it
/// draws as part of the display instead of the panel face.
class LcdScope extends InheritedWidget {
  const LcdScope({super.key, required super.child});

  static bool inLcd(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LcdScope>() != null;

  @override
  bool updateShouldNotify(LcdScope oldWidget) => false;
}

/// A status LED with its label ("BLE", "GPS", "REC").
///
/// On the panel face it is a round LED (lit: [PanelColors.lampOn] with a
/// soft glow; dark: [PanelColors.lampOff]) followed by a silkscreen
/// label. Inside an [LcdReadout] it is a display dot after the label,
/// lit or unlit in the LCD's colours.
class Lamp extends StatelessWidget {
  const Lamp({
    super.key,
    required this.label,
    required this.on,
    this.color,
    this.semanticValue,
  });

  final String label;
  final bool on;

  /// Lit colour override (e.g. [PanelColors.ok] or [PanelColors.danger]).
  final Color? color;

  /// Read by VoiceOver instead of "on"/"off" ("connected", "no fix").
  final String? semanticValue;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final lcd = LcdScope.inLcd(context);
    final Widget dot;
    final Widget text;
    if (lcd) {
      final lit = color ?? c.lcdText;
      dot = _Dot(
        size: 9,
        fill: on ? lit : c.lcdSegmentOff,
        rim: on ? lit : c.lcdSegmentOff,
        glow: null,
      );
      text = Text(label.toUpperCase(),
          style: PanelText.silkscreen(context, color: c.lcdTextDim)
              .copyWith(fontSize: 12, letterSpacing: 1.5));
    } else {
      final lit = color ?? c.lampOn;
      dot = _Dot(
        size: 10,
        fill: on ? lit : c.lampOff,
        rim: on ? (color == null ? c.lampOnRim : lit) : c.screwSlot,
        glow: on ? lit : null,
      );
      text = Text(label.toUpperCase(),
          style: PanelText.silkscreen(context, color: on ? c.legend : null)
              .copyWith(fontSize: 10, letterSpacing: 1.8));
    }
    return Semantics(
      label: label,
      value: semanticValue ?? (on ? 'on' : 'off'),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: lcd
            ? [Flexible(child: text), const SizedBox(width: 6), dot]
            : [dot, const SizedBox(width: 7), Flexible(child: text)],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(
      {required this.size,
      required this.fill,
      required this.rim,
      required this.glow});
  final double size;
  final Color fill, rim;
  final Color? glow;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: fill,
          border: Border.all(color: rim, width: 1),
          boxShadow: glow == null
              ? null
              : [
                  BoxShadow(
                      color: glow!.withValues(alpha: 0.55),
                      blurRadius: 6,
                      spreadRadius: 0.5),
                ],
        ),
      );
}

/// The LED of a [PanelKey]: a small lamp with no label.
class KeyLed extends StatelessWidget {
  const KeyLed({super.key, required this.on, this.color});
  final bool on;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final lit = color ?? c.lampOn;
    return ExcludeSemantics(
      child: _Dot(
        size: 10,
        fill: on ? lit : c.lampOff,
        rim: on ? c.lampOnRim : c.screwSlot,
        glow: on ? lit : null,
      ),
    );
  }
}
