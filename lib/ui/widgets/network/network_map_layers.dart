// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/database/app_database.dart';
import '../../../providers.dart';
import '../../../services/coverage_interpolation.dart';
import '../../../services/network/network_coverage.dart';
import '../../../services/network/network_density.dart';
import '../../../services/network/network_drive_loader.dart';
import '../../../services/network/network_meshes.dart';
import '../../../services/network/network_types.dart';
import '../../../services/network_cells.dart';
import '../../../services/network_map_data.dart';
import '../../../utils/link_margin.dart';
import '../../../utils/signal_color_mapper.dart';
import '../../panel/panel.dart';
import '../../panel_screens/survey-map/survey_panel_parts.dart';
import '../../theme/app_theme.dart';
import 'mesh_mark.dart';
import 'network_providers.dart';

/// Opacity of the current drive's cells and of the earlier drives' (the
/// base layer under it).
const networkCurrentOpacity = 0.6;
const networkEarlierOpacity = 0.25;

Color networkCellColour(NetworkCell c) => c.bestMarginDb == null
    ? SignalColorMapper.noData
    : SignalColorMapper.fromMargin(c.bestMarginDb!);

/// A Meshtastic cell's circle: its radius as a share of the 50 m square
/// (a small gap between neighbours, so a road of cells reads as a row of
/// beads, not one bar).
const networkRoundMarkRadius = 0.46;

/// A MeshCore cell's diamond: its half diagonal as a share of the square
/// (a little more than the circle's radius: about the same area).
const networkDiamondMarkHalf = networkRoundMarkRadius * diamondScale;

/// On a square heard on both meshes: each mark's size against a single
/// mark, and how far (share of the square) its centre sits left / right.
/// Each mark stays in its own half with a gap between them (the diamond's
/// half diagonal 0.46 × 1.18 × 0.46 ≈ 0.25 of the square from a centre
/// 0.28 off the middle: about 0.03 short of it; the circle 0.07), so
/// neither covers the other at any zoom where squares are drawn one by
/// one (integration pass 2026-11-27: the round mark sat partly behind the
/// diamond).
const networkPairScale = 0.46;
const networkPairOffset = 0.28;

/// The cells of one 50 m square: one per mesh heard there, Meshtastic
/// first.
List<List<NetworkCell>> networkCellSquares(Iterable<NetworkCell> cells) {
  final by = <(int, int), List<NetworkCell>>{};
  for (final c in cells) {
    (by[c.key] ??= []).add(c);
  }
  return [
    for (final g in by.values)
      g
        ..sort((a, b) => MeshMark.of(a.protocol)
            .index
            .compareTo(MeshMark.of(b.protocol).index)),
  ];
}

/// The mark of [cell] as a polygon on the ground: a circle (Meshtastic)
/// or a diamond (MeshCore) filling its square, or, on a square heard on
/// both meshes ([slot] 0 = left, 1 = right of [slots] 2), half the square
/// each, side by side.
List<LatLng> networkCellMarkPoints(NetworkCell cell,
    {int slot = 0, int slots = 1}) {
  final w = cell.east - cell.west, h = cell.north - cell.south;
  final cy = (cell.south + cell.north) / 2;
  // Two marks: left and right of the centre, each in its own half with a
  // gap between them ([networkPairScale], [networkPairOffset]).
  final pair = slots > 1;
  final cx = (cell.west + cell.east) / 2 +
      (pair ? (slot == 0 ? -1 : 1) * networkPairOffset * w : 0);
  final scale = pair ? networkPairScale : 1.0;
  switch (MeshMark.of(cell.protocol)) {
    case MeshMark.round:
      final rx = w * networkRoundMarkRadius * scale,
          ry = h * networkRoundMarkRadius * scale;
      return [
        for (var i = 0; i < 32; i++)
          LatLng(cy + ry * math.sin(i * math.pi / 16),
              cx + rx * math.cos(i * math.pi / 16)),
      ];
    case MeshMark.diamond:
      final dx = w * networkDiamondMarkHalf * scale,
          dy = h * networkDiamondMarkHalf * scale;
      return [
        LatLng(cy + dy, cx),
        LatLng(cy, cx + dx),
        LatLng(cy - dy, cx),
        LatLng(cy, cx - dx),
      ];
  }
}

/// Every cell of [cells] as its mesh mark ([networkCellMarkPoints]), in
/// its margin colour at [opacity].
/// With [rim], a thin light outline keeps two marks of a shared square
/// (and neighbours) apart.
///
/// A square is shared when both meshes were heard in it in [cells] or in
/// [alongside] (the other layer: earlier drives under the current one),
/// and then each mark takes its mesh's side (round left, diamond right),
/// so a faint earlier round mark never sits behind a current diamond.
List<Polygon> networkCellMarks(Iterable<NetworkCell> cells, double opacity,
    {bool rim = false, Iterable<NetworkCell> alongside = const []}) {
  final marks = <(int, int), Set<MeshMark>>{};
  for (final c in [...cells, ...alongside]) {
    (marks[c.key] ??= {}).add(MeshMark.of(c.protocol));
  }
  return [
    for (final square in networkCellSquares(cells))
      for (final c in square)
        Polygon(
          points: (marks[c.key]?.length ?? 1) > 1
              ? networkCellMarkPoints(c,
                  slot: MeshMark.of(c.protocol).index, slots: 2)
              : networkCellMarkPoints(c),
          // Heard only through a relay we can't name: a hollow mark in
          // the colour of the signal that reached us.
          color: networkCellColour(c)
              .withValues(alpha: c.viaRelayOnly ? opacity * 0.2 : opacity),
          borderStrokeWidth: c.viaRelayOnly ? 2.5 : (rim ? 1 : 0),
          borderColor: c.viaRelayOnly
              ? networkCellColour(c)
                  .withValues(alpha: math.min(1, opacity + 0.35))
              : Colors.white.withValues(alpha: 0.8),
        ),
  ];
}

/// How a network map is drawn (Phase 4): the density layer, the node
/// filter, the covered route and the stops. Everything off = phase 2.
class NetworkLayerOptions {
  /// The drives analysed (null while loading: tracks and cells only).
  final NetworkMapReport? report;

  /// Signal + density.
  final bool density;

  /// Density as a blue shift (else saturation).
  final bool blue;

  /// Only this node's receptions and density cells.
  final int? filterNode;

  const NetworkLayerOptions({
    this.report,
    this.density = false,
    this.blue = false,
    this.filterNode,
  });
}

/// Colour of a density cell holding [count] nodes on a map whose busiest
/// cell holds [max]: saturation (grey → vivid violet) by default, or a
/// blue shift (pale cyan → deep blue).
Color networkDensityColour(int count, int max, {bool blue = false}) {
  final t = max <= 1 ? 1.0 : ((count - 1) / (max - 1)).clamp(0.0, 1.0);
  return blue
      ? HSLColor.fromAHSL(1, 190 + 45 * t, 0.85, 0.75 - 0.4 * t).toColor()
      : HSLColor.fromAHSL(1, 280, 0.1 + 0.8 * t, 0.5).toColor();
}

/// Opacity of the density squares (under the signal cells).
const networkDensityOpacity = 0.45;

/// [data]'s cells narrowed to [node]: the cells where it painted, coloured
/// by its own best margin there, from the drives in [sessions] only.
List<NetworkCell> filteredNetworkCells(NetworkMapData data, int node,
    {Set<int>? sessions}) {
  final out = <NetworkCell>[];
  for (final c in data.allCells) {
    if (sessions != null && c.sessionIds.intersection(sessions).isEmpty) {
      continue;
    }
    final row = c.nodes.where((n) => n.nodeNum == node && n.minHops == 0);
    if (row.isEmpty) continue;
    out.add(NetworkCell(
      row: c.row,
      col: c.col,
      south: c.south,
      west: c.west,
      north: c.north,
      east: c.east,
      bestMarginDb: row.first.bestMarginDb,
      nodes: [row.first],
      sessionIds: c.sessionIds,
      protocol: c.protocol,
    ));
  }
  return out;
}

/// Route colours: covered, not covered (driven, nothing heard within
/// ~250 m and a minute), unknown (grey dashed: Bluetooth link down or no
/// GPS fix).
const networkCoveredColour = Color(0xDD3987E5);
const networkUncoveredColour = Color(0xCCE8E2D6);
const networkUnknownColour = Color(0xCC8A8F98);

Polyline _segmentLine(RouteSegment s, {required bool current}) {
  final unknown = s.state.unknown;
  final colour = switch (s.state) {
    RouteStepState.covered => networkCoveredColour,
    RouteStepState.uncovered => networkUncoveredColour,
    _ => networkUnknownColour,
  };
  return Polyline(
    points: [for (final p in s.points) LatLng(p.lat, p.lon)],
    strokeWidth: s.state == RouteStepState.covered ? 4 : (unknown ? 3 : 2),
    color: current ? colour : colour.withValues(alpha: colour.a * 0.5),
    pattern: unknown
        ? StrokePattern.dashed(segments: const [8, 6])
        : const StrokePattern.solid(),
  );
}

/// One drive's route: its covered / not covered / unknown segments when
/// the analysis has them, else the plain track.
List<Polyline> _routeLines(
    int sessionId, List<(double, double)> track, List<RouteSegment>? segments,
    {required bool current}) {
  if (segments != null && segments.isNotEmpty) {
    return [
      for (final s in segments)
        if (s.points.length >= 2) _segmentLine(s, current: current),
    ];
  }
  if (track.length < 2) return const [];
  return [
    Polyline(
      points: [for (final (lat, lon) in track) LatLng(lat, lon)],
      strokeWidth: current ? 3 : 2,
      color: current ? const Color(0xCC3987E5) : const Color(0x663987E5),
    ),
  ];
}

/// The flutter_map layers of a network map, bottom to top: density
/// squares (Signal + density), the earlier drives' cells (faint), the
/// route (covered / not covered / unknown, or the plain track before the
/// analysis is ready), the current drive's cells, the stops. With a node
/// filter only that node's cells and density show. Spread into
/// `FlutterMap.children`.
List<Widget> networkMapLayers(NetworkMapData data,
    {bool showTracks = true,
    bool showEarlier = true,
    NetworkLayerOptions options = const NetworkLayerOptions()}) {
  final current = data.currentSessionId;
  final report = options.report;
  final node = options.filterNode;
  final filtered = node != null && report != null;

  // With one node picked every square would count 1: no density then.
  final densityCells = report == null || !options.density || filtered
      ? const <DensityCell>[]
      : report.density.cells.values.toList();
  final densityMax = report?.density.maxCount ?? 0;

  final segmentsBySession = <int, List<RouteSegment>>{};
  for (final s
      in report?.combined.coverage.segments ?? const <RouteSegment>[]) {
    (segmentsBySession[s.sessionId] ??= []).add(s);
  }

  final List<NetworkCell> currentCells, earlierCells;
  if (filtered) {
    currentCells =
        filteredNetworkCells(data, node, sessions: report.proSessions);
    earlierCells = const [];
  } else {
    currentCells = data.currentCells;
    earlierCells = showEarlier ? data.earlierCells : const [];
  }

  return [
    if (densityCells.isNotEmpty)
      PolygonLayer(
        key: const ValueKey('network-density-cells'),
        polygons: [
          for (final c in densityCells)
            () {
              final b = report!.density.grid.boundsOf(c.key);
              return Polygon(
                points: [
                  LatLng(b.south, b.west),
                  LatLng(b.north, b.west),
                  LatLng(b.north, b.east),
                  LatLng(b.south, b.east),
                ],
                color: networkDensityColour(c.count, densityMax,
                        blue: options.blue)
                    .withValues(alpha: networkDensityOpacity),
                // How many different nodes; drawn only where it fits
                // the square at this zoom.
                label: '${c.count}',
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black, blurRadius: 3)],
                ),
              );
            }(),
        ],
      ),
    if (earlierCells.isNotEmpty)
      PolygonLayer(
        key: const ValueKey('network-earlier-cells'),
        // Small round marks stay round (the default simplifies them into
        // polygons).
        simplificationTolerance: 0,
        polygons: networkCellMarks(earlierCells, networkEarlierOpacity,
            alongside: currentCells),
      ),
    if (showTracks)
      PolylineLayer(
        key: const ValueKey('network-tracks'),
        polylines: [
          for (final MapEntry(key: id, value: t) in data.tracks.entries)
            // A two-node Survey's drives share the phone's track: once.
            if ((showEarlier || id == current) && data.drawsTrack(id))
              ..._routeLines(id, t, segmentsBySession[id],
                  current:
                      data.currentSessionIds.contains(id) || id == current),
        ],
      ),
    PolygonLayer(
      key: const ValueKey('network-current-cells'),
      // Small round marks stay round (the default simplifies them into
      // polygons).
      simplificationTolerance: 0,
      polygons: networkCellMarks(currentCells, networkCurrentOpacity,
          rim: true, alongside: earlierCells),
    ),
    NetworkCellDots(cells: currentCells),
    if (report != null && report.stops.isNotEmpty)
      MarkerLayer(
        key: const ValueKey('network-stops'),
        markers: [
          for (final s in report.stops)
            if (showEarlier || s.sessionId == current)
              Marker(
                point: LatLng(s.lat, s.lon),
                // Room for "stopped 12 min" in the app's wide font (110
                // overflowed by a few pixels); the label is centred.
                width: 150,
                height: 22,
                child: NetworkStopMarker(minutes: s.minutes),
              ),
        ],
      ),
  ];
}

/// A 50 m cell is a few pixels wide once a whole drive is on screen, too
/// small to see or tap: below [minCellPx] each square gets a mark of its
/// colour instead (the ground-sized marks take over when zoomed in): a
/// round mark for Meshtastic, a diamond for MeshCore, both side by side on
/// a square heard on both meshes.
class NetworkCellDots extends StatelessWidget {
  final List<NetworkCell> cells;

  /// Packets a selected node relayed to us (the all-drives view): each
  /// mark hollow with a dot in its middle, apart from the node's own.
  final bool relayedBy;
  const NetworkCellDots(
      {super.key, required this.cells, this.relayedBy = false});

  static const minCellPx = 14.0;
  static const dotPx = 14.0;

  /// Screen patch (px) that shows one mark per mesh when zoomed out.
  static const binPx = 16.0;

  /// Metres per logical pixel at [lat] and [zoom] (Web Mercator).
  static double metresPerPixel(double lat, double zoom) =>
      156543.03392 * math.cos(lat * math.pi / 180) / math.pow(2, zoom);

  @override
  Widget build(BuildContext context) {
    if (cells.isEmpty) return const SizedBox.shrink();
    final camera = MapCamera.of(context);
    final mpp = metresPerPixel(camera.center.latitude, camera.zoom);
    if (InterpolationParams.cellMeters / mpp >= minCellPx) {
      return const SizedBox.shrink();
    }
    // One mark per mesh per patch of screen the size of a mark: zoomed
    // out, a drive's squares are a few pixels apart and drawing each one
    // piled marks into a smear. Each patch shows its best square of each
    // mesh (the same "best link" rule as a square).
    final bins = <(int, int), Map<MeshMark, NetworkCell>>{};
    for (final c in cells) {
      final p = camera.projectAtZoom(LatLng(c.centerLat, c.centerLon));
      final key = ((p.dx / binPx).floor(), (p.dy / binPx).floor());
      final byMark = bins[key] ??= {};
      final mark = MeshMark.of(c.protocol);
      final old = byMark[mark];
      if (old == null || _better(c, old)) byMark[mark] = c;
    }
    return MarkerLayer(
      key: ValueKey(
          relayedBy ? 'network-cell-dots-relayed-by' : 'network-cell-dots'),
      markers: [
        for (final bin in bins.values)
          () {
            final marks = [
              for (final m in MeshMark.values)
                if (bin[m] case final c?) c
            ];
            final lat =
                marks.fold(0.0, (s, c) => s + c.centerLat) / marks.length;
            final lon =
                marks.fold(0.0, (s, c) => s + c.centerLon) / marks.length;
            final pair = marks.length > 1;
            return Marker(
              point: LatLng(lat, lon),
              width: pair ? dotPx * 2 : dotPx,
              height: dotPx,
              child: IgnorePointer(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final c in marks)
                      if (relayedBy)
                        RelayedByMark(
                            mark: MeshMark.of(c.protocol),
                            size: dotPx,
                            colour: networkCellColour(c))
                      else
                        MeshMarkIcon.of(c.protocol,
                            size: dotPx,
                            colour: networkCellColour(c),
                            border: Colors.white,
                            borderWidth: c.viaRelayOnly ? 2.5 : 1.5,
                            filled: !c.viaRelayOnly),
                  ],
                ),
              ),
            );
          }(),
      ],
    );
  }

  static bool _better(NetworkCell a, NetworkCell b) {
    // A square with a node heard directly beats a relay-only one.
    if (a.viaRelayOnly != b.viaRelayOnly) return b.viaRelayOnly;
    final ma = a.bestMarginDb, mb = b.bestMarginDb;
    if (ma == null) return false;
    return mb == null || ma > mb;
  }
}

/// The mark of a packet a selected node relayed to us (all-drives view):
/// its mesh's shape hollow in [colour], with a dot in the middle.
class RelayedByMark extends StatelessWidget {
  const RelayedByMark(
      {super.key,
      required this.mark,
      required this.size,
      required this.colour});

  final MeshMark mark;
  final double size;
  final Color colour;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            MeshMarkIcon(
                mark: mark,
                size: size,
                colour: colour,
                borderWidth: 2,
                filled: false),
            Container(
              width: size * 0.3,
              height: size * 0.3,
              decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
            ),
          ],
        ),
      );
}

/// [cells] (packets a selected node relayed to us) as ground-sized marks:
/// hollow, a dotted rim in the signal's colour.
List<Polygon> networkRelayedByMarks(Iterable<NetworkCell> cells) => [
      for (final c in cells)
        Polygon(
          points: networkCellMarkPoints(c),
          color: networkCellColour(c).withValues(alpha: 0.08),
          borderStrokeWidth: 2.5,
          borderColor: networkCellColour(c),
          pattern: const StrokePattern.dotted(),
        ),
    ];

/// "stopped 6 min" on a network map (§4 Q3: stops count for the signal,
/// not for density or nodes per mile).
class NetworkStopMarker extends StatelessWidget {
  final int minutes;
  const NetworkStopMarker({super.key, required this.minutes});

  @override
  Widget build(BuildContext context) {
    final chrome = Theme.of(context).mapChrome;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: chrome.panel,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_parking, size: 12, color: chrome.onOverlay),
            const SizedBox(width: 3),
            Text('stopped $minutes min',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: chrome.onOverlay)),
          ],
        ),
      ),
    );
  }
}

/// The margin key of a network map (one [MarginBand] legend for the app),
/// what the faint cells are, the route key, and the Signal only / Signal +
/// density toggle ([onDensity]; null hides it).
class NetworkLegend extends StatefulWidget {
  final bool hasEarlier;
  final bool density;
  final bool blue;
  final int densityMax;
  final bool hasRoute;
  final ValueChanged<bool>? onDensity;

  /// Density/filter need Pro for this map (shows a PRO tag on the toggle).
  final bool densityLocked;

  /// Starts folded to one row of colours ("Key"); a tap opens it. For the
  /// map detail on a phone, where the open key covered a third of the map.
  final bool collapsible;

  /// The meshes on the map (`sessions.protocol` values). With two, the key
  /// says which shape is which (round = Meshtastic, diamond = MeshCore);
  /// with one, nothing about shapes.
  final List<String> meshes;

  const NetworkLegend({
    super.key,
    this.collapsible = false,
    this.meshes = const [],
    this.hasEarlier = false,
    this.density = false,
    this.blue = false,
    this.densityMax = 0,
    this.hasRoute = false,
    this.onDensity,
    this.densityLocked = false,
  });

  @override
  State<NetworkLegend> createState() => _NetworkLegendState();
}

class _NetworkLegendState extends State<NetworkLegend> {
  bool _open = false;

  bool get hasEarlier => widget.hasEarlier;
  bool get density => widget.density;
  bool get blue => widget.blue;
  int get densityMax => widget.densityMax;
  bool get hasRoute => widget.hasRoute;
  ValueChanged<bool>? get onDensity => widget.onDensity;
  bool get densityLocked => widget.densityLocked;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final body = PanelText.body(context, color: c.legend)
        .copyWith(fontSize: 12.5, height: 1.3);
    final note = body.copyWith(color: c.silkscreen);
    Widget line(Color colour, String text, {bool dashed = false}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              child: dashed
                  ? Row(children: [
                      Container(width: 6, height: 3, color: colour),
                      const SizedBox(width: 4),
                      Container(width: 6, height: 3, color: colour),
                    ])
                  : Container(height: 3, color: colour),
            ),
            const SizedBox(width: 7),
            Flexible(child: Text(text, style: body)),
          ],
        );
    Widget swatch(Color colour) => Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: colour,
            border: Border.all(color: Colors.black38, width: 0.5),
          ),
        );
    final twoMeshes = orderedMeshes(widget.meshes).length > 1;
    Widget shape(String protocol, {double size = 12}) =>
        MeshMarkIcon.of(protocol,
            size: size, colour: c.legend, border: c.legend, borderWidth: 0);
    // Where the map gives the open key less height than it needs (a
    // small phone at large text) its list scrolls, so the close key
    // never runs off the top of the map. Unbounded (a list): as is.
    return LayoutBuilder(
      builder: (context, box) => Container(
        key: const ValueKey('network-legend'),
        padding: const EdgeInsets.all(4),
        decoration: mapKeyDecoration(c),
        constraints: box.maxHeight.isFinite
            ? BoxConstraints(maxHeight: box.maxHeight)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // The toggle and the folded key share a line where they fit:
            // the folded legend covers less of the map than two lines.
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (onDensity != null)
                  NetworkDensityToggle(
                      density: density,
                      locked: densityLocked,
                      onChanged: onDensity!),
                if (widget.collapsible)
                  Semantics(
                    button: true,
                    expanded: _open,
                    child: InkWell(
                      key: const ValueKey('network-legend-toggle'),
                      onTap: () => setState(() => _open = !_open),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!_open) ...[
                                for (final b in MarginBand.values)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 2),
                                    child: swatch(b.colour),
                                  ),
                                if (twoMeshes) ...[
                                  const SizedBox(width: 4),
                                  shape(meshMeshtastic, size: 11),
                                  const SizedBox(width: 2),
                                  shape(meshMeshCore, size: 11),
                                ],
                              ],
                              const SizedBox(width: 4),
                              MapKeyLabel(_open ? 'Hide key' : 'Key', size: 11),
                              Icon(
                                  _open
                                      ? Icons.expand_more
                                      : Icons.chevron_right,
                                  size: 18,
                                  color: c.silkscreen),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (!widget.collapsible || _open)
              // Where the map gives the open key less height than it needs
              // (a small phone at large text), it scrolls instead of running
              // off the top of the map with its close key.
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The four bands two to a line: short.
                        Wrap(
                          spacing: 10,
                          runSpacing: 2,
                          children: [
                            for (final b in MarginBand.values)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  swatch(b.colour),
                                  const SizedBox(width: 5),
                                  Text('${b.label} ${b.shortRange}',
                                      style: body),
                                ],
                              ),
                          ],
                        ),
                        Text(
                            hasEarlier
                                ? 'dB margin, best per 50 m · faint: earlier drives'
                                : 'dB margin, best link per 50 m',
                            style: note),
                        Padding(
                          key: const ValueKey('network-legend-relayed'),
                          padding: const EdgeInsets.only(top: 3),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              MeshMarkIcon(
                                  mark: MeshMark.round,
                                  size: 12,
                                  colour: c.legend,
                                  filled: false),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text('Hollow: heard through a relay',
                                    style: body),
                              ),
                            ],
                          ),
                        ),
                        if (twoMeshes)
                          Padding(
                            key: const ValueKey('network-legend-meshes'),
                            padding: const EdgeInsets.only(top: 3),
                            child: Semantics(
                              label: 'Round mark: Meshtastic. '
                                  'Diamond: MeshCore.',
                              excludeSemantics: true,
                              child: Wrap(
                                spacing: 12,
                                children: [
                                  for (final m in [
                                    meshMeshtastic,
                                    meshMeshCore
                                  ])
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        shape(m),
                                        const SizedBox(width: 5),
                                        Text(meshName(m), style: body),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        if (density && densityMax > 0) ...[
                          const SizedBox(height: 4),
                          Row(
                            key: const ValueKey('network-density-key'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('1', style: body),
                              const SizedBox(width: 4),
                              for (var i = 0; i < 5; i++)
                                Container(
                                  width: 12,
                                  height: 10,
                                  color: networkDensityColour(
                                      1 + ((densityMax - 1) * i / 4).round(),
                                      densityMax,
                                      blue: blue),
                                ),
                              const SizedBox(width: 4),
                              Text('$densityMax nodes', style: body),
                            ],
                          ),
                          Text('Number = different nodes heard within ~250 m',
                              style: note),
                        ],
                        if (hasRoute) ...[
                          const SizedBox(height: 4),
                          line(networkCoveredColour, 'Route: something heard'),
                          line(networkUncoveredColour, 'Route: nothing heard'),
                          line(networkUnknownColour,
                              'Unknown (link down, no GPS)',
                              dashed: true),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Signal only / Signal + density, as two small keys with LEDs. [locked]:
/// no drive of this map may show density (Pro, D3): tapping it opens the
/// paywall (the caller decides).
class NetworkDensityToggle extends StatelessWidget {
  final bool density;
  final bool locked;
  final ValueChanged<bool> onChanged;

  const NetworkDensityToggle({
    super.key,
    required this.density,
    required this.onChanged,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    Widget option(bool value, String label, Key key, {String? tag}) {
      final selected = density == value;
      return Semantics(
        key: key,
        button: true,
        selected: selected,
        label: [label, if (tag != null) tag].join(', '),
        excludeSemantics: true,
        child: InkWell(
          onTap: () => onChanged(value),
          borderRadius: BorderRadius.circular(5),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? c.keyFaceSelected : c.keyFace,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                  color: selected ? c.accent : c.keyEdge, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                KeyLed(on: selected),
                const SizedBox(width: 6),
                MapKeyLabel(label, size: 11),
                if (tag != null) ...[
                  const SizedBox(width: 5),
                  PanelTag(tag),
                ],
              ],
            ),
          ),
        ),
      );
    }

    // Wraps onto two lines where it is given little room (the Live
    // map's strip on a small phone).
    return Wrap(
      key: const ValueKey('network-density-toggle'),
      spacing: 6,
      runSpacing: 4,
      children: [
        option(false, 'Signal', const ValueKey('network-signal-only')),
        option(true, '+ Density', const ValueKey('network-signal-density'),
            tag: locked ? 'Pro' : null),
      ],
    );
  }
}

/// "ONLY SOLAR" with a clear key: the map is filtered on one node.
class NetworkFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onClear;
  const NetworkFilterChip(
      {super.key, required this.label, required this.onClear});

  @override
  Widget build(BuildContext context) => MapFocusKey(
        key: const ValueKey('network-filter-chip'),
        icon: Icons.filter_alt,
        label: 'Only $label',
        clearTooltip: 'Show every node',
        onClear: onClear,
      );
}

/// A key on the map saying what it is narrowed to, with a clear (×) key:
/// the node filter, or the node / relay a row put on the map.
class MapFocusKey extends StatelessWidget {
  const MapFocusKey({
    super.key,
    required this.icon,
    required this.label,
    required this.clearTooltip,
    required this.onClear,
  });

  final IconData icon;
  final String label;
  final String clearTooltip;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return ConstrainedBox(
      constraints:
          BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 120),
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: mapKeyDecoration(c)
              .copyWith(border: Border.all(color: c.accent, width: 1.5)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InkWell(
                  onTap: onClear,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 10, right: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const KeyLed(on: true),
                          const SizedBox(width: 8),
                          Icon(icon, size: 18, color: c.accentInk),
                          const SizedBox(width: 6),
                          Flexible(child: MapKeyLabel(label, size: 13)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: clearTooltip,
                icon: Icon(Icons.close, size: 20, color: c.legend),
                onPressed: onClear,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tap on a network map: the popover of the square under [at], if any,
/// with what each mesh heard there. [onNode]: tap-to-filter on a node row
/// (the sheet closes first). With [toleranceM] a tap beside a square opens
/// the nearest one within that distance (zoomed out, a square is smaller
/// than a fingertip).
void showNetworkCellAt(BuildContext context, NetworkMapData data, LatLng at,
    {ValueChanged<int>? onNode, double toleranceM = 0}) {
  var here = cellsAt(data.allCells, at.latitude, at.longitude);
  if (here.isEmpty && toleranceM > 0) {
    var best = toleranceM;
    NetworkCell? nearest;
    for (final c in data.allCells) {
      final d =
          geoDistanceM(at.latitude, at.longitude, c.centerLat, c.centerLon);
      if (d <= best) {
        best = d;
        nearest = c;
      }
    }
    if (nearest != null) {
      here = [
        for (final c in data.allCells)
          if (c.key == nearest.key) c
      ];
    }
  }
  if (here.isEmpty) return;
  final square = networkCellSquares(here).first;
  showNetworkCellPopover(context, square.first,
      alsoHere: square.skip(1).toList(),
      drives: data.sessions.length,
      onNode: onNode);
}

/// The nodes heard in [cell] (and in [alsoHere], the other mesh's cell of
/// the same square): short name, best SNR, hops, last heard.
Future<void> showNetworkCellPopover(BuildContext context, NetworkCell cell,
        {List<NetworkCell> alsoHere = const [],
        int drives = 1,
        ValueChanged<int>? onNode}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: PanelColors.of(context).face,
      builder: (sheet) => NetworkCellPopover(
        cell: cell,
        alsoHere: alsoHere,
        drives: drives,
        onNode: onNode == null
            ? null
            : (n) {
                Navigator.of(sheet).pop();
                onNode(n);
              },
      ),
    );

class NetworkCellPopover extends ConsumerWidget {
  final NetworkCell cell;

  /// The square's cells of the other mesh(es): a square heard on both
  /// meshes lists each mesh's nodes under its own heading.
  final List<NetworkCell> alsoHere;
  final int drives;

  /// Tap-to-filter on a node heard directly here (Pro; the caller checks).
  final ValueChanged<int>? onNode;
  const NetworkCellPopover(
      {super.key,
      required this.cell,
      this.alsoHere = const [],
      this.drives = 1,
      this.onNode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final nodes = {
      for (final n in ref.watch(nodesProvider).valueOrNull ?? const <Node>[])
        n.nodeId: n
    };
    final cells = [cell, ...alsoHere];
    final both = cells.length > 1;
    double? margin;
    for (final x in cells) {
      final m = x.bestMarginDb;
      if (m != null && (margin == null || m > margin)) margin = m;
    }
    final count = cells.fold<int>(0, (n, x) => n + x.nodes.length);
    final relayOnly = cells.every((x) => x.viaRelayOnly);

    Widget nodeRow(NetworkCell x, NodeInCell n) => InkWell(
          key: ValueKey('network-cell-node-${n.nodeNum}'),
          onTap: onNode != null && n.minHops == 0
              ? () => onNode!(n.nodeNum)
              : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  MeshMarkIcon.of(x.protocol,
                      size: 16,
                      colour: n.bestMarginDb == null
                          ? SignalColorMapper.noData
                          : SignalColorMapper.fromMargin(n.bestMarginDb!)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(networkNodeLabel(n.nodeNum, nodes[n.nodeNum]),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: PanelText.legend(context, size: 16)),
                        const SizedBox(height: 2),
                        Text(
                            [
                              n.bestSnr == null
                                  ? 'no signal of its own here'
                                  : '${n.bestSnr!.toStringAsFixed(1)} dB SNR',
                              n.minHops == 0
                                  ? 'direct'
                                  : '${n.minHops} hop${n.minHops == 1 ? '' : 's'}',
                              agoLabel(n.lastHeard),
                            ].join(' · '),
                            style:
                                PanelText.body(context).copyWith(fontSize: 14)),
                      ],
                    ),
                  ),
                  if (onNode != null && n.minHops == 0)
                    Icon(Icons.filter_alt_outlined,
                        color: c.silkscreen,
                        semanticLabel: 'Show only this node'),
                ],
              ),
            ),
          ),
        );

    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
        child: ListView(
          key: const ValueKey('network-cell-popover'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(panelGutter, 0, panelGutter, 16),
          children: [
            Text('$count node${count == 1 ? '' : 's'} heard here'.toUpperCase(),
                style: PanelText.legend(context, size: 17)
                    .copyWith(letterSpacing: 1.5)),
            const SizedBox(height: 2),
            Text(
                [
                  '50 M SQUARE',
                  if (both) 'BOTH MESHES',
                  if (drives > 1) 'ALL $drives DRIVES',
                ].join(' · '),
                style: PanelText.silkscreen(context)),
            if (margin != null) ...[
              const SizedBox(height: 10),
              LcdReadout(
                big: '${margin >= 0 ? '+' : ''}${margin.toStringAsFixed(1)}',
                bigUnit: 'dB margin',
                semanticLabel: 'Best link ${MarginBand.of(margin).label}, '
                    '${margin.toStringAsFixed(1)} dB margin',
                lines: [
                  LcdLine(relayOnly ? 'Signal from a relay' : 'Best link',
                      MarginBand.of(margin).label)
                ],
                child: SMeter.margin(marginDb: margin),
              ),
            ],
            const SizedBox(height: 10),
            for (final x in cells) ...[
              if (both)
                Padding(
                  key: ValueKey('network-cell-mesh-${x.protocol ?? ''}'),
                  padding: const EdgeInsets.only(top: 8, bottom: 2),
                  child: Row(
                    children: [
                      MeshMarkIcon.of(x.protocol,
                          size: 12, colour: c.legend, border: c.legend),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            [
                              meshName(x.protocol).toUpperCase(),
                              '${x.nodes.length} node${x.nodes.length == 1 ? '' : 's'}',
                              if (x.bestMarginDb case final m?)
                                '${m >= 0 ? '+' : ''}${m.round()} dB',
                            ].join(' · '),
                            style: PanelText.silkscreen(context)),
                      ),
                    ],
                  ),
                ),
              for (final (i, n) in x.nodes.indexed) ...[
                if (i > 0) const PanelRule(),
                nodeRow(x, n),
              ],
            ],
            const SizedBox(height: 8),
            PanelNote(
                text: relayOnly
                    ? 'These packets reached you through a relay the app '
                        "couldn't name, so the signal is that relay's, not "
                        "the senders'. The mark is hollow."
                    : "A relayed packet's signal is the relay's: it counts "
                        'for the node you heard it from, never its sender.'),
          ],
        ),
      ),
    );
  }
}
