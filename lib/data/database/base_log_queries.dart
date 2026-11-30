// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Queries on the base log tables (schema v14, test mesh T4). Kept out of
// app_database.dart so the base log stays in one place.

import 'package:drift/drift.dart';

import 'app_database.dart';

/// Everything one base log holds (export, merge).
class BaseLogData {
  final BaseLog log;
  final List<BaseLogPacket> packets;
  final List<BaseLogProbe> probes;
  final List<BaseLogCounter> counters;
  final List<BaseLogMinute> minutes;

  const BaseLogData({
    required this.log,
    required this.packets,
    required this.probes,
    required this.counters,
    required this.minutes,
  });
}

/// A base log with its row counts, for lists.
class BaseLogSummary {
  final BaseLog log;
  final int packets;
  final int probes;
  final int counters;
  final int minutes;

  const BaseLogSummary(
      this.log, this.packets, this.probes, this.counters, this.minutes);

  /// Rough size in the database, bytes (for the storage limit).
  int get approxBytes => approxLogBytes(
      packets: packets, probes: probes, counters: counters, minutes: minutes);
}

/// Rough bytes the rows of a log take (SQLite row + index), measured on a
/// test database: good enough for a size limit in hundreds of MB.
int approxLogBytes(
        {int packets = 0, int probes = 0, int counters = 0, int minutes = 0}) =>
    packets * 160 + probes * 120 + counters * 140 + minutes * 260;

extension BaseLogQueries on AppDatabase {
  Future<int> createBaseLog(BaseLogsCompanion log) =>
      into(baseLogs).insert(log);

  Future<BaseLog?> getBaseLog(int id) =>
      (select(baseLogs)..where((l) => l.id.equals(id))).getSingleOrNull();

  Future<BaseLog?> getBaseLogByUuid(String uuid) =>
      (select(baseLogs)..where((l) => l.uuid.equals(uuid))).getSingleOrNull();

  /// The run this device was recording when the app stopped, if any.
  Future<BaseLog?> openBaseLog() => (select(baseLogs)
        ..where((l) => l.endedAt.isNull() & l.imported.equals(false))
        ..orderBy([(l) => OrderingTerm.desc(l.id)])
        ..limit(1))
      .getSingleOrNull();

  /// The newest run recorded on this device.
  Future<BaseLog?> newestOwnBaseLog() => (select(baseLogs)
        ..where((l) => l.imported.equals(false))
        ..orderBy([(l) => OrderingTerm.desc(l.id)])
        ..limit(1))
      .getSingleOrNull();

  Future<void> updateBaseLog(int id, BaseLogsCompanion log) =>
      (update(baseLogs)..where((l) => l.id.equals(id))).write(log);

  Future<void> endBaseLog(int id, DateTime at, {String? reason}) =>
      updateBaseLog(
          id, BaseLogsCompanion(endedAt: Value(at), stopReason: Value(reason)));

  /// Write queued rows in one transaction.
  Future<void> insertBaseLogRows({
    List<BaseLogPacketsCompanion> packets = const [],
    List<BaseLogProbesCompanion> probes = const [],
    List<BaseLogCountersCompanion> counters = const [],
    List<BaseLogMinutesCompanion> minutes = const [],
  }) =>
      batch((b) {
        b.insertAll(baseLogPackets, packets);
        b.insertAll(baseLogProbes, probes);
        b.insertAll(baseLogCounters, counters);
        b.insertAll(baseLogMinutes, minutes);
      });

  /// Our node refused pong [pongPacketId] after its row was written.
  Future<void> markBaseLogProbeRefused(
          int logId, int pongPacketId, String reason) =>
      (update(baseLogProbes)
            ..where((p) =>
                p.logId.equals(logId) & p.pongPacketId.equals(pongPacketId)))
          .write(BaseLogProbesCompanion(
              answered: const Value(false), error: Value(reason)));

  /// The last [limit] probes of log [logId], oldest first.
  Future<List<BaseLogProbe>> recentBaseLogProbes(int logId,
      {int limit = 5000}) async {
    final rows = await (select(baseLogProbes)
          ..where((p) => p.logId.equals(logId))
          ..orderBy([(p) => OrderingTerm.desc(p.id)])
          ..limit(limit))
        .get();
    return rows.reversed.toList();
  }

  Future<BaseLogSummary> baseLogSummary(BaseLog log) async {
    Future<int> count(String table) async {
      final r = await customSelect(
          'SELECT COUNT(*) AS n FROM $table WHERE log_id = ?',
          variables: [Variable.withInt(log.id)]).getSingle();
      return r.read<int>('n');
    }

    return BaseLogSummary(
      log,
      await count('base_log_packets'),
      await count('base_log_probes'),
      await count('base_log_counters'),
      await count('base_log_minutes'),
    );
  }

  /// Every base log, newest first, with counts. Re-emits when logs change.
  Stream<List<BaseLogSummary>> watchBaseLogs({bool? imported}) {
    final q = select(baseLogs)
      ..orderBy([(l) => OrderingTerm.desc(l.startedAt)]);
    if (imported != null) q.where((l) => l.imported.equals(imported));
    return q.watch().asyncMap(
        (logs) async => [for (final l in logs) await baseLogSummary(l)]);
  }

  Future<BaseLogData> getBaseLogData(int id) async {
    final log = (await getBaseLog(id))!;
    return BaseLogData(
      log: log,
      packets: await (select(baseLogPackets)
            ..where((p) => p.logId.equals(id))
            ..orderBy([(p) => OrderingTerm.asc(p.timestamp)]))
          .get(),
      probes: await (select(baseLogProbes)
            ..where((p) => p.logId.equals(id))
            ..orderBy([(p) => OrderingTerm.asc(p.timestamp)]))
          .get(),
      counters: await (select(baseLogCounters)
            ..where((p) => p.logId.equals(id))
            ..orderBy([(p) => OrderingTerm.asc(p.timestamp)]))
          .get(),
      minutes: await (select(baseLogMinutes)
            ..where((p) => p.logId.equals(id))
            ..orderBy([(p) => OrderingTerm.asc(p.minuteStart)]))
          .get(),
    );
  }

  /// Delete log [id] and its rows.
  Future<void> deleteBaseLog(int id) => transaction(() async {
        await (delete(baseLogPackets)..where((p) => p.logId.equals(id))).go();
        await (delete(baseLogProbes)..where((p) => p.logId.equals(id))).go();
        await (delete(baseLogCounters)..where((p) => p.logId.equals(id))).go();
        await (delete(baseLogMinutes)..where((p) => p.logId.equals(id))).go();
        await (delete(baseLogs)..where((l) => l.id.equals(id))).go();
      });

  /// Store an imported log: replaces a log with the same uuid. Returns the
  /// new id.
  Future<int> storeImportedBaseLog({
    required BaseLogsCompanion log,
    required List<BaseLogPacketsCompanion> Function(int logId) packets,
    required List<BaseLogProbesCompanion> Function(int logId) probes,
    required List<BaseLogCountersCompanion> Function(int logId) counters,
    required List<BaseLogMinutesCompanion> Function(int logId) minutes,
  }) =>
      transaction(() async {
        final old = await getBaseLogByUuid(log.uuid.value);
        if (old != null) await deleteBaseLog(old.id);
        final id = await into(baseLogs).insert(log);
        await insertBaseLogRows(
          packets: packets(id),
          probes: probes(id),
          counters: counters(id),
          minutes: minutes(id),
        );
        return id;
      });

  /// Imported logs whose time span overlaps [from]..[to] (an open log runs
  /// to its last row, taken as now).
  Future<List<BaseLog>> importedBaseLogsOverlapping(
      DateTime from, DateTime to) async {
    final logs = await (select(baseLogs)
          ..where((l) =>
              l.imported.equals(true) & l.startedAt.isSmallerOrEqualValue(to)))
        .get();
    return [
      for (final l in logs)
        if (!(l.endedAt ?? DateTime.now()).isBefore(from)) l
    ];
  }

  /// Watch the imported logs (the walker's merge reruns when one comes or
  /// goes).
  Stream<List<BaseLog>> watchImportedBaseLogs() =>
      (select(baseLogs)..where((l) => l.imported.equals(true))).watch();

  /// Probes of [runId] from [fromNodeNum] in logs [logIds].
  Future<List<BaseLogProbe>> baseLogProbesForRun(
          List<int> logIds, int runId, int? fromNodeNum) =>
      (select(baseLogProbes)
            ..where((p) =>
                p.logId.isIn(logIds) &
                p.runId.equals(runId) &
                (fromNodeNum == null
                    ? const Constant(true)
                    : p.fromNodeNum.equals(fromNodeNum))))
          .get();

  /// Packets from [fromNodeNum] with one of [packetIds] in logs [logIds].
  Future<List<BaseLogPacket>> baseLogPacketsWithIds(
      List<int> logIds, int fromNodeNum, List<int> packetIds) async {
    final out = <BaseLogPacket>[];
    for (var i = 0; i < packetIds.length; i += 500) {
      final chunk = packetIds.sublist(i, (i + 500).clamp(0, packetIds.length));
      out.addAll(await (select(baseLogPackets)
            ..where((p) =>
                p.logId.isIn(logIds) &
                p.fromNodeNum.equals(fromNodeNum) &
                p.meshPacketId.isIn(chunk)))
          .get());
    }
    return out;
  }

  /// Rows of logs [logIds] between [from] and [to].
  Future<List<BaseLogCounter>> baseLogCountersBetween(
          List<int> logIds, DateTime from, DateTime to) =>
      (select(baseLogCounters)
            ..where((c) =>
                c.logId.isIn(logIds) & c.timestamp.isBetweenValues(from, to))
            ..orderBy([(c) => OrderingTerm.asc(c.timestamp)]))
          .get();

  Future<List<BaseLogMinute>> baseLogMinutesBetween(
          List<int> logIds, DateTime from, DateTime to) =>
      (select(baseLogMinutes)
            ..where((m) =>
                m.logId.isIn(logIds) & m.minuteStart.isBetweenValues(from, to))
            ..orderBy([(m) => OrderingTerm.asc(m.minuteStart)]))
          .get();

  Future<List<BaseLogPacket>> baseLogPacketsBetween(
          List<int> logIds, DateTime from, DateTime to) =>
      (select(baseLogPackets)
            ..where((p) =>
                p.logId.isIn(logIds) & p.timestamp.isBetweenValues(from, to)))
          .get();
}
