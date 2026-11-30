// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Bridge style of the network drive card: the three formats lay out
// with no overflow (long title, four hardware names, an empty route), the
// card carries the drive's numbers, and no node name shows unless asked.
// NETWORK_CARD_RENDER_DIR=/some/dir writes bridge-<format>.png (and
// bridge-<format>-empty.png) to look at.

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
import 'package:mesh_analyzer/ui/widgets/network/themes/bridge_network_card.dart';

import '../net_fixtures.dart';

int _node(int t) => 0x10000000 + (t ~/ 90) * 0x101;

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
      final n = _node(t);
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
      names: {
        for (var t = 0; t <= 1500; t += 90) _node(t): 'Ridge${t ~/ 90}',
      },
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
  testWidgets('Bridge network card: three formats, names only on request',
      (tester) async {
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
      hardware: const [
        'T1000-E, stock antenna',
        'Heltec V3 with 5.8 dBi roof whip',
        'RAK WisBlock on the dash',
        'Station G2 in the trunk',
      ],
      presets: const ['Long Fast'],
      protocolLabel: 'Meshtastic',
      bestConnectedRelays: 5,
      bestConnectedName: 'Hilltop',
    );
    expect(report.combined.strongestName, startsWith('Ridge'),
        reason: 'the fixture names the strongest node');
    final segments = report.combined.coverage.segments;
    final hidden = NetworkCardRoute.of(segments);
    addTearDown(tester.view.reset);

    Future<void> pump(ReportFormat format, NetworkCardRoute route,
        {required String title, bool names = false, String? png}) async {
      final key = GlobalKey();
      tester.view.physicalSize = format.size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox.fromSize(
            size: format.size,
            child: BridgeNetworkCard(
              data: data,
              title: title,
              format: format,
              route: route,
              showNodeNames: names,
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull,
          reason: '${format.name} overflowed or threw');
      if (dir == null || png == null) return;
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/$png.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    for (final format in ReportFormat.values) {
      await pump(format, hidden,
          title: networkCardTitle(data), png: 'bridge-${format.name}');
      expect(find.text('nodes per mile'), findsOneWidget);
      expect(find.text('of the route covered'), findsOneWidget);
      expect(find.text('MESH NETWORK DRIVE'), findsOneWidget);
      expect(find.text('ROUTE'), findsOneWidget);
      expect(find.text('TIME'), findsOneWidget);
      expect(find.text('HEARD DIRECTLY'), findsOneWidget);
      expect(find.textContaining('dB SNR, direct'), findsOneWidget);
      expect(find.text('through 5 relays'), findsOneWidget);
      expect(find.textContaining('Station G2 in the trunk'), findsOneWidget);
      expect(find.text('Long Fast'), findsOneWidget);
      expect(find.text('The start and end of the route are not shown.'),
          findsOneWidget);
      expect(find.textContaining('MESHUREMENT.COM'), findsOneWidget);
      expect(find.byKey(const ValueKey('network-card-route')), findsOneWidget);
      if (format == ReportFormat.wide) {
        expect(find.textContaining('Direct '), findsOneWidget);
      } else {
        expect(find.text('PACKETS BY HOPS'), findsOneWidget);
        expect(find.text('DIRECT'), findsOneWidget);
      }
      // Names off: no node name, and never a node number.
      expect(find.textContaining('Ridge'), findsNothing);
      expect(find.textContaining('Hilltop'), findsNothing);
      expect(find.textContaining('!1'), findsNothing);
    }

    for (final format in ReportFormat.values) {
      // Names on: the strongest and best-connected lines carry them.
      await pump(format, hidden, title: networkCardTitle(data), names: true);
      expect(find.textContaining(RegExp(r'^Ridge\d+ · ')), findsOneWidget);
      expect(find.text('Hilltop · through 5 relays'), findsOneWidget);

      // A long title and a route with nothing left to draw.
      await pump(format, NetworkCardRoute.empty,
          title: 'Saturday evening loop through the Cove, the canyon and '
              'back along Highway 111 with the roof whip',
          png: 'bridge-${format.name}-empty');
      expect(find.text('nodes per mile'), findsOneWidget);
      expect(find.text('COVERED'), findsNothing, reason: 'no key, no route');
      const tooShort =
          NetworkCardRoute(pieces: [], endsHidden: true, drivesHidden: 1);
      await pump(format, tooShort, title: networkCardTitle(data));
      expect(
          find.text(
              'The route is too short to show with its start and end hidden.'),
          findsOneWidget);
    }
  });
}
