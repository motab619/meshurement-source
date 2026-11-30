// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Test mesh T2 (requirements §6): the estimated coverage layer is about the
// base, so a spot reached only through a relay counts as no direct margin,
// like a timeout; the relay's signal is never a base sample.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/estimate_samples.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';

PacketEvent _ack(int id,
        {int hops = 0,
        double? snr,
        int? rssi,
        double? relaySnr,
        int? relayRssi,
        double? upSnr,
        int? upHops}) =>
    PacketEvent(
      id: id,
      sessionId: 1,
      timestamp: DateTime(2026, 11, 20),
      direction: PacketDirection.ack,
      sourceNodeId: 1,
      rxSnr: snr,
      rxRssi: rssi,
      relayRxSnr: relaySnr,
      relayRxRssi: relayRssi,
      uplinkSnr: upSnr,
      uplinkHopCount: upHops,
      hopCount: hops,
      rxLat: 33.7,
      rxLon: -116.2,
      packetType: PacketType.ack,
      channelIndex: 0,
      viaMqtt: false,
      sourceKind: SourceKind.ack,
    );

PingResult _ping(int txId, String status, int ackId) => PingResult(
      tx: PacketEvent(
        id: txId,
        sessionId: 1,
        timestamp: DateTime(2026, 11, 20),
        direction: PacketDirection.tx,
        sourceNodeId: 1,
        hopCount: 0,
        rxLat: 33.69,
        rxLon: -116.2,
        packetType: PacketType.ping,
        channelIndex: 0,
        viaMqtt: false,
        sourceKind: SourceKind.passive,
      ),
      correlation: PingCorrelation(
          id: txId, txEventId: txId, ackEventId: ackId, ackStatus: status),
    );

EstimateSamples _of(List<PacketEvent> acks, List<PingResult> pings,
        {bool rssi = false}) =>
    EstimateSamples.from(
        rx: acks,
        pings: pings,
        rssi: rssi,
        scaleOf: (_) => MarginScale.fallback);

void main() {
  test('received only through a relay: no direct margin at the reply', () {
    // Schema v13: the relay's signal sits in relay_rx_*, rx_* is empty.
    final s = _of([_ack(2, hops: 1, relaySnr: 9, relayRssi: -80)],
        [_ping(1, AckStatus.received, 2)]);
    expect(s.values, [EstimateSamples.silentMarginDb]);
    expect(s.ids, [2]);
    expect(s.silent, 1);
  });

  test('an older relayed reply that kept a signal is still silence', () {
    final s = _of([_ack(2, hops: 1, snr: 9, rssi: -80)],
        [_ping(1, AckStatus.received, 2)]);
    expect(s.values, [EstimateSamples.silentMarginDb]);
    expect(s.silent, 1);
    final r = _of([_ack(2, hops: 1, snr: 9, rssi: -80)],
        [_ping(1, AckStatus.received, 2)],
        rssi: true);
    expect(r.values, [EstimateSamples.silentRssi]);
  });

  test('implicit (a relay passed the ping on): silence', () {
    final s = _of([_ack(2, relaySnr: 3, relayRssi: -95)],
        [_ping(1, AckStatus.implicit, 2)]);
    expect(s.values, [EstimateSamples.silentMarginDb]);
    expect(s.silent, 1);
  });

  test('back leg direct, out leg through a relay: the base was heard here',
      () {
    final s = _of([_ack(2, snr: 2.5, upSnr: 5, upHops: 1)],
        [_ping(1, AckStatus.received, 2)]);
    expect(s.values, [MarginScale.fallback.marginDb(snr: 2.5)]);
    expect(s.silent, 0);
  });

  test('a direct reply is a sample, as before', () {
    final s = _of([_ack(2, snr: -7.5)], [_ping(1, AckStatus.received, 2)]);
    expect(s.values, [10.0]);
    expect(s.silent, 0);
  });
}
