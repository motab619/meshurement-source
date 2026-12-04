// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/network_queries.dart';
import '../../../providers.dart';

/// The small readout on a Coverage list row: how many sessions (drives),
/// when the last one started, and readings (Link test) or nodes heard
/// (Survey).
class MapListSummary {
  const MapListSummary({
    required this.sessions,
    required this.last,
    required this.readings,
    this.nodes,
  });

  final int sessions;
  final DateTime? last;

  /// Direct readings recorded (Link test maps).
  final int readings;

  /// Distinct nodes heard (Survey maps); null on a Link test map.
  final int? nodes;
}

/// [MapListSummary] for one map; re-read when the session count changes.
final mapListSummaryProvider = FutureProvider.autoDispose
    .family<MapListSummary, CoverageMap>((ref, map) async {
  ref.watch(sessionCountProvider);
  final db = ref.watch(databaseProvider);
  final sessions = await db.getSessionsForMap(map.id);
  DateTime? last;
  for (final s in sessions) {
    if (last == null || s.startedAt.isAfter(last)) last = s.startedAt;
  }
  int? nodes;
  var readings = 0;
  if (map.isNetwork) {
    final row = await db.customSelect(
      'SELECT COUNT(DISTINCT pe.source_node_id) AS n FROM packet_events pe '
      'JOIN sessions s ON s.id = pe.session_id '
      "WHERE s.coverage_map_id = ? AND pe.direction != 'tx'",
      variables: [Variable.withInt(map.id)],
    ).getSingleOrNull();
    nodes = row?.read<int>('n') ?? 0;
  } else {
    readings = (await db.coverageMapCounts(map.id)).packets;
  }
  return MapListSummary(
    sessions: sessions.length,
    last: last,
    readings: readings,
    nodes: nodes,
  );
});

/// "Nov 27" for this year, "Nov 27 2025" before.
String shortDate(DateTime t) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final l = t.toLocal();
  final now = DateTime.now();
  final md = '${months[l.month - 1]} ${l.day}';
  return l.year == now.year ? md : '$md ${l.year}';
}
