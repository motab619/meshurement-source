// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// One map, two meshes (live view 1.1, package D): the Survey layers on the
// Live map (NetworkLiveLayers + NetworkLiveLegend + NetworkLiveControls)
// and the saved map detail, with one mesh and with both (a MeshCore drive
// alongside the demo's newest Meshtastic drive), sparse and dense, zoomed
// out and in, dark and light, phone, 320 at text 1.3 and iPad. Fails on any
// exception or overflow. PNGs with
//   LIVE_RENDER_DIR=/some/dir flutter test test/live/onemap/

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mesh_analyzer/services/network_cells.dart';
import 'package:mesh_analyzer/services/network_map_data.dart';
import 'package:mesh_analyzer/ui/live/shell/live_layers.dart';
import 'package:mesh_analyzer/ui/panel_screens/start/start_kit.dart'
    show StartMode;
import 'package:mesh_analyzer/ui/screens/network_map_detail_screen.dart';
import 'package:mesh_analyzer/ui/widgets/base_map_layers.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_live.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_map_layers.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_providers.dart';

import 'onemap_harness.dart';

/// The Live map as the shell mounts it: one FlutterMap, the Survey layers
/// and the folded colour key (the layers sheet holds Signal / + Density).
class _LiveMap extends StatelessWidget {
  const _LiveMap(
      {super.key,
      required this.mapId,
      required this.center,
      required this.zoom});
  final int mapId;
  final LatLng center;
  final double zoom;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(children: [
          FlutterMap(
            options: MapOptions(initialCenter: center, initialZoom: zoom),
            children: [
              const BaseMapLayers(),
              NetworkLiveLayers(mapId: mapId),
            ],
          ),
          // The folded key; a tap opens the layers sheet (Signal /
          // + Density and the colour key).
          Positioned(
            left: 8,
            bottom: 12,
            child: LiveMapKeyChip(
                layers: LiveLayersContext(
                    mode: StartMode.survey, networkMapId: mapId)),
          ),
        ]),
      );
}

/// The map's data once its providers have loaded (watched by a
/// placeholder so the auto-dispose providers stay alive).
Future<NetworkMapData> _data(WidgetTester tester, Seeded s,
    {required bool dark}) async {
  await tester.pumpWidget(UncontrolledProviderScope(
    container: s.container,
    child: app(Consumer(builder: (context, ref, _) {
      ref.watch(networkMapDataProvider(s.mapId));
      ref.watch(networkReportProvider(s.mapId));
      return const SizedBox.expand();
    }), dark: dark),
  ));
  await settle(tester);
  return s.container.read(networkMapDataProvider(s.mapId)).requireValue;
}

/// Centre of the newest drive's track, and a point where both meshes were
/// heard in one square (or any square).
(LatLng, LatLng) _focus(NetworkMapData d) {
  final t = d.tracks[d.currentSessionId]!;
  final mid = t[t.length ~/ 2];
  final squares = networkCellSquares(d.currentCells);
  final shared = squares.where((s) => s.length > 1).toList();
  final pick = (shared.isNotEmpty
      ? shared
      : squares)[(shared.isNotEmpty ? shared : squares).length ~/ 3];
  return (
    LatLng(mid.$1, mid.$2),
    LatLng(pick.first.centerLat, pick.first.centerLon)
  );
}

void main() {
  final variants = <(String, bool, bool)>[
    ('one', false, false),
    ('two', true, false),
    ('two-dense', true, true),
  ];
  for (final (mesh, meshCore, dense) in variants) {
    for (final dark in [true, false]) {
      final theme = dark ? 'dark' : 'light';
      testWidgets('Live map $mesh $theme: zoomed out, in, key, popover',
          (tester) async {
        await window(tester, phone);
        final s = await seed(tester, meshCore: meshCore, dense: dense);
        final d = await _data(tester, s, dark: dark);
        expect(d.twoMeshes, meshCore);
        final (mid, square) = _focus(d);
        for (final (zoomName, centre, zoom) in [
          ('out', mid, 13.2),
          ('mid', square, 15.6),
          ('in', square, 17.2),
        ]) {
          await tester.pumpWidget(UncontrolledProviderScope(
            container: s.container,
            child: app(
                _LiveMap(
                    key: ValueKey(zoomName),
                    mapId: s.mapId,
                    center: centre,
                    zoom: zoom),
                dark: dark),
          ));
          await settle(tester, 8);
          expect(tester.takeException(), isNull);
          await png(tester, 'live-$mesh-$zoomName-$theme');
        }
        // One map, both meshes: no split, no pane labels.
        expect(find.byType(FlutterMap), findsOneWidget);
        expect(find.byKey(const ValueKey('live-mesh-choice')), findsNothing);
        expect(find.byKey(const ValueKey('network-legend-meshes')),
            findsNothing); // folded
        await tester.tap(find.byKey(const ValueKey('live-map-key')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // The layers sheet's key says which shape is which with both
        // meshes on the map.
        expect(find.byKey(const ValueKey('network-legend-meshes')),
            meshCore ? findsOneWidget : findsNothing);
        await png(tester, 'live-$mesh-key-$theme');
        Navigator.of(
                tester.element(find.byKey(const ValueKey('live-layers-sheet'))))
            .pop();
        await tester.pumpAndSettle();

        // The popover of a square (both meshes' nodes on a shared one).
        final ctx = tester.element(find.byType(FlutterMap));
        final ref = ProviderScope.containerOf(ctx);
        expect(ref, s.container);
        showNetworkCellAt(ctx, d, square, onNode: (_) {});
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
            find.byKey(const ValueKey('network-cell-popover')), findsOneWidget);
        if (meshCore &&
            networkCellSquares(d.currentCells).any((q) => q.length > 1)) {
          expect(find.byKey(const ValueKey('network-cell-mesh-meshtastic')),
              findsOneWidget);
          expect(find.byKey(const ValueKey('network-cell-mesh-meshcore')),
              findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await png(tester, 'live-$mesh-popover-$theme');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      });
    }
  }

  testWidgets('Live map two meshes, 320 at text 1.3, key open', (tester) async {
    await window(tester, narrow);
    final s = await seed(tester, meshCore: true);
    final d = await _data(tester, s, dark: true);
    final (mid, _) = _focus(d);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: s.container,
      child: app(_LiveMap(mapId: s.mapId, center: mid, zoom: 14),
          dark: true, scale: 1.3),
    ));
    await settle(tester, 8);
    await tester.tap(find.byKey(const ValueKey('live-map-key')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await png(tester, 'live-two-narrow-x1.3');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });

  for (final (sizeName, size, scale) in [
    ('phone', phone, 1.0),
    ('narrow', narrow, 1.3),
    ('ipad', ipad, 1.0),
  ]) {
    for (final meshCore in [false, true]) {
      for (final dark in [true, false]) {
        final name =
            '${meshCore ? 'two' : 'one'}-$sizeName-${dark ? 'dark' : 'light'}';
        testWidgets('map detail $name', (tester) async {
          await window(tester, size);
          final s = await seed(tester, meshCore: meshCore);
          final maps =
              await tester.runAsync(() => s.db.select(s.db.coverageMaps).get());
          final map = maps!.firstWhere((m) => m.id == s.mapId);
          await tester.pumpWidget(UncontrolledProviderScope(
            container: s.container,
            child:
                app(NetworkMapDetailScreen(map: map), dark: dark, scale: scale),
          ));
          await settle(tester);
          await tester.pump(const Duration(seconds: 1));
          await settle(tester);
          expect(tester.takeException(), isNull);
          // The mesh switch is gone: one map, both meshes.
          expect(find.byKey(const ValueKey('network-protocol-choice')),
              findsNothing);
          await png(tester, 'detail-$name');
          await tester.tap(find.byKey(const ValueKey('network-legend-toggle')));
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('network-legend-meshes')),
              meshCore ? findsOneWidget : findsNothing);
          await png(tester, 'detail-key-$name');
          await tester.tap(find.byKey(const ValueKey('network-legend-toggle')));
          await tester.pump();

          final list = find
              .descendant(
                  of: find.byKey(const ValueKey('network-results')),
                  matching: find.byType(Scrollable))
              .first;
          await tester.scrollUntilVisible(
              find.byKey(const ValueKey('network-links-card')), 200,
              scrollable: list);
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('network-mesh-tag-meshcore')),
              meshCore ? findsWidgets : findsNothing);
          await png(tester, 'detail-links-$name');
          await tester.scrollUntilVisible(
              find.byKey(const ValueKey('network-show-earlier'),
                  skipOffstage: false),
              300,
              scrollable: list);
          await tester.drag(list, const Offset(0, -300));
          await tester.pump();
          expect(tester.takeException(), isNull);
          await png(tester, 'detail-drives-$name');
          if (meshCore) {
            expect(
                find.byWidgetPredicate((w) =>
                    w.key is ValueKey<String> &&
                    (w.key! as ValueKey<String>)
                        .value
                        .startsWith('network-drive-mesh-')),
                findsWidgets);
          }
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(milliseconds: 100));
        });
      }
    }
  }

  test('NetworkCell keys of a shared square agree', () {
    // (guards the side-by-side drawing: both meshes' cells of a square
    // share their key)
    const a = NetworkCell(
        row: 3,
        col: 4,
        south: 0,
        west: 0,
        north: 1,
        east: 1,
        bestMarginDb: 5,
        nodes: [],
        sessionIds: {},
        protocol: 'meshtastic');
    const b = NetworkCell(
        row: 3,
        col: 4,
        south: 0,
        west: 0,
        north: 1,
        east: 1,
        bestMarginDb: -2,
        nodes: [],
        sessionIds: {},
        protocol: 'meshcore');
    final squares = networkCellSquares([b, a]);
    expect(squares.single.map((c) => c.protocol), ['meshtastic', 'meshcore']);
    final left = networkCellMarkPoints(a, slot: 0, slots: 2);
    final right = networkCellMarkPoints(b, slot: 1, slots: 2);
    double cx(List<LatLng> p) =>
        p.map((e) => e.longitude).reduce((x, y) => x + y) / p.length;
    expect(cx(left), lessThan(0.5));
    expect(cx(right), greaterThan(0.5));
    expect(right, hasLength(4)); // a diamond
    expect(left.length, greaterThan(8)); // a circle
    // Side by side, each fully visible: a gap between them, and each in
    // its own half of the square.
    final leftEast = left.map((e) => e.longitude).reduce(math.max);
    final rightWest = right.map((e) => e.longitude).reduce(math.min);
    expect(rightWest - leftEast, greaterThan(0.05));
    expect(leftEast, lessThan(0.5));
    expect(rightWest, greaterThan(0.5));

    // An earlier drive's round mark under a current diamond takes the left
    // side too (the layers pair across).
    final earlier = networkCellMarks([a], 0.25, alongside: [b]).single;
    expect(
        earlier.points.map((e) => e.longitude).reduce(math.max), lessThan(0.5));
    final alone = networkCellMarks([a], 0.25).single;
    expect(alone.points.map((e) => e.longitude).reduce(math.max),
        greaterThan(0.9));
  });
}
