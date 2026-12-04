// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// OWNER: package F (details sheet). The constructor and
// [LiveDetailsSheet.show] are the contract.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'details/live_details_content.dart';

export 'details/end_session.dart'
    show
        confirmAndEndSession,
        endSession,
        endedSessionIdProvider,
        endingSessionProvider;
export 'details/ended_session_report.dart' show EndedSessionReport;
export 'details/live_details_content.dart'
    show LiveDetailsContent, LiveDetailsFocus;

/// The one details sheet behind the living element: totals, signal
/// charts, airtime and channel, the nodes (the second one too), trace
/// routes, every alert, setup and END SESSION ([LiveDetailsContent]). A
/// draggable sheet on a phone; on a wide window dock [LiveDetailsContent]
/// itself instead.
class LiveDetailsSheet extends ConsumerWidget {
  const LiveDetailsSheet({super.key, this.focus});

  /// The section to open scrolled to (null: the top, as always).
  final LiveDetailsFocus? focus;

  /// Open the details as a bottom sheet; with [focus], scrolled to that
  /// section (the second node's entry on the mode line opens the Nodes
  /// section).
  static Future<void> show(BuildContext context, {LiveDetailsFocus? focus}) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        // Above the system bar at the bottom (Android's three-button bar
        // is opaque edge-to-edge overlay; Galaxy A16, 2026-11-08).
        builder: (context) => Padding(
          padding: EdgeInsets.only(
            bottom: math.max(
              MediaQuery.viewInsetsOf(context).bottom,
              MediaQuery.viewPaddingOf(context).bottom,
            ),
          ),
          child: LiveDetailsSheet(focus: focus),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.3,
        maxChildSize: 0.92,
        expand: false,
        builder: (context, scrollController) => LiveDetailsContent(
            scrollController: scrollController, focus: focus),
      );
}
