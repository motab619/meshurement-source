// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Coverage tab and what it opens, front-panel style, on demo data:
// phone in Night and Bright, 320 wide at text 1.3 and an iPad. Fails on
// any exception or overflow; with PANEL_RENDER_DIR=<dir> writes PNGs:
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel_screens/coverage/

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import 'package:mesh_analyzer/demo/demo_profile.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/ui/screens/coverage_map_detail_screen.dart';
import 'package:mesh_analyzer/ui/screens/rig_comparison_screen.dart';
import 'package:mesh_analyzer/ui/widgets/comparison_actions.dart';
import 'package:mesh_analyzer/ui/widgets/export_dialog.dart';
import 'package:mesh_analyzer/ui/widgets/session_verdict.dart';
import 'package:mesh_analyzer/ui/widgets/terrain_opt_in_sheet.dart';
import 'package:mesh_analyzer/ui/widgets/terrain_profile_sheet.dart';
import 'package:mesh_analyzer/ui/screens/coverage_map_list_screen.dart';
import 'package:mesh_analyzer/ui/widgets/ping_dots.dart';

import 'coverage_render_harness.dart';

void main() {
  group('coverage list', () {
    for (final rc in standardCases) {
      testWidgets('maps ${rc.suffix()}', (tester) async {
        await pumpCoverage(tester, 'list', rc,
            home: (_) => const CoverageMapListScreen(), tall: 1500);
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets('fresh install', (tester) async {
      await pumpCoverage(tester, 'list-empty', const RenderCase(phoneSize),
          empty: true, home: (_) => const CoverageMapListScreen());
      expect(tester.takeException(), isNull);
    });
  });

  group('link test map', () {
    for (final rc in standardCases) {
      testWidgets('signal ${rc.suffix()}', (tester) async {
        await pumpCoverage(tester, 'detail-signal', rc,
            home: (s) => CoverageMapDetailScreen(map: s.cove),
            afterPump: (tester, s) async {
              // Open the sheet to read the sessions.
              if (rc.size.width < 800) {
                await tester.drag(find.byKey(const ValueKey('layer-signal')),
                    const Offset(0, -500));
                await settle(tester, 6);
              }
            });
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets('pings by path, relay mesh', (tester) async {
      await pumpCoverage(tester, 'detail-path', const RenderCase(phoneSize),
          home: (s) => CoverageMapDetailScreen(
                map: s.byId(s.ids.relayMapId),
                showPings: true,
                showOnlySessions: {s.ids.relayRidge},
                initialColouring: PingColouring.path,
              ));
      expect(tester.takeException(), isNull);
    });
    testWidgets('pings margin both legs, light', (tester) async {
      await pumpCoverage(
          tester, 'detail-twoway', const RenderCase(phoneSize, dark: false),
          home: (s) => CoverageMapDetailScreen(
                map: s.byId(s.ids.relayMapId),
                showPings: true,
                showOnlySessions: {s.ids.relayMoved},
              ));
      expect(tester.takeException(), isNull);
    });
  });

  group('compare', () {
    for (final rc in standardCases) {
      testWidgets('two sides ${rc.suffix()}', (tester) async {
        await pumpCoverage(tester, 'compare', rc,
            overrides: [aiAnalysisAvailableProvider.overrideWithValue(true)],
            home: (s) => RigComparisonScreen(
                  map: s.byId(s.ids.relayMapId),
                  sessionIdsA: [s.ids.noRelay],
                  sessionIdsB: [s.ids.relayRidge],
                ),
            afterPump: (tester, s) async {
              await tester.runAsync(
                  () => Future<void>.delayed(const Duration(seconds: 2)));
              await settle(tester, 8);
              if (rc.size.width < 800) {
                await tester.drag(find.byKey(const ValueKey('compare-rssi')),
                    const Offset(0, -500));
                await settle(tester, 6);
              }
            },
            tall: rc.size.width < 800 ? 2400 : null);
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets('by distance, scrolled', (tester) async {
      await pumpCoverage(
          tester, 'compare-range', const RenderCase(phoneSize, dark: false),
          home: (s) => RigComparisonScreen(
                map: s.byId(s.ids.relayMapId),
                sessionIdsA: [s.ids.noRelay],
                sessionIdsB: [s.ids.relayRidge],
              ),
          afterPump: (tester, s) async {
            await tester.runAsync(
                () => Future<void>.delayed(const Duration(seconds: 3)));
            await settle(tester, 12);
          },
          tall: 8000);
      expect(tester.takeException(), isNull);
    });
    testWidgets('picker', (tester) async {
      await pumpCoverage(tester, 'compare-picker', const RenderCase(phoneSize),
          home: (s) =>
              RigComparisonPickerScreen(map: s.byId(s.ids.relayMapId)));
      expect(tester.takeException(), isNull);
    });
  });

  group('sheets and dialogs', () {
    for (final rc in const [
      RenderCase(phoneSize),
      RenderCase(phoneSize, dark: false),
      RenderCase(narrowSize, scale: 1.3),
    ]) {
      testWidgets('export ${rc.suffix()}', (tester) async {
        await pumpCoverage(tester, 'export', rc,
            home: (s) => Consumer(
                  builder: (context, ref, _) => Scaffold(
                    body: Center(
                      child: TextButton(
                        onPressed: () => showExportDialog(context, ref,
                            mapId: s.cove.id, mapName: 'Cove', sessionId: 1),
                        child: const Text('go'),
                      ),
                    ),
                  ),
                ),
            afterPump: (tester, s) async {
              await tester.tap(find.text('go'));
              await settle(tester, 4);
            });
        expect(tester.takeException(), isNull);
      });
      testWidgets('terrain opt-in ${rc.suffix()}', (tester) async {
        await pumpCoverage(tester, 'terrain-optin', rc,
            home: (s) => const Scaffold(body: TerrainOptInSheet()));
        expect(tester.takeException(), isNull);
      });
      testWidgets('line of sight ${rc.suffix()}', (tester) async {
        await pumpCoverage(tester, 'terrain-profile', rc,
            overrides: [
              elevationSourceProvider.overrideWithValue(demoElevationSource())
            ],
            home: (s) => const Scaffold(
                  body: TerrainProfileSheet(
                    base: LatLng(33.6626, -116.2989),
                    target: LatLng(33.6726, -116.2889),
                  ),
                ));
        expect(tester.takeException(), isNull);
      });
      testWidgets('verdict ${rc.suffix()}', (tester) async {
        await pumpCoverage(tester, 'verdict', rc,
            home: (s) => const Scaffold(
                  body: Padding(
                    padding: EdgeInsets.all(16),
                    child: SessionVerdictText(sessionId: 1),
                  ),
                ));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
