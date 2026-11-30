// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Ping dot colour and shape on the map detail (test mesh T2): the shape is
// the path in both colourings.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/ping_path.dart';
import 'package:mesh_analyzer/ui/widgets/ping_dots.dart';
import 'package:mesh_analyzer/utils/signal_color_mapper.dart';

const solar = SessionRelay(id: 4, sessionId: 1, nodeNum: 0x29, name: 'Solar');
const roof = SessionRelay(id: 9, sessionId: 2, nodeNum: 0x44, name: 'Roof');

void main() {
  const direct = PingPath(PingPathKind.direct);
  const viaSolar = PingPath(PingPathKind.viaRelay, relay: solar);
  const viaUnknown = PingPath(PingPathKind.viaRelay);
  const lost = PingPath(PingPathKind.lost);
  const notSent = PingPath(PingPathKind.notOnAir);
  final colours = relayColours(const [roof, solar]);

  test('relay colours follow the order relays were recorded', () {
    expect(colours[0x29], relayPalette[0]);
    expect(colours[0x44], relayPalette[1]);
  });

  test('Margin: colour from the margin, shape from the path', () {
    expect(pingDotStyle(direct, colouring: PingColouring.margin, marginDb: 25),
        PingDotStyle(SignalColorMapper.fromMargin(25), PingShape.filled));
    expect(
        pingDotStyle(viaSolar, colouring: PingColouring.margin, marginDb: 5),
        PingDotStyle(SignalColorMapper.fromMargin(5), PingShape.ringed));
    expect(pingDotStyle(viaSolar, colouring: PingColouring.margin),
        const PingDotStyle(SignalColorMapper.noData, PingShape.ringed),
        reason: 'a relayed reply has no base margin');
    expect(pingDotStyle(lost, colouring: PingColouring.margin),
        const PingDotStyle(pathLostColour, PingShape.hollow));
    expect(pingDotStyle(notSent, colouring: PingColouring.margin).shape,
        PingShape.small);
  });

  test('Path: direct, one colour per relay, an unmatched relay, lost', () {
    PingDotStyle path(PingPath p) =>
        pingDotStyle(p, colouring: PingColouring.path, relayColour: colours);
    expect(path(direct),
        const PingDotStyle(pathDirectColour, PingShape.filled));
    expect(path(viaSolar), PingDotStyle(colours[0x29]!, PingShape.ringed));
    expect(path(viaUnknown),
        const PingDotStyle(pathUnknownRelayColour, PingShape.ringed));
    expect(path(lost), const PingDotStyle(pathLostColour, PingShape.hollow));
  });

  test('circles: a ringed dot is a dot and a ring; hollow has no fill', () {
    const at = LatLng(33.7, -116.2);
    expect(pingDotCircles(at, const PingDotStyle(Colors.red, PingShape.filled)),
        hasLength(1));
    final ringed =
        pingDotCircles(at, const PingDotStyle(Colors.red, PingShape.ringed));
    expect(ringed, hasLength(2));
    expect(ringed.first.color, Colors.transparent);
    final hollow =
        pingDotCircles(at, const PingDotStyle(Colors.red, PingShape.hollow));
    expect(hollow.single.color, Colors.transparent);
    expect(hollow.single.borderColor, Colors.red);
  });
}
