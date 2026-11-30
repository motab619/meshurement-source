// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The connected node's own packet counters (test mesh requirements §4,
// phase T4): what the base logger records next to the packets it hears.
// Meshtastic sends LocalStats to its phone (TELEMETRY_APP from our own
// node, never on air, every 15 min on 2.7.26: DeviceTelemetry.cpp);
// MeshCore answers GET_STATS (core, radio and packet counters). Services
// reach it with `radioAs<RadioCountersSource>(radio)`, so the abstract
// [MeshRadio] (and every test fake of it) stays as it was.

import 'mesh_radio.dart';

/// One counter sample. Every field may be unknown (null), never 0 for
/// unknown: the counters are totals since the node started.
class RadioCounters {
  /// When the phone received the sample.
  final DateTime measuredAt;
  final int? uptimeS;

  /// % of the last minute the frequency was busy, and % of the last hour
  /// our radio transmitted.
  final double? channelUtilPct;
  final double? airUtilTxPct;
  final int? packetsTx;

  /// Every packet received, good and bad.
  final int? packetsRx;
  final int? packetsRxBad;
  final int? rxDupe;
  final int? txRelay;
  final int? txRelayCanceled;
  final int? txDropped;
  final int? onlineNodes;
  final int? totalNodes;

  /// dBm; null when not measured (Meshtastic sends 0 then).
  final int? noiseFloorDbm;

  const RadioCounters({
    required this.measuredAt,
    this.uptimeS,
    this.channelUtilPct,
    this.airUtilTxPct,
    this.packetsTx,
    this.packetsRx,
    this.packetsRxBad,
    this.rxDupe,
    this.txRelay,
    this.txRelayCanceled,
    this.txDropped,
    this.onlineNodes,
    this.totalNodes,
    this.noiseFloorDbm,
  });

  @override
  String toString() => 'RadioCounters(rx $packetsRx, bad $packetsRxBad, '
      'dupe $rxDupe, noise $noiseFloorDbm)';
}

/// A radio that reports its own counters (see the file comment).
abstract interface class RadioCountersSource implements MeshRadio {
  /// Each sample as it arrives.
  Stream<RadioCounters> get counters;

  /// The latest sample since connecting, or null.
  RadioCounters? get lastCounters;
}
