// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../providers.dart';
import '../../services/ping_path.dart';
import '../panel/panel.dart';

/// A finished session's relay summary ("Direct on 62 % of the route, only
/// through Solar on 21 %, no contact on 17 %."), null when it had no relays
/// or sent nothing.
final relayPathSummaryProvider =
    FutureProvider.autoDispose.family<String?, int>((ref, sessionId) async {
  final db = ref.watch(databaseProvider);
  final relays = await db.getSessionRelays(sessionId);
  if (relays.isEmpty) return null;
  final events = await db.getEventsForSession(sessionId);
  final byId = {for (final e in events) e.id: e};
  final correlations = await db.getPingsForSession(sessionId);
  return sessionRelaySummary(
    relays: relays,
    pings: [
      for (final c in correlations.values)
        if (byId[c.txEventId] case final tx?)
          PingResult(tx: tx, correlation: c),
    ],
    eventsById: byId,
  );
});

/// [relayPathSummaryProvider] as a line of text; nothing when there is no
/// summary (test mesh sessions only).
class RelayPathSummaryText extends ConsumerWidget {
  final int sessionId;
  final TextStyle? style;
  const RelayPathSummaryText({super.key, required this.sessionId, this.style});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = ref.watch(relayPathSummaryProvider(sessionId)).valueOrNull;
    if (text == null) return const SizedBox.shrink();
    return Text(text,
        key: ValueKey('relay-summary-$sessionId'),
        style: style ?? PanelText.body(context));
  }
}
