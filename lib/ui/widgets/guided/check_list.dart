// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../../services/guided/plan_models.dart';
import '../../panel/panel.dart';
import 'guided_styles.dart';

/// Label on a preflight row's fix key.
String preflightFixLabel(PreflightFix fix) => switch (fix) {
      PreflightFix.none => '',
      PreflightFix.connectRadio => 'Connect',
      PreflightFix.openRadioSetup => 'Open Node Setup',
      PreflightFix.setBaseLocation => 'Set base location',
      PreflightFix.enableRemoteAtBase => 'Enable at the base',
      PreflightFix.walkToBaseInstead => 'Walk to it instead',
      PreflightFix.openAppSettings => 'Open Settings',
      PreflightFix.openLocationSettings => 'Open Settings',
    };

/// A manual-style checklist, one numbered line per [CheckRow]: an LED
/// (cyan ok, blinking while waiting, orange to check, red to fix), the
/// label, a dotted leader and the state in words ("OK", "WAIT", "CHECK",
/// "FIX") so no row relies on colour alone; the detail under it and a fix
/// key when the row has one. Used by the preflight step, the node-change
/// progress list and the remote base change screen.
class CheckList extends StatelessWidget {
  const CheckList({super.key, required this.rows, this.onFix});

  final List<CheckRow> rows;
  final void Function(PreflightFix fix)? onFix;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _Row(row: rows[i], onFix: onFix),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.row, this.onFix});

  final CheckRow row;
  final void Function(PreflightFix fix)? onFix;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final colour = checkStatusColour(c, row.status);
    final word = checkStatusText(row.status).toUpperCase();
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: CheckDot(status: row.status, showWord: false),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LeaderLine(
                  label: Text(row.label,
                      style: PanelText.body(context, color: c.legend).copyWith(
                          fontSize: 14.5, fontWeight: FontWeight.w700)),
                  status: word,
                  statusStyle:
                      PanelText.legend(context, size: 13, color: colour),
                ),
                if (row.detail.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(row.detail, style: PanelText.body(context)),
                  ),
                if (row.fix != PreflightFix.none && onFix != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: PanelButton(
                      label: preflightFixLabel(row.fix),
                      onPressed: () {
                        GuidedHaptics.tap();
                        onFix!(row.fix);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A label, a dotted leader and a status word on one line; a long label
/// wraps first and the leader sits on its last line.
class LeaderLine extends StatelessWidget {
  const LeaderLine({
    super.key,
    required this.label,
    required this.status,
    required this.statusStyle,
  });

  final Widget label;
  final String status;
  final TextStyle statusStyle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final statusWidth = (TextPainter(
        text: TextSpan(text: status, style: statusStyle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout())
          .width;
      final labelMax = (box.maxWidth - statusWidth - 30)
          .clamp(box.maxWidth * 0.3, box.maxWidth);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: labelMax),
            child: label,
          ),
          const Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(height: 14, child: LeaderDots()),
            ),
          ),
          Text(status, style: statusStyle, maxLines: 1),
        ],
      );
    });
  }
}

/// A run of leader dots on the baseline, as in a printed procedure.
class LeaderDots extends StatelessWidget {
  const LeaderDots({super.key});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _Dots(PanelColors.of(context).hairline));
}

class _Dots extends CustomPainter {
  _Dots(this.colour);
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
  bool shouldRepaint(_Dots old) => old.colour != colour;
}

/// The state of a check in words, shown at the end of its leader.
String checkStatusText(CheckStatus s) => switch (s) {
      CheckStatus.ok => 'OK',
      CheckStatus.busy => 'Wait',
      CheckStatus.warn => 'Check',
      CheckStatus.fail => 'Fix',
    };

/// The LED colour of a check state.
Color checkStatusColour(PanelColors c, CheckStatus s) => switch (s) {
      CheckStatus.ok => c.ok,
      CheckStatus.busy => c.muted,
      CheckStatus.warn => c.fix,
      CheckStatus.fail => c.danger,
    };

/// The status LED with (optionally) its state in words. Busy blinks,
/// unless the system asks for reduced motion.
class CheckDot extends StatefulWidget {
  const CheckDot({super.key, required this.status, this.showWord = true});

  final CheckStatus status;
  final bool showWord;

  @override
  State<CheckDot> createState() => _CheckDotState();
}

class _CheckDotState extends State<CheckDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void didUpdateWidget(CheckDot old) {
    super.didUpdateWidget(old);
    if (old.status != widget.status) _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  bool get _reduceMotion =>
      mounted && (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void _sync() {
    if (widget.status == CheckStatus.busy && !_reduceMotion) {
      _blink.repeat();
    } else {
      _blink.stop();
      _blink.value = 0;
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final busy = widget.status == CheckStatus.busy;
    // Waiting blinks in the display colour; the steady states light their
    // own colour.
    final color = busy ? c.display : checkStatusColour(c, widget.status);
    final word = checkStatusText(widget.status).toUpperCase();
    return Semantics(
      label: checkStatusText(widget.status),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _blink,
            builder: (context, _) => Opacity(
              opacity: busy && _blink.value >= 0.5 ? 0.25 : 1,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  border: Border.all(color: c.screwSlot, width: 1),
                  boxShadow: [
                    BoxShadow(
                        color: color.withValues(alpha: 0.45), blurRadius: 5),
                  ],
                ),
              ),
            ),
          ),
          if (widget.showWord) ...[
            const SizedBox(width: 6),
            Text(word,
                style: PanelText.legend(context, size: 12, color: color)),
          ],
        ],
      ),
    );
  }
}
