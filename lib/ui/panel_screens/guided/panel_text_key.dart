// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../panel/panel.dart';

/// A hard key like the kit's [RecKey], but its label keeps the case it is
/// given. For keys whose exact wording matters outside the app: the
/// paywall's purchase key ("Try free for 1 month", App Review) and the
/// welcome flow's Next / Done. The kit's keys always upper-case.
///
/// [primary] = the orange face (the one action of the screen); otherwise
/// a plain key face.
class PanelTextKey extends StatefulWidget {
  const PanelTextKey({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = true,
    this.child,
    this.minHeight = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;

  /// Shown instead of the label (a spinner while a purchase runs); the
  /// label is still what VoiceOver reads.
  final Widget? child;
  final double minHeight;

  @override
  State<PanelTextKey> createState() => _PanelTextKeyState();
}

class _PanelTextKeyState extends State<PanelTextKey> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final enabled = widget.onPressed != null;
    final face = widget.primary ? c.accent : c.keyFace;
    final rim = widget.primary ? c.accentRim : c.keyEdge;
    final ink = widget.primary ? c.onAccent : c.legend;
    const travel = 2.0;
    final drop = _down ? 0.0 : travel;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: enabled ? () => setState(() => _down = false) : null,
          onTapUp: enabled ? (_) => setState(() => _down = false) : null,
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 60),
            constraints: BoxConstraints(minHeight: widget.minHeight),
            margin: EdgeInsets.only(top: travel - drop, bottom: drop),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: face,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: rim, width: 2),
              boxShadow: drop > 0
                  ? [BoxShadow(color: c.keyShadow, offset: Offset(0, drop))]
                  : null,
            ),
            child: widget.child ??
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: PanelText.legend(context, size: 16, color: ink)
                      .copyWith(letterSpacing: 0.8),
                ),
          ),
        ),
      ),
    );
  }
}
