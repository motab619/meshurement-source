// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/live/live_mode.dart';
import '../../panel/panel.dart';
import '../../panel_screens/live/live_chrome.dart';
import '../../widgets/beacon_status.dart';
import '../details/end_session.dart';
import '../link_meter.dart';
import '../survey_last_heard.dart';

/// The height kept for the living element in [mode] at [textScale], so
/// the map above it does not jump when the element's content changes (a
/// reading arrives, a line appears): package C's elements keep one height
/// in every state, measured at 390 pt / text 1.0 and 320 pt / text 1.3
/// (LinkMeter 128.8 and 142.8, SurveyLastHeard 110.0 and 121.2) and
/// followed in between. An element taller than this still gets its
/// height.
double livingElementReserve(StartMode mode, [double textScale = 1]) {
  final t = ((textScale - 1) / 0.3).clamp(0.0, 2.0);
  return mode == StartMode.survey ? 110.0 + 11.2 * t : 128.8 + 14.0 * t;
}

/// The bottom of the Live screen, one strip of panel face above the tab
/// bar: the mode's one living element (Link test: [LinkMeter]; Survey:
/// [SurveyLastHeard]; on the base node itself its beacon controls) and the
/// keys under it: START TEST while idle; END and DETAILS while recording.
///
/// [wide]: the element and the keys share one row (iPad, a phone held
/// sideways), so the map keeps its height.
class LiveBottomDock extends ConsumerWidget {
  const LiveBottomDock({
    super.key,
    required this.mode,
    required this.recording,
    required this.onBase,
    required this.onStart,
    required this.onDetails,
    this.wide = false,
  });

  final StartMode mode;
  final bool recording;

  /// The phone is connected to the base node (its beacon controls show
  /// in the element's place: there is no signal to read on the sender).
  final bool onBase;

  /// START TEST: the start panel.
  final VoidCallback onStart;

  /// DETAILS and a tap on the element: the details sheet (or the docked
  /// panel on a wide window).
  final VoidCallback onDetails;

  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final reserve =
        livingElementReserve(mode, MediaQuery.textScalerOf(context).scale(1));

    final Widget element = onBase
        ? const Align(
            alignment: Alignment.centerLeft,
            child: BaseBeaconBanner(),
          )
        : Semantics(
            hint: 'Opens the details',
            child: GestureDetector(
              key: const ValueKey('live-living-element'),
              behavior: HitTestBehavior.opaque,
              onTap: onDetails,
              child: mode == StartMode.survey
                  ? const SurveyLastHeard()
                  : const LinkMeter(),
            ),
          );
    final host = ConstrainedBox(
      key: const ValueKey('live-element-host'),
      constraints: BoxConstraints(minHeight: reserve),
      child: Align(alignment: Alignment.topLeft, child: element),
    );

    final ending = ref.watch(endingSessionProvider);
    final keys = recording
        ? [
            Expanded(
              child: _DockKey(
                key: const ValueKey('live-end-key'),
                label: 'END',
                semanticLabel: 'End session',
                danger: true,
                icon: Icons.stop,
                onPressed:
                    ending ? null : () => confirmAndEndSession(context, ref),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DockKey(
                key: const ValueKey('live-details-key'),
                label: 'DETAILS',
                semanticLabel: 'Details',
                icon: Icons.expand_less,
                onPressed: onDetails,
              ),
            ),
          ]
        : [
            Expanded(
              child: _DockKey(
                key: const ValueKey('session-key'),
                label: 'START TEST',
                semanticLabel: 'Start a test',
                primary: true,
                icon: Icons.fiber_manual_record,
                onPressed: onStart,
              ),
            ),
          ];

    final body = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 3, child: host),
              const SizedBox(width: 16),
              SizedBox(
                width: recording ? 300 : 220,
                child: Row(children: keys),
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              host,
              const SizedBox(height: 8),
              Row(children: keys),
            ],
          );

    return DecoratedBox(
      key: const ValueKey('live-bottom-dock'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.faceTop, c.face],
        ),
        border: Border(top: BorderSide(color: c.edge, width: 1.5)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x40000000), blurRadius: 6, offset: Offset(0, -2)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 900 : 640),
            child: body,
          ),
        ),
      ),
    );
  }
}

/// A dock key, at least 56 pt: START TEST in the orange of the one
/// primary action, END in the danger red (it stops data collection),
/// DETAILS a plain key.
class _DockKey extends StatelessWidget {
  const _DockKey({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.icon,
    this.onPressed,
    this.primary = false,
    this.danger = false,
  });

  final String label;
  final String semanticLabel;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final (Color? face, Color? frame, Color ink) = primary
        ? (c.accent, c.accentRim, c.onAccent)
        : danger
            ? (c.danger, c.onDanger.withValues(alpha: 0.5), c.onDanger)
            : (null, null, c.legend);
    return LiveHardKey(
      semanticLabel: semanticLabel,
      onPressed: onPressed,
      face: face,
      frame: frame,
      minSize: 56,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: ink),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  style: PanelText.legend(context, size: 15, color: ink)
                      .copyWith(letterSpacing: 2)),
            ),
          ),
        ],
      ),
    );
  }
}
