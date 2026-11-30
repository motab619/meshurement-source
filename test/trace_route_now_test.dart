// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// "Trace route now" (test mesh requirements §5): to the session's base,
// hop limit from the relays, never on the public channel, one at a time and
// one per 30 s, shown as text and saved as a trace route row.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/trace_route_now.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_mesh_radio.dart';

const baseNum = 0x0000BA5E, solar = 0xA1B2C329, me = 1;

void main() {
  group('route text', () {
    String name(int n) => switch (n) {
          baseNum => 'Base',
          solar => 'Solar',
          _ => '!${n.toRadixString(16)}',
        };

    test('out and back through a relay', () {
      const r = TracerouteResult(
        target: baseNum,
        route: [solar],
        snrTowards: [6.25, -2],
        routeBack: [solar],
        snrBack: [3, -0.75],
        roundTrip: Duration(seconds: 4),
      );
      expect(traceRouteOutLine(r, name), 'You → Solar (6 dB) → Base (−2 dB)');
      expect(traceRouteBackLine(r, name), 'Base → Solar (3 dB) → You (−1 dB)');
      expect(snrHopsText(r.snrTowards), '6.25;-2');
      expect(snrHopsText(r.snrBack), '3;-0.75');
    });

    test('direct, an unrecorded hop, an unknown SNR, no way back', () {
      const r = TracerouteResult(
        target: baseNum,
        route: [null],
        snrTowards: [null, 4],
        roundTrip: Duration(seconds: 2),
      );
      expect(traceRouteOutLine(r, name), 'You → ? → Base (4 dB)');
      expect(traceRouteBackLine(r, name), isNull);
      expect(snrHopsText(r.snrTowards), '?;4');
      expect(snrHopsText(const []), isNull);
    });

    test('hop limit: one per relay, 1 to 3', () {
      expect(traceHopLimit(0), 1);
      expect(traceHopLimit(2), 2);
      expect(traceHopLimit(6), 3);
    });

    test('failures in words', () {
      expect(traceFailureText('TIMEOUT'),
          'No answer from the base (trace route timed out).');
      expect(traceFailureText('NO_CHANNEL'), 'Trace route failed (NO_CHANNEL).');
    });
  });

  group('TraceRouteNow', () {
    late AppDatabase db;
    late FakeMeshRadio radio;
    late RadioRoles roles;
    late Session session;
    late DateTime now;
    late List<(int, int?)> calls;
    late Completer<TracerouteResult> answer;
    late TraceRouteNow tracer;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      roles = RadioRoles(await SharedPreferences.getInstance());
      await roles.putRelay(
          const RelayNode(nodeNum: solar, name: 'Solar', index: 1));
      db = AppDatabase.forTesting(NativeDatabase.memory());
      radio = FakeMeshRadio(myNodeId: me);
      final baseRow = await db.upsertNode(nodeId: baseNum, longName: 'Base');
      final mapId = await db.createCoverageMap(name: 'Park');
      final sid =
          await db.createSession(coverageMapId: mapId, baseNodeId: baseRow);
      session = (await db.getSessionById(sid))!;
      now = DateTime(2026, 11, 20, 10);
      calls = [];
      answer = Completer();
      tracer = TraceRouteNow(
        db: db,
        radio: radio,
        roles: roles,
        clock: () => now,
        position: () => (lat: 33.7, lon: -116.2, alt: null, accuracy: 4.0),
        trace: (target, {hopLimit}) {
          calls.add((target, hopLimit));
          return answer.future;
        },
      );
    });

    tearDown(() async {
      await radio.dispose();
      await db.close();
    });

    test('traces the base with one hop per relay and saves the row',
        () async {
      final run = tracer.run(session);
      await Future<void>.delayed(Duration.zero);
      expect(tracer.running, isTrue);
      expect(tracer.blocker(session), 'A trace route is running.');
      answer.complete(const TracerouteResult(
        target: baseNum,
        route: [solar],
        snrTowards: [6, -2],
        routeBack: [],
        snrBack: [-1],
        roundTrip: Duration(seconds: 3),
      ));
      final r = (await run)!;
      expect(calls, [(baseNum, 1)]);
      expect(r.text, 'You → Solar (6 dB) → Base (−2 dB)\nBase → You (−1 dB)');
      expect(tracer.running, isFalse);

      final rows = await db.getEventsForSession(session.id,
          includeMisses: true, includeRelayed: true);
      final row = rows.single;
      expect(row.sourceKind, SourceKind.traceroute);
      expect(row.packetType, PacketType.traceroute);
      expect(row.routeOut, 'You → Solar (6 dB) → Base (−2 dB)');
      expect(row.routeBack, 'Base → You (−1 dB)');
      expect(row.snrOutHops, '6;-2');
      expect(row.snrBackHops, '-1');
      expect(row.uplinkHopCount, 1);
      expect(row.hopCount, 0);
      expect(row.fromNodeNum, baseNum);
      expect(row.toNodeNum, me);
      expect((row.rxLat, row.rxLon), (33.7, -116.2));
      expect(row.traceError, isNull);
      // Not a sample: Base Mode reads leave it out.
      expect(await db.getEventsForSession(session.id), isEmpty);
    });

    test('a failed trace is saved with its reason', () async {
      answer.complete(const TracerouteResult.failed(baseNum, 'TIMEOUT'));
      final r = (await tracer.run(session))!;
      expect(r.text, 'No answer from the base (trace route timed out).');
      final row = (await db.getEventsForSession(session.id,
              includeMisses: true))
          .single;
      expect(row.traceError, 'TIMEOUT');
      expect(row.routeOut, isNull);
    });

    test('at most one every 30 s', () async {
      answer.complete(const TracerouteResult.failed(baseNum, 'TIMEOUT'));
      await tracer.run(session);
      now = now.add(const Duration(seconds: 12));
      expect(tracer.blocker(session), 'One trace route every 30 s: wait 18 s.');
      expect(await tracer.run(session), isNull);
      expect(calls, hasLength(1));
      now = now.add(const Duration(seconds: 18));
      expect(tracer.blocker(session), isNull);
    });

    test('never on the public channel, never without a session or link',
        () async {
      radio.onPublicChannel = true;
      expect(tracer.blocker(session), contains('public channel'));
      expect(await tracer.run(session), isNull);
      expect(calls, isEmpty);
      radio.onPublicChannel = false;
      expect(tracer.blocker(null), 'Start a session first.');
      radio.setState(RadioConnectionState.disconnected);
      expect(tracer.blocker(session), 'Connect to your node first.');
    });

    test('MeshCore sessions have no trace route', () async {
      final s = await db.createSession(
          coverageMapId: session.coverageMapId, protocol: 'meshcore');
      expect(tracer.blocker(await db.getSessionById(s)),
          'Trace routes are for Meshtastic nodes.');
    });
  });
}
