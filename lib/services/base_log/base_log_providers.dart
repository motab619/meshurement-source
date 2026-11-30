// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/database/base_log_queries.dart';
import '../../providers.dart';
import 'base_log_merge.dart';

/// Every base log on this device (recorded here or imported), newest first.
final baseLogsProvider = StreamProvider.autoDispose<List<BaseLogSummary>>(
    (ref) => ref.watch(databaseProvider).watchBaseLogs());

/// The imported base logs (the merge reruns when one comes or goes).
final importedBaseLogsProvider = StreamProvider<List<BaseLog>>(
    (ref) => ref.watch(databaseProvider).watchImportedBaseLogs());

final baseLogMergeServiceProvider = Provider<BaseLogMergeService>(
    (ref) => BaseLogMergeService(ref.watch(databaseProvider)));

/// The merged base report of a session, or null when no imported log
/// overlaps it.
final sessionMergeProvider =
    FutureProvider.autoDispose.family<SessionMerge?, int>((ref, sessionId) {
  final logs = ref.watch(importedBaseLogsProvider).valueOrNull;
  if (logs == null || logs.isEmpty) return Future.value(null);
  return ref.watch(baseLogMergeServiceProvider).forSession(sessionId);
});

/// Lost pings of a map that an imported log explains, by tx event id (the
/// map's dots and tap readout).
final mapLostPingsProvider = FutureProvider.autoDispose
    .family<Map<int, LostPingExplained>, int>((ref, mapId) {
  final logs = ref.watch(importedBaseLogsProvider).valueOrNull;
  if (logs == null || logs.isEmpty) return Future.value(const {});
  return ref.watch(baseLogMergeServiceProvider).lostForMap(mapId);
});
