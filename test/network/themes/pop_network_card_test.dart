// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Pop style of the network drive card: the three formats lay out with
// no overflow (long title, four hardware names, an empty route), the key
// texts are there, and no node name shows unless asked for.
// NETWORK_CARD_RENDER_DIR=/some/dir writes pop-<format>.png (plus
// pop-<format>-<variant>.png for the edge cases) to look at.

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
import 'package:mesh_analyzer/ui/widgets/network/themes/pop_network_card.dart';

import '../net_fixtures.dart';

const _names = [
  'Hilltop',
  'Cove Oasis',
  'Solar Ridge',
  'Mesa Repeater',
  'Desert Owl',
  'Palm Relay',
  'Canyon Base',
  'Quarry Node',
];

/// Every node number the winding drive hears.
final Map<int, String> _nodeNames = () {
  final m = <int, String>{};
  var i = 0;
  for (var t = 0; t <= 1500; t += 2) {
    final n = 0x10000000 + (t ~/ 90) * 0x101;
    for (final node in [n, n + 0x5000]) {
      m.putIfAbsent(node, () => '${_names[i % _names.length]} ${i++}');
    }
  }
  return m;
}();

/// A winding drive with a Bluetooth gap and several named nodes.
NetworkMapReport _windingReport({bool miles = true}) {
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
      miles: miles,
      names: _nodeNames,
      proSessions: const {});
}

NetworkCardData _data(NetworkMapReport report,
        {List<String> hardware = const ['T1000-E, stock antenna'],
        int drives = 1}) =>
    NetworkCardData(
      summary: report.combined,
      drives: drives,
      startedAt: DateTime(2026, 11, 20, 9, 14),
      nodeCounts: report.mapNodeCounts,
      hardware: hardware,
      presets: const ['Long Fast'],
      protocolLabel: 'Meshtastic',
      bestConnectedRelays: 4,
      bestConnectedName: 'Mesa Repeater 3',
    );

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

/// Every string drawn by a Text / RichText under [finder].
List<String> _texts(WidgetTester tester) => [
      for (final e in find.byType(RichText).evaluate())
        (e.widget as RichText).text.toPlainText(),
    ];

void main() {
  final dir = Platform.environment['NETWORK_CARD_RENDER_DIR'];

  testWidgets('Pop network card: formats, texts, names, PNGs', (tester) async {
    await tester.runAsync(() async {
      await _font('Fredoka', ['Fredoka-Variable.ttf']);
    });
    addTearDown(tester.view.reset);
    final report = _windingReport();
    final segments = report.combined.coverage.segments;
    final route = NetworkCardRoute.of(segments);
    final data = _data(report);
    final strongestName = report.combined.strongestName;
    expect(strongestName, isNotNull, reason: 'the fixture names its nodes');

    Future<void> pump(ReportFormat format, Widget card, String file) async {
      final key = GlobalKey();
      tester.view.physicalSize = format.size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox.fromSize(size: format.size, child: card),
        ),
      ));
      expect(tester.takeException(), isNull,
          reason: '$file overflowed or threw');
      if (dir == null) return;
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/$file.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    for (final format in ReportFormat.values) {
      await pump(
          format,
          PopNetworkCard(
            data: data,
            title: networkCardTitle(data),
            format: format,
            route: route,
          ),
          'pop-${format.name}');
      expect(find.textContaining('nodes per mile'), findsOneWidget);
      expect(find.textContaining('of the route covered'), findsOneWidget);
      expect(find.textContaining('dB SNR'), findsOneWidget);
      expect(find.textContaining('through 4 relays'), findsOneWidget);
      expect(find.textContaining('T1000-E, stock antenna'), findsOneWidget);
      expect(find.text('Long Fast'), findsOneWidget);
      expect(find.text('MESH NETWORK DRIVE'), findsOneWidget);
      expect(find.text('LoRa Field Report'), findsOneWidget);
      expect(find.text('meshurement.com'), findsOneWidget);
      expect(find.textContaining('start and end of the route are not shown'),
          findsOneWidget);
      expect(find.byKey(const ValueKey('network-card-hops')), findsOneWidget);
      expect(find.byKey(const ValueKey('network-card-route')), findsOneWidget);
      // Names off: no node name anywhere, and never a node number.
      final texts = _texts(tester).join('\n');
      for (final name in {..._nodeNames.values, 'Mesa Repeater 3'}) {
        expect(texts.contains(name), isFalse, reason: '$name on the card');
      }
      expect(RegExp(r'!?[0-9a-f]{8}').hasMatch(texts), isFalse,
          reason: 'a node number on the card');
    }

    // Names on: the two lines carry them.
    for (final format in ReportFormat.values) {
      await pump(
          format,
          PopNetworkCard(
            data: data,
            title: networkCardTitle(data),
            format: format,
            route: route,
            showNodeNames: true,
          ),
          'pop-${format.name}-names');
      expect(find.textContaining('$strongestName · '), findsOneWidget);
      expect(find.textContaining('Mesa Repeater 3 · through 4 relays'),
          findsOneWidget);
    }

    // Edge cases: a long title, four hardware names and several drives in
    // km; a route with nothing left once the ends are hidden; no route.
    final crowded = _data(_windingReport(miles: false),
        hardware: const [
          'T1000-E, stock antenna',
          'Heltec V3 on the roof, 5.8 dBi whip',
          'RAK WisBlock in the glovebox',
          'Station G2 with a Yagi on the mast',
        ],
        drives: 3);
    final kmRoute = NetworkCardRoute.of(
        _windingReport(miles: false).combined.coverage.segments);
    const tooShort =
        NetworkCardRoute(pieces: [], endsHidden: true, drivesHidden: 1);
    for (final format in ReportFormat.values) {
      await pump(
          format,
          PopNetworkCard(
            data: crowded,
            title: 'A very long title for the drive card that goes on and on '
                'past the edge of any format',
            format: format,
            route: kmRoute,
          ),
          'pop-${format.name}-crowded');
      expect(find.textContaining('nodes per km'), findsOneWidget);
      expect(find.text('MESH NETWORK DRIVES'), findsOneWidget);
      expect(find.textContaining('Station G2'), findsOneWidget);

      await pump(
          format,
          PopNetworkCard(
            data: data,
            title: networkCardTitle(data),
            format: format,
            route: tooShort,
          ),
          'pop-${format.name}-short');
      expect(find.textContaining('too short to show'), findsOneWidget);

      await pump(
          format,
          PopNetworkCard(
            data: data,
            title: networkCardTitle(data),
            format: format,
            route: NetworkCardRoute.empty,
          ),
          'pop-${format.name}-empty');
      expect(find.text('No route to show.'), findsOneWidget);
    }
  });
}
