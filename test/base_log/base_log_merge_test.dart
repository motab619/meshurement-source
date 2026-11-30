// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Merging an imported base log with the walker's sessions: lost pongs
// split into "the base heard it" and "the base never heard it", out-leg
// fill-ins, a duplicate import, partial overlap, and deleting the import
// undoes it (the walker's rows are never touched).

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/base_log_queries.dart';
import 'package:mesh_analyzer/services/base_log/base_log_merge.dart';
import 'package:mesh_analyzer/services/base_log/meshlog_file.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import 'log_seed.dart';
import 'walker_seed.dart';

void main() {
  late AppDatabase logger;
  late AppDatabase walker;
  final t0 = DateTime.utc(2026, 11, 20, 10);

  setUp(() {
    logger = AppDatabase.forTesting(NativeDatabase.memory());
    walker = AppDatabase.forTesting(NativeDatabase.memory());
  });
  tearDown(() async {
    await logger.close();
    await walker.close();
  });

  Future<int> importLog(
      {List<int> seqs = const [1, 2, 3],
      List<int> packetIds = const [],
      DateTime? start,
      DateTime? end,
      int runId = 0xbeef}) async {
    final id = await seedLog(logger,
        seqs: seqs, packetIds: packetIds, start: start, end: end, runId: runId);
    final r = await importMeshlog(
        walker, encodeMeshlog(await logger.getBaseLogData(id)),
        installId: 'walker-phone');
    return r.logId;
  }

  test('lost pongs: the base heard some, never heard others', () async {
    final (_, session, tx) = await seedWalker(walker,
        start: t0,
        length: const Duration(minutes: 50),
        pings: const [
          SeedPing(1, AckStatus.received, seq: 1),
          SeedPing(2, AckStatus.received, seq: 2),
          SeedPing(3, AckStatus.timeout, seq: 3), // base heard (log seq 3)
          SeedPing(4, AckStatus.timeout, seq: 4), // never heard
          SeedPing(5, AckStatus.implicit, seq: 5), // relay only: lost
          SeedPing(6, AckStatus.throttled, seq: 6), // never on air
        ]);
    await importLog();
    final m = (await BaseLogMergeService(walker).forSession(session))!;
    expect(m.lostTotal, 3);
    expect(m.lost.keys, unorderedEquals([tx[3], tx[4], tx[5]]));
    final heard = m.lost[tx[3]]!;
    expect(heard.kind, LostPingKind.baseHeard);
    // The out leg as the base heard it fills in for the lost pong.
    expect(heard.uplinkSnr, -6.25);
    expect(heard.uplinkRssi, -104);
    expect(heard.uplinkHopCount, 1);
    expect(heard.uplinkRelay, 0x3f);
    expect(m.lost[tx[4]]!.kind, LostPingKind.baseNeverHeard);
    expect(m.lost[tx[4]]!.uplinkSnr, isNull);
    expect(m.baseHeard, 1);
    expect(m.baseNeverHeard, 2);
    expect(m.sentence,
        'Of 3 lost pings the base heard only 1: the way out is the weak side.');
    expect(m.coversAll, isTrue);
    // The base's view of the frequency.
    expect(m.busyMedianPct, 12.0);
    expect(m.strangers, 1);
    expect(m.noiseFloorDbm, -110);
    expect(m.unreadableShare, isNotNull);

    // The walker's rows are unchanged: nothing was written to them.
    final pings = await walker.getPingsForSession(session);
    expect(pings[tx[3]]!.ackStatus, AckStatus.timeout);
    final events = await walker.getEventsForSession(session);
    expect(events.every((e) => e.uplinkSnr == null), isTrue);
  });

  test('the way back is the weak side when the base heard most', () async {
    final (_, session, _) = await seedWalker(walker,
        start: t0,
        length: const Duration(minutes: 30),
        pings: const [
          SeedPing(1, AckStatus.timeout, seq: 1),
          SeedPing(2, AckStatus.timeout, seq: 2),
          SeedPing(3, AckStatus.timeout, seq: 3),
          SeedPing(4, AckStatus.timeout, seq: 4),
        ]);
    await importLog();
    final m = (await BaseLogMergeService(walker).forSession(session))!;
    expect(m.sentence,
        'Of 4 lost pings the base heard 3: the way back is the weak side.');
  });

  test('classic pings join by (from, packet id)', () async {
    final (_, session, tx) = await seedWalker(walker,
        start: t0,
        length: const Duration(minutes: 20),
        runId: null,
        pings: const [
          SeedPing(5, 'error:MAX_RETRANSMIT', packetId: 77),
          SeedPing(6, AckStatus.timeout, packetId: 78),
        ]);
    await importLog(seqs: const [], packetIds: [77]);
    final m = (await BaseLogMergeService(walker).forSession(session))!;
    expect(m.lost[tx[5]]!.kind, LostPingKind.baseHeard);
    expect(m.lost[tx[5]]!.uplinkSnr, -7.5);
    expect(m.lost[tx[6]]!.kind, LostPingKind.baseNeverHeard);
  });

  test('a run id from another day does not match (±12 h)', () async {
    final (_, session, tx) = await seedWalker(walker,
        start: t0,
        length: const Duration(minutes: 20),
        pings: const [SeedPing(3, AckStatus.timeout, seq: 3)]);
    // Same run id and seq, two days earlier: a log that doesn't cover
    // the session is not even used.
    await importLog(start: t0.subtract(const Duration(days: 2)));
    expect(await BaseLogMergeService(walker).forSession(session), isNull);
    // Covering the session, but its probe 3 was heard 2 days off.
    final m = mergeSession(
      sessionId: session,
      sessionStart: t0,
      sessionEnd: t0.add(const Duration(minutes: 20)),
      runId: 0xbeef,
      pings: [
        MergePing(
            txEventId: tx[3]!,
            sentAt: t0.add(const Duration(minutes: 3)),
            status: AckStatus.timeout,
            fromNodeNum: walkerNode,
            seq: 3),
      ],
      logs: [
        await walker
            .getBaseLogData((await walker.watchBaseLogs().first).single.log.id)
      ]
          .map((d) => BaseLogData(
              log: d.log.copyWith(
                  startedAt: t0,
                  endedAt: Value(t0.add(const Duration(hours: 1)))),
              packets: d.packets,
              probes: d.probes,
              counters: d.counters,
              minutes: d.minutes))
          .toList(),
    );
    expect(m.lost[tx[3]]!.kind, LostPingKind.baseNeverHeard);
  });

  test('partial overlap says what the log covers', () async {
    final (_, session, tx) = await seedWalker(walker,
        start: t0,
        length: const Duration(minutes: 120),
        pings: const [
          SeedPing(3, AckStatus.timeout, seq: 3),
          SeedPing(90, AckStatus.timeout, seq: 90),
        ]);
    await importLog(); // 10:00–11:00
    final m = (await BaseLogMergeService(walker).forSession(session))!;
    expect(m.coversAll, isFalse);
    expect(m.coverage, closeTo(0.5, 0.01));
    expect(
        m.coverTo!.isAtSameMomentAs(t0.add(const Duration(hours: 1))), isTrue);
    expect(m.lostTotal, 2);
    expect(m.lostOutside, 1);
    expect(m.lost.keys, [tx[3]]);
    expect(m.sentence, startsWith('Of 1 lost ping the base heard it'));
  });

  test('a duplicate import changes nothing; deleting it undoes the merge',
      () async {
    final (mapId, session, tx) = await seedWalker(walker,
        start: t0,
        length: const Duration(minutes: 30),
        pings: const [SeedPing(3, AckStatus.timeout, seq: 3)]);
    final id = await seedLog(logger);
    final bytes = encodeMeshlog(await logger.getBaseLogData(id));
    await importMeshlog(walker, bytes, installId: 'walker-phone');
    // The same log again.
    await importMeshlog(walker, bytes, installId: 'walker-phone');
    expect(await walker.watchBaseLogs().first, hasLength(1));
    final service = BaseLogMergeService(walker);
    expect((await service.lostForMap(mapId)).keys, [tx[3]]);
    expect(await service.sessionsWithLogs(mapId), {session});
    final log = (await walker.watchBaseLogs().first).single.log;
    await walker.deleteBaseLog(log.id);
    expect(await service.forSession(session), isNull);
    expect(await service.lostForMap(mapId), isEmpty);
  });

  test('MeshCore sessions: lost link checks are not matched', () async {
    final (_, session, _) = await seedWalker(walker,
        start: t0,
        length: const Duration(minutes: 30),
        protocol: 'meshcore',
        runId: null,
        pings: const [SeedPing(3, AckStatus.timeout)]);
    await importLog();
    final m = (await BaseLogMergeService(walker).forSession(session))!;
    expect(m.lost, isEmpty);
    expect(m.lostUnmatched, 1);
    expect(m.sentence, isNotEmpty);
  });
}
