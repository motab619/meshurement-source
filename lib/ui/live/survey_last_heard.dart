// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// OWNER: package C (living elements).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart' show useMilesProvider;
import '../../services/live/live_alert.dart';
import '../../services/live/live_mode.dart';
import '../../services/live/live_reading.dart';
import '../../services/live/nodes_heard.dart';
import '../panel/panel.dart';
import 'elements/element_providers.dart';
import 'elements/margin_meter.dart';
import 'elements/survey_view.dart';
import 'live_logbook_sheet.dart';

/// Survey's living element: the last node heard, in words (who, direct or
/// via relay, its margin band, its mesh when two nodes listen, its age,
/// any telemetry), and the one node count ([nodesHeardProvider]). A new
/// reading lights the display for a moment ("NEW" for a first-time node).
/// Silence reads as data: "Nothing yet · listening 10:04 · 2.1 mi", then
/// "Last heard 6:12 ago · 1.8 mi since". The handle and the LOG key (or a
/// swipe up) open the logbook; a plain tap on the body is the Live
/// screen's (details sheet). One height in every state.
class SurveyLastHeard extends ConsumerWidget {
  const SurveyLastHeard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reading = ref.watch(liveReadingProvider);
    final line = ref.watch(liveModeLineProvider);
    final recording = line.recording;
    final nodes = recording ? ref.watch(nodesHeardProvider).valueOrNull : null;
    final quiet = recording ? ref.watch(quietSpellProvider) : null;
    final miles = ref.watch(useMilesProvider);
    return LiveTicker(
      active: recording || reading != null,
      builder: (context, now) {
        final v = SurveyView.of(
          reading: reading,
          recording: recording,
          now: now,
          quiet: quiet,
          startedAt: line.startedAt,
          nodes: nodes,
          twoNodes: line.second != null,
          miles: miles,
        );
        return SwipeUpToOpen(
          onOpen: () => LiveLogbookSheet.show(context),
          child: Semantics(
            container: true,
            child: LiveLcdWindow(
              key: ValueKey('survey-last-heard-${v.state.name}'),
              highlight: v.highlight,
              padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
              child: _Body(key: const ValueKey('survey-last-heard'), view: v),
            ),
          ),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({super.key, required this.view});
  final SurveyView view;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final v = view;
    final titleStyle = PanelText.value(context, size: 20, color: c.lcdText);
    final small = PanelText.silkscreen(context, color: c.lcdText)
        .copyWith(fontSize: 12, letterSpacing: 1.2, height: 1.3);
    final detail = [
      if (v.detail.isNotEmpty) v.detail,
      if (v.telemetry.isNotEmpty) v.telemetry,
    ].join(' · ');
    // The detail line carries the most words: tighter spacing, and the
    // proportional B612 for a time ("10:04", B612 Mono writes "10: 04").
    final line = _timeFont(
        small.copyWith(letterSpacing: 0.2), '${v.detail}${v.titleRight}');
    final dimmed = line.copyWith(color: c.lcdTextDim);
    // A status line ("LAST HEARD 6:12 AGO") and a name of up to 20
    // characters shrink to fit, so they are never cut; a longer name
    // ellipsizes.
    final statusTitle = v.state == SurveyState.ready ||
        v.state == SurveyState.listening ||
        v.state == SurveyState.quiet ||
        v.title.length <= 20;
    final title = Text(
      v.title.toUpperCase(),
      key: const ValueKey('survey-title'),
      maxLines: 1,
      overflow: statusTitle ? TextOverflow.visible : TextOverflow.ellipsis,
      style: _timeFont(PanelText.forNumber(titleStyle, v.title), v.title),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Handle(),
        Semantics(
          label: v.semantics,
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.3)
                      .scale(24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (v.isNew) ...[
                        PanelTag('New',
                            key: const ValueKey('survey-new'),
                            color: c.lcdText),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: statusTitle
                            ? Align(
                                alignment: Alignment.centerLeft,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: title,
                                ),
                              )
                            : title,
                      ),
                      if (v.titleRight.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(v.titleRight.toUpperCase(),
                            key: const ValueKey('survey-age'),
                            maxLines: 1,
                            style: _timeFont(small, v.titleRight)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (v.marginDb != null) ...[
                      Padding(
                        // Centred on the first line.
                        padding: const EdgeInsets.only(top: 4),
                        child: Opacity(
                          opacity: v.dimDetail ? 0.55 : 1,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: meterRampColour(context, v.marginDb!),
                              border: Border.all(color: c.lcdText, width: 1),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                    ],
                    Expanded(
                      child: Text(
                        detail.toUpperCase(),
                        key: const ValueKey('survey-detail'),
                        // Two lines at large text sizes rather than cutting
                        // "via relay" or the mesh tag (integration pass).
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: v.dimDetail ? dimmed : line,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    v.count.toUpperCase(),
                    key: const ValueKey('survey-count'),
                    maxLines: 1,
                    style:
                        PanelText.legend(context, size: 14, color: c.lcdText),
                  ),
                ),
              ),
            ),
            const _LogKey(),
          ],
        ),
      ],
    );
  }
}

/// The sheet handle at the top: a drag affordance (the logbook opens on a
/// swipe up anywhere on the element, or a tap here).
class _Handle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return ExcludeSemantics(
      child: GestureDetector(
        key: const ValueKey('survey-handle'),
        behavior: HitTestBehavior.opaque,
        onTap: () => LiveLogbookSheet.show(context),
        child: Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 4, right: 6),
          child: Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: c.lcdTextDim,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// LOG ⌃: opens the logbook. 44 pt tall, the element's only key.
class _LogKey extends StatelessWidget {
  const _LogKey();

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Semantics(
      button: true,
      label: 'Open the logbook',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('survey-logbook-key'),
          onTap: () => LiveLogbookSheet.show(context),
          borderRadius: BorderRadius.circular(4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('LOG',
                      style: PanelText.silkscreen(context, color: c.lcdText)
                          .copyWith(fontSize: 12, fontWeight: FontWeight.w700)),
                  Icon(Icons.keyboard_arrow_up, size: 22, color: c.lcdText),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _timeFont(TextStyle style, String text) =>
    text.contains(':') || text.contains('.')
        ? style.copyWith(fontFamily: PanelText.decimalFamily)
        : style;

/// Opens on any swipe up: 20 px of upward drag, or a flick (Andy
/// 2026-11-30: a slow swipe on the handle did nothing, it needed a fast
/// flick of 150 px/s).
class SwipeUpToOpen extends StatefulWidget {
  const SwipeUpToOpen({super.key, required this.onOpen, required this.child});
  final VoidCallback onOpen;
  final Widget child;

  @override
  State<SwipeUpToOpen> createState() => _SwipeUpToOpenState();
}

class _SwipeUpToOpenState extends State<SwipeUpToOpen> {
  double _dy = 0;
  bool _opened = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragStart: (_) {
          _dy = 0;
          _opened = false;
        },
        onVerticalDragUpdate: (d) {
          _dy += d.delta.dy;
          if (!_opened && _dy < -20) {
            _opened = true;
            widget.onOpen();
          }
        },
        onVerticalDragEnd: (d) {
          if (!_opened && (d.primaryVelocity ?? 0) < -80) {
            _opened = true;
            widget.onOpen();
          }
        },
        child: widget.child,
      );
}
