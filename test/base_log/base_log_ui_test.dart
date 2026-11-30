// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The merged base report (never a null result, phone and wide windows),
// the Pro gate on importing, the base log list and the map's lost-ping dot
// for a ping the base heard.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/base_log_queries.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_log/base_log_merge.dart';
import 'package:mesh_analyzer/services/base_log/base_log_providers.dart';
import 'package:mesh_analyzer/services/ping_path.dart';
import 'package:mesh_analyzer/services/pro_entitlement.dart';
import 'package:mesh_analyzer/ui/screens/base_logs_screen.dart';
import 'package:mesh_analyzer/ui/screens/pro_paywall_screen.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/ui/widgets/ping_dots.dart';
import 'package:mesh_analyzer/ui/widgets/pro_tag.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../layout/window_sizes.dart';
import '../pro_entitlement_test.dart' show FakeStore;

final t0 = DateTime.utc(2026, 11, 20, 10);

Session session({int minutes = 50}) => Session(
      id: 1,
      coverageMapId: 1,
      name: 'Cove drive',
      startedAt: t0,
      endedAt: t0.add(Duration(minutes: minutes)),
      isActive: false,
      remoteNodeId: null,
      hwAntenna: '',
      hwNodeModel: '',
      hwNotes: '',
      pingIntervalSec: 30,
      rangeTestActive: false,
      loraPreset: 'MEDIUM_FAST',
      packetAirtimeMs: 0,
      protocol: 'meshtastic',
      mode: 'base',
      recordedWithPro: false,
      beaconKind: '',
      beaconIntervalSec: 0,
      packetCount: 0,
    );

BaseLog log({DateTime? end}) => BaseLog(
      id: 1,
      uuid: 'u',
      startedAt: t0,
      endedAt: end ?? t0.add(const Duration(hours: 1)),
      nodeNum: 0x20,
      nodeName: 'MeshTest Base',
      installId: 'ipad',
      imported: true,
    );

SessionMerge merge(
        {int heard = 9,
        int never = 5,
        DateTime? coverTo,
        int outside = 0,
        double? unreadable = 0.31,
        int? noise = -110,
        double? busy = 12}) =>
    SessionMerge(
      sessionId: 1,
      sessionStart: t0,
      sessionEnd: t0.add(const Duration(minutes: 50)),
      coverFrom: t0,
      coverTo: coverTo ?? t0.add(const Duration(minutes: 50)),
      lost: {
        for (var i = 0; i < heard + never; i++)
          i: LostPingExplained(
              txEventId: i,
              kind: i < heard
                  ? LostPingKind.baseHeard
                  : LostPingKind.baseNeverHeard),
      },
      lostTotal: heard + never + outside,
      lostOutside: outside,
      lostUnmatched: 0,
      busyMedianPct: busy,
      busyMaxPct: busy == null ? null : busy * 2,
      strangers: 3,
      unreadableShare: unreadable,
      noiseFloorDbm: noise,
      logs: [log()],
    );

Future<ProEntitlement> entitlement(bool pro) async => ProEntitlement(
    prefs: await SharedPreferences.getInstance(),
    store: FakeStore(),
    proOverride: pro);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
        appName: 'Meshurement',
        packageName: 'x',
        version: '1.0.0',
        buildNumber: '1',
        buildSignature: '');
  });

  Future<void> pumpReport(WidgetTester tester, Size size, SessionMerge? m,
      {Session? s}) async {
    await setWindow(tester, size);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionMergeProvider.overrideWith((ref, id) async => m),
      ],
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: BaseLogReportScreen(session: s ?? session()),
      ),
    ));
    await tester.pump();
  }

  String text(WidgetTester tester, String key) {
    final w = tester.widget(find.byKey(ValueKey(key)));
    if (w is Text) return w.data ?? w.textSpan!.toPlainText();
    return tester
        .widgetList<RichText>(find.descendant(
            of: find.byKey(ValueKey(key)), matching: find.byType(RichText)))
        .map((r) => r.text.toPlainText())
        .join(' ');
  }

  testWidgets('the report: the two kinds, one sentence, the base side (phone)',
      (tester) async {
    await pumpReport(tester, phone, merge());
    expect(text(tester, 'base-report-sentence'),
        'Of 14 lost pings the base heard 9: the way back is the weak side.');
    expect(text(tester, 'base-report-cover'),
        'The base log covers the whole session.');
    expect(text(tester, 'base-report-heard'), contains('9'));
    expect(text(tester, 'base-report-never'), contains('5'));
    expect(text(tester, 'base-report-busy'), contains('Median 12 %'));
    expect(text(tester, 'base-report-busy'), contains('at most 24 %'));
    expect(text(tester, 'base-report-strangers'), contains('3 nodes'));
    expect(text(tester, 'base-report-unreadable'), contains('31 %'));
    expect(text(tester, 'base-report-noise'), contains('-110 dBm'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('partial cover says what the log covers (wide)', (tester) async {
    await pumpReport(
        tester,
        iPad11,
        merge(
            heard: 2,
            never: 0,
            outside: 3,
            coverTo: t0.add(const Duration(minutes: 20))));
    expect(text(tester, 'base-report-cover'),
        allOf(contains('20 of 50 min'), contains('3 lost pings fall outside')));
    expect(text(tester, 'base-report-sentence'),
        contains('the base heard all 2: the way back'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('never a blank: no counters, no channel figures, no losses',
      (tester) async {
    await pumpReport(tester, phone,
        merge(heard: 0, never: 0, unreadable: null, noise: null, busy: null));
    expect(
        text(tester, 'base-report-sentence'), contains('No pings were lost'));
    expect(text(tester, 'base-report-unreadable'),
        contains('Not enough counter data'));
    expect(text(tester, 'base-report-busy'), contains('no channel figures'));
    expect(find.byKey(const ValueKey('base-report-noise')), findsNothing);
  });

  testWidgets('no overlapping log: says how to get one', (tester) async {
    await pumpReport(tester, phone, null);
    expect(find.byKey(const ValueKey('base-report-none')), findsOneWidget);
  });

  group('Pro gate on import', () {
    Future<void> pumpList(WidgetTester tester, bool pro) async {
      await setWindow(tester, phone);
      final prefs = await SharedPreferences.getInstance();
      final e = await entitlement(pro);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          proEntitlementProvider.overrideWithValue(e),
          isProProvider.overrideWith((ref) => Stream.value(pro)),
          baseLogsProvider.overrideWith(
              (ref) => Stream.value([BaseLogSummary(log(), 1200, 40, 4, 60)])),
        ],
        child:
            MaterialApp(theme: AppTheme.dark(), home: const BaseLogsScreen()),
      ));
      await tester.pump();
    }

    testWidgets('without Pro, Import opens the paywall', (tester) async {
      await pumpList(tester, false);
      expect(find.byType(ProTag), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('base-log-import')));
      await tester.pumpAndSettle();
      expect(find.byType(ProPaywallScreen), findsOneWidget);
      expect(proIncludedFeatures, contains(ProFeature.baseLogImport));
    });

    testWidgets(
        'with Pro there is no tag; logs are listed with Share and '
        'Delete', (tester) async {
      await pumpList(tester, true);
      expect(find.byType(ProTag), findsNothing);
      expect(find.byKey(const ValueKey('base-log-1')), findsOneWidget);
      expect(find.textContaining('1200 packets'), findsOneWidget);
      expect(find.textContaining('imported'), findsOneWidget);
      expect(find.byKey(const ValueKey('base-log-share-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('base-log-delete-1')), findsOneWidget);
    });
  });

  test('ProFeature.baseLogImport is appended, never reordered', () {
    expect(ProFeature.values.indexOf(ProFeature.baseLogImport),
        ProFeature.values.indexOf(ProFeature.multipleRelays) + 1);
    // Viewing never needs Pro (imported logs stay viewable after a lapse).
  });

  group('map dots', () {
    const lost = PingPath(PingPathKind.lost);

    test('a lost ping the base heard: hollow with a dot', () {
      final s =
          pingDotStyle(lost, colouring: PingColouring.margin, baseHeard: true);
      expect(s.shape, PingShape.lostBaseHeard);
      expect(pingDotCircles(const LatLng(0, 0), s), hasLength(2));
      expect(pingDotStyle(lost, colouring: PingColouring.margin).shape,
          PingShape.hollow);
      // Only lost pings change.
      expect(
          pingDotStyle(const PingPath(PingPathKind.direct),
                  colouring: PingColouring.path, baseHeard: true)
              .shape,
          PingShape.filled);
      expect(pingDotCircles(const LatLng(0, 0), s).first, isA<CircleMarker>());
    });

    test('the tap readout says which kind', () {
      expect(
          lostPingReadoutSuffix(const LostPingExplained(
              txEventId: 1,
              kind: LostPingKind.baseHeard,
              uplinkSnr: -6.4,
              uplinkHopCount: 1)),
          'The base heard it at -6 dB via 1 hop; its answer was lost on the '
          'way back (base log)');
      expect(
          lostPingReadoutSuffix(const LostPingExplained(
              txEventId: 1, kind: LostPingKind.baseNeverHeard)),
          'The base never heard it (base log)');
    });
  });
}
