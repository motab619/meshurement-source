// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_test/flutter_test.dart';

import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/services/airtime_model.dart';
import 'package:mesh_analyzer/services/ping_tries.dart';
import 'package:mesh_analyzer/utils/constants.dart';

void main() {
  final longFast = MeshtasticPresets.fromId('LONG_FAST')!;
  final longModerate = MeshtasticPresets.fromId('LONG_MODERATE')!;

  group('retransmitIntervalMs', () {
    test('LONG_FAST is about 7 s', () {
      final airtime = AirtimeModel.pingAirtimeMs(longFast);
      expect(airtime, inInclusiveRange(300, 600));
      final i = retransmitIntervalMs(longFast);
      expect(i, closeTo(2 * airtime + 56 * (2.5 * 8.192 + 7.6) + 4500, 0.01));
      expect(i, inInclusiveRange(6800, 7300));
    });

    test('unknown preset falls back to LONG_FAST', () {
      expect(retransmitIntervalMs(null), retransmitIntervalMs(longFast));
    });

    test('LONG_MODERATE separates its observed clusters', () {
      final i = retransmitIntervalMs(longModerate);
      // Replies seen at 3–7 s, 12–14 s and 21–23 s.
      for (final ms in [3000, 7000]) {
        expect(estimateTries(ms, i), 1);
      }
      for (final ms in [12000, 14000]) {
        expect(estimateTries(ms, i), 2);
      }
      // 21.0 s is the computed 2 × 10.5 s; the margin keeps the whole
      // recorded third-try cluster on the third send.
      for (final ms in [20900, 21000, 23742]) {
        expect(estimateTries(ms, i), 3);
      }
    });
  });

  test('estimateTries classifies LONG_FAST round trips', () {
    final i = retransmitIntervalMs(longFast);
    expect(estimateTries(1500, i), 1);
    expect(estimateTries(5000, i), 1);
    expect(estimateTries(8400, i), 2);
    expect(estimateTries(9900, i), 2);
    expect(estimateTries(16000, i), 3);
    expect(estimateTries(20300, i), 3);
    expect(estimateTries(60000, i), maxPingTries);
    expect(estimateTries(0, i), 1);
  });

  group('PingTryStats', () {
    test('mix of outcomes', () {
      final s = PingTryStats.of([
        (status: AckStatus.received, roundTripMs: 1500), // 1
        (status: AckStatus.received, roundTripMs: 5000), // 1
        (status: AckStatus.implicit, roundTripMs: 8400), // 2
        (status: AckStatus.received, roundTripMs: 16000), // 3
        (status: AckStatus.timeout, roundTripMs: null), // 3
        (status: 'error:MAX_RETRANSMIT', roundTripMs: null), // 3
        (status: 'error:PKI_SEND_FAIL_PUBLIC_KEY', roundTripMs: null), // off air
        (status: AckStatus.throttled, roundTripMs: null), // off air
        (status: AckStatus.received, roundTripMs: null), // unknown: left out
      ], preset: longFast)!;
      expect(s.onAir, 6);
      expect(s.answered, 4);
      expect(s.firstTry, 2);
      expect(s.transmissions, 1 + 1 + 2 + 3 + 3 + 3);
      expect(s.firstTryRate, closeTo(2 / 6, 1e-9));
      expect(s.firstTryPct, 33);
      expect(s.avgTries, closeTo(13 / 6, 1e-9));
      expect(firstTryText(s), 'First try: 33 % (estimated)');
      expect(retriedNote(s), 'pings are being retried: about 2.2 sends each');
    });

    test('mostly first tries: no retried note', () {
      final s = PingTryStats.of([
        for (var i = 0; i < 9; i++)
          (status: AckStatus.received, roundTripMs: 1800),
        (status: AckStatus.received, roundTripMs: 9000),
      ], preset: longFast)!;
      expect(s.firstTryPct, 90);
      expect(s.avgTries, closeTo(1.1, 1e-9));
      expect(retriedNote(s), isNull);
    });

    test('null without round trips, and for MeshCore', () {
      expect(
          PingTryStats.of([
            (status: AckStatus.received, roundTripMs: null),
            (status: AckStatus.timeout, roundTripMs: null),
          ]),
          isNull);
      expect(
          PingTryStats.of([
            (status: AckStatus.received, roundTripMs: 1500),
          ], protocol: RadioProtocol.meshcore),
          isNull);
      expect(PingTryStats.of(const []), isNull);
    });

    test('combine sums sessions and skips nulls', () {
      final a = PingTryStats.of([
        (status: AckStatus.received, roundTripMs: 1500),
        (status: AckStatus.timeout, roundTripMs: null),
      ])!;
      final c = PingTryStats.combine([a, null, a])!;
      expect(c.onAir, 4);
      expect(c.answered, 2);
      expect(c.firstTry, 2);
      expect(c.transmissions, 8);
      expect(PingTryStats.combine([null]), isNull);
    });
  });

  test('intervals per preset (printed for the record)', () {
    for (final id in [
      'LONG_FAST',
      'LONG_MODERATE',
      'MEDIUM_FAST',
      'SHORT_TURBO'
    ]) {
      final p = MeshtasticPresets.fromId(id)!;
      // ignore: avoid_print
      print('$id: airtime ${AirtimeModel.pingAirtimeMs(p).toStringAsFixed(0)} '
          'ms, interval ${retransmitIntervalMs(p).toStringAsFixed(0)} ms');
      expect(retransmitIntervalMs(p), greaterThan(4500));
    }
  });
}
