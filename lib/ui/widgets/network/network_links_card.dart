// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/database/app_database.dart';
import '../../../services/network/network_links.dart';
import '../../../services/network/network_types.dart';
import '../../../services/rig_math.dart';
import '../../../services/units.dart';
import '../../../utils/link_margin.dart';
import '../../../utils/signal_color_mapper.dart';
import '../../../utils/user_errors.dart';
import 'network_node_readings.dart';
import 'network_providers.dart';

String _snr(double v) =>
    '${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(1)} dB';

/// "Your links into the mesh": the nodes heard directly on a network map,
/// what each one passed on and whether it hears us (trace routes).
class NetworkLinksCard extends StatelessWidget {
  final List<MeshLink> links;

  /// Relays heard passing packets on but never by name.
  final List<UnnamedRelay> unnamed;
  final Map<int, Node> nodes;

  /// Tap on a link whose node reported a position: show it on the map.
  final ValueChanged<int>? onNode;

  /// Tap on an unnamed relay: show where it was heard.
  final ValueChanged<UnnamedRelay>? onRelay;
  final bool miles;

  /// The node that reached us through the most relays (2+).
  final ({int node, int relays})? bestConnected;

  /// Nodes sending with the maximum hop limit, of those known.
  final ({int atMax, int known}) hopLimits;

  const NetworkLinksCard(
      {super.key,
      required this.links,
      this.unnamed = const [],
      required this.nodes,
      this.onNode,
      this.onRelay,
      this.miles = false,
      this.bestConnected,
      this.hopLimits = (atMax: 0, known: 0)});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dim = theme.colorScheme.onSurfaceVariant;
    final body = theme.textTheme.bodyMedium?.copyWith(color: dim);
    final colours = relayByteColours(unnamed);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your links into the mesh',
                style: theme.textTheme.titleMedium),
            Text('What your node heard with its own radio.', style: body),
            if (bestConnected case final b?)
              Padding(
                key: const ValueKey('network-best-connected'),
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Best connected: '
                  '${networkNodeLabel(b.node, nodes[b.node])}, through '
                  '${b.relays} relays',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            if (hopLimits.atMax > 0)
              Padding(
                key: const ValueKey('network-hop-limits'),
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${hopLimits.atMax} of ${hopLimits.known} nodes send with '
                  'the maximum hop limit ($maxHopLimit)',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            for (final l in links) _row(context, l, body),
            if (unnamed.isNotEmpty) ...[
              const Divider(height: 20),
              Text('Relays without a name', style: theme.textTheme.titleSmall),
              Text(
                  'Only the end of their id is known. Tap one to see '
                  'where you heard it.',
                  style: body),
              for (final u in unnamed)
                _unnamedRow(context, u, body, colours[u.relayByte]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _unnamedRow(
      BuildContext context, UnnamedRelay u, TextStyle? body, Color? colour) {
    final theme = Theme.of(context);
    final b = u.relayByte;
    final strongest = b == null ? null : u.strongest;
    final span = u.spanM;
    final nodesN = u.brought.length;
    final facts = [
      '$nodesN node${nodesN == 1 ? '' : 's'}',
      '${u.packets} packet${u.packets == 1 ? '' : 's'}',
      if (u.bestSnr != null) 'best ${_snr(u.bestSnr!)}',
    ].join(' · ');
    final where = [
      if (strongest != null && span >= 200)
        'Heard over ${formatDistance(span, miles: miles)}',
      if (strongest?.rssi case final r?)
        'strongest ${r < 0 ? '−' : ''}${r.abs()} dBm',
    ].join(' · ');
    final tappable = strongest != null && onRelay != null;
    return InkWell(
      key: ValueKey('network-unnamed-relay-${b ?? 'none'}'),
      onTap: tappable ? () => onRelay!(u) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 5, right: 10),
              child: Icon(Icons.circle,
                  size: 12, color: colour ?? theme.colorScheme.outline),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    b == null
                        ? 'Relays that gave no id'
                        : 'A relay ending in ${_relayId(b)}',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text('Brought you $facts', style: theme.textTheme.bodyMedium),
                  if (where.isNotEmpty) Text(where, style: body),
                ],
              ),
            ),
            if (tappable)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 4),
                child: Icon(Icons.chevron_right,
                    color: theme.colorScheme.onSurfaceVariant,
                    semanticLabel: 'Show on the map'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, MeshLink l, TextStyle? body) {
    final theme = Theme.of(context);
    final node = nodes[l.node];
    final placed = node?.lastLat != null && node?.lastLon != null;
    final names = [
      for (final n in l.brought) networkNodeLabel(n, nodes[n]),
    ]..sort();
    final shown = names.take(3).join(', ');
    final more = names.length > 3 ? ' +${names.length - 3}' : '';
    final String hears;
    if (l.twoWay) {
      hears = l.hearsUsSnr == null
          ? 'Hears you: yes (answered a trace route)'
          : 'Hears you: yes, at ${_snr(l.hearsUsSnr!)} SNR';
    } else if (l.traces > 0) {
      hears = 'Hears you: no proof. ${l.traces} trace '
          'route${l.traces == 1 ? '' : 's'} got no answer';
    } else {
      hears = 'Hears you: not checked yet';
    }
    return InkWell(
      key: ValueKey('network-link-${l.node}'),
      onTap: placed && onNode != null ? () => onNode!(l.node) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3, right: 10),
              child: Icon(
                l.twoWay ? Icons.sync_alt : Icons.south_west,
                size: 20,
                color: l.twoWay
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
                semanticLabel: l.twoWay ? 'Two-way link' : 'Heard only',
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    networkNodeLabel(l.node, node),
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    [
                      'Heard directly',
                      '${l.directPackets} '
                          'packet${l.directPackets == 1 ? '' : 's'}',
                      if (l.bestSnr != null) 'best ${_snr(l.bestSnr!)}',
                    ].join(' · '),
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (l.brought.isNotEmpty)
                    Text(
                      'Brought you ${l.brought.length} '
                      'node${l.brought.length == 1 ? '' : 's'}: '
                      '$shown$more',
                      style: theme.textTheme.bodyMedium,
                    ),
                  Text(hears, style: body),
                ],
              ),
            ),
            if (placed && onNode != null)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 4),
                child: Icon(Icons.chevron_right,
                    color: theme.colorScheme.onSurfaceVariant,
                    semanticLabel: 'Show on the map'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Markers for the nodes heard on a network map that reported a position
/// (their own Position packets; where the node says it is, not where we
/// were). Filled = heard directly, hollow = only through a relay.
class NetworkNodeMarkers extends StatelessWidget {
  /// Every node heard, and the ones heard directly.
  final Set<int> heard;
  final Set<int> direct;
  final Map<int, Node> nodes;

  /// A colour per relayed node: its relay's outline colour, so a node can
  /// be matched to the circle of the relay that brought it. Nodes without
  /// one use the default (primary = direct, a mid blue = relayed).
  final Map<int, Color> colours;

  /// Tap on a marker; without it the node's sheet opens.
  final void Function(Node node, bool direct)? onTap;

  const NetworkNodeMarkers(
      {super.key,
      required this.heard,
      required this.direct,
      required this.nodes,
      this.colours = const {},
      this.onTap});

  /// Direct = the app's highlight; relayed = its relay's colour, else a
  /// mid blue (never grey: it vanished among the map's labels).
  Color _colour(int n, ColorScheme scheme) =>
      direct.contains(n) ? scheme.primary : colours[n] ?? relayedNodeColour;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MarkerLayer(
      key: const ValueKey('network-node-markers'),
      markers: [
        for (final n in heard)
          if (nodes[n] case final node?
              when node.lastLat != null && node.lastLon != null)
            Marker(
              key: ValueKey('network-node-$n'),
              point: LatLng(node.lastLat!, node.lastLon!),
              width: 140,
              height: 52,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap != null
                    ? onTap!(node, direct.contains(n))
                    : showNetworkNodeSheet(context, node,
                        direct: direct.contains(n)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      direct.contains(n)
                          ? Icons.cell_tower
                          : Icons.cell_tower_outlined,
                      size: 26,
                      color: _colour(n, scheme),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        networkNodeLabel(n, node),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: _colour(n, scheme),
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

/// What we know about a node heard on a network map.
Future<void> showNetworkNodeSheet(BuildContext context, Node node,
        {required bool direct,
        List<NodePath> paths = const [],
        Map<int, Color> relayColours = const {},
        ({int minHops, int maxHops, int? hopLimit})? hops,
        Future<List<NodeReadingRow>>? readings,
        bool imperial = false}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.6),
      builder: (context) {
        final theme = Theme.of(context);
        final dim = theme.colorScheme.onSurfaceVariant;
        final hw = radioModelName(node.hwModel);
        final relays = [
          for (final p in paths)
            if (!p.direct && p.relayByte != null) p
        ];
        final noId = paths
            .where((p) => !p.direct && p.relayByte == null)
            .fold(0, (n, p) => n + p.packets);
        return SafeArea(
          child: SingleChildScrollView(
            key: const ValueKey('network-node-sheet'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(networkNodeLabel(node.nodeId, node),
                    style: theme.textTheme.headlineSmall),
                Text(
                  [
                    if (node.longName.isNotEmpty) node.longName,
                    if (hw.isNotEmpty) hw,
                    shortNodeId(node.nodeId),
                  ].join(' · '),
                  style: theme.textTheme.bodyMedium?.copyWith(color: dim),
                ),
                const SizedBox(height: 12),
                Text(
                  direct ? 'Heard directly' : 'Heard only through relays',
                  style: theme.textTheme.titleMedium,
                ),
                if (hops case final h? when h.maxHops > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 2),
                    child: HopDots(minHops: h.minHops, maxHops: h.maxHops),
                  ),
                if (hops case final h? when h.maxHops > 0)
                  Text(
                    [
                      h.minHops == h.maxHops
                          ? '${h.maxHops} hop${h.maxHops == 1 ? '' : 's'} away'
                          : '${h.minHops} to ${h.maxHops} hops away',
                      if (h.hopLimit case final l?)
                        'hop limit $l${l >= maxHopLimit ? ' (the maximum)' : ''}',
                    ].join(' · '),
                    key: const ValueKey('network-node-hops'),
                    style: theme.textTheme.bodyLarge,
                  ),
                if (relays.isNotEmpty || noId > 0) ...[
                  const SizedBox(height: 8),
                  for (final p in relays)
                    Padding(
                      key: ValueKey('network-node-path-${p.relayByte}'),
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(Icons.circle,
                              size: 14,
                              color: relayColours[p.relayByte] ??
                                  relayedNodeColour),
                          const SizedBox(width: 10),
                          Text('Relay …${_relayId(p.relayByte)}',
                              style: theme.textTheme.bodyLarge
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                          const Spacer(),
                          Text(
                              '${p.packets} '
                              'packet${p.packets == 1 ? '' : 's'}',
                              style: theme.textTheme.bodyLarge),
                        ],
                      ),
                    ),
                  if (noId > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(Icons.circle,
                              size: 14, color: theme.colorScheme.outline),
                          const SizedBox(width: 10),
                          Text('Relay not given',
                              style: theme.textTheme.bodyLarge),
                          const Spacer(),
                          Text('$noId packet${noId == 1 ? '' : 's'}',
                              style: theme.textTheme.bodyLarge),
                        ],
                      ),
                    ),
                ],
                if (readings != null)
                  FutureBuilder<List<NodeReadingRow>>(
                    future: readings,
                    builder: (context, snap) {
                      final rows = snap.data ?? const <NodeReadingRow>[];
                      final role = NodeReadingTiles.roleOf(rows);
                      if (role == null && !NodeReadingTiles.hasAny(rows)) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text('What it reports',
                                    style: theme.textTheme.titleMedium),
                                if (role != null) ...[
                                  const SizedBox(width: 10),
                                  Container(
                                    key: const ValueKey('node-role'),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                          color: theme.colorScheme.outline),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(role,
                                        style: theme.textTheme.labelLarge),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 8),
                            NodeReadingTiles(
                                readings: rows, imperial: imperial),
                          ],
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 12),
                Text(
                  'Dots on the map: where you heard it. Marker: where the '
                  'node last said it is.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: dim),
                ),
              ],
            ),
          ),
        );
      },
    );

/// Distinct outline colours for unnamed relays (none of the signal
/// colours), by the relay's place in the list, so the ones drawn together
/// (the first three) never share one.
const _relayColours = [
  Color(0xFF7E57C2),
  Color(0xFF00897B),
  Color(0xFFD81B60),
  Color(0xFF3949AB),
  Color(0xFF6D4C41),
  Color(0xFFEF6C00),
  Color(0xFF00ACC1),
  Color(0xFF546E7A),
];

/// Relay id byte → colour: the relays with an outline first (so they
/// match their circles), then the rest, in [relays]' order.
Map<int, Color> relayByteColours(List<UnnamedRelay> relays) {
  final ordered = [
    ...relays.where((u) => u.relayByte != null && u.likelyArea != null),
    ...relays.where((u) => u.relayByte != null && u.likelyArea == null),
  ];
  return {
    for (final (i, u) in ordered.indexed) u.relayByte!: relayOutlineColour(i),
  };
}

/// A relayed node whose relay has no outline on the map.
const relayedNodeColour = Color(0xFF1E88E5);

/// Node → the outline colour of the unnamed relay that brought it (the
/// first in [relays]' order that did), for the relays that get an outline.
Map<int, Color> relayedNodeColours(List<UnnamedRelay> relays) {
  final out = <int, Color>{};
  final ranked =
      relays.where((u) => u.relayByte != null && u.likelyArea != null);
  for (final (i, u) in ranked.indexed) {
    for (final n in u.brought) {
      out.putIfAbsent(n, () => relayOutlineColour(i));
    }
  }
  return out;
}

/// Dots where one node's packets were heard (a tap on the node), coloured
/// by the signal they arrived with: its own when heard directly, its
/// relay's otherwise.
Widget networkHeardDots(BuildContext context, Iterable<NetReception> heardAt,
    {Map<int, Color>? relayColours}) {
  final scheme = Theme.of(context).colorScheme;
  // By relay (which path carried the packet) when colours are given: the
  // node itself = the app's highlight, no relay id = grey.
  Color byRelay(NetReception r) {
    if (r.direct) return scheme.primary;
    final b = r.relayNode;
    if (b == null || b & 0xff == 0) return scheme.outline;
    return relayColours![b & 0xff] ?? relayedNodeColour;
  }

  return CircleLayer(key: const ValueKey('network-heard-dots'), circles: [
    for (final r in heardAt)
      if (r.hasPosition)
        CircleMarker(
          point: LatLng(r.lat!, r.lon!),
          radius: 7,
          color: relayColours != null
              ? byRelay(r)
              : switch (
                  MarginScale.fallback.marginDb(snr: r.snr, rssi: r.rssi)) {
                  final m? => SignalColorMapper.fromMargin(m),
                  null => scheme.outline,
                },
          borderColor: Colors.black,
          borderStrokeWidth: 1.5,
        ),
  ]);
}

Color relayOutlineColour(int rank) =>
    _relayColours[rank % _relayColours.length];

String _relayId(int? b) => b == null ? '' : b.toRadixString(16).padLeft(2, '0');

/// A circle of [radiusM] around a point, as polygon points.
List<LatLng> _circle(double lat, double lon, double radiusM) {
  const n = 60;
  final dLat = radiusM / 111320;
  final dLon = radiusM / (111320 * math.cos(lat * math.pi / 180));
  return [
    for (var i = 0; i < n; i++)
      LatLng(lat + dLat * math.cos(2 * math.pi * i / n),
          lon + dLon * math.sin(2 * math.pi * i / n)),
  ];
}

Polygon _relayOutline(BuildContext context, UnnamedRelay u,
    {required int rank, bool selected = false}) {
  final area = u.likelyArea!;
  final c = relayOutlineColour(rank);
  return Polygon(
    points: _circle(area.lat, area.lon, area.radiusM),
    color: c.withValues(alpha: selected ? 0.16 : 0.05),
    borderColor: c,
    borderStrokeWidth: selected ? 3 : 2,
    pattern: StrokePattern.dashed(segments: const [8, 6]),
    label:
        '…${_relayId(u.relayByte)}${selected ? ' probably around here' : ''}',
    labelStyle: TextStyle(
        color: c,
        fontSize: 12,
        fontWeight: FontWeight.bold,
        backgroundColor:
            Theme.of(context).colorScheme.surface.withValues(alpha: 0.8)),
  );
}

/// A dashed outline per unnamed relay (heard at 3+ places) around where
/// it was strongest: roughly where it could be, never a position.
class NetworkRelayOutlines extends StatelessWidget {
  final List<UnnamedRelay> relays;

  /// How many to draw, the ones that brought the most first (the list's
  /// order); the others show on a tap of their row. More than a couple
  /// cover each other (field, 2026-11-26).
  final int max;
  const NetworkRelayOutlines({super.key, required this.relays, this.max = 3});

  @override
  Widget build(BuildContext context) => PolygonLayer(
        key: const ValueKey('network-relay-outlines'),
        polygons: [
          for (final (i, u) in relays
              .where((u) => u.relayByte != null && u.likelyArea != null)
              .take(max)
              .indexed)
            _relayOutline(context, u, rank: i),
        ],
      );
}

/// One unnamed relay drawn on the map (after a tap on its row): a dot at
/// every place it was heard from, coloured by signal, inside its dashed
/// outline, "probably around here".
List<Widget> networkRelayAreaLayers(BuildContext context, UnnamedRelay relay,
    {int rank = 0}) {
  final scheme = Theme.of(context).colorScheme;
  return [
    if (relay.relayByte != null && relay.likelyArea != null)
      PolygonLayer(key: const ValueKey('network-relay-area'), polygons: [
        _relayOutline(context, relay, rank: rank, selected: true)
      ]),
    CircleLayer(circles: [
      for (final h in relay.heardAt)
        CircleMarker(
          point: LatLng(h.lat, h.lon),
          radius: 7,
          color: switch (
              MarginScale.fallback.marginDb(snr: h.snr, rssi: h.rssi)) {
            final m? => SignalColorMapper.fromMargin(m),
            null => scheme.outline,
          },
          borderColor: Colors.black,
          borderStrokeWidth: 1.5,
        ),
    ]),
  ];
}
