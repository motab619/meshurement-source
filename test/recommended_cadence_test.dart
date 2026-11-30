// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The recommended cadence (Meshtastic LLC, 2026-11-25; Andy picked the 2 %
// budget with the beacon on): defaults at 2 % of the channel for the ping
// and the reply, faster allowed down to 15 s, never under the 5 % floor.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_presets.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/services/airtime_model.dart';

void main() {
  const longFast = MeshtasticPresets.longFast;
  final mediumFast = MeshtasticPresets.fromId('MEDIUM_FAST')!;
  const shortTurbo = MeshtasticPresets.shortTurbo;
  const longSlow = MeshtasticPresets.longSlow;

  test('pings: 2 % of the channel for ping and reply, in 5 s steps', () {
    // Long Fast: ~1.1 s per exchange / 2 % = 56 s → 60 s.
    expect(AirtimeModel.recommendedIntervalSecFor(longFast), 60);
    expect(AirtimeModel.recommendedIntervalSecFor(mediumFast), 20);
    // Never under 10 s, however fast the preset.
    expect(AirtimeModel.recommendedIntervalSecFor(shortTurbo),
        AirtimeModel.recommendedMinSec);
    for (final p in [longFast, mediumFast, shortTurbo, longSlow]) {
      final rec = AirtimeModel.recommendedIntervalSecFor(p);
      expect(rec % 5, 0, reason: p.id);
      expect(AirtimeModel.exchangeDutyFor(p, rec),
          lessThanOrEqualTo(AirtimeModel.recommendedDuty));
    }
  });

  test('relays repeat the exchange, so the recommendation grows', () {
    expect(AirtimeModel.recommendedIntervalSecFor(longFast, relaysAllowed: 1),
        greaterThan(AirtimeModel.recommendedIntervalSecFor(longFast)));
  });

  test('faster than recommended stops at 15 s or the budget floor', () {
    expect(AirtimeModel.lowestIntervalSecFor(longFast), 15);
    expect(AirtimeModel.lowestIntervalSecFor(mediumFast), 15);
    // Already under 15 s: no faster than recommended.
    expect(AirtimeModel.lowestIntervalSecFor(shortTurbo),
        AirtimeModel.recommendedIntervalSecFor(shortTurbo));
    // Long Slow: the 5 % budget floor (61 s) wins over 15 s.
    expect(AirtimeModel.lowestIntervalSecFor(longSlow),
        AirtimeModel.minIntervalSecFor(longSlow));
    expect(AirtimeModel.lowestIntervalSecFor(longSlow), greaterThan(15));
  });

  test('base beacon: 2 % recommendation, 15 s lowest, MeshCore too', () {
    expect(AirtimeModel.recommendedBeaconSecFor(longFast), 31);
    expect(AirtimeModel.lowestBeaconSecFor(longFast), 15);
    expect(AirtimeModel.lowestBeaconSecFor(longSlow),
        AirtimeModel.minIntervalSecFor(longSlow));
    final mc = AirtimeModel.recommendedBeaconSecFor(longFast,
        protocol: RadioProtocol.meshcore);
    expect(mc, greaterThanOrEqualTo(AirtimeModel.recommendedMinSec));
  });

  // 2026-11-26: a base logger's pong is larger than an ACK, so while it
  // answers the interval stretches to keep the same share of the channel.
  test('two-way: the pong stretches the interval, same share', () {
    expect(AirtimeModel.hopExchangeAirtimeMsFor(longFast),
        greaterThan(AirtimeModel.exchangeAirtimeMsFor(longFast)));
    expect(AirtimeModel.hopIntervalSecFor(longFast, 60), 70);
    for (final p in [longFast, mediumFast, shortTurbo, longSlow]) {
      for (final sec in [15, 60, 300]) {
        final hop = AirtimeModel.hopIntervalSecFor(p, sec);
        expect(hop % 5, 0);
        expect(AirtimeModel.hopExchangeAirtimeMsFor(p) / hop,
            lessThanOrEqualTo(AirtimeModel.exchangeAirtimeMsFor(p) / sec),
            reason: '${p.id} $sec s');
      }
    }
  });
}
