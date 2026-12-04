// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/network/network_trace_runner.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/ui/live/details/details_parts.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_trace_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_mesh_radio.dart';

void main() {
  test('agoLabel words an age', () {
    expect(agoLabel(const Duration(seconds: 8)), '8s ago');
    expect(agoLabel(const Duration(minutes: 3, seconds: 5)), '3 min ago');
    expect(agoLabel(const Duration(hours: 1, minutes: 4)), '1 h 4 min ago');
    expect(agoLabel(const Duration(seconds: -2)), '0s ago');
  });

  test('linkWords: one wording per Bluetooth state', () {
    expect(linkWords(RadioConnectionState.ready), 'Connected');
    expect(linkWords(RadioConnectionState.reconnecting),
        'Link lost, reconnecting…');
  });

  test('linkGapsTotal counts an open gap up to now', () {
    final t = DateTime(2026, 11, 27, 10);
    final gaps = [
      SessionLinkGap(
          id: 1,
          sessionId: 1,
          start: t,
          end: t.add(const Duration(seconds: 40))),
      SessionLinkGap(
          id: 2, sessionId: 1, start: t.add(const Duration(minutes: 5))),
    ];
    expect(linkGapsTotal(gaps, t.add(const Duration(minutes: 6))),
        const Duration(seconds: 100));
  });

  test(
      'trace summary: a runner not started for this drive never says "No '
      'drive is recording" (audit bug 10)', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final receptions = StreamController<NetReception>.broadcast();
    addTearDown(receptions.close);
    final runner = NetworkTraceRunner(
        radio: FakeMeshRadio(), prefs: prefs, receptions: receptions.stream);
    final map = await db.createCoverageMap(name: 'V', kind: MapKind.network);
    final id =
        await db.createSession(coverageMapId: map, mode: SessionMode.network);
    final session = (await db.getSessionById(id))!;
    expect(runner.decisionText, 'No drive is recording.');
    expect(traceSummaryFor(runner, session), 'Starting…');
    await prefs.setBool(NetworkTraceRunner.prefEnabled, false);
    expect(traceSummaryFor(runner, session), 'Off');
  });
}
