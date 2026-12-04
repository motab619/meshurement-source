// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/ble/radio_scanner.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart'
    show
        bleAdapterStateProvider,
        gpsStatusProvider,
        meshLinkStateProvider,
        useMilesProvider;
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/ui/live/elements/element_providers.dart';
import 'package:mesh_analyzer/ui/live/elements/meter_logic.dart';
import 'package:mesh_analyzer/ui/live/live.dart';

/// The Step 0 widgets build from the shared providers (overridden with
/// values, as every package's render test can).
void main() {
  final now = DateTime(2026, 11, 27, 10);
  final reading = LiveReading(
    time: now,
    protocol: RadioProtocol.meshtastic,
    nodeNum: 0xa385,
    nodeLabel: 'Cedar Roof Node',
    hops: 1,
    snr: -2,
    rssi: -120,
    marginDb: 15.5,
  );
  const line = LiveModeLineData(
    recording: true,
    mode: StartMode.survey,
    nodes: [
      LiveNodeLine(
          slot: LiveNodeSlot.main,
          protocol: RadioProtocol.meshtastic,
          rangeSetting: 'Long Fast',
          link: RadioConnectionState.ready),
    ],
  );
  const alert = LiveAlert(
      level: LiveAlertLevel.amber,
      id: LiveAlertId.secondNodeLinkLost,
      title: 'Second node link lost',
      text: 'The Bluetooth link to Heltec 9C is down.');

  Future<void> pump(WidgetTester tester, Widget child) =>
      tester.pumpWidget(ProviderScope(
        overrides: [
          liveModeLineProvider.overrideWithValue(line),
          // The mode line's lamps and main node entry.
          meshLinkStateProvider
              .overrideWith((ref) => Stream.value(RadioConnectionState.ready)),
          bleAdapterStateProvider
              .overrideWith((ref) => Stream.value(RadioAdapterState.on)),
          gpsStatusProvider.overrideWith(
              (ref) => Stream.value(const GpsState(GpsStatus.fix))),
          liveAlertProvider.overrideWithValue(alert),
          liveAlertsProvider.overrideWithValue(const [alert]),
          liveReadingProvider.overrideWithValue(reading),
          recentReadingsProvider.overrideWithValue([reading]),
          useMilesProvider.overrideWithValue(true),
          liveClockProvider.overrideWithValue(() => now),
          linkPingScheduleProvider.overrideWithValue(null),
          recentPingMarksProvider.overrideWith(_NoMarks.new),
          quietSpellProvider.overrideWith(_NoQuiet.new),
          logbookNodePositionsProvider.overrideWithValue(const {}),
          nodesHeardProvider.overrideWith(
              (ref) => Stream.value(const NodesHeard(total: 17, direct: 5))),
        ],
        child: MaterialApp(home: Scaffold(body: child)),
      ));

  testWidgets('every stub renders from the providers', (tester) async {
    await pump(tester, const LiveModeLine());
    await tester.pump();
    // Read-only words: the mode, then the node's mesh and range setting.
    expect(find.text('SURVEY'), findsOneWidget);
    expect(find.text('MESHTASTIC'), findsOneWidget);
    expect(find.text('Long Fast'), findsOneWidget);

    await pump(tester, const LiveAlertSlot());
    expect(find.textContaining('Heltec 9C'), findsOneWidget);

    // Not from the base and not a reply: the Link test meter waits.
    await pump(tester, const LinkMeter());
    expect(find.byKey(const ValueKey('link-meter-waiting')), findsOneWidget);

    await pump(tester, const SurveyLastHeard());
    await tester.pump();
    expect(find.text('CEDAR ROOF NODE'), findsOneWidget);
    expect(find.text('17 NODES (5 DIRECT)'), findsOneWidget);

    await pump(tester, const LiveLogbookSheet());
    expect(find.text('Cedar Roof Node'), findsOneWidget);
    expect(find.text('MT'), findsOneWidget);

    // The details sheet reads the database, the radio and the session
    // too: its tests are under test/live/details/.
    expect(tester.takeException(), isNull);
  });

  testWidgets('show() opens the sheets', (tester) async {
    await pump(
        tester,
        Builder(
            builder: (context) => TextButton(
                onPressed: () => LiveLogbookSheet.show(context),
                child: const Text('log'))));
    await tester.tap(find.text('log'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('live-logbook')), findsOneWidget);
  });
}

class _NoMarks extends RecentPingMarks {
  @override
  List<PingMark> build() => const [];
}

class _NoQuiet extends QuietSpellNotifier {
  @override
  QuietSpell? build() => null;
}
