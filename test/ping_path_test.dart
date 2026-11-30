// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Test mesh T2: which way each ping went, the leg margins that colour its
// dot, the tap readout and the session summary sentence.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/ping_path.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';

const solarNum = 0xA1B2C329, roofNum = 0x0D0E0F44;
const solar =
    SessionRelay(id: 1, sessionId: 1, nodeNum: solarNum, name: 'Solar');
const roof = SessionRelay(id: 2, sessionId: 1, nodeNum: roofNum, name: 'Roof');

PingCorrelation corr(String status, {int? ack = 2, int? rtt = 3100}) =>
    PingCorrelation(
        id: 1,
        txEventId: 1,
        ackEventId: ack,
        roundTripMs: rtt,
        ackStatus: status);

PacketEvent reply({
  int hops = 0,
  int? relay,
  double? snr,
  int? rssi,
  double? relaySnr,
  double? upSnr,
  int? upHops,
  int? upRelay,
  int? from,
}) =>
    PacketEvent(
      id: 2,
      sessionId: 1,
      timestamp: DateTime(2026, 11, 20),
      direction: PacketDirection.ack,
      sourceNodeId: 1,
      hopCount: hops,
      packetType: PacketType.ack,
      channelIndex: 0,
      viaMqtt: false,
      sourceKind: SourceKind.ack,
      rxSnr: snr,
      rxRssi: rssi,
      relayNode: relay,
      relayRxSnr: relaySnr,
      uplinkSnr: upSnr,
      uplinkHopCount: upHops,
      uplinkRelay: upRelay,
      fromNodeNum: from,
    );

void main() {
  const relays = [solar, roof];

  group('resolveRelay', () {
    test('exactly one relay ends in the byte', () {
      expect(resolveRelay(0x29, relays), solar);
      expect(resolveRelay(0x44, relays), roof);
      expect(resolveRelay(0x99, relays), isNull);
      expect(resolveRelay(null, relays), isNull);
    });

    test('two relays ending in the same byte: unresolved', () {
      const twin =
          SessionRelay(id: 3, sessionId: 1, nodeNum: 0x11111129, name: 'Twin');
      expect(resolveRelay(0x29, const [solar, twin]), isNull);
    });
  });

  group('pingPathOf', () {
    test('direct: reply heard with hops 0', () {
      final p = pingPathOf(corr(AckStatus.received), reply(snr: 5), relays);
      expect(p.kind, PingPathKind.direct);
      expect(p.onAir, isTrue);
    });

    test('via a relay: reply relay byte names one session relay', () {
      final p = pingPathOf(
          corr(AckStatus.received), reply(hops: 1, relay: 0x29), relays);
      expect(p.kind, PingPathKind.viaRelay);
      expect(p.relay, solar);
      expect(p.backRelayed, isTrue);
      expect(p.outRelayed, isFalse);
      expect(p.backHops, 1);
    });

    test('via an unknown relay: "a relay"', () {
      final p = pingPathOf(
          corr(AckStatus.received), reply(hops: 1, relay: 0x77), relays);
      expect(p.kind, PingPathKind.viaRelay);
      expect(p.relay, isNull);
      expect(p.relayByte, 0x77);
    });

    test('out leg through a relay (base logger), back direct', () {
      final p = pingPathOf(corr(AckStatus.received),
          reply(snr: 3, upSnr: -2, upHops: 1, upRelay: 0x44), relays);
      expect(p.kind, PingPathKind.viaRelay);
      expect(p.relay, roof);
      expect(p.outRelayed, isTrue);
      expect(p.backRelayed, isFalse);
    });

    test('timeouts and own MAX_RETRANSMIT NAKs are lost', () {
      expect(pingPathOf(corr(AckStatus.timeout, ack: null), null, relays).kind,
          PingPathKind.lost);
      expect(
          pingPathOf(corr(AckStatus.errorWithReason('MAX_RETRANSMIT')), null,
                  relays)
              .kind,
          PingPathKind.lost);
    });

    test('implicit: lost, naming the relay heard passing it on', () {
      final p =
          pingPathOf(corr(AckStatus.implicit), reply(from: roofNum), relays);
      expect(p.kind, PingPathKind.lost);
      expect(p.relay, roof);
    });

    test('NAKs and held-back pings never went on air', () {
      for (final s in [
        AckStatus.throttled,
        AckStatus.errorWithReason('NO_CHANNEL'),
      ]) {
        final p = pingPathOf(corr(s), null, relays);
        expect(p.kind, PingPathKind.notOnAir, reason: s);
        expect(p.onAir, isFalse);
      }
    });

    test('pending', () {
      expect(
          pingPathOf(corr(AckStatus.timeout, ack: null), null, relays,
                  pending: true)
              .kind,
          PingPathKind.pending);
    });
  });

  group('leg margins', () {
    const scale = MarginScale.fallback;
    test(
        'one leg known (Meshtastic classic): the back leg, whatever the '
        'choice is for weaker', () {
      final a = reply(snr: 0);
      final back = scale.marginDb(snr: 0)!;
      expect(pingMarginDb(a, scale, LegChoice.weaker), back);
      expect(pingMarginDb(a, scale, LegChoice.back), back);
      expect(pingMarginDb(a, scale, LegChoice.out), isNull);
      expect(hasBothLegs(a, scale), isFalse);
    });

    test('both legs: weaker is the smaller margin', () {
      final a = reply(snr: 2, upSnr: -6);
      expect(hasBothLegs(a, scale), isTrue);
      expect(pingMarginDb(a, scale, LegChoice.weaker), scale.marginDb(snr: -6));
      expect(pingMarginDb(a, scale, LegChoice.out), scale.marginDb(snr: -6));
      expect(pingMarginDb(a, scale, LegChoice.back), scale.marginDb(snr: 2));
    });

    test('out leg measured as SNR only: the back leg is read from SNR too', () {
      // Nodes side by side on MeshCore (field test 2026-11-23): SNR 13 both
      // ways, back RSSI -18 dBm. With the RSSI lead the back leg read about
      // 110 dB next to an out leg that cannot exceed SNR + the limit.
      final a = reply(snr: 13.5, rssi: -18, upSnr: 13);
      expect(backMarginDb(a, scale), scale.marginDb(snr: 13.5));
      expect((backMarginDb(a, scale)! - outMarginDb(a, scale)!).abs(),
          lessThan(1));
      // Without an out-leg measurement the back leg keeps its RSSI lead.
      final b = reply(snr: 13.5, rssi: -18);
      expect(backMarginDb(b, scale), scale.marginDb(snr: 13.5, rssi: -18));
      expect(
          backMarginDb(b, scale)!, greaterThan(backMarginDb(a, scale)! + 20));
    });

    test('a relayed leg has no base margin', () {
      final a = reply(hops: 1, relay: 0x29, relaySnr: 8, upSnr: -1);
      expect(backMarginDb(a, scale), isNull);
      expect(pingMarginDb(a, scale, LegChoice.weaker), scale.marginDb(snr: -1));
      final b = reply(snr: 4, upSnr: 9, upHops: 1);
      expect(outMarginDb(b, scale), isNull);
      expect(pingMarginDb(b, scale, LegChoice.weaker), scale.marginDb(snr: 4));
    });
  });

  group('pingPathReadout', () {
    test('both legs, out through a relay: its signal is the relay\'s', () {
      final a = reply(snr: 6, upSnr: -3, upHops: 1, upRelay: 0x29);
      final p = pingPathOf(corr(AckStatus.received), a, relays);
      expect(pingPathReadout(p, a, roundTripMs: 3100),
          'Out via Solar (1 hop), −3 dB from Solar · Back 6 dB direct · 3.1 s');
    });

    test('Meshtastic classic direct: back only', () {
      final a = reply(snr: 5.6);
      final p = pingPathOf(corr(AckStatus.received), a, relays);
      expect(
          pingPathReadout(p, a, roundTripMs: 1200), 'Back 6 dB direct · 1.2 s');
    });

    test('back through a relay: "from Solar", never as the base\'s', () {
      final a = reply(hops: 1, relay: 0x29, relaySnr: 4.2);
      final p = pingPathOf(corr(AckStatus.received), a, relays);
      final text = pingPathReadout(p, a, roundTripMs: 2500);
      expect(text, 'Back via Solar (1 hop), 4 dB from Solar · 2.5 s');
    });

    test('unknown relay', () {
      final a = reply(hops: 2, relay: 0x77);
      final p = pingPathOf(corr(AckStatus.received), a, relays);
      expect(pingPathReadout(p, a), 'Back via a relay (2 hops)');
    });

    test('lost, implicit, refused, held back, waiting', () {
      expect(
          pingPathReadout(const PingPath(PingPathKind.lost), null,
              status: AckStatus.timeout),
          'No reply');
      final imp =
          pingPathOf(corr(AckStatus.implicit), reply(from: solarNum), relays);
      expect(pingPathReadout(imp, null, status: AckStatus.implicit),
          'Heard by Solar passing it on · no reply from the base');
      expect(
          pingPathReadout(const PingPath(PingPathKind.notOnAir), null,
              status: AckStatus.errorWithReason('NO_CHANNEL')),
          'Refused (NO_CHANNEL)');
      expect(
          pingPathReadout(const PingPath(PingPathKind.notOnAir), null,
              status: AckStatus.throttled),
          'Held back by radio (not sent)');
      expect(pingPathReadout(const PingPath(PingPathKind.pending), null),
          'Waiting for the reply');
    });
  });

  group('relayPathSummary', () {
    PingPath direct() => const PingPath(PingPathKind.direct);
    PingPath via(SessionRelay? r) =>
        PingPath(PingPathKind.viaRelay, relay: r, backRelayed: true);
    PingPath lost() => const PingPath(PingPathKind.lost);
    PingPath nak() => const PingPath(PingPathKind.notOnAir);

    test('the requirements\' example', () {
      final paths = [
        for (var i = 0; i < 62; i++) direct(),
        for (var i = 0; i < 21; i++) via(solar),
        for (var i = 0; i < 17; i++) lost(),
        for (var i = 0; i < 9; i++) nak(), // never on air: left out
      ];
      final s = relayPathShares(paths, relays);
      expect(s.onAir, 100);
      expect(
          relayPathSummary(s),
          'Direct on 62 % of the route, only through Solar on 21 %, '
          'no contact on 17 %.');
    });

    test('percentages add up to 100', () {
      final s = relayPathShares([direct(), via(solar), lost()], relays);
      expect(
          relayPathSummary(s),
          'Direct on 34 % of the route, only through Solar on 33 %, '
          'no contact on 33 %.');
      expect(wholePercents([1, 1, 1]).reduce((a, b) => a + b), 100);
    });

    test('two relays and an unmatched one, in recorded order', () {
      final s = relayPathShares(
          [direct(), direct(), via(roof), via(solar), via(null)], relays);
      expect(
          relayPathSummary(s),
          'Direct on 40 % of the route, only through Solar on 20 %, '
          'Roof on 20 % and a relay on 20 %.');
    });

    test('all direct; nothing on air', () {
      expect(relayPathSummary(relayPathShares([direct()], relays)),
          'Direct on 100 % of the route.');
      expect(relayPathSummary(relayPathShares([nak()], relays)), isNull);
    });

    test('a tiny share reads "under 1 %"', () {
      final s = relayPathShares(
          [for (var i = 0; i < 300; i++) direct(), lost()], relays);
      expect(relayPathSummary(s),
          'Direct on 100 % of the route, no contact on under 1 %.');
    });
  });
}
