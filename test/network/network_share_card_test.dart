// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The network share card (docs/design/network-mode.md D6): the route with
// its start and end hidden, no node name unless asked for, the sheet's
// switches, and the three formats laid out without overflow.
// NETWORK_CARD_RENDER_DIR=/some/dir writes the formats as PNGs to look at.

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/services/network/network_card.dart';
import 'package:mesh_analyzer/services/network/network_coverage.dart';
import 'package:mesh_analyzer/services/network/network_drive_loader.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/report_style.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_share_card.dart';

import 'net_fixtures.dart';
import 'network_phase4_ui_test.dart' show pumpDetail, tearDownTree;

double _length(NetworkCardRoute r) {
  var m = 0.0;
  for (final p in r.pieces) {
    for (var i = 1; i < p.points.length; i++) {
      m += math.sqrt(math.pow(p.points[i].x - p.points[i - 1].x, 2) +
          math.pow(p.points[i].y - p.points[i - 1].y, 2));
    }
  }
  return m;
}

/// A drive east at 15 m/s for [seconds], node 0x29 heard along the first
/// third.
NetworkMapReport _report({int seconds = 300, int session = 1}) =>
    buildNetworkMapReport(
        [
          NetworkDrive(
            sessionId: session,
            start: sec(0),
            end: sec(seconds),
            track: straightDrive(
                fromS: 0, toS: seconds, every: 5, session: session),
            receptions: [
              for (var t = 0; t <= seconds / 3; t += 10)
                rx(t, 0x11110029,
                    east: t * 15.0, snr: 4.5 + t / 10, session: session),
              rx(30, 0x22220077,
                  east: 450, hops: 1, relay: 0x29, snr: 2, session: session),
            ],
          ),
        ],
        miles: true,
        names: {0x11110029: 'HILL'},
        proSessions: const {});

/// A winding drive with a Bluetooth gap and several nodes, for the PNGs.
NetworkMapReport _windingReport() {
  final track = <TrackFix>[];
  final recs = <NetReception>[];
  var x = 0.0, y = 0.0;
  for (var t = 0; t <= 1500; t += 2) {
    final heading = 0.9 * math.sin(t / 170) + t / 900;
    x += 26 * math.cos(heading);
    y += 26 * math.sin(heading);
    final p = at(x, y);
    track.add(TrackFix(
        sessionId: 1, time: sec(t), lat: p.lat, lon: p.lon, accuracyM: 5));
    final heard = t < 520 || (t > 760 && t < 1000) || t > 1340;
    if (heard && t % 14 == 0) {
      final n = 0x10000000 + (t ~/ 90) * 0x101;
      recs.add(rx(t, n, east: x, north: y, snr: 9.5 - (t % 9)));
      if (t % 42 == 0) {
        recs.add(rx(t + 1, n + 0x5000,
            east: x, north: y, hops: 1 + t % 3, relay: n & 0xff, snr: 1));
      }
    }
  }
  return buildNetworkMapReport(
      [
        NetworkDrive(
          sessionId: 1,
          start: sec(0),
          end: sec(1500),
          track: track,
          receptions: recs,
          linkDown: [TimeSpan(sec(1100), sec(1180))],
        ),
      ],
      miles: true,
      names: const {},
      proSessions: const {});
}

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  group('NetworkCardRoute', () {
    final segments = _report().combined.coverage.segments;

    test('hides the first and last 500 m of the drive', () {
      final whole = NetworkCardRoute.of(segments, hideEndsM: 0);
      final hidden = NetworkCardRoute.of(segments);
      expect(_length(whole), closeTo(4500, 5));
      expect(_length(hidden), closeTo(3500, 5));
      expect(hidden.endsHidden, isTrue);
      expect(whole.endsHidden, isFalse);
      // Nothing within 500 m of the start (the origin) is drawn.
      for (final p in hidden.extent) {
        final d = math.sqrt(p.x * p.x + p.y * p.y);
        expect(d, greaterThan(499));
        expect(d, lessThan(4001));
      }
      expect({for (final p in hidden.pieces) p.state},
          {RouteStepState.covered, RouteStepState.uncovered});
    });

    test('is metres from the start, turned by a fixed angle', () {
      final a = NetworkCardRoute.of(segments, hideEndsM: 0);
      final b = NetworkCardRoute.of(segments, hideEndsM: 0);
      final first = a.pieces.first.points.first;
      expect(first.x, closeTo(0, 0.01));
      expect(first.y, closeTo(0, 0.01));
      final end = a.pieces.last.points.last;
      expect(end.x, b.pieces.last.points.last.x, reason: 'same every share');
      // The drive went due east; the picture doesn't.
      expect(end.y.abs(), greaterThan(1));
      final north = NetworkCardRoute.of(segments, hideEndsM: 0, rotation: 0);
      expect(north.pieces.last.points.last.x, closeTo(4500, 5));
      expect(north.pieces.last.points.last.y, closeTo(0, 1));
    });

    test('a drive shorter than both ends draws nothing', () {
      final short = _report(seconds: 60).combined.coverage.segments; // 900 m
      final r = NetworkCardRoute.of(short);
      expect(r.isEmpty, isTrue);
      expect(r.drivesHidden, 1);
      expect(NetworkCardRoute.of(short, hideEndsM: 0).isEmpty, isFalse);
      expect(NetworkCardRoute.of(const []).isEmpty, isTrue);
    });
  });

  test('strongest line: no name unless asked, never a node number', () {
    final r = _report();
    NetworkCardData data(NetworkMapReport r) =>
        NetworkCardData(summary: r.combined, drives: 1, startedAt: sec(0));
    expect(data(r).strongestLine(showName: false), '14.5 dB SNR, direct');
    expect(data(r).strongestLine(showName: true), 'HILL · 14.5 dB SNR, direct');
    final unnamed = buildNetworkMapReport(r.drives,
        miles: true, names: {0x11110029: '!11110029'}, proSessions: const {});
    expect(data(unnamed).strongestLine(showName: true), '14.5 dB SNR, direct');
  });

  testWidgets('the three formats lay out; PNGs on request', (tester) async {
    await tester.runAsync(() async {
      await _font('B612', [
        'B612-Regular.ttf',
        'B612-Italic.ttf',
        'B612-Bold.ttf',
        'B612-BoldItalic.ttf',
      ]);
      await _font('B612Mono', ['B612Mono-Regular.ttf', 'B612Mono-Bold.ttf']);
    });
    final dir = Platform.environment['NETWORK_CARD_RENDER_DIR'];
    final report = _windingReport();
    final data = NetworkCardData(
      summary: report.combined,
      drives: 1,
      startedAt: DateTime(2026, 11, 20, 9, 14),
      nodeCounts: report.mapNodeCounts,
      hardware: const ['T1000-E, stock antenna'],
      presets: const ['Long Fast'],
      protocolLabel: 'Meshtastic',
    );
    final segments = report.combined.coverage.segments;
    addTearDown(tester.view.reset);
    for (final hide in [true, false]) {
      final route =
          NetworkCardRoute.of(segments, hideEndsM: hide ? hideRouteEndsM : 0);
      for (final format in ReportFormat.values) {
        final key = GlobalKey();
        tester.view.physicalSize = format.size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox.fromSize(
              size: format.size,
              child: NetworkShareCard(
                data: data,
                title: networkCardTitle(data),
                format: format,
                route: route,
              ),
            ),
          ),
        ));
        expect(tester.takeException(), isNull,
            reason: '${format.name} overflowed or threw');
        expect(find.textContaining('nodes per mile'), findsOneWidget);
        if (format != ReportFormat.wide) {
          expect(find.text('PACKETS BY HOPS'), findsOneWidget);
        }
        if (dir == null) continue;
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/network-${format.name}${hide ? '' : '-whole'}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    }
  });

  testWidgets('sheet: names off and ends hidden every time; free',
      (tester) async {
    await pumpDetail(tester, pro: false, recordedWithPro: false);
    // Tall, so the preview and the switches under it are built together.
    tester.view.physicalSize = const Size(402, 1700) * 3;
    await tester.pumpAndSettle();
    Future<void> open() async {
      await tester.tap(find.byKey(const ValueKey('network-map-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('network-map-share-card')));
      await tester.pumpAndSettle();
    }

    await open();
    final card = find.byType(NetworkShareCard);
    expect(card, findsOneWidget);
    expect(find.text('SHARE'), findsOneWidget, reason: 'no Pro gate');
    Finder inCard(String text) =>
        find.descendant(of: card, matching: find.textContaining(text));
    expect(inCard('10.5 dB SNR, direct'), findsOneWidget);
    expect(inCard('HILL'), findsNothing);
    expect(inCard('start and end of the route are not shown'), findsOneWidget);
    expect(inCard('nodes per mile'), findsOneWidget);
    expect(inCard('of the route covered'), findsOneWidget);
    expect(inCard('Valley'), findsNothing, reason: 'never the map name');

    final names = find.byKey(const ValueKey('network-card-names'));
    await tester.tap(names);
    await tester.pumpAndSettle();
    expect(inCard('Hilltop · 10.5 dB SNR, direct'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('network-card-hide-ends')));
    await tester.pumpAndSettle();
    expect(inCard('not shown'), findsNothing);

    // Closed and opened again: both back to their defaults.
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await open();
    expect(inCard('HILL'), findsNothing);
    expect(inCard('start and end of the route are not shown'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tearDownTree(tester);
  });

  testWidgets('map recorded with two nodes: the menu still opens the sheet',
      (tester) async {
    // Field test 2026-11-27: on a map with a Meshtastic and a MeshCore
    // drive "Share drive report…" did nothing (the main mesh's report was
    // read while nothing kept it loaded).
    final db = await pumpDetail(tester, pro: false, recordedWithPro: false);
    await tester.runAsync(() async {
      final map = (await db.select(db.coverageMaps).get()).single;
      await db.createSession(
          coverageMapId: map.id,
          mode: SessionMode.network,
          channelName: '',
          protocol: 'meshcore',
          loraPreset: 'MC_SF7_BW62.5_CR5');
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    tester.view.physicalSize = const Size(402, 1700) * 3;
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const ValueKey('network-map-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('network-map-share-card')));
    await tester.pumpAndSettle();
    final card = find.byType(NetworkShareCard);
    expect(card, findsOneWidget);
    // The main node's mesh only: its one drive, its range setting.
    expect(
        find.descendant(of: card, matching: find.textContaining('Long Fast')),
        findsWidgets);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tearDownTree(tester);
  });
}
