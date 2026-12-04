// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

/// Front-panel parts for the chrome that floats over the Live map: a strip
/// of panel face, a small LCD window, small hard keys and a CAUTION /
/// WARNING card with its actions. Built from the kit's colours and text
/// styles (lib/ui/panel/); the kit's own parts assume a full panel around
/// them, these are sized for a map overlay.
library;

import 'package:flutter/material.dart';

import '../../panel/panel.dart';

/// A small floating strip of panel face over the map: the face gradient,
/// a thin frame and a soft drop shadow so it reads against bright tiles.
class LiveStrip extends StatelessWidget {
  const LiveStrip({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    this.frame,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Frame colour override (orange for an action, red for a warning).
  final Color? frame;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: frame ?? c.edge, width: 1.5),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.faceTop, c.face],
        ),
        boxShadow: const [
          BoxShadow(
              color: Color(0x59000000), blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// A small LCD window: the kit's display colours and bezel, with any
/// content inside (marked as LCD, so a [Lamp] in it draws as a display
/// dot). Use [lcdLabelStyle] and [lcdValueStyle] for its text.
class LiveLcd extends StatelessWidget {
  const LiveLcd({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(10, 7, 10, 8),
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Drop shadow under the window (on when it floats over the map).
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return LcdScope(
      child: Container(
        decoration: BoxDecoration(
          color: c.lcdEdge,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: c.edge, width: 1),
          boxShadow: shadow
              ? const [
                  BoxShadow(
                      color: Color(0x59000000),
                      blurRadius: 8,
                      offset: Offset(0, 2)),
                ]
              : null,
        ),
        padding: const EdgeInsets.all(2),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(c.lcdBackground, c.lcdEdge, 0.45)!,
                c.lcdBackground,
              ],
              stops: const [0, 0.2],
            ),
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

/// A dim label inside an LCD ("SNR", "LAST").
TextStyle lcdLabelStyle(BuildContext context, {double size = 11}) =>
    PanelText.silkscreen(context, color: PanelColors.of(context).lcdTextDim)
        .copyWith(fontSize: size, letterSpacing: 1.2, height: 1.3);

/// A value inside an LCD.
TextStyle lcdValueStyle(BuildContext context,
        {double size = 13, Color? color}) =>
    PanelText.value(context,
            size: size, color: color ?? PanelColors.of(context).lcdText)
        .copyWith(letterSpacing: 0.6, height: 1.25);

/// A lamp dot with no label, in the LCD's colours (or [color] when lit).
class LcdDot extends StatelessWidget {
  const LcdDot({super.key, required this.on, this.color, this.size = 9});

  final bool on;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final lit = color ?? c.lcdText;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? lit : c.lcdSegmentOff,
          boxShadow: on && color != null
              ? [BoxShadow(color: lit.withValues(alpha: 0.6), blurRadius: 4)]
              : null,
        ),
      ),
    );
  }
}

/// A small hard key over the map (locate, compass, close): a 48 px key
/// cap with a hard shadow line under it that it travels onto when
/// pressed, an optional LED in the top corner and a tooltip.
class LiveHardKey extends StatefulWidget {
  const LiveHardKey({
    super.key,
    required this.child,
    required this.semanticLabel,
    this.onPressed,
    this.tooltip,
    this.led,
    this.ledColor,
    this.selected = false,
    this.toggled,
    this.frame,
    this.face,
    this.minSize = 48,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final String? tooltip;

  /// The key's LED: null = no LED, false = dark, true = lit.
  final bool? led;
  final Color? ledColor;

  /// Lit face (orange frame), as a selected panel key.
  final bool selected;

  /// Reported to VoiceOver as a toggle when not null.
  final bool? toggled;

  /// Frame colour override.
  final Color? frame;

  /// Key face override (the orange of a primary key).
  final Color? face;
  final double minSize;
  final EdgeInsetsGeometry padding;

  @override
  State<LiveHardKey> createState() => _LiveHardKeyState();
}

class _LiveHardKeyState extends State<LiveHardKey> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final enabled = widget.onPressed != null;
    const travel = 2.0;
    final drop = _down ? 0.0 : travel;
    Widget cap = AnimatedContainer(
      duration: const Duration(milliseconds: 60),
      constraints: BoxConstraints(
          minWidth: widget.minSize, minHeight: widget.minSize - travel),
      margin: EdgeInsets.only(top: travel - drop, bottom: drop),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: widget.face ?? (widget.selected ? c.keyFaceSelected : c.keyFace),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
            color: widget.frame ?? (widget.selected ? c.accent : c.keyEdge),
            width: 2),
        boxShadow: [
          if (drop > 0) BoxShadow(color: c.keyShadow, offset: Offset(0, drop)),
          const BoxShadow(
              color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          IconTheme.merge(
            data: IconThemeData(color: c.legend, size: 22),
            child: DefaultTextStyle.merge(
              style: PanelText.legend(context, size: 13),
              child: widget.child,
            ),
          ),
          if (widget.led != null)
            Positioned(
              top: 4,
              right: 4,
              child: _Led(on: widget.led!, color: widget.ledColor),
            ),
        ],
      ),
    );
    if (widget.tooltip != null) {
      cap = Tooltip(message: widget.tooltip!, child: cap);
    }
    return Semantics(
      button: true,
      enabled: enabled,
      toggled: widget.toggled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: enabled ? () => setState(() => _down = false) : null,
          onTapUp: enabled ? (_) => setState(() => _down = false) : null,
          onTap: widget.onPressed,
          child: cap,
        ),
      ),
    );
  }
}

class _Led extends StatelessWidget {
  const _Led({required this.on, this.color});
  final bool on;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final lit = color ?? c.lampOn;
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? lit : c.lampOff,
        border: Border.all(color: on ? c.lampOnRim : c.screwSlot, width: 0.8),
        boxShadow: on
            ? [BoxShadow(color: lit.withValues(alpha: 0.6), blurRadius: 4)]
            : null,
      ),
    );
  }
}

/// A manual-style CAUTION / WARNING card floating over the map: the kit's
/// [PanelNote] on a strip of panel face, with its actions under it and an
/// optional close key. [onTap] makes the whole card a button too.
class LiveNoteCard extends StatelessWidget {
  const LiveNoteCard({
    super.key,
    required this.text,
    this.kind = PanelNoteKind.caution,
    this.title,
    this.actions = const [],
    this.onClose,
    this.closeKey,
    this.closeTooltip = 'Close',
    this.onTap,
    this.liveRegion = false,
  });

  final String text;
  final PanelNoteKind kind;

  /// Caption ("CAUTION · OLD KEY"); defaults to the kind's word.
  final String? title;

  /// Usually [PanelButton]s.
  final List<Widget> actions;
  final VoidCallback? onClose;
  final Key? closeKey;
  final String closeTooltip;
  final VoidCallback? onTap;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    Widget note = PanelNote(text: text, kind: kind, title: title);
    if (liveRegion) note = Semantics(liveRegion: true, child: note);
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: note),
            if (onClose != null) ...[
              const SizedBox(width: 6),
              LiveHardKey(
                key: closeKey,
                semanticLabel: closeTooltip,
                tooltip: closeTooltip,
                onPressed: onClose,
                child: Icon(Icons.close, size: 18, color: c.body),
              ),
            ],
          ],
        ),
        if (actions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: actions,
            ),
          ),
      ],
    );
    final strip = LiveStrip(
      padding: const EdgeInsets.all(6),
      frame: kind == PanelNoteKind.warning ? c.danger : c.edge,
      child: body,
    );
    if (onTap == null) return strip;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: strip,
      ),
    );
  }
}
