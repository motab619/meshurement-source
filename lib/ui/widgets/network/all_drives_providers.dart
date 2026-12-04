// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/network_queries.dart';
import '../../../providers.dart';
import '../../../services/network/all_drives.dart';
import '../../../services/network/neighbor_links.dart';
import 'network_providers.dart';

/// Every Survey drive of every Survey map together (the all-drives view),
/// live as drives record: rebuilt when rows or track points are added, the
/// newest state only (a burst of packets doesn't queue builds), off the UI
/// isolate for big sets ([buildAllDrivesDataAsync]).
final allDrivesProvider = StreamProvider.autoDispose<AllDrivesData>((ref) {
  final db = ref.watch(databaseProvider);
  final own = ref.watch(ownNodeNumsProvider);

  final out = StreamController<AllDrivesData>();
  var busy = false, pending = false;
  Future<void> run() async {
    if (busy) {
      pending = true;
      return;
    }
    busy = true;
    try {
      do {
        pending = false;
        final sessions = await db.watchSurveySessions().first;
        final events = await db.watchSurveyEvents().first;
        final track = await db.watchSurveyTrackPoints().first;
        final data = await buildAllDrivesDataAsync(events, sessions,
            own: own, trackPoints: track);
        if (!out.isClosed) out.add(data);
      } while (pending && !out.isClosed);
    } catch (e, st) {
      if (!out.isClosed) out.addError(e, st);
    } finally {
      busy = false;
    }
  }

  final subs = [
    db.watchSurveySessions().listen((_) => run()),
    db.watchSurveyEvents().listen((_) => run()),
    db.watchSurveyTrackPoints().listen((_) => run()),
  ];
  ref.onDispose(() {
    for (final s in subs) {
      s.cancel();
    }
    out.close();
  });
  return out.stream;
});

/// How many Survey drives there are, on any map (the Coverage tab's "All
/// drives" row shows from one).
final surveyDriveCountProvider = StreamProvider.autoDispose<int>((ref) => ref
    .watch(databaseProvider)
    .watchSurveySessions()
    .map((sessions) => sessions.length));

/// Which nodes hear which, from the Neighbor Info reports heard on any
/// Survey drive.
final allDrivesNeighborLinksProvider =
    StreamProvider.autoDispose<NeighborLinks>((ref) => ref
        .watch(databaseProvider)
        .watchSurveyNeighborReports()
        .map(NeighborLinks.fromRows));

/// Showing one node only (tap-to-filter) is free since 2026-11-30 (Andy;
/// it followed D3 before). Kept so callers read the rule in one place.
bool allDrivesFilterFree(Iterable<Session> sessions, {required bool isPro}) =>
    true;
