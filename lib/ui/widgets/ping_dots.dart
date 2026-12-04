// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../data/database/app_database.dart';
import '../../services/ping_path.dart';
import '../../utils/signal_color_mapper.dart';

// Ping dots on the map detail's round-trip layer (test mesh T2,
// requirements §6). Two colourings of the same dots: Margin (the link
// margin of the weaker leg, or the one leg known) and Path (direct, one
// colour per relay, lost). In both, the shape says the path: filled =
// direct, ringed = through a relay on either leg, hollow = no reply.

/// How the ping dots are coloured.
enum PingColouring {
  margin('Margin'),
  path('Path');

  final String label;
  const PingColouring(this.label);
}

/// The shape of a ping dot.
enum PingShape {
  /// Direct both ways.
  filled,

  /// Through a relay on either leg.
  ringed,

  /// No reply from the base.
  hollow,

  /// No reply, but an imported base log shows the base heard the ping (its
  /// answer was lost on the way back): hollow with a dot in the middle.
  lostBaseHeard,

  /// Never on air (refused or held back), or still waiting: small.
  small,
}

/// Colours of the Path colouring (they follow the colour-blind option:
/// [SignalColorMapper.good] / [SignalColorMapper.bad]).
Color get pathDirectColour => SignalColorMapper.good;
Color get pathLostColour => SignalColorMapper.bad;

/// Through a relay none of the session's relays matches.
Color get pathUnknownRelayColour => SignalColorMapper.unknown;
const pingNotSentColour = Color(0xFFE67E22);
const pingPendingColour = Color(0xFF95A5A6);

/// One colour per relay, in the order relays first appear on the map.
const relayPalette = [
  Color(0xFF8E44AD), // purple
  Color(0xFF00ACC1), // cyan
  Color(0xFFD81B60), // pink
  Color(0xFF3949AB), // indigo
  Color(0xFF6D4C41), // brown
  Color(0xFF00897B), // teal
];

/// [relayPalette] colour of each relay node number among [relays], in the
/// order they appear (by row id).
Map<int, Color> relayColours(Iterable<SessionRelay> relays) {
  final sorted = relays.toList()..sort((a, b) => a.id.compareTo(b.id));
  final out = <int, Color>{};
  for (final r in sorted) {
    out.putIfAbsent(
        r.nodeNum, () => relayPalette[out.length % relayPalette.length]);
  }
  return out;
}

/// A ping dot's colour and shape.
@immutable
class PingDotStyle {
  final Color colour;
  final PingShape shape;
  const PingDotStyle(this.colour, this.shape);

  @override
  bool operator ==(Object other) =>
      other is PingDotStyle && other.colour == colour && other.shape == shape;

  @override
  int get hashCode => Object.hash(colour, shape);

  @override
  String toString() => 'PingDotStyle($colour, $shape)';
}

/// The dot for [path]: [marginDb] is the margin the Margin colouring uses
/// (null = no base reading, drawn as "no data"); [relayColour] the Path
/// colour of each relay node number.
///
/// [baseHeard]: an imported base log shows the base heard this lost ping.
PingDotStyle pingDotStyle(
  PingPath path, {
  required PingColouring colouring,
  double? marginDb,
  Map<int, Color> relayColour = const {},
  bool baseHeard = false,
}) {
  switch (path.kind) {
    case PingPathKind.pending:
      return const PingDotStyle(pingPendingColour, PingShape.small);
    case PingPathKind.notOnAir:
      return const PingDotStyle(pingNotSentColour, PingShape.small);
    case PingPathKind.lost:
      return PingDotStyle(pathLostColour,
          baseHeard ? PingShape.lostBaseHeard : PingShape.hollow);
    case PingPathKind.direct:
    case PingPathKind.viaRelay:
      break;
  }
  final shape =
      path.kind == PingPathKind.direct ? PingShape.filled : PingShape.ringed;
  if (colouring == PingColouring.margin) {
    return PingDotStyle(
        marginDb == null
            ? SignalColorMapper.noData
            : SignalColorMapper.fromMargin(marginDb),
        shape);
  }
  if (path.kind == PingPathKind.direct) {
    return PingDotStyle(pathDirectColour, shape);
  }
  return PingDotStyle(
      relayColour[path.relay?.nodeNum] ?? pathUnknownRelayColour, shape);
}

/// The map circles of a dot with [style] at [at] (a ringed dot is two: the
/// dot and a ring around it, so the ring shows on any map style).
List<CircleMarker> pingDotCircles(LatLng at, PingDotStyle style) {
  final c = style.colour;
  switch (style.shape) {
    case PingShape.filled:
      return [
        CircleMarker(
            point: at,
            radius: 7,
            color: c.withValues(alpha: 0.85),
            borderColor: Colors.black54,
            borderStrokeWidth: 1),
      ];
    case PingShape.ringed:
      return [
        CircleMarker(
            point: at,
            radius: 10,
            color: Colors.transparent,
            borderColor: c,
            borderStrokeWidth: 2),
        CircleMarker(
            point: at,
            radius: 5.5,
            color: c.withValues(alpha: 0.9),
            borderColor: Colors.black54,
            borderStrokeWidth: 1),
      ];
    case PingShape.hollow:
      return [
        CircleMarker(
            point: at,
            radius: 7,
            color: Colors.transparent,
            borderColor: c,
            borderStrokeWidth: 3),
      ];
    case PingShape.lostBaseHeard:
      return [
        CircleMarker(
            point: at,
            radius: 7,
            color: Colors.transparent,
            borderColor: c,
            borderStrokeWidth: 3),
        CircleMarker(
            point: at,
            radius: 2.5,
            color: c,
            borderColor: Colors.white70,
            borderStrokeWidth: 0.5),
      ];
    case PingShape.small:
      return [
        CircleMarker(
            point: at,
            radius: 4,
            color: c.withValues(alpha: 0.85),
            borderColor: Colors.black54,
            borderStrokeWidth: 1),
      ];
  }
}

/// A small legend swatch drawn like the dot.
class PingShapeIcon extends StatelessWidget {
  final PingShape shape;
  final Color colour;
  const PingShapeIcon(this.shape, this.colour, {super.key});

  @override
  Widget build(BuildContext context) {
    final icon = switch (shape) {
      PingShape.filled => Icons.circle,
      PingShape.ringed => Icons.radio_button_checked,
      PingShape.hollow => Icons.radio_button_unchecked,
      PingShape.lostBaseHeard => Icons.adjust,
      PingShape.small => Icons.hourglass_bottom,
    };
    return Icon(icon, size: 12, color: colour);
  }
}

/// A relay's pin: an antenna in its colour with its name under it.
Marker relayPinMarker({
  required LatLng at,
  required String name,
  required Color colour,
  VoidCallback? onTap,
  Key? key,
}) =>
    Marker(
      point: at,
      width: 120,
      height: 48,
      alignment: Alignment.center,
      child: GestureDetector(
        key: key,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.settings_input_antenna,
                size: 24,
                color: colour,
                shadows: const [Shadow(color: Colors.white, blurRadius: 4)]),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 10)),
            ),
          ],
        ),
      ),
    );
