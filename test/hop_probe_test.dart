// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The hop-test frames: fixed vectors, same bytes in, same values out.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/hop_probe.dart';

void main() {
  group('vectors', () {
    test('round-trips a ping with tx power and role in 7 bytes', () {
      const ping = HopPing(runId: 0xbeef, seq: 513, txPowerDbm: 1, role: 0);
      final b = ping.encode();
      expect(b.length, hopPingBytes);
      expect(b, [0x13, 0xbe, 0xef, 0x02, 0x01, 0x01, 0x00]);
      expect(HopPing.decode(b), ping);
      // Unknowns, and a negative power.
      expect(const HopPing(runId: 1, seq: 1).encode().sublist(5), [0x80, 0xff]);
      expect(HopPing.decode(const HopPing(runId: 1, seq: 1).encode()),
          const HopPing(runId: 1, seq: 1));
      final neg = HopPing.decode(
          const HopPing(runId: 1, seq: 1, txPowerDbm: -9, role: 2).encode())!;
      expect(neg.txPowerDbm, -9);
      expect(neg.role, 2);
    });

    test('still decodes the old 5-byte ping and 9-byte pong', () {
      expect(HopPing.decode([0x13, 0xbe, 0xef, 0x02, 0x01]),
          const HopPing(runId: 0xbeef, seq: 513));
      final oldPong = const HopPong(
              runId: 7,
              seq: 12,
              hops: 2,
              snrDb: -3.25,
              rssiDbm: -104,
              relayByte: 0x3f)
          .encode()
          .sublist(0, hopPongMinBytes);
      expect(
          HopPong.decode(oldPong),
          const HopPong(
              runId: 7,
              seq: 12,
              hops: 2,
              snrDb: -3.25,
              rssiDbm: -104,
              relayByte: 0x3f));
    });

    test('round-trips an extended pong in 27 bytes', () {
      const full = HopPong(
        runId: 7,
        seq: 12,
        hops: 2,
        snrDb: -3.25,
        rssiDbm: -104,
        relayByte: 0x3f,
        baseTxPowerDbm: 1,
        baseRole: 0,
        baseRxMsOfDay: 86399999,
        baseProcMs: 42,
        baseLat: 33.6803123,
        baseLon: -116.2378456,
        baseSource: HopPositionSource.device,
        baseAccuracyM: 6,
      );
      final b = full.encode();
      expect(b.length, hopPongBytes);
      expect(b[0], 0x14);
      expect(HopPong.decode(b), full);
      final r = HopPong.decode(const HopPong(
        runId: 7,
        seq: 12,
        baseLat: 33.6803123,
        baseLon: -116.2378456,
        baseSource: HopPositionSource.radio,
      ).encode())!;
      expect(r.baseSource, HopPositionSource.radio);
      expect(r.baseAccuracyM, isNull);
    });

    test('marks unknowns and clamps out-of-range values', () {
      final b = const HopPong(runId: 1, seq: 1).encode();
      expect(b.sublist(5, 9), [0xff, 0x80, 0, 0]);
      expect(b.sublist(9), [
        0x80, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x7f, 0xff, 0xff, //
        0xff, 0x7f, 0xff, 0xff, 0xff, 0, 0xff,
      ]);
      expect(HopPong.decode(b), const HopPong(runId: 1, seq: 1));
      final c = HopPong.decode(const HopPong(
        runId: 1,
        seq: 1,
        hops: 0,
        snrDb: 40,
        rssiDbm: -200,
        baseProcMs: 1000000,
        baseAccuracyM: 999,
        baseLat: 1,
        baseLon: 2,
        baseSource: HopPositionSource.device,
      ).encode());
      expect(
          c,
          const HopPong(
            runId: 1,
            seq: 1,
            hops: 0,
            snrDb: 31.75,
            rssiDbm: -128,
            baseProcMs: 0xfffe,
            baseLat: 1,
            baseLon: 2,
            baseSource: HopPositionSource.device,
            baseAccuracyM: 254,
          ));
      // Half a position, or one out of range, is no position; a receive
      // time outside the day is unknown.
      expect(
          HopPong.decode(const HopPong(
            runId: 1,
            seq: 1,
            baseLat: 33,
            baseSource: HopPositionSource.device,
            baseAccuracyM: 5,
            baseRxMsOfDay: 86400000,
          ).encode()),
          const HopPong(runId: 1, seq: 1));
      expect(
          HopPong.decode(
              const HopPong(runId: 1, seq: 1, baseLat: 91, baseLon: 0)
                  .encode()),
          const HopPong(runId: 1, seq: 1));
      expect(() => const HopPing(runId: 0x10000, seq: 1).encode(),
          throwsArgumentError);
      expect(
          () => const HopPong(runId: 1, seq: -1).encode(), throwsArgumentError);
    });

    test('rejects short frames and other versions; ignores trailing bytes', () {
      expect(HopPong.decode([0x14, 0, 1, 0, 2]), isNull);
      expect(HopPong.decode([0x14, 0, 1, 0, 2, 0, 0, 0]), isNull);
      expect(decodeHopFrame([0x23, 0, 1, 0, 2]), isNull);
      expect(HopPing.decode([0x13]), isNull);
      // A ping cut between the old and new length: the base fields it has.
      expect(HopPing.decode([0x13, 0, 1, 0, 2, 0]),
          const HopPing(runId: 1, seq: 2));
      // A longer (future) frame still decodes.
      final longer = Uint8List(40)
        ..setAll(0,
            const HopPong(runId: 3, seq: 4, hops: 1, baseProcMs: 9).encode());
      expect(HopPong.decode(longer),
          const HopPong(runId: 3, seq: 4, hops: 1, baseProcMs: 9));
      final ping = Uint8List(12)
        ..setAll(0, const HopPing(runId: 3, seq: 4, txPowerDbm: 20).encode());
      expect(HopPing.decode(ping),
          const HopPing(runId: 3, seq: 4, txPowerDbm: 20));
      // A frame sliced out of a bigger buffer.
      final buf = Uint8List(50)
        ..setAll(
            10, const HopPong(runId: 3, seq: 4, baseRxMsOfDay: 1234).encode());
      expect(HopPong.decode(Uint8List.sublistView(buf, 10, 37))!.baseRxMsOfDay,
          1234);
    });

    test('ms since UTC midnight, and back to the day nearest the send time',
        () {
      final t = DateTime.utc(2026, 11, 18, 23, 59, 59, 900);
      expect(msOfUtcDay(t), 86399900);
      expect(
          hopTimeFromMsOfUtcDay(
              msOfUtcDay(t), t.subtract(const Duration(milliseconds: 500))),
          t);
      // Sent just before midnight, heard just after.
      final after = DateTime.utc(2026, 11, 19, 0, 0, 0, 300);
      expect(hopTimeFromMsOfUtcDay(msOfUtcDay(after), t), after);
      // Sent just after midnight, base clock a little behind (still the
      // previous day).
      expect(hopTimeFromMsOfUtcDay(msOfUtcDay(t), after), t);
      // A local-time send time works the same.
      expect(hopTimeFromMsOfUtcDay(msOfUtcDay(after), t.toLocal()), after);
    });
  });

  group('Meshurement frames', () {
    test('ASCII ping is not a hop frame (version 7, reserved)', () {
      final ascii = 'ping'.codeUnits;
      expect(ascii[0] >> 4, 7);
      expect(HopPing.decode(ascii), isNull);
      expect(HopPong.decode(ascii), isNull);
      expect(decodeHopFrame(ascii), isNull);
      // Even padded to pong length.
      expect(decodeHopFrame([...ascii, ...List.filled(30, 0)]), isNull);
    });

    test('plan frames (0x11, 0x12) and empty input are not mine', () {
      expect(decodeHopFrame([0x11, 0x12, 0x34, 0, 3, 1, 2, 3]), isNull);
      expect(decodeHopFrame([0x12, 0x12, 0x34, 0, 3, 4, 0, 10, 0, 0]), isNull);
      expect(decodeHopFrame(const []), isNull);
      // A ping is not a pong and vice versa.
      expect(HopPong.decode(const HopPing(runId: 1, seq: 2).encode()), isNull);
      expect(HopPing.decode(const HopPong(runId: 1, seq: 2).encode()), isNull);
      expect(decodeHopFrame(const HopPong(runId: 1, seq: 2).encode()),
          isA<HopPong>());
    });

    test('never throws on short input', () {
      for (var n = 0; n < hopPongBytes; n++) {
        for (final first in [0x13, 0x14]) {
          final bytes = [first, ...List.filled(n, 0xff)];
          expect(() => decodeHopFrame(bytes), returnsNormally);
        }
      }
    });

    test('a pong cut between 9 and 27 bytes keeps only the old fields', () {
      final full = const HopPong(
              runId: 9, seq: 10, hops: 1, baseProcMs: 5, baseTxPowerDbm: 20)
          .encode();
      final cut = HopPong.decode(full.sublist(0, 20))!;
      expect(cut, const HopPong(runId: 9, seq: 10, hops: 1));
    });

    test('RSSI 0 is written as -1 (0 means unknown); quarter-dB SNR kept', () {
      final p = HopPong.decode(
          const HopPong(runId: 1, seq: 1, rssiDbm: 0, snrDb: 7.75).encode())!;
      expect(p.rssiDbm, -1);
      expect(p.snrDb, 7.75);
      // -32 dB would be -128, the unknown sentinel: clamped to -127.
      expect(
          HopPong.decode(const HopPong(runId: 1, seq: 1, snrDb: -40).encode())!
              .snrDb,
          -31.75);
    });

    test('tx power 0 (radio default) survives; -128 is unknown', () {
      expect(
          HopPing.decode(
                  const HopPing(runId: 1, seq: 1, txPowerDbm: 0).encode())!
              .txPowerDbm,
          0);
      expect(
          HopPing.decode(
                  const HopPing(runId: 1, seq: 1, txPowerDbm: -128).encode())!
              .txPowerDbm,
          -127);
      expect(
          HopPing.decode(const HopPing(runId: 1, seq: 1, role: 0xff).encode())!
              .role,
          isNull);
    });

    test('all u16 run ids and seqs round-trip at the edges', () {
      for (final v in [0, 1, 0xff, 0x100, 0x7fff, 0x8000, 0xffff]) {
        expect(HopPing.decode(HopPing(runId: v, seq: 0xffff - v).encode()),
            HopPing(runId: v, seq: 0xffff - v));
        expect(HopPong.decode(HopPong(runId: v, seq: v).encode()),
            HopPong(runId: v, seq: v));
      }
    });

    test('negative coordinates round half up (JS Math.round)', () {
      final p = HopPong.decode(
          const HopPong(runId: 1, seq: 1, baseLat: -33.68031235, baseLon: 10)
              .encode())!;
      expect(p.baseLat, closeTo(-33.6803123, 1e-9));
      expect(p.baseLon, 10.0);
    });
  });

  group('ProbeModeDetector', () {
    final t0 = DateTime.utc(2026, 11, 20, 12);
    DateTime at(int s) => t0.add(Duration(seconds: s));

    test('opens with one hop ping; a pong means logger mode', () {
      final d = ProbeModeDetector();
      expect(d.mode, ProbeMode.detecting);
      expect(d.nextProbe(at(0)), ProbeKind.hop);
      d.sent(ProbeKind.hop, at(0));
      expect(d.hopResult(answered: true), ProbeModeChange.enteredHop);
      expect(d.mode, ProbeMode.hop);
      expect(d.nextProbe(at(30)), ProbeKind.hop);
    });

    test('no pong: classic, with a hop ping every 5 minutes', () {
      final d = ProbeModeDetector();
      d.sent(d.nextProbe(at(0)), at(0));
      expect(d.hopResult(answered: false), ProbeModeChange.enteredClassic);
      expect(d.mode, ProbeMode.classic);
      expect(d.nextProbe(at(30)), ProbeKind.classic);
      expect(d.classicResult(receipt: true), isNull);
      expect(d.nextProbe(at(299)), ProbeKind.classic);
      expect(d.nextProbe(at(300)), ProbeKind.hop);
      d.sent(ProbeKind.hop, at(300));
      expect(d.hopResult(answered: false), isNull);
      expect(d.mode, ProbeMode.classic);
      expect(d.nextProbe(at(330)), ProbeKind.classic);
      expect(d.nextProbe(at(600)), ProbeKind.hop);
      // A logger started late answers.
      d.sent(ProbeKind.hop, at(600));
      expect(d.hopResult(answered: true), ProbeModeChange.enteredHop);
      expect(d.nextProbe(at(630)), ProbeKind.hop);
    });

    test('3 lost pongs, then a classic ping with a receipt: logger stopped',
        () {
      final d = ProbeModeDetector();
      d.sent(ProbeKind.hop, at(0));
      d.hopResult(answered: true);
      for (var i = 1; i <= 2; i++) {
        d.sent(ProbeKind.hop, at(i * 30));
        expect(d.hopResult(answered: false), isNull);
        expect(d.nextProbe(at(i * 30 + 1)), ProbeKind.hop);
      }
      d.sent(ProbeKind.hop, at(90));
      d.hopResult(answered: false);
      expect(d.hopLossesInRow, 3);
      expect(d.nextProbe(at(120)), ProbeKind.classic);
      d.sent(ProbeKind.classic, at(120));
      expect(d.classicResult(receipt: true), ProbeModeChange.loggerStopped);
      expect(d.mode, ProbeMode.classic);
      // The last hop ping went at 90 s: the next try is 5 minutes after it.
      expect(d.nextProbe(at(150)), ProbeKind.classic);
      expect(d.nextProbe(at(390)), ProbeKind.hop);
    });

    test('3 lost pongs and no receipt either: still logger mode, count again',
        () {
      final d = ProbeModeDetector();
      d.sent(ProbeKind.hop, at(0));
      d.hopResult(answered: true);
      for (var i = 0; i < 3; i++) {
        d.hopResult(answered: false);
      }
      expect(d.nextProbe(at(120)), ProbeKind.classic);
      expect(d.classicResult(receipt: false), isNull);
      expect(d.mode, ProbeMode.hop);
      expect(d.hopLossesInRow, 0);
      expect(d.nextProbe(at(150)), ProbeKind.hop);
    });

    test('a pong between losses resets the count', () {
      final d = ProbeModeDetector();
      d.hopResult(answered: true);
      d.hopResult(answered: false);
      d.hopResult(answered: false);
      d.hopResult(answered: true);
      d.hopResult(answered: false);
      d.hopResult(answered: false);
      expect(d.nextProbe(at(0)), ProbeKind.hop);
      expect(d.mode, ProbeMode.hop);
    });

    test('a classic result outside the logger check changes nothing', () {
      final d = ProbeModeDetector();
      expect(d.classicResult(receipt: true), isNull);
      expect(d.mode, ProbeMode.detecting);
      d.hopResult(answered: true);
      expect(d.classicResult(receipt: true), isNull);
      expect(d.mode, ProbeMode.hop);
    });
  });
}
