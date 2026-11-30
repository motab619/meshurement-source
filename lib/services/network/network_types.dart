// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math';

import '../../data/database/app_database.dart';
import '../../utils/constants.dart';

/// Plain inputs shared by the Network Mode services
/// (`docs/design/network-mode.md`, phases 3 and 4). Nothing here reads the
/// database: callers turn rows into these ([NetReception.fromEvent]).

/// One packet heard during a Network drive.
class NetReception {
  /// The drive (session) it was heard in.
  final int sessionId;
  final DateTime time;

  /// Mesh node number of the sender (`packet_events.from_node_num`).
  final int fromNodeNum;

  /// Relays it passed (`hop_count`; 0 = heard from the sender itself).
  final int hops;

  /// Last byte of the node whose transmission we heard (`relay_node`),
  /// null when the firmware didn't say (before 2.6).
  final int? relayNode;

  /// The hop limit the sender started the packet with (`hop_start`, 1 to
  /// 7); null when the firmware didn't say.
  final int? hopStart;

  final double? snr;
  final int? rssi;

  /// The phone's position when it was heard; null without a fix.
  final double? lat, lon;

  /// GPS accuracy (m) of that position, null when unknown.
  final double? accuracyM;

  const NetReception({
    this.sessionId = 0,
    required this.time,
    required this.fromNodeNum,
    this.hops = 0,
    this.relayNode,
    this.hopStart,
    this.snr,
    this.rssi,
    this.lat,
    this.lon,
    this.accuracyM,
  });

  bool get direct => hops == 0;
  bool get hasPosition => lat != null && lon != null;

  /// A received row as a reception, or null when the row is not one: not
  /// received (tx/ack), no sender number, heard over MQTT, or not a signal
  /// sample at the phone (`SourceKind.notSamples`: trace routes, misses,
  /// log-only packets, late replies).
  static NetReception? fromEvent(PacketEvent e) {
    if (e.direction != PacketDirection.rx) return null;
    if (e.viaMqtt) return null;
    if (SourceKind.notSamples.contains(e.sourceKind)) return null;
    final from = e.fromNodeNum;
    if (from == null) return null;
    return NetReception(
      sessionId: e.sessionId,
      time: e.timestamp,
      fromNodeNum: from,
      hops: e.hopCount,
      relayNode: e.relayNode,
      hopStart: e.hopStart,
      snr: e.rxSnr,
      rssi: e.rxRssi,
      lat: e.rxLat,
      lon: e.rxLon,
      accuracyM: e.gpsAccuracy,
    );
  }

  @override
  String toString() => 'NetReception(!${fromNodeNum.toRadixString(16)} '
      'hops $hops relay ${relayNode?.toRadixString(16)} snr $snr @ $time)';
}

/// One GPS fix of a drive's track.
class TrackFix {
  final int sessionId;
  final DateTime time;
  final double lat, lon;

  /// Horizontal accuracy (m); null = unknown, treated as usable.
  final double? accuracyM;

  const TrackFix({
    this.sessionId = 0,
    required this.time,
    required this.lat,
    required this.lon,
    this.accuracyM,
  });

  @override
  String toString() => 'TrackFix(${lat.toStringAsFixed(5)}, '
      '${lon.toStringAsFixed(5)} @ $time)';
}

/// A stretch of time, start inclusive, end exclusive.
class TimeSpan {
  final DateTime start, end;
  const TimeSpan(this.start, this.end);

  Duration get duration => end.difference(start);
  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  @override
  String toString() => 'TimeSpan($start → $end)';
}

/// One Network drive (session) and what it recorded.
class NetworkDrive {
  final int sessionId;

  /// When the session started and ended; [end] null = still recording
  /// (the last fix or reception then stands in).
  final DateTime start;
  final DateTime? end;

  /// The GPS track (any order).
  final List<TrackFix> track;

  /// Every reception (any order; non-paintable ones too: they count for the
  /// hop mix).
  final List<NetReception> receptions;

  /// When the phone ↔ node Bluetooth link was down.
  final List<TimeSpan> linkDown;

  const NetworkDrive({
    required this.sessionId,
    required this.start,
    this.end,
    this.track = const [],
    this.receptions = const [],
    this.linkDown = const [],
  });

  /// [end], else the latest fix or reception, else [start].
  DateTime get effectiveEnd {
    if (end != null) return end!;
    var last = start;
    for (final f in track) {
      if (f.time.isAfter(last)) last = f.time;
    }
    for (final r in receptions) {
      if (r.time.isAfter(last)) last = r.time;
    }
    return last;
  }

  Duration get duration => effectiveEnd.difference(start);
}

/// The Network Mode window (§4 Q2, D4): a track point or route step is
/// credited with a paintable reception heard within this time ...
const networkWindow = Duration(seconds: 60);

/// ... and this distance (metres) of it.
const networkWindowM = 500.0;

const _earthRadiusM = 6371008.8;

/// Great-circle distance in metres (haversine).
double geoDistanceM(double lat1, double lon1, double lat2, double lon2) {
  const rad = pi / 180;
  final dLat = (lat2 - lat1) * rad;
  final dLon = (lon2 - lon1) * rad;
  final a = sin(dLat / 2) * sin(dLat / 2) +
      cos(lat1 * rad) * cos(lat2 * rad) * sin(dLon / 2) * sin(dLon / 2);
  return 2 * _earthRadiusM * asin(min(1.0, sqrt(a)));
}

/// Metres per mile, for nodes per mile.
const metresPerMile = 1609.344;
