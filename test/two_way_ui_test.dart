// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Two-way probe UI (test mesh requirements §4–§6): the Live HUD's Out and
// Back, the ping-dot readout, the "logger stopped" banner and the "Be the
// base logger" screen at phone and iPad sizes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/hop_probe.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/active_probe_service.dart';
import 'package:mesh_analyzer/services/base_log/base_log_providers.dart';
import 'package:mesh_analyzer/services/base_logger.dart';
import 'package:mesh_analyzer/services/base_logger_providers.dart';
import 'package:mesh_analyzer/ui/screens/base_logger_screen.dart';
import 'package:mesh_analyzer/ui/screens/map_screen.dart' show livePingReadout;
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/ui/live/live.dart';
import 'package:mesh_analyzer/ui/widgets/out_back_readout.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_hop_radio.dart';
import 'layout/window_sizes.dart';

const baseNum = 0x20;
const walkerNum = 0xA1B2C311;
const solarNum = 0x7712343F;

PingSample twoWay({
  double? outSnr = -6.5,
  int? outHops = 0,
  int? outRelay,
  double? backSnr = 4.0,
  int backHops = 0,
  int? backRelay,
}) =>
    PingSample(
      sentAt: DateTime.now().subtract(const Duration(milliseconds: 3100)),
      answeredAt: DateTime.now(),
      status: AckStatus.received,
      snr: backSnr,
      rssi: backSnr == null ? null : -95,
      fromBase: backHops == 0,
      hops: backHops,
      relayByte: backRelay,
      uplinkSnr: outSnr,
      uplinkRssi: outSnr == null ? null : -112,
      uplinkHops: outHops,
      uplinkRelay: outRelay,
      hopProbe: true,
    );

void main() {
  late SharedPreferences prefs;
  late FakeHopRadio radio;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    radio = FakeHopRadio(myNodeId: baseNum)
      ..displayName = 'MeshTest Base'
      ..deviceRole = 0;
    radio.nodes[walkerNum] =
        const RadioNode(num: walkerNum, longName: 'MeshTest Mobile');
    radio.nodes[solarNum] = const RadioNode(num: solarNum, longName: 'Solar');
  });

  group('readouts', () {
    test('Out and Back in words, a relayed leg named by its relay', () {
      expect(outBackText(twoWay(), radio),
          'Out −6.5 dB direct · Back 4.0 dB direct');
      expect(
          outBackText(twoWay(outSnr: null, outHops: 1, outRelay: 0x3f), radio),
          'Out 1 hop via Solar · Back 4.0 dB direct');
      expect(outBackText(twoWay(outHops: null), radio),
          'Out −6.5 dB hops unknown · Back 4.0 dB direct');
      expect(legPath(2, 0x99, radio), '2 hops via …99');
    });

    test('the Live ping-dot readout: both legs with a logger', () {
      expect(livePingReadout(twoWay(), radio),
          startsWith('Base replied · Out −6.5 dB direct · Back 4.0 dB direct'));
      expect(livePingReadout(twoWay(), radio), contains('round trip 3.1 s'));
      // A classic reply: the base → you reading only.
      final classic = PingSample(
          sentAt: DateTime(2026),
          answeredAt: DateTime(2026).add(const Duration(seconds: 1)),
          status: AckStatus.received,
          snr: 3);
      expect(livePingReadout(classic, radio),
          'Base replied · Reply 3.0 dB SNR (base → you) · round trip 1.0 s');
    });

    test('the logger screen\'s line for a ping heard', () {
      final now = DateTime(2026, 11, 20, 12);
      final r = LoggedPing(
          at: now.subtract(const Duration(seconds: 14)),
          from: walkerNum,
          runId: 1,
          seq: 12,
          hops: 2,
          snr: -3,
          relay: 0x3f,
          pongPacketId: 5);
      expect(
          heardPingLine(r,
              nameOf: (_) => 'MeshTest Mobile',
              relayName: (_) => null,
              now: now),
          '#12 from MeshTest Mobile · 2 hops via …3f · SNR −3.0 dB · 14 s ago');
      final direct = LoggedPing(
          at: now, from: walkerNum, runId: 1, seq: 13, hops: 0, error: 'x');
      expect(heardPingLine(direct, nameOf: (_) => 'M', now: now),
          '#13 from M · direct · 0 s ago · not answered (x)');
    });
  });

  testWidgets('the base logger alert shows with a close key', (tester) async {
    // It was a banner of its own; now one of the Live alert slot's.
    final alert = liveAlertsFrom(LiveAlertInputs(
            now: DateTime(2026), loggerStoppedAt: DateTime(2026)))
        .single;
    expect(alert.id, LiveAlertId.baseLoggerStopped);
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: LiveAlertCard(alert: alert)),
      ),
    ));
    expect(
        find.textContaining('base logger stopped answering'), findsOneWidget);
    expect(find.text('CAUTION · BASE LOGGER'), findsOneWidget);
    expect(find.byKey(const ValueKey('live-alert-close')), findsOneWidget);
    expect(
        liveAlertsFrom(LiveAlertInputs(now: DateTime(2026))), isEmpty);
  });

  group('Be the base logger screen', () {
    late BaseLogger logger;
    Future<void> pump(WidgetTester tester, Size size) async {
      await setWindow(tester, size);
      logger = BaseLogger(
        radio: radio,
        prefs: prefs,
        store: MemoryBaseLoggerStore(),
      );
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          // The base log list (no database here).
          baseLogsProvider.overrideWith((ref) => Stream.value(const [])),
          meshRadioProvider.overrideWithValue(radio),
          baseLoggerProvider.overrideWith((ref) => logger),
          meshLinkStateProvider
              .overrideWith((ref) => Stream.value(RadioConnectionState.ready)),
          radioChannelStatsProvider.overrideWith((ref) => Stream.value(
              RadioChannelStats(
                  airUtilTxPercent: 0.4,
                  channelUtilizationPercent: 7.25,
                  measuredAt: DateTime(2026)))),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const BaseLoggerScreen(),
        ),
      ));
      await tester.pump();
    }

    testWidgets('start, answer a ping, show it (phone)', (tester) async {
      await pump(tester, phone);
      expect(find.byKey(const ValueKey('logger-plug-in')), findsOneWidget);
      expect(find.text('Off'), findsOneWidget);
      expect(find.text('7.3%'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('logger-start')));
      await tester.pump();
      await tester.pump();
      expect(find.text('Answering pings'), findsOneWidget);
      expect(find.byKey(const ValueKey('logger-stop')), findsOneWidget);

      await tester.runAsync(() async {
        radio.pushPacket(radio.hopPacket(
            const HopPing(runId: 9, seq: 12).encode(),
            from: walkerNum,
            type: PacketType.hopPing,
            snr: -3,
            hopStart: 3,
            hopLimit: 1,
            relayNode: 0x3f));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
      expect(radio.sentFrames, hasLength(1));
      final line =
          find.textContaining('#12 from MeshTest Mobile · 2 hops via Solar');
      await tester.scrollUntilVisible(line, 200);
      expect(line, findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('logger-answered')),
              matching: find.text('1')),
          findsOneWidget);
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('logger-stop')), -200);
      await tester.tap(find.byKey(const ValueKey('logger-stop')));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      expect(logger.isOn, isFalse);
      await tester.pump();
      expect(find.byKey(const ValueKey('logger-start')), findsOneWidget);
    });

    testWidgets('refuses the public channel and says why', (tester) async {
      radio.onPublicChannel = true;
      await pump(tester, phone);
      await tester.tap(find.byKey(const ValueKey('logger-start')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('logger-refused')), findsOneWidget);
      expect(find.textContaining('public channel'), findsOneWidget);
      expect(logger.isOn, isFalse);
    });

    testWidgets('iPad: a centred column, no overflow', (tester) async {
      await pump(tester, iPad13Landscape);
      final start = tester.getRect(find.byKey(const ValueKey('logger-start')));
      expect(start.left, greaterThan(300), reason: 'centred, not edge to edge');
      expect(tester.takeException(), isNull);
    });
  });
}
