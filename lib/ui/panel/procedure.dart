// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import 'panel_colors.dart';
import 'panel_surface.dart';
import 'silkscreen.dart';

/// What a [ProcedureStep]'s status word means, and so its colour.
enum ProcedureStatus {
  /// Done / good (cyan): "OK", "READY".
  ok,

  /// Needs the user (orange): "FIX", "CHECK".
  fix,

  /// Not reached yet / working (muted): "WAIT", "—".
  wait,

  /// Neutral information (body ink): "NEW", "2 OF 3".
  info,
}

/// Width of the step number column; subtitles and actions indent by it.
const _numberWidth = 28.0;

/// One numbered line of a manual-style checklist:
///
///     2  CHANNEL ·························· FIX
///        On your private channel. It can't hear the mesh.
///        [SWITCH TO PUBLIC MESH]
///
/// Label and status word are mono caps; [subtitle] is a sentence in the
/// normal UI font. [action] (usually a [PanelButton]) sits under it.
class ProcedureStep extends StatelessWidget {
  const ProcedureStep({
    super.key,
    required this.number,
    required this.label,
    required this.status,
    this.statusKind = ProcedureStatus.info,
    this.subtitle,
    this.action,
  });

  /// Shown as given ("1", "2a").
  final String number;
  final String label;

  /// The status word at the end of the leader ("OK"), upper-cased.
  final String status;
  final ProcedureStatus statusKind;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final statusColour = switch (statusKind) {
      ProcedureStatus.ok => c.ok,
      ProcedureStatus.fix => c.fix,
      ProcedureStatus.wait => c.muted,
      ProcedureStatus.info => c.body,
    };
    final labelStyle = PanelText.legend(context, size: 13.5);
    final statusStyle =
        PanelText.legend(context, size: 13.5, color: statusColour).copyWith(
      fontWeight: statusKind == ProcedureStatus.wait ||
              statusKind == ProcedureStatus.info
          ? FontWeight.w400
          : FontWeight.w700,
    );
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _numberWidth,
                child: Text(number,
                    style: labelStyle.copyWith(
                        color: c.silkscreen, fontWeight: FontWeight.w400)),
              ),
              // A long label wraps before the leader; the leader and the
              // status word sit on its last line, as in a printed manual.
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  // The label gets what is left after the status word and
                  // a short run of leader dots.
                  final statusWidth = (TextPainter(
                    text: TextSpan(
                        text: status.toUpperCase(), style: statusStyle),
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    maxLines: 1,
                  )..layout())
                      .width;
                  final labelMax = (box.maxWidth - statusWidth - 16 - 14)
                      .clamp(box.maxWidth * 0.3, box.maxWidth);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: labelMax),
                        child: UnbrokenText(label.toUpperCase(),
                            style: labelStyle),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: SizedBox(
                            height: 14,
                            child:
                                CustomPaint(painter: _LeaderDots(c.hairline)),
                          ),
                        ),
                      ),
                      Text(status.toUpperCase(), style: statusStyle),
                    ],
                  );
                }),
              ),
            ],
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(left: _numberWidth, top: 3),
              child: Text(subtitle!, style: PanelText.body(context)),
            ),
          if (action != null)
            Padding(
              padding: const EdgeInsets.only(left: _numberWidth, top: 2),
              child: action!,
            ),
        ],
      ),
    );
  }
}

class _LeaderDots extends CustomPainter {
  _LeaderDots(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height - 4;
    final p = Paint()..color = colour;
    for (var x = 1.0; x < size.width; x += 4) {
      canvas.drawCircle(Offset(x, y), 0.9, p);
    }
  }

  @override
  bool shouldRepaint(_LeaderDots old) => old.colour != colour;
}

/// A numbered checklist ([ProcedureStep]s) with the panel's inner
/// gutter and even spacing between steps.
class ProcedureList extends StatelessWidget {
  const ProcedureList({super.key, required this.steps, this.padded = true});

  final List<ProcedureStep> steps;

  /// Apply [panelGutter] left and right (off when already padded).
  final bool padded;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padded ? panelGutter : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            steps[i],
          ],
        ],
      ),
    );
  }
}

/// How loud a [PanelNote] is, as in an operating manual.
enum PanelNoteKind {
  /// NOTE: helpful context (orange bar).
  note,

  /// CAUTION: something could go wrong (orange, boxed).
  caution,

  /// WARNING: data or a node's settings at risk (red, boxed).
  warning,
}

/// The manual's boxed NOTE / CAUTION / WARNING: a mono caption and a
/// sentence or two in the normal UI font.
class PanelNote extends StatelessWidget {
  const PanelNote({
    super.key,
    required this.text,
    this.kind = PanelNoteKind.note,
    this.title,
  });

  final String text;
  final PanelNoteKind kind;

  /// Caption override; defaults to NOTE / CAUTION / WARNING.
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
            top: boxed ? BorderSide(color: colour, width: 1) : BorderSide.none,
            right:
                boxed ? BorderSide(color: colour, width: 1) : BorderSide.none,
            bottom:
                boxed ? BorderSide(color: colour, width: 1) : BorderSide.none,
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
            Text(text, style: PanelText.body(context)),
          ],
        ),
      ),
    );
  }
}
