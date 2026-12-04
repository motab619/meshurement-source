// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/network_queries.dart';
import '../../../providers.dart';
import '../../../services/live/live_mode.dart';
import '../../panel/panel.dart';
import '../../panel_screens/start/start_kit.dart';
import '../../widgets/network/network_recording_summary.dart';
import 'details_parts.dart';
import 'end_session.dart';
import 'ended_session_report.dart';
import 'link_test_details.dart';

/// The live details (live view 1.1, package F): the one place behind the
/// Live screen for everything that is not status at a glance. A header
/// that repeats the mode line's text, then while recording the mode's
/// sections ([LinkTestDetails] / [NetworkRecordingSummary]: totals,
/// signal, airtime and channel, nodes, trace routes, setup)
/// and END SESSION pinned at the bottom. Holds no readout of the last
/// signal and no lamp the Live screen already shows.
///
/// It fills the height it is given: in [LiveDetailsSheet] (a draggable
/// sheet on a phone, [scrollController] from it), in [SessionPanel] while
/// recording, or docked beside / under the map on a wide window
/// ([onClose] set: no drag handle, a close key instead).
class LiveDetailsContent extends ConsumerWidget {
  const LiveDetailsContent(
      {super.key, this.scrollController, this.onClose, this.focus});

  /// Open scrolled to this section (and the Signal section opened for
  /// [LiveDetailsFocus.signal]); null = the top.
  final LiveDetailsFocus? focus;

  /// The sheet's scroll controller (a [DraggableScrollableSheet]'s).
  final ScrollController? scrollController;

  /// Docked: the header's close key (`session-panel-close`) calls it.
  final VoidCallback? onClose;

  bool get docked => onClose != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final session = ref.watch(activeSessionProvider).valueOrNull;
    final line = ref.watch(liveModeLineProvider);
    final ending = ref.watch(endingSessionProvider);

    final header = Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              line.titleText,
              key: const ValueKey('live-details-header'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PanelText.silkscreen(context, color: c.body),
            ),
          ),
        ),
        if (docked)
          IconButton(
            key: const ValueKey('session-panel-close'),
            tooltip: 'Close',
            icon: Icon(Icons.close, color: c.silkscreen),
            onPressed: onClose,
          ),
      ],
    );

    final List<Widget> body;
    if (session == null) {
      body = [
        const EndedSessionReport(),
        const SizedBox(height: 14),
        DetailsSection(
          key: const ValueKey('details-idle'),
          title: 'Not recording',
          children: [
            PanelLine(
                'Nothing is recording. Start a test from the Live screen; '
                'this page then shows its totals, airtime and nodes.',
                color: c.muted),
          ],
        ),
        const LiveNodesSection(),
      ];
    } else if (session.isNetwork) {
      body = [NetworkRecordingSummary(session: session)];
    } else {
      body = [LinkTestDetails(session: session)];
    }

    return Column(
      key: const ValueKey('live-details-content'),
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('live-details'),
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: _ScrollToFocus(
              focus: focus,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!docked)
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: c.hairline,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  header,
                  const SizedBox(height: 10),
                  ...body,
                ],
              ),
            ),
          ),
        ),
        // While recording, End session is pinned to the bottom edge,
        // visible at any sheet height and scroll position (new-user
        // walkthrough 2026-11-08: it was below the fold at half height).
        if (session != null)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.hairline)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: RecKey(
                  key: const ValueKey('end-session'),
                  label: 'End session',
                  kind: RecKeyKind.danger,
                  onPressed:
                      ending ? null : () => confirmAndEndSession(context, ref),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A section of the details to open at.
enum LiveDetailsFocus {
  /// The nodes (main and second node): the second node's entry on the
  /// mode line.
  nodes,

  /// The signal charts, opened (the demo's `charts` screen).
  signal,
}

/// Which section the details opened at ([LiveDetailsContent.focus]), for
/// the sections below it (Signal opens itself for
/// [LiveDetailsFocus.signal]).
class LiveDetailsFocusScope extends InheritedWidget {
  const LiveDetailsFocusScope(
      {super.key, required this.focus, required super.child});

  final LiveDetailsFocus? focus;

  static LiveDetailsFocus? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<LiveDetailsFocusScope>()
      ?.focus;

  @override
  bool updateShouldNotify(LiveDetailsFocusScope old) => old.focus != focus;
}

/// Keeps [focus]'s section at the top while the details fill in (the
/// sections load from the database and grow above it for a few frames),
/// until the user scrolls or [_maxFrames] frames have passed.
class _ScrollToFocus extends StatefulWidget {
  const _ScrollToFocus({required this.focus, required this.child});
  final LiveDetailsFocus? focus;
  final Widget child;

  @override
  State<_ScrollToFocus> createState() => _ScrollToFocusState();
}

class _ScrollToFocusState extends State<_ScrollToFocus> {
  static const _maxFrames = 60;
  int _frames = 0;

  @override
  void initState() {
    super.initState();
    if (widget.focus != null) _schedule();
  }

  void _schedule() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _scroll());

  bool _isTarget(Widget w) => switch (widget.focus) {
        LiveDetailsFocus.nodes => w is LiveNodesSection,
        LiveDetailsFocus.signal => w.key == const ValueKey('details-signal'),
        null => false,
      };

  void _scroll() {
    if (!mounted || ++_frames > _maxFrames) return;
    // A drag or fling of the user's ends it (our own jumps are not
    // "scrolling").
    if (Scrollable.maybeOf(context)?.position.isScrollingNotifier.value ??
        false) {
      return;
    }
    Element? found;
    void visit(Element e) {
      if (found != null) return;
      if (_isTarget(e.widget)) {
        found = e;
        return;
      }
      e.visitChildElements(visit);
    }

    context.visitChildElements(visit);
    if (found != null) Scrollable.ensureVisible(found!);
    // Again after the next frame (only when something redraws: no busy
    // loop).
    _schedule();
  }

  @override
  Widget build(BuildContext context) =>
      LiveDetailsFocusScope(focus: widget.focus, child: widget.child);
}
