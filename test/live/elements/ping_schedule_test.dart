// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The link meter's countdown (integration pass, 2026-11-27): the schedule
// moves the moment a ping is sent, not on the next 5 s live tick, so
// "NEXT 0:00" never sits after a ping.

import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/active_probe_service.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/live/live_alert.dart';
import 'package:mesh_analyzer/ui/live/elements/element_providers.dart';
import 'package:mesh_analyzer/ui/live/elements/meter_logic.dart';

import '../../fakes/fake_mesh_radio.dart';

void main() {
  test('the schedule follows each ping sent at once, with no tick', () {
    fakeAsync((async) {
      final start = DateTime(2026, 11, 27, 10);
      DateTime now() => start.add(async.elapsed);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final radio = FakeMeshRadio();
      final probe = ActiveProbeService(
          db: db, radio: radio, gps: GpsService(), clock: now);

      late Session session;
      () async {
        final baseId = await db.upsertNode(nodeId: 2);
        final mapId =
            await db.createCoverageMap(name: 'm', baseNodeId: baseId);
        final id = await db.createSession(coverageMapId: mapId);
        session = (await db.getSessionById(id))!;
      }();
      async.flushMicrotasks();
      probe.start(sessionId: session.id, baseMeshNodeId: 2, intervalSec: 60);

      final container = ProviderContainer(overrides: [
        activeProbeServiceProvider.overrideWithValue(probe),
        activeSessionProvider.overrideWith((ref) => Stream.value(session)),
        // No tick at all: the schedule must move without one.
        liveTickProvider.overrideWith((ref) => const Stream.empty()),
      ]);
      final seen = <PingSchedule?>[];
      container.listen<PingSchedule?>(
          linkPingScheduleProvider, (_, s) => seen.add(s),
          fireImmediately: true);
      async.flushMicrotasks();

      final first = container.read(linkPingScheduleProvider);
      expect(first?.intervalSec, 60);
      expect(first?.nextAt, start.add(const Duration(seconds: 60)));

      // The first ping goes out at 60 s: the next one is due at 120 s,
      // straight away (well inside one 5 s tick).
      async.elapse(const Duration(seconds: 60));
      final after = container.read(linkPingScheduleProvider);
      expect(after?.nextAt, start.add(const Duration(seconds: 120)));
      expect(after?.countdown(now()), const Duration(seconds: 60));
      expect(seen.last?.nextAt, start.add(const Duration(seconds: 120)));

      // Stopped: no schedule.
      probe.stop();
      async.flushMicrotasks();
      expect(container.read(linkPingScheduleProvider), isNull);

      container.dispose();
      probe.dispose();
      radio.dispose();
      db.close();
      async.flushMicrotasks();
    });
  });
}
