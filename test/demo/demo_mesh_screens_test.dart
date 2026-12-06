// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Every test mesh / Network Mode demo screen opens on the seeded demo data
// at a phone and an iPad size without layout errors, showing what its
// screenshot is for. DEMO_RENDER_DIR=/dir writes each as a PNG.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/demo/demo_mesh_screens.dart';
import 'package:mesh_analyzer/demo/demo_relay_story.dart';
import 'package:mesh_analyzer/ui/screens/all_drives_screen.dart';
import 'package:mesh_analyzer/ui/screens/base_logs_screen.dart';
import 'package:mesh_analyzer/ui/live/live.dart' show SurveyLastHeard;
import 'package:mesh_analyzer/ui/screens/map_screen.dart';
import 'package:mesh_analyzer/ui/screens/network_map_detail_screen.dart';
import 'package:mesh_analyzer/ui/screens/rig_comparison_screen.dart';

import '../layout/window_sizes.dart';
import 'demo_harness.dart';

void main() {
  test('the screens tested here are all of them', () {
    expect(DemoMeshScreens.names, [
      'relays',
      'twoway',
      'relay-compare',
      'logger',
      'base-report',
      'relay-setup',
      'network',
      'network-density',
      'network-live',
      'network-all',
      'network-both',
      'report-mesh',
    ]);
  });

  for (final (label, size) in [('phone', phone), ('ipad', iPad11)]) {
    group(label, () {
      testWidgets('relays: Path colouring, relay pin, summary', (tester) async {
        await pumpDemoScreen(tester, 'relays', size: size);
        await renderPng(tester, 'relays-$label');
        // On a phone the session rows sit under the layer keys and the
        // headline: open the results sheet.
        if (size == phone) {
          await tester.drag(find.byKey(const ValueKey('layer-signal')),
              const Offset(0, -420));
          await settle(tester, 4);
        }
        expect(find.textContaining('Direct on '), findsWidgets);
        expect(find.textContaining('only through Solar'), findsWidgets);
        expect(find.byKey(const ValueKey('relay-pin-$demoSolarNodeNum')),
            findsOneWidget);
      });

      testWidgets('twoway: Margin with Weaker / Out / Back and a readout',
          (tester) async {
        await pumpDemoScreen(tester, 'twoway', size: size);
        await renderPng(tester, 'twoway-$label');
        expect(find.text('WEAKER'), findsOneWidget);
        expect(find.text('OUT'), findsOneWidget);
        expect(find.text('BACK'), findsOneWidget);
        final readout = find.byKey(const ValueKey('ping-readout'));
        expect(readout, findsOneWidget);
        expect(
            find.descendant(of: readout, matching: find.textContaining('Out ')),
            findsOneWidget);
      });

      testWidgets('relay-compare: without vs with the relay', (tester) async {
        await pumpDemoScreen(tester, 'relay-compare', size: size);
        await renderPng(tester, 'relay-compare-$label');
        expect(find.byType(RigComparisonScreen), findsOneWidget);
        expect(find.textContaining('relay'), findsWidgets);
      });

      testWidgets('logger: on and answering, pings heard', (tester) async {
        await pumpDemoScreen(tester, 'logger', size: size);
        await renderPng(tester, 'logger-$label');
        expect(find.text('Answering pings'), findsOneWidget);
        expect(find.text('The base node of your test mesh'), findsOneWidget);
        expect(find.textContaining('from Rover', skipOffstage: false),
            findsWidgets);
        await stopDemoLogger(tester);
      });

      testWidgets('base-report: lost pings both ways', (tester) async {
        await pumpDemoScreen(tester, 'base-report', size: size);
        await renderPng(tester, 'base-report-$label');
        expect(find.byType(BaseLogReportScreen), findsOneWidget);
        expect(find.textContaining('lost pings the base heard'), findsWidgets);
      });

      testWidgets('relay-setup: the relay card filled in', (tester) async {
        await pumpDemoScreen(tester, 'relay-setup', size: size);
        await renderPng(tester, 'relay-setup-$label');
        expect(find.byKey(const ValueKey('relay-row-$demoSolarNodeNum')),
            findsOneWidget);
        expect(find.textContaining('Relay 1 · Solar'), findsOneWidget);
      });

      testWidgets('network: map detail and summary', (tester) async {
        await pumpDemoScreen(tester, 'network', size: size);
        await renderPng(tester, 'network-$label');
        expect(find.byType(NetworkMapDetailScreen), findsOneWidget);
        expect(find.text('Cove drive'), findsWidgets);
      });

      testWidgets('network-both: the second node\'s MeshCore drive is there',
          (tester) async {
        await pumpDemoScreen(tester, 'network-both', size: size);
        await renderPng(tester, 'network-both-$label');
        expect(find.byType(NetworkMapDetailScreen), findsOneWidget);
        expect(find.textContaining('MeshCore'), findsWidgets);
      });

      testWidgets('network-density: density on', (tester) async {
        await pumpDemoScreen(tester, 'network-density', size: size);
        await renderPng(tester, 'network-density-$label');
        expect(find.byType(NetworkMapDetailScreen), findsOneWidget);
      });

      testWidgets('network-all: every Survey drive and the nodes',
          (tester) async {
        await pumpDemoScreen(tester, 'network-all', size: size);
        await renderPng(tester, 'network-all-$label');
        expect(find.byType(AllDrivesScreen), findsOneWidget);
        expect(find.byKey(const ValueKey('all-drives-summary')), findsOneWidget);
      });

      testWidgets('network-live: the Live map during a drive', (tester) async {
        await pumpDemoScreen(tester, 'network-live', size: size);
        await renderPng(tester, 'network-live-$label');
        expect(find.byType(MapScreen), findsOneWidget);
        // The mode line says Survey; the living element is the last node
        // heard with the one node count.
        expect(find.text('SURVEY'), findsOneWidget);
        expect(find.byType(SurveyLastHeard), findsOneWidget);
      });

      testWidgets('report-mesh: Both directions and Path', (tester) async {
        await pumpDemoScreen(tester, 'report-mesh', size: size);
        await renderPng(tester, 'report-mesh-$label');
        // Night style writes the labels in capitals.
        expect(
            find.textContaining(RegExp('both directions', caseSensitive: false),
                findRichText: true),
            findsWidgets);
        expect(
            find.textContaining(RegExp(r'via relay \d+ ?%'),
                findRichText: true),
            findsWidgets);
      });
    });
  }
}
