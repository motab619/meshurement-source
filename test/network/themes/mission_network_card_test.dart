// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Mission style of the network drive card: the three formats lay out
// without overflow (long title, four hardware names, a route with nothing
// to draw), the content is the night card's, and no node name shows unless
// asked for.
// NETWORK_CARD_RENDER_DIR=/some/dir writes mission-<format>.png (and
// mission-<format>-empty.png, mission-<format>-names.png) to look at.

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/network/network_card.dart';
import 'package:mesh_analyzer/services/network/network_drive_loader.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/ui/widgets/field_report/report_style.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_share_card.dart'
    show networkCardTitle;
import 'package:mesh_analyzer/ui/widgets/network/themes/mission_network_card.dart';
import 'package:mesh_analyzer/utils/app_info.dart';

import '../net_fixtures.dart';

/// Node names the card must never show without "Show node names".
final _names = {
  for (var k = 0; k <= 1500 ~/ 90; k++) 0x10000000 + k * 0x101: 'Ridge$k',
};
const _bestName = 'Hilltop';

/// A winding drive with a Bluetooth gap and several named nodes.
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
      names: _names,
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
  testWidgets('Mission network card: three formats, content, no names',
      (tester) async {
    await tester.runAsync(() async {
      await _font('B612', [
        'B612-Regular.ttf',
        'B612-Italic.ttf',
        'B612-Bold.ttf',
        'B612-BoldItalic.ttf',
      ]);
      await _font('B612Mono', ['B612Mono-Regular.ttf', 'B612Mono-Bold.ttf']);
      await _font('CourierPrime',
          ['CourierPrime-Regular.ttf', 'CourierPrime-Bold.ttf']);
    });
    final dir = Platform.environment['NETWORK_CARD_RENDER_DIR'];
    final report = _windingReport();
    final data = NetworkCardData(
      summary: report.combined,
      drives: 1,
      startedAt: DateTime(2026, 11, 20, 9, 14),
      nodeCounts: report.mapNodeCounts,
      hardware: const [
        'T1000-E, stock antenna',
        'Heltec V3 with 5.8 dBi roof whip',
        'RAK WisBlock on the mast',
        'Station G2 with Yagi',
      ],
      presets: const ['Long Fast'],
      protocolLabel: 'Meshtastic',
      bestConnectedRelays: 3,
      bestConnectedName: _bestName,
    );
    expect(report.combined.strongestName, isNotNull,
        reason: 'the fixture must have a name to hide');
    final segments = report.combined.coverage.segments;
    final hidden = NetworkCardRoute.of(segments);
    expect(hidden.isEmpty, isFalse);
    const longTitle = 'Coachella Valley evening loop past the date groves, '
        'the wash and the east ridge, second attempt with the roof whip';
    const emptyRoute =
        NetworkCardRoute(pieces: [], endsHidden: true, drivesHidden: 1);

    final cases = [
      ('', networkCardTitle(data), hidden, false),
      ('-names', networkCardTitle(data), hidden, true),
      ('-long', longTitle, hidden, false),
      ('-empty', networkCardTitle(data), emptyRoute, false),
      (
        '-whole',
        networkCardTitle(data),
        NetworkCardRoute.of(segments, hideEndsM: 0),
        false
      ),
    ];
    addTearDown(tester.view.reset);
    for (final (suffix, title, route, names) in cases) {
      for (final format in ReportFormat.values) {
        final key = GlobalKey();
        tester.view.physicalSize = format.size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox.fromSize(
              size: format.size,
              child: MissionNetworkCard(
                data: data,
                title: title,
                format: format,
                route: route,
                showNodeNames: names,
              ),
            ),
          ),
        ));
        final what = '${format.name}$suffix';
        expect(tester.takeException(), isNull,
            reason: '$what overflowed or threw');

        expect(find.textContaining('Nodes per mile'), findsOneWidget,
            reason: what);
        expect(find.textContaining('Of the route covered'), findsOneWidget);
        expect(find.textContaining('DRIVE DATA'), findsOneWidget);
        expect(find.textContaining('PACKETS BY HOPS'), findsOneWidget);
        expect(find.textContaining('FINDINGS AND EQUIPMENT'), findsOneWidget);
        expect(find.text('HARDWARE'), findsOneWidget);
        expect(find.text('Long Fast'), findsOneWidget);
        expect(find.text('MESH NETWORK DRIVE'), findsOneWidget);
        expect(find.text(AppInfo.website), findsOneWidget);
        expect(find.textContaining('through 3 relays'), findsOneWidget);
        expect(find.textContaining('dB SNR, direct'), findsOneWidget);
        expect(
            find.byKey(const ValueKey('network-card-route')), findsOneWidget);
        if (route.endsHidden && !route.isEmpty) {
          expect(
              find.textContaining('start and end of the route are not shown'),
              findsOneWidget);
        }
        if (route.isEmpty) {
          expect(find.textContaining('too short to show'), findsOneWidget);
        }
        if (!route.endsHidden) {
          expect(find.textContaining('not shown'), findsNothing);
        }

        // Names only with the switch; never a node number.
        final strongest = report.combined.strongestName!;
        if (names) {
          expect(find.textContaining('$strongest · '), findsOneWidget);
          expect(find.textContaining('$_bestName · '), findsOneWidget);
        } else {
          expect(find.textContaining(_bestName), findsNothing);
          for (final n in _names.values) {
            expect(find.textContaining(RegExp('\\b$n\\b')), findsNothing,
                reason: '$what shows $n');
          }
        }
        expect(find.textContaining(RegExp(r'![0-9a-f]{8}')), findsNothing);

        if (dir == null) continue;
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/mission-${format.name}$suffix.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    }
  });

  testWidgets('Mission network card: a short drive heard nothing',
      (tester) async {
    final report = buildNetworkMapReport(
        [
          NetworkDrive(
            sessionId: 1,
            start: sec(0),
            end: sec(20),
            track: straightDrive(fromS: 0, toS: 20, every: 5),
            receptions: const [],
          ),
        ],
        miles: false,
        names: const {},
        proSessions: const {});
    final data =
        NetworkCardData(summary: report.combined, drives: 1, startedAt: sec(0));
    addTearDown(tester.view.reset);
    for (final format in ReportFormat.values) {
      tester.view.physicalSize = format.size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(Center(
        child: SizedBox.fromSize(
          size: format.size,
          child: MissionNetworkCard(
            data: data,
            title: networkCardTitle(data),
            format: format,
            route: NetworkCardRoute.of(report.combined.coverage.segments),
          ),
        ),
      ));
      expect(tester.takeException(), isNull, reason: format.name);
      expect(find.textContaining('Nothing heard'), findsOneWidget);
      expect(find.textContaining('FINDINGS AND EQUIPMENT'), findsNothing);
    }
  });
}
