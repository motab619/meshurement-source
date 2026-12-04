// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/network/network_meshes.dart';

export '../../../services/network/network_meshes.dart' show MeshMark;

/// The two marks a Survey map tells its meshes apart by (live view 1.1):
/// round = Meshtastic, diamond = MeshCore. Colour stays the link margin;
/// the shape alone says the mesh.

/// [MeshMark]'s outline in a box of [size] centred on [centre]: a circle,
/// or a square turned 45° whose corners touch the box (about the same
/// area as the circle once [diamondScale] enlarges it).
Path meshMarkPath(MeshMark mark, Offset centre, double size) {
  final r = size / 2;
  switch (mark) {
    case MeshMark.round:
      return Path()..addOval(Rect.fromCircle(center: centre, radius: r));
    case MeshMark.diamond:
      final d = r * diamondScale;
      return Path()
        ..moveTo(centre.dx, centre.dy - d)
        ..lineTo(centre.dx + d, centre.dy)
        ..lineTo(centre.dx, centre.dy + d)
        ..lineTo(centre.dx - d, centre.dy)
        ..close();
  }
}

/// A diamond's half diagonal against a circle's radius in the same box:
/// a bit more than the radius, so the two read as the same size (a
/// diamond inside the circle's box has only 64 % of its area).
const diamondScale = 1.18;

/// One mesh mark: filled with [colour] and rimmed with [border], or
/// hollow ([filled] false: the rim in [colour]).
class MeshMarkPainter extends CustomPainter {
  final MeshMark mark;
  final Color colour;
  final Color border;
  final double borderWidth;
  final bool filled;

  const MeshMarkPainter({
    required this.mark,
    required this.colour,
    this.border = Colors.white,
    this.borderWidth = 1.5,
    this.filled = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Keep the diamond's corners inside the box.
    final box = math.min(size.width, size.height) /
        (mark == MeshMark.diamond ? diamondScale : 1);
    final path =
        meshMarkPath(mark, size.center(Offset.zero), box - borderWidth);
    if (filled) {
      canvas.drawPath(path, Paint()..color = colour);
      if (borderWidth > 0) {
        canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = borderWidth
              ..color = border);
      }
    } else {
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(borderWidth, 2)
            ..color = colour);
    }
  }

  @override
  bool shouldRepaint(MeshMarkPainter old) =>
      old.mark != mark ||
      old.colour != colour ||
      old.border != border ||
      old.borderWidth != borderWidth ||
      old.filled != filled;
}

/// A mesh mark as a widget of [size] (legend rows, popover rows, cell
/// marks when zoomed out).
class MeshMarkIcon extends StatelessWidget {
  final MeshMark mark;
  final Color colour;
  final double size;
  final Color border;
  final double borderWidth;
  final bool filled;

  const MeshMarkIcon({
    super.key,
    required this.mark,
    required this.colour,
    this.size = 14,
    this.border = Colors.black54,
    this.borderWidth = 1,
    this.filled = true,
  });

  /// The mark of [protocol] (`sessions.protocol`).
  MeshMarkIcon.of(
    String? protocol, {
    super.key,
    required this.colour,
    this.size = 14,
    this.border = Colors.black54,
    this.borderWidth = 1,
    this.filled = true,
  }) : mark = MeshMark.of(protocol);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: MeshMarkPainter(
            mark: mark,
            colour: colour,
            border: border,
            borderWidth: borderWidth,
            filled: filled,
          ),
        ),
      );
}
