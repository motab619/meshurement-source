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
import '../../../services/network/network_types.dart';
import '../../../services/network_cells.dart';
import '../../../services/network_map_data.dart';
import '../../../utils/link_margin.dart';
import '../../../utils/signal_color_mapper.dart';
import '../../theme/app_theme.dart';
import 'network_providers.dart';

/// Opacity of the current drive's cells and of the earlier drives' (the
/// base layer under it).
const networkCurrentOpacity = 0.6;
const networkEarlierOpacity = 0.25;

Color networkCellColour(NetworkCell c) => c.bestMarginDb == null
    ? SignalColorMapper.noData
    : SignalColorMapper.fromMargin(c.bestMarginDb!);

Polygon _cellPolygon(NetworkCell c, double opacity) => Polygon(
      points: [
        LatLng(c.south, c.west),
        LatLng(c.north, c.west),
        LatLng(c.north, c.east),
        LatLng(c.south, c.east),
      ],
      color: networkCellColour(c).withValues(alpha: opacity),
    );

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
    ));
  }
  return out;
}

/// Route colours: covered, not covered (driven, nothing heard within
/// ~500 m and a minute), unknown (grey dashed: Bluetooth link down or no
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

  final densityCells = report == null || !options.density
      ? const <DensityCell>[]
      : (filtered
          ? report.filterFor(node).densityCells
          : report.density.cells.values.toList());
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
              );
            }(),
        ],
      ),
    if (earlierCells.isNotEmpty)
      PolygonLayer(
        key: const ValueKey('network-earlier-cells'),
        polygons: [
          for (final c in earlierCells) _cellPolygon(c, networkEarlierOpacity)
        ],
      ),
    if (showTracks)
      PolylineLayer(
        key: const ValueKey('network-tracks'),
        polylines: [
          for (final MapEntry(key: id, value: t) in data.tracks.entries)
            if (showEarlier || id == current)
              ..._routeLines(id, t, segmentsBySession[id],
                  current: id == current),
        ],
      ),
    PolygonLayer(
      key: const ValueKey('network-current-cells'),
      polygons: [
        for (final c in currentCells) _cellPolygon(c, networkCurrentOpacity)
      ],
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
/// small to see or tap: below [minCellPx] each cell gets a dot of its
/// colour instead (the squares take over when zoomed in).
class NetworkCellDots extends StatelessWidget {
  final List<NetworkCell> cells;
  const NetworkCellDots({super.key, required this.cells});

  static const minCellPx = 14.0;
  static const dotPx = 14.0;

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
    return MarkerLayer(
      key: const ValueKey('network-cell-dots'),
      markers: [
        for (final c in cells)
          Marker(
            point: LatLng((c.south + c.north) / 2, (c.west + c.east) / 2),
            width: dotPx,
            height: dotPx,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: networkCellColour(c),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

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

  const NetworkLegend({
    super.key,
    this.collapsible = false,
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
    final theme = Theme.of(context);
    final chrome = theme.mapChrome;
    final small = theme.textTheme.bodySmall;
    final note = small?.copyWith(color: chrome.onOverlayMuted);
    final on = small?.copyWith(color: chrome.onOverlay);
    Widget line(Color c, String text, {bool dashed = false}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              child: dashed
                  ? Row(children: [
                      Container(width: 5, height: 3, color: c),
                      const SizedBox(width: 3),
                      Container(width: 5, height: 3, color: c),
                    ])
                  : Container(height: 3, color: c),
            ),
            const SizedBox(width: 6),
            Flexible(child: Text(text, style: on)),
          ],
        );
    return Container(
      key: const ValueKey('network-legend'),
      padding: const EdgeInsets.all(8),
      decoration: chrome.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onDensity != null) ...[
            NetworkDensityToggle(
                density: density, locked: densityLocked, onChanged: onDensity!),
            const SizedBox(height: 6),
          ],
          if (widget.collapsible)
            InkWell(
              key: const ValueKey('network-legend-toggle'),
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!_open)
                      for (final b in MarginBand.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 3),
                          child: Icon(Icons.square, size: 10, color: b.colour),
                        ),
                    const SizedBox(width: 3),
                    Text(_open ? 'Hide key' : 'Key', style: on),
                    Icon(_open ? Icons.expand_more : Icons.chevron_right,
                        size: 16, color: chrome.onOverlay),
                  ],
                ),
              ),
            ),
          if (!widget.collapsible || _open) ...[
            for (final b in MarginBand.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.square, size: 10, color: b.colour),
                  const SizedBox(width: 6),
                  // Wraps where the Live map gives the legend little width
                  // (a phone: it overflowed by 26 px).
                  Flexible(
                      child: Text('${b.label} (${b.range} margin)', style: on)),
                ],
              ),
            Text('Best link heard in each 50 m square', style: note),
            if (hasEarlier) Text('Faint: earlier drives', style: note),
            if (density && densityMax > 0) ...[
              const SizedBox(height: 4),
              Row(
                key: const ValueKey('network-density-key'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('1', style: on),
                  const SizedBox(width: 4),
                  for (var i = 0; i < 5; i++)
                    Container(
                      width: 12,
                      height: 10,
                      color: networkDensityColour(
                          1 + ((densityMax - 1) * i / 4).round(), densityMax,
                          blue: blue),
                    ),
                  const SizedBox(width: 4),
                  Text('$densityMax nodes', style: on),
                ],
              ),
              Text('Depth = nodes heard within ~500 m', style: note),
            ],
            if (hasRoute) ...[
              const SizedBox(height: 4),
              line(networkCoveredColour, 'Route: something heard'),
              line(networkUncoveredColour, 'Route: nothing heard'),
              line(networkUnknownColour, 'Unknown (link down, no GPS)',
                  dashed: true),
            ],
          ],
        ],
      ),
    );
  }
}

/// Signal only / Signal + density. [locked]: no drive of this map may show
/// density (Pro, D3): tapping it opens the paywall (the caller decides).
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
    final theme = Theme.of(context);
    final chrome = theme.mapChrome;
    Widget option(bool value, String label, Key key) {
      final selected = density == value;
      return InkWell(
        key: key,
        onTap: () => onChanged(value),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: selected ? theme.colorScheme.primary : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(label,
              style: theme.textTheme.labelSmall?.copyWith(
                  color: selected
                      ? theme.colorScheme.onPrimary
                      : chrome.onOverlay)),
        ),
      );
    }

    return Row(
      key: const ValueKey('network-density-toggle'),
      mainAxisSize: MainAxisSize.min,
      children: [
        option(false, 'Signal only', const ValueKey('network-signal-only')),
        const SizedBox(width: 4),
        option(true, locked ? 'Signal + density · PRO' : 'Signal + density',
            const ValueKey('network-signal-density')),
      ],
    );
  }
}

/// "Only Solar" with a clear button: the map is filtered on one node.
class NetworkFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onClear;
  const NetworkFilterChip(
      {super.key, required this.label, required this.onClear});

  @override
  Widget build(BuildContext context) => InputChip(
        key: const ValueKey('network-filter-chip'),
        avatar: const Icon(Icons.filter_alt, size: 16),
        label: Text('Only $label'),
        onDeleted: onClear,
        deleteButtonTooltipMessage: 'Show every node',
      );
}

/// Tap on a network map: the popover of the cell under [at], if any.
/// [onNode]: tap-to-filter on a node row (the sheet closes first).
/// With [toleranceM] a tap beside a cell opens the nearest one within
/// that distance (zoomed out, a cell is smaller than a fingertip).
void showNetworkCellAt(BuildContext context, NetworkMapData data, LatLng at,
    {ValueChanged<int>? onNode, double toleranceM = 0}) {
  var cell = cellAt(data.allCells, at.latitude, at.longitude);
  if (cell == null && toleranceM > 0) {
    var best = toleranceM;
    for (final c in data.allCells) {
      final d = geoDistanceM(at.latitude, at.longitude, (c.south + c.north) / 2,
          (c.west + c.east) / 2);
      if (d <= best) {
        best = d;
        cell = c;
      }
    }
  }
  if (cell == null) return;
  showNetworkCellPopover(context, cell,
      drives: data.sessions.length, onNode: onNode);
}

/// The nodes heard in [cell]: short name, best SNR, hops, last heard.
Future<void> showNetworkCellPopover(BuildContext context, NetworkCell cell,
        {int drives = 1, ValueChanged<int>? onNode}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => NetworkCellPopover(
        cell: cell,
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
  final int drives;

  /// Tap-to-filter on a node heard directly here (Pro; the caller checks).
  final ValueChanged<int>? onNode;
  const NetworkCellPopover(
      {super.key, required this.cell, this.drives = 1, this.onNode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dim = theme.colorScheme.onSurfaceVariant;
    final nodes = {
      for (final n in ref.watch(nodesProvider).valueOrNull ?? const <Node>[])
        n.nodeId: n
    };
    final margin = cell.bestMarginDb;
    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
        child: ListView(
          key: const ValueKey('network-cell-popover'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(
              '${cell.nodes.length} node${cell.nodes.length == 1 ? '' : 's'} '
              'heard here',
              style: theme.textTheme.titleMedium,
            ),
            if (margin != null)
              Text(
                'Best link: ${MarginBand.of(margin).label}, '
                '${margin.toStringAsFixed(1)} dB margin',
                style: theme.textTheme.bodySmall?.copyWith(color: dim),
              ),
            const SizedBox(height: 8),
            for (final n in cell.nodes)
              ListTile(
                key: ValueKey('network-cell-node-${n.nodeNum}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.circle,
                    size: 14,
                    color: n.bestMarginDb == null
                        ? SignalColorMapper.noData
                        : SignalColorMapper.fromMargin(n.bestMarginDb!)),
                title: Text(networkNodeLabel(n.nodeNum, nodes[n.nodeNum])),
                subtitle: Text([
                  n.bestSnr == null
                      ? 'no signal of its own here'
                      : '${n.bestSnr!.toStringAsFixed(1)} dB SNR',
                  n.minHops == 0
                      ? 'direct'
                      : '${n.minHops} hop${n.minHops == 1 ? '' : 's'}',
                  agoLabel(n.lastHeard),
                ].join(' · ')),
                trailing: onNode != null && n.minHops == 0
                    ? const Icon(Icons.filter_alt_outlined,
                        semanticLabel: 'Show only this node')
                    : null,
                onTap: onNode != null && n.minHops == 0
                    ? () => onNode!(n.nodeNum)
                    : null,
              ),
            const SizedBox(height: 4),
            Text(
              '${drives > 1 ? 'All $drives drives on this map. ' : ''}'
              "A relayed packet's signal is the relay's: it counts for the "
              'node you heard it from, never for its sender.',
              style: theme.textTheme.bodySmall?.copyWith(color: dim),
            ),
          ],
        ),
      ),
    );
  }
}
