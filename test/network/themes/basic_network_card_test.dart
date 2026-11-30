// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Basic style of the network drive report: the three formats lay out
// without overflow (long title, four hardware names, an empty route), the
// key texts are there, and no node name shows unless asked for.
// NETWORK_CARD_RENDER_DIR=/some/dir writes the formats as PNGs to look at.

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
import 'package:mesh_analyzer/ui/widgets/network/themes/basic_network_card.dart';

import '../net_fixtures.dart';

/// Every node the winding drive hears, named, so a leak would show.
const _nodeNames = <String>[
  'Ridge', 'Hilltop', 'Kestrel', 'Oasis', 'Canyon', 'Mesa', 'Palms', 'Dune', //
  'Quarry', 'Arroyo', 'Summit', 'Wash', 'Bluff', 'Sage', 'Yucca', 'Flats',
  'Tower', 'Gully',
];

int _node(int k) => 0x10000000 + k * 0x101;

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
      final n = _node(t ~/ 90);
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
        for (var k = 0; k < _nodeNames.length; k++) ...{
          _node(k): _nodeNames[k],
          _node(k) + 0x5000: '${_nodeNames[k]} Far',
        },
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
  testWidgets('Basic network card: three formats, key texts, no names',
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
      hardware: const ['T1000-E, stock antenna'],
      presets: const ['Long Fast'],
      protocolLabel: 'Meshtastic',
      bestConnectedRelays: 4,
      bestConnectedName: 'Summit',
    );
    final stressed = NetworkCardData(
      summary: report.combined,
      drives: 3,
      startedAt: DateTime(2026, 11, 20, 9, 14),
      nodeCounts: report.mapNodeCounts,
      hardware: const [
        'T1000-E, stock antenna',
        'Heltec V3 with 5.8 dBi roof whip on the truck',
        'RAK WisBlock 4631 in a Pelican case',
        'Station G2, 8 dBi fibreglass on the mast',
      ],
      presets: const ['Long Fast', 'Medium Slow'],
      protocolLabel: 'Meshtastic',
      bestConnectedRelays: 5,
      bestConnectedName: 'Summit',
    );
    final segments = report.combined.coverage.segments;
    final hidden = NetworkCardRoute.of(segments);
    expect(hidden.isEmpty, isFalse);
    const longTitle = 'Saturday morning loop through the cove, the canyon '
        'road and back over the ridge to the trailhead parking';

    addTearDown(tester.view.reset);

    Future<GlobalKey> pump(NetworkCardData d, ReportFormat format,
        NetworkCardRoute route, String title,
        {bool names = false}) async {
      final key = GlobalKey();
      tester.view.physicalSize = format.size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox.fromSize(
            size: format.size,
            child: BasicNetworkCard(
              data: d,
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
      return key;
    }

    Future<void> save(GlobalKey key, String name) async {
      if (dir == null) return;
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    void noNames() {
      for (final n in _nodeNames) {
        expect(find.textContaining(n), findsNothing,
            reason: 'node name "$n" on the card without showNodeNames');
      }
    }

    for (final format in ReportFormat.values) {
      // The usual card.
      final key = await pump(data, format, hidden, networkCardTitle(data));
      expect(find.textContaining('Nodes per mile'), findsOneWidget);
      expect(find.text('of the route covered'), findsOneWidget);
      expect(find.text('MESH NETWORK DRIVE'), findsOneWidget);
      expect(find.text('NODES HEARD'), findsOneWidget);
      expect(find.text('HEARD DIRECTLY'), findsOneWidget);
      expect(find.text('PACKETS BY HOPS'), findsOneWidget);
      expect(find.text('Direct'), findsOneWidget);
      expect(find.text('STRONGEST'), findsOneWidget);
      expect(find.text('through 4 relays'), findsOneWidget);
      expect(find.text('T1000-E, stock antenna'), findsOneWidget);
      expect(find.text('Long Fast'), findsOneWidget);
      expect(find.text('Meshtastic'), findsOneWidget);
      expect(find.text('Covered'), findsOneWidget);
      expect(find.text('The start and end of the route are not shown.'),
          findsOneWidget);
      expect(find.text('meshurement.com'), findsOneWidget);
      final strongest = data.strongestLine(showName: false)!;
      expect(find.text(strongest), findsOneWidget);
      noNames();
      await save(key, 'basic-${format.name}');

      // Names on: the two lines carry them.
      await pump(data, format, hidden, networkCardTitle(data), names: true);
      expect(find.text(data.strongestLine(showName: true)!), findsOneWidget);
      expect(find.text('Summit · through 4 relays'), findsOneWidget);

      // Long title, four hardware names, three drives, whole route.
      final whole = NetworkCardRoute.of(segments, hideEndsM: 0);
      final k2 = await pump(stressed, format, whole, longTitle);
      expect(find.text('MESH NETWORK DRIVES'), findsOneWidget);
      expect(find.text('DRIVES'), findsOneWidget);
      expect(find.textContaining('Pelican case'), findsOneWidget);
      expect(find.textContaining('not shown'), findsNothing);
      noNames();
      await save(k2, 'basic-${format.name}-stressed');

      // No route at all, and one too short once its ends are hidden.
      final k3 = await pump(data, format, NetworkCardRoute.empty, longTitle);
      expect(find.text('Covered'), findsNothing);
      await save(k3, 'basic-${format.name}-empty');
      const tooShort =
          NetworkCardRoute(pieces: [], endsHidden: true, drivesHidden: 1);
      await pump(data, format, tooShort, networkCardTitle(data));
      expect(find.textContaining('not shown'), findsNothing,
          reason: 'the empty box says it instead');
    }
  });
}
