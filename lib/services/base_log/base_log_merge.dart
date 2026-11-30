// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Merging an imported base log with the walker's sessions (test mesh
// requirements §4, phase T4; Pro). Pure: the walker's recorded rows are
// never rewritten, the merged view is derived each time, so deleting the
// import undoes it.
//
// Join keys: a hop probe by run id + seq (and the
// walker's node), anything else by (from_node_num, mesh_packet_id), both
// within ±12 h of the walker's send time (a run id or packet id can come
// round again). For each lost ping the log covers: "the base heard it"
// (the out leg arrived, the answer was lost) or "the base never heard
// it"; for the first kind, the out leg as the base heard it.

import 'dart:math' as math;

import '../../data/database/app_database.dart';
import '../../data/database/base_log_queries.dart';
import '../../utils/constants.dart';
import 'base_log_model.dart';

/// How far apart the walker's send and the base's receive may be and
/// still be the same probe.
const mergeTimeSlack = Duration(hours: 12);

enum LostPingKind {
  /// The base heard the ping; its answer (or receipt) never came back.
  baseHeard,

  /// The base never heard the ping.
  baseNeverHeard,
}

/// One lost ping, as the base log explains it.
class LostPingExplained {
  final int txEventId;
  final LostPingKind kind;

  /// The out leg as the base heard it (only for [LostPingKind.baseHeard]).
  final DateTime? baseRxAt;
  final double? uplinkSnr;
  final int? uplinkRssi;
  final int? uplinkHopCount;
  final int? uplinkRelay;

  const LostPingExplained({
    required this.txEventId,
    required this.kind,
    this.baseRxAt,
    this.uplinkSnr,
    this.uplinkRssi,
    this.uplinkHopCount,
    this.uplinkRelay,
  });
}

/// A walker's ping, as the merge needs it.
class MergePing {
  final int txEventId;
  final DateTime sentAt;
  final int? fromNodeNum;
  final int? seq;
  final int? meshPacketId;

  /// `AckStatus` of the ping.
  final String status;

  const MergePing({
    required this.txEventId,
    required this.sentAt,
    required this.status,
    this.fromNodeNum,
    this.seq,
    this.meshPacketId,
  });

  /// Lost: on air with no reply from the base (a relay-only receipt
  /// counts as lost, requirements §15).
  bool get lost => AckStatus.isNoReply(status) || status == AckStatus.implicit;
}

/// The merged picture of one session and the imported logs that overlap it.
class SessionMerge {
  final int sessionId;
  final DateTime sessionStart;
  final DateTime sessionEnd;

  /// The part of the session the logs cover (null: none).
  final DateTime? coverFrom;
  final DateTime? coverTo;

  /// Lost pings inside the covered part, explained, by tx event id.
  final Map<int, LostPingExplained> lost;

  /// Lost pings in the session, and how many fell outside the logs or
  /// couldn't be matched (MeshCore link checks, no packet id).
  final int lostTotal;
  final int lostOutside;
  final int lostUnmatched;

  /// The base's view of the frequency over the covered part.
  final double? busyMedianPct;
  final double? busyMaxPct;
  final int strangers;
  final double? unreadableShare;
  final int? noiseFloorDbm;

  /// Names of the logs used.
  final List<BaseLog> logs;

  const SessionMerge({
    required this.sessionId,
    required this.sessionStart,
    required this.sessionEnd,
    required this.coverFrom,
    required this.coverTo,
    required this.lost,
    required this.lostTotal,
    required this.lostOutside,
    required this.lostUnmatched,
    required this.busyMedianPct,
    required this.busyMaxPct,
    required this.strangers,
    required this.unreadableShare,
    required this.noiseFloorDbm,
    required this.logs,
  });

  int get baseHeard =>
      lost.values.where((l) => l.kind == LostPingKind.baseHeard).length;
  int get baseNeverHeard =>
      lost.values.where((l) => l.kind == LostPingKind.baseNeverHeard).length;

  /// The covered share of the session, 0..1.
  double get coverage {
    final from = coverFrom, to = coverTo;
    if (from == null || to == null) return 0;
    final all = sessionEnd.difference(sessionStart).inSeconds;
    if (all <= 0) return 1;
    return (to.difference(from).inSeconds / all).clamp(0.0, 1.0);
  }

  /// The log covers the whole session (within a minute either end).
  bool get coversAll {
    final from = coverFrom, to = coverTo;
    return from != null &&
        to != null &&
        !from.isAfter(sessionStart.add(const Duration(minutes: 1))) &&
        !to.isBefore(sessionEnd.subtract(const Duration(minutes: 1)));
  }

  /// The one sentence (never null): what the log says about the lost
  /// pings it covers.
  String get sentence {
    final n = lost.length;
    final heard = baseHeard;
    final never = baseNeverHeard;
    if (n == 0) {
      return lostTotal == 0
          ? 'No pings were lost in this session; the base log shows the '
              'frequency it worked on.'
          : 'None of the $lostTotal lost pings fall inside the base log, so '
              'it can\'t say which way they were lost.';
    }
    final of = 'Of $n lost ping${n == 1 ? '' : 's'}';
    if (heard == 0) {
      return '$of the base heard none: the way out (you → base) is the '
          'weak side.';
    }
    if (never == 0) {
      return '$of the base heard ${heard == 1 ? 'it' : 'all $heard'}: the '
          'way back (base → you) is the weak side.';
    }
    if (heard > never) {
      return '$of the base heard $heard: the way back is the weak side.';
    }
    if (never > heard) {
      return '$of the base heard only $heard: the way out is the weak side.';
    }
    return '$of the base heard $heard: both directions lose pings.';
  }
}

/// [a] or [b], whichever is later / earlier.
DateTime _max(DateTime a, DateTime b) => a.isAfter(b) ? a : b;
DateTime _min(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

bool _near(DateTime a, DateTime b) => a.difference(b).abs() <= mergeTimeSlack;

/// Merge [pings] of one session with the imported [logs] (pure).
/// [runId] is the session's hop probe run id (null: classic only);
/// [joinable] false for sessions the base log can't match (MeshCore).
SessionMerge mergeSession({
  required int sessionId,
  required DateTime sessionStart,
  required DateTime sessionEnd,
  required int? runId,
  required List<MergePing> pings,
  required List<BaseLogData> logs,
  bool joinable = true,
}) {
  // The covered part: the union's hull of each log's overlap, clipped to
  // the session (logs rarely overlap each other).
  DateTime? from, to;
  final used = <BaseLogData>[];
  for (final d in logs) {
    final ls = d.log.startedAt;
    final le = d.log.endedAt ?? sessionEnd;
    final f = _max(ls, sessionStart);
    final t = _min(le, sessionEnd);
    if (t.isBefore(f)) continue;
    used.add(d);
    from = from == null ? f : _min(from, f);
    to = to == null ? t : _max(to, t);
  }
  bool covered(DateTime t) => used.any((d) =>
      !t.isBefore(d.log.startedAt) && !t.isAfter(d.log.endedAt ?? sessionEnd));

  // Join indexes.
  final probes = <(int, int), List<BaseLogProbe>>{};
  final packets = <(int, int), List<BaseLogPacket>>{};
  for (final d in used) {
    for (final p in d.probes) {
      probes.putIfAbsent((p.runId, p.seq), () => []).add(p);
    }
    for (final p in d.packets) {
      final id = p.meshPacketId;
      if (id != null) packets.putIfAbsent((p.fromNodeNum, id), () => []).add(p);
    }
  }

  final explained = <int, LostPingExplained>{};
  var total = 0, outside = 0, unmatched = 0;
  for (final ping in pings) {
    if (!ping.lost) continue;
    total++;
    if (!covered(ping.sentAt)) {
      outside++;
      continue;
    }
    if (!joinable ||
        ping.fromNodeNum == null ||
        ((runId == null || ping.seq == null) && ping.meshPacketId == null)) {
      unmatched++;
      continue;
    }
    BaseLogProbe? probe;
    if (runId != null && ping.seq != null) {
      for (final p in probes[(runId, ping.seq!)] ?? const <BaseLogProbe>[]) {
        if (p.fromNodeNum == ping.fromNodeNum &&
            _near(p.timestamp, ping.sentAt)) {
          probe = p;
          break;
        }
      }
    }
    BaseLogPacket? packet;
    if (probe == null && ping.meshPacketId != null) {
      for (final p in packets[(ping.fromNodeNum!, ping.meshPacketId!)] ??
          const <BaseLogPacket>[]) {
        if (_near(p.timestamp, ping.sentAt)) {
          packet = p;
          break;
        }
      }
    }
    explained[ping.txEventId] = probe != null
        ? LostPingExplained(
            txEventId: ping.txEventId,
            kind: LostPingKind.baseHeard,
            baseRxAt: probe.timestamp,
            uplinkSnr: probe.rxSnr,
            uplinkRssi: probe.rxRssi,
            uplinkHopCount: probe.hopCount,
            uplinkRelay: probe.relayNode,
          )
        : packet != null
            ? LostPingExplained(
                txEventId: ping.txEventId,
                kind: LostPingKind.baseHeard,
                baseRxAt: packet.timestamp,
                uplinkSnr: packet.rxSnr,
                uplinkRssi: packet.rxRssi,
                uplinkHopCount: packet.hopCount,
                uplinkRelay: packet.relayNode,
              )
            : LostPingExplained(
                txEventId: ping.txEventId,
                kind: LostPingKind.baseNeverHeard,
              );
  }

  // The base's view of the frequency over the covered part.
  final busy = <double>[];
  final strangers = <int>{};
  final counters = <CounterPoint>[];
  final noise = <int>[];
  final packetTimes = <DateTime>[];
  if (from != null && to != null) {
    bool inCover(DateTime t) => !t.isBefore(from!) && !t.isAfter(to!);
    for (final d in used) {
      for (final m in d.minutes) {
        if (inCover(m.minuteStart) && m.channelUtilPct != null) {
          busy.add(m.channelUtilPct!);
        }
      }
      for (final p in d.packets) {
        if (!inCover(p.timestamp)) continue;
        packetTimes.add(p.timestamp);
        if (p.stranger == true) strangers.add(p.fromNodeNum);
      }
      for (final c in d.counters) {
        if (!inCover(c.timestamp)) continue;
        if (c.noiseFloorDbm != null) noise.add(c.noiseFloorDbm!);
        counters.add(CounterPoint(
          at: c.timestamp,
          uptimeS: c.uptimeS,
          packetsRx: c.packetsRx,
          packetsRxBad: c.packetsRxBad,
          rxDupe: c.rxDupe,
        ));
      }
    }
    // No minute rows: the counters' figure.
    if (busy.isEmpty) {
      for (final d in used) {
        for (final c in d.counters) {
          if (inCover(c.timestamp) && c.channelUtilPct != null) {
            busy.add(c.channelUtilPct!);
          }
        }
      }
    }
  }
  counters.sort((a, b) => a.at.compareTo(b.at));
  final meshtastic =
      used.every((d) => (d.log.protocol ?? 'meshtastic') == 'meshtastic');
  final unreadable = meshtastic
      ? unreadableShareOver(
          counters,
          (a, b) =>
              packetTimes.where((t) => !t.isBefore(a) && t.isBefore(b)).length)
      : null;
  final nf = median(noise);

  return SessionMerge(
    sessionId: sessionId,
    sessionStart: sessionStart,
    sessionEnd: sessionEnd,
    coverFrom: from,
    coverTo: to,
    lost: explained,
    lostTotal: total,
    lostOutside: outside,
    lostUnmatched: unmatched,
    busyMedianPct: median(busy),
    busyMaxPct: busy.isEmpty ? null : busy.reduce(math.max),
    strangers: strangers.length,
    unreadableShare: unreadable,
    noiseFloorDbm: nf?.round(),
    logs: [for (final d in used) d.log],
  );
}

/// Loads what [mergeSession] needs from the database.
class BaseLogMergeService {
  BaseLogMergeService(this._db);
  final AppDatabase _db;

  /// The merge for [sessionId], or null when no imported log overlaps it.
  Future<SessionMerge?> forSession(int sessionId) async {
    final s = await _db.getSessionById(sessionId);
    if (s == null) return null;
    return _merge(s);
  }

  /// The lost-ping explanations of every session of map [mapId], by tx
  /// event id (the map's dots).
  Future<Map<int, LostPingExplained>> lostForMap(int mapId) async {
    final out = <int, LostPingExplained>{};
    for (final s in await _db.getSessionsForMap(mapId)) {
      final m = await _merge(s);
      if (m != null) out.addAll(m.lost);
    }
    return out;
  }

  /// Sessions of map [mapId] that an imported log overlaps.
  Future<Set<int>> sessionsWithLogs(int mapId) async {
    final out = <int>{};
    for (final s in await _db.getSessionsForMap(mapId)) {
      final end = s.endedAt ?? DateTime.now();
      if ((await _db.importedBaseLogsOverlapping(s.startedAt, end))
          .isNotEmpty) {
        out.add(s.id);
      }
    }
    return out;
  }

  Future<SessionMerge?> _merge(Session s) async {
    final end = s.endedAt ?? DateTime.now();
    final logs = await _db.importedBaseLogsOverlapping(s.startedAt, end);
    if (logs.isEmpty) return null;
    final data = [for (final l in logs) await _db.getBaseLogData(l.id)];
    final corr = await _db.getPingsForSession(s.id);
    final events = await _db.getEventsForSession(s.id,
        includeMisses: true, includeRelayed: true);
    final byId = {for (final e in events) e.id: e};
    final pings = <MergePing>[
      for (final c in corr.values)
        if (byId[c.txEventId] case final tx?)
          MergePing(
            txEventId: tx.id,
            sentAt: tx.timestamp,
            status: c.ackStatus,
            fromNodeNum: tx.fromNodeNum,
            seq: tx.seq,
            meshPacketId: tx.meshPacketId,
          ),
    ];
    return mergeSession(
      sessionId: s.id,
      sessionStart: s.startedAt,
      sessionEnd: end,
      runId: s.runId,
      pings: pings,
      logs: data,
      joinable: s.protocol != 'meshcore',
    );
  }
}
