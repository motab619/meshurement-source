// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../panel/panel.dart';
import '../../panel_screens/start/start_kit.dart';
import '../../widgets/field_report/field_report_sheet.dart';
import '../../widgets/relay_path_summary.dart';
import '../../widgets/session_verdict.dart';
import 'end_session.dart';

/// The Link test just ended ([endedSessionIdProvider]): its verdict and
/// the field report offer (`ended-session-report`), until a new session
/// starts or the offer is closed. Nothing when there is no such session.
/// Shown at the top of the start panel and, when the session was ended
/// from the details sheet, in the sheet itself.
class EndedSessionReport extends ConsumerWidget {
  const EndedSessionReport({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final endedId = ref.watch(endedSessionIdProvider);
    if (endedId == null) return const SizedBox.shrink();
    final c = PanelColors.of(context);
    return PanelSurface(
      key: const ValueKey('ended-session-report'),
      headerLeft: 'Last session',
      headerRight: 'Saved',
      screws: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          gutter(Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The verdict in the Compare screen's voice: "Base
                    // heard 41 % · farthest 2.2 mi · median +7 dB".
                    DefaultTextStyle.merge(
                      style: PanelText.legend(context, size: 13.5),
                      child: SessionVerdictText(sessionId: endedId),
                    ),
                    // Test mesh: where the base was reached directly,
                    // only through a relay, or not at all.
                    DefaultTextStyle.merge(
                      style: PanelText.body(context),
                      child: RelayPathSummaryText(sessionId: endedId),
                    ),
                    PanelLine(
                        'Share a field report: a picture of how far the '
                        'base reached, with your home area hidden.',
                        color: c.muted),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                icon: Icon(Icons.close, color: c.silkscreen),
                onPressed: () =>
                    ref.read(endedSessionIdProvider.notifier).state = null,
              ),
            ],
          )),
          const SizedBox(height: 4),
          gutter(Align(
            alignment: Alignment.centerLeft,
            child: PanelButton(
              key: const ValueKey('share-field-report'),
              label: 'Share field report',
              onPressed: () => showSessionFieldReport(context, endedId),
            ),
          )),
        ],
      ),
    );
  }
}
