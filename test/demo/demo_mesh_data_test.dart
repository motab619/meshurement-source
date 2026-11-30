// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The demo's test mesh and Network Mode data run through the app's own
// analysis: path shares add up, both legs are there and sometimes far
// apart, the base log merge finds both kinds of lost ping, the Field
// Report gets its link lines, and the network summary is sane.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/demo/demo_mesh_seeder.dart';
import 'package:mesh_analyzer/demo/demo_relay_story.dart';
import 'package:mesh_analyzer/demo/demo_seeder.dart';
import 'package:mesh_analyzer/services/base_log/base_log_merge.dart';
import 'package:mesh_analyzer/services/field_report/field_report_loader.dart';
import 'package:mesh_analyzer/services/network/network_drive_loader.dart';
import 'package:mesh_analyzer/services/ping_path.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';

void main() {
  late AppDatabase db;
  late DemoMeshIds ids;

  setUpAll(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.upsertNode(nodeId: DemoSeeder.mobileNodeNum, longName: 'Rover');
    await db.upsertNode(
        nodeId: DemoSeeder.baseNodeNum, longName: 'Cove Trailhead Base');
    ids = await DemoMeshSeeder.run(
      db: db,
      mobileNodeNum: DemoSeeder.mobileNodeNum,
      baseNodeNum: DemoSeeder.baseNodeNum,
      now: DateTime(2026, 11, 20, 18),
    );
  });
  tearDownAll(() => db.close());

  Future<
      ({
        List<PacketEvent> events,
        Map<int, PingCorrelation> pings,
        List<SessionRelay> relays
      })> load(int sid) async => (
        events: await db.getEventsForSession(sid,
            includeMisses: true, includeRelayed: true),
        pings: await db.getPingsForSession(sid),
        relays: await db.getSessionRelays(sid),
      );

  List<PingPath> paths(
      ({
        List<PacketEvent> events,
        Map<int, PingCorrelation> pings,
        List<SessionRelay> relays
      }) s) {
    final byId = {for (final e in s.events) e.id: e};
    return [
      for (final c in s.pings.values)
        pingPathOf(c, c.ackEventId == null ? null : byId[c.ackEventId!],
            s.relays),
    ];
  }

  test('three hop sessions on one map, Solar recorded in two', () async {
    final sessions = await db.getSessionsForMap(ids.relayMapId);
    expect(sessions.map((s) => s.probeKind).toSet(), {'hop'});
    expect(sessions.every((s) => s.runId != null && !s.isActive), isTrue);
    expect((await db.getSessionRelays(ids.noRelay)), isEmpty);
    final ridge = (await db.getSessionRelays(ids.relayRidge)).single;
    final moved = (await db.getSessionRelays(ids.relayMoved)).single;
    expect(ridge.name, 'Solar');
    expect(ridge.positionSource, 'node_gps');
    // Moved more than 50 m (Compare's "relay moved" note).
    expect(
        demoSolarRidge.latitude != moved.lat ||
            demoSolarRidge.longitude != moved.lon,
        isTrue);
  });

  test('path shares add up to 100 and show all three kinds', () async {
    for (final sid in [ids.relayRidge, ids.relayMoved]) {
      final s = await load(sid);
      final shares = relayPathShares(paths(s), s.relays);
      expect(shares.direct + shares.viaAnyRelay + shares.lost, shares.onAir);
      expect(shares.direct, greaterThan(0));
      expect(shares.viaAnyRelay, greaterThan(0));
      expect(shares.lost, greaterThan(0));
      final pct = wholePercents(
          [shares.direct, shares.viaAnyRelay, shares.lost]);
      expect(pct.reduce((a, b) => a + b), 100);
      final sentence = relayPathSummary(shares)!;
      expect(sentence, startsWith('Direct on '));
      expect(sentence, contains('only through Solar'));
      expect(sentence, contains('no contact'));
    }
    // Without the relay: direct or lost only.
    final a = await load(ids.noRelay);
    final sa = relayPathShares(paths(a), a.relays);
    expect(sa.viaAnyRelay, 0);
    expect(sa.lost, greaterThan(sa.direct ~/ 2));
  });

  test('both legs on every direct answer, sometimes 10+ dB apart; '
      'relay-only receipts and mixed paths', () async {
    final scale = MarginScale.forPresetId('MEDIUM_FAST');
    var both = 0, far = 0, implicit = 0, mixed = 0;
    for (final sid in [ids.noRelay, ids.relayRidge, ids.relayMoved]) {
      final s = await load(sid);
      final byId = {for (final e in s.events) e.id: e};
      for (final c in s.pings.values) {
        if (c.ackStatus == AckStatus.implicit) implicit++;
        final ack = c.ackEventId == null ? null : byId[c.ackEventId!];
        if (c.ackStatus != AckStatus.received || ack == null) continue;
        expect(ack.uplinkHopCount, isNotNull);
        if (hasBothLegs(ack, scale)) {
          both++;
          if ((ack.uplinkSnr! - ack.rxSnr!).abs() >= 10) far++;
        }
        if ((ack.uplinkHopCount! > 0) != (ack.hopCount > 0)) mixed++;
        // A relayed leg never carries the base's signal.
        if (ack.hopCount > 0) {
          expect(ack.rxSnr, isNull);
          expect(ack.relayRxSnr, isNotNull);
        }
        if (ack.uplinkHopCount! > 0) expect(ack.uplinkSnr, isNull);
      }
    }
    expect(both, greaterThan(100));
    expect(far, greaterThanOrEqualTo(3));
    expect(implicit, greaterThanOrEqualTo(2));
    expect(mixed, greaterThan(5));
  });

  test('the base log merge finds both kinds of lost ping', () async {
    final merge = BaseLogMergeService(db);
    for (final sid in [ids.noRelay, ids.relayRidge]) {
      final m = (await merge.forSession(sid))!;
      expect(m.coversAll, isTrue);
      expect(m.baseHeard, greaterThan(0));
      expect(m.baseNeverHeard, greaterThan(0));
      expect(m.lostUnmatched, 0);
      expect(m.lost.length, m.lostTotal);
      expect(m.strangers, greaterThanOrEqualTo(3));
      expect(m.busyMedianPct, inInclusiveRange(2, 25));
      expect(m.busyMaxPct, greaterThan(m.busyMedianPct!));
      expect(m.unreadableShare, isNotNull);
      expect(m.noiseFloorDbm, inInclusiveRange(-112, -100));
    }
    // The next day's drive isn't in the log.
    expect(await merge.forSession(ids.relayMoved), isNull);
  });

  test('Field Report of the relay drive has both link lines', () async {
    final d = (await FieldReportLoader(db).session(ids.relayRidge))!;
    expect(d.bothWays?.outMarginDb, isNotNull);
    expect(d.bothWays?.backMarginDb, isNotNull);
    final p = d.paths!;
    expect(p.direct + p.viaRelay + p.lost, p.onAir);
    expect(p.percents.reduce((a, b) => a + b), 100);
  });

  test('network map: two drives, a sane summary', () async {
    final sessions = await db.getSessionsForMap(ids.networkMapId);
    expect(sessions, hasLength(2));
    expect(sessions.every((s) => s.mode == SessionMode.network), isTrue);
    expect(sessions.where((s) => s.recordedWithPro), hasLength(1));
    expect(await db.getLinkGaps(ids.drive1), hasLength(1));
    expect(await db.networkTraceRows(ids.drive1), isNotEmpty);

    final drives = await db.loadNetworkDrives(ids.networkMapId,
        own: {DemoSeeder.mobileNodeNum, DemoSeeder.baseNodeNum});
    final report = await analyzeNetworkMap(drives,
        proSessions: {ids.drive2}, offThread: false);
    final c = report.analysis.combined;
    expect(c.uniqueNodes, inInclusiveRange(15, 25));
    expect(c.coverage.coveredPercent, inInclusiveRange(60, 98));
    // Silent stretches: route where nothing was heard.
    expect(c.coverage.uncoveredM, greaterThan(300));
    expect(c.coverage.radioOfflineM, greaterThan(0)); // the Bluetooth gap
    expect(report.analysis.stopsBySession[ids.drive1], hasLength(2));
    expect(report.nodeCounts[ids.drive1]!.viaRelay, greaterThan(0));
    expect(report.density.maxCount, greaterThan(0));
    expect(c.strongest, isNotNull);
  });
}
