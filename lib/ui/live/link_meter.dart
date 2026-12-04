// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// OWNER: package C (living elements).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/radio/mesh_radio.dart';
import '../../services/live/live_alert.dart';
import '../../services/live/live_mode.dart';
import '../../services/live/live_reading.dart';
import '../panel/panel.dart';
import 'elements/element_providers.dart';
import 'elements/link_meter_view.dart';
import 'elements/margin_meter.dart';
import 'elements/meter_logic.dart';

/// Link test's living element: a big meter on the link margin of the
/// newest reply or base packet ([liveReadingProvider]'s list), with its
/// band word. The needle snaps to each reading and only dims as it ages;
/// under it, how long ago the base was heard and the ping schedule; at
/// the right, the MISS lamp and the last pings answered / missed. Calm
/// when the base isn't heard (the alert slot above carries the alarm).
/// Sizes itself, with one height in every state.
class LinkMeter extends ConsumerWidget {
  const LinkMeter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reading = linkReadingOf(ref.watch(recentReadingsProvider));
    final line = ref.watch(liveModeLineProvider);
    final recording = line.recording;
    final protocol = line.main?.protocol ?? reading?.protocol;
    final schedule = recording ? ref.watch(linkPingScheduleProvider) : null;
    final marks =
        recording ? ref.watch(recentPingMarksProvider) : const <PingMark>[];
    final notHeard = recording
        ? ref
            .watch(liveAlertsProvider)
            .where((a) => a.id == LiveAlertId.baseNotHeard)
            .firstOrNull
        : null;
    final noun = protocol == RadioProtocol.meshcore ? 'link check' : 'ping';
    return LiveTicker(
      active: recording || reading != null,
      builder: (context, now) {
        final v = LinkMeterView.of(
          reading: reading,
          recording: recording,
          now: now,
          baseNotHeard: notHeard != null,
          notHeardSince: notHeard?.since ?? line.startedAt,
          schedule: schedule,
          marks: marks,
          protocol: protocol ?? RadioProtocol.meshtastic,
        );
        return Semantics(
          container: true,
          label: v.semantics,
          excludeSemantics: true,
          child: LiveLcdWindow(
            key: ValueKey('link-meter-${v.state.name}'),
            child: KeyedSubtree(
              key: const ValueKey('link-meter'),
              child: MarginMeter(
                marginDb: v.marginDb,
                legs: v.legs,
                headline: v.headline,
                headlineValue: v.headlineValue,
                freshness: v.freshness,
                status: v.status,
                statusRight: v.statusRight ?? '',
                trailing: recording
                    ? _MissColumn(
                        miss: v.miss,
                        marks: [for (final m in marks) m.answered],
                        noun: noun)
                    : null,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The MISS lamp over the answered / missed strip.
class _MissColumn extends StatelessWidget {
  const _MissColumn(
      {required this.miss, required this.marks, required this.noun});
  final bool miss;
  final List<bool> marks;
  final String noun;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Lamp(
            key: const ValueKey('link-meter-miss'),
            label: 'Miss',
            on: miss,
            semanticValue: miss ? 'last $noun got no reply' : 'off',
          ),
          const SizedBox(height: 5),
          PingStrip(answered: marks, noun: noun),
        ],
      );
}
