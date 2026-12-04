// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'panel_colors.dart';
import 'silkscreen.dart';

/// Inner gutter of a panel: kit widgets inside a [PanelSurface] line up
/// on this inset (the screws sit in the corners outside it).
const panelGutter = 22.0;

/// A framed instrument panel: the face, a 2 px frame, optional corner
/// screws, an optional header strip (silkscreen label left and right)
/// and an optional silkscreen footer line.
///
/// [child] gets no padding of its own: wrap content in
/// `EdgeInsets.symmetric(horizontal: panelGutter)` (keys, LCD) or use the
/// kit widgets that already carry it.
class PanelSurface extends StatelessWidget {
  const PanelSurface({
    super.key,
    required this.child,
    this.headerLeft,
    this.headerRight,
    this.footer,
    this.footerCentered = false,
    this.screws = true,
  });

  final Widget child;

  /// Header strip labels, shown upper-cased in silkscreen.
  final String? headerLeft, headerRight;

  /// One short silkscreen line under the content ("SELECT A MODE…").
  final String? footer;
  final bool footerCentered;

  /// Draw the four corner screws.
  final bool screws;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final hasHeader = headerLeft != null || headerRight != null;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasHeader)
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 16, 30, 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 4,
              children: [
                if (headerLeft != null)
                  Text(headerLeft!.toUpperCase(),
                      style: PanelText.silkscreen(context)),
                if (headerRight != null)
                  Text(headerRight!.toUpperCase(),
                      style: PanelText.silkscreen(context)),
              ],
            ),
          )
        else
          const SizedBox(height: 22),
        child,
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 14, 26, 22),
            child: Text(
              footer!.toUpperCase(),
              textAlign: footerCentered ? TextAlign.center : TextAlign.start,
              style: PanelText.silkscreen(context, color: c.muted)
                  .copyWith(fontSize: 10, letterSpacing: 1.6),
            ),
          )
        else
          const SizedBox(height: 24),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.edge, width: 2),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.faceTop, c.face],
          stops: const [0, 0.35],
        ),
      ),
      child: Stack(
        children: [
          content,
          if (screws) ...[
            const Positioned(left: 7, top: 7, child: PanelScrew(angle: 35)),
            const Positioned(right: 7, top: 7, child: PanelScrew(angle: -20)),
            const Positioned(left: 7, bottom: 7, child: PanelScrew(angle: 70)),
            const Positioned(right: 7, bottom: 7, child: PanelScrew(angle: 10)),
          ],
        ],
      ),
    );
  }
}

/// A slotted screw head, drawn at a fixed angle (screws on a real panel
/// never all line up).
class PanelScrew extends StatelessWidget {
  const PanelScrew({super.key, this.angle = 35, this.size = 12});

  /// Slot angle in degrees.
  final double angle;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _ScrewPainter(c.screw, c.screwSlot, angle),
      ),
    );
  }
}

class _ScrewPainter extends CustomPainter {
  _ScrewPainter(this.head, this.slot, this.angle);
  final Color head, slot;
  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final centre = size.center(Offset.zero);
    canvas.drawCircle(centre, r - 0.75, Paint()..color = head);
    canvas.drawCircle(
        centre,
        r - 0.75,
        Paint()
          ..color = slot
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    final a = angle * math.pi / 180;
    final d = Offset(math.cos(a), math.sin(a)) * (r - 2.5);
    canvas.drawLine(
        centre - d,
        centre + d,
        Paint()
          ..color = slot
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_ScrewPainter old) =>
      old.head != head || old.slot != slot || old.angle != angle;
}
