// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/database/app_database.dart';
import '../../../services/network/neighbor_links.dart';
import '../../../services/network/network_links.dart';
import '../../../services/network/network_types.dart';
import '../../../services/rig_math.dart';
import '../../../services/units.dart';
import '../../../utils/link_margin.dart';
import '../../../utils/signal_color_mapper.dart';
import '../../../utils/user_errors.dart';
import '../../panel/panel.dart';
import '../../panel_screens/survey-map/survey_panel_parts.dart';
import '../../../services/network/network_meshes.dart';
import 'mesh_mark.dart';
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

  /// Neighbor Info reports heard on the map: they can name a relay we only
  /// knew by its last byte.
  final NeighborLinks neighbors;

  /// Our own nodes, never the answer to a relay byte.
  final Set<int> ownNodes;

  const NetworkLinksCard(
      {super.key,
      required this.links,
      this.unnamed = const [],
      required this.nodes,
      this.onNode,
      this.onRelay,
      this.miles = false,
      this.bestConnected,
      this.hopLimits = (atMax: 0, known: 0),
      this.neighbors = NeighborLinks.empty,
      this.ownNodes = const {}});

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final colours = relayByteColours(unnamed);
    final twoWay = links.where((l) => l.twoWay).length;
    // A map recorded with two nodes: each row says its mesh.
    final tag = orderedMeshes([
          for (final l in links) l.mesh,
          for (final u in unnamed) u.mesh,
        ]).length >
        1;
    final readouts = <Widget>[
      if (bestConnected case final b?)
        ReadoutTile(
          key: const ValueKey('network-best-connected'),
          label: 'Best connected',
          value: networkNodeLabel(b.node, nodes[b.node]),
          unit: '${b.relays} relays',
        ),
      if (hopLimits.atMax > 0)
        ReadoutTile(
          key: const ValueKey('network-hop-limits'),
          label: 'Hop limit $maxHopLimit',
          value: '${hopLimits.atMax}/${hopLimits.known}',
          unit: 'nodes',
          valueColor: c.fix,
        ),
    ];
    return PanelSurface(
      headerLeft: 'Your links into the mesh',
      headerRight: links.isEmpty
          ? null
          : '${links.length} direct${twoWay > 0 ? ' · $twoWay two-way' : ''}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: panelGutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (readouts.isNotEmpty) ...[
              ReadoutGrid(tiles: readouts, maxColumns: 2),
              const SizedBox(height: 12),
            ],
            if (links.isNotEmpty) ...[
              Text('Heard by your node’s own radio.',
                  style: PanelText.body(context, color: c.silkscreen)),
              const SizedBox(height: 4),
            ],
            for (final (i, l) in links.indexed) ...[
              if (i > 0) const PanelRule(),
              _row(context, l, tag: tag),
            ],
            if (unnamed.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Silkscreen('Relays without a name'),
              const SizedBox(height: 6),
              Text(
                  'Only the end of their id is known. Tap one for where '
                  'you heard it.',
                  style: PanelText.body(context, color: c.silkscreen)),
              const SizedBox(height: 4),
              for (final (i, u) in unnamed.indexed) ...[
                if (i > 0) const PanelRule(),
                _unnamedRow(context, u, colours[u.relayByte], tag: tag),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _unnamedRow(BuildContext context, UnnamedRelay u, Color? colour,
      {bool tag = false}) {
    final c = PanelColors.of(context);
    final b = u.relayByte;
    final strongest = b == null ? null : u.strongest;
    final span = u.spanM;
    final nodesN = u.brought.length;
    final named = b == null || u.mesh == meshMeshCore
        ? null
        : neighbors.nodeForRelayByte(b, exclude: ownNodes);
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
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3, right: 12),
                child: _ColourDot(colour: colour ?? c.muted),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b == null ? 'NO RELAY ID' : 'RELAY …${_relayId(b)}',
                      style: PanelText.legend(context, size: 17),
                    ),
                    if (tag) _MeshTag(u.mesh),
                    if (named != null)
                      Text(
                        'Probably ${networkNodeLabel(named, nodes[named])}: '
                        'named in a Neighbor Info report',
                        key: ValueKey('network-unnamed-relay-name-$b'),
                        style: PanelText.body(context, color: c.legend),
                      ),
                    const SizedBox(height: 6),
                    MiniMeter(
                      marginDb: MiniMeter.marginOfSnr(u.bestSnr),
                      reading: u.bestSnr == null ? '–' : _snr(u.bestSnr!),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        'Brought $nodesN node${nodesN == 1 ? '' : 's'}',
                        '${u.packets} packet${u.packets == 1 ? '' : 's'}',
                      ].join(' · '),
                      style: PanelText.legend(context, size: 12.5)
                          .copyWith(letterSpacing: 0.6),
                    ),
                    if (where.isNotEmpty)
                      Text(where,
                          style: PanelText.body(context, color: c.silkscreen)),
                  ],
                ),
              ),
              if (tappable)
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 2),
                  child: Icon(Icons.chevron_right,
                      color: c.silkscreen, semanticLabel: 'Show on the map'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, MeshLink l, {bool tag = false}) {
    final c = PanelColors.of(context);
    final node = nodes[l.node];
    final placed = node?.lastLat != null && node?.lastLon != null;
    final names = [
      for (final n in l.brought) networkNodeLabel(n, nodes[n]),
    ]..sort();
    final shown = names.take(3).join(', ');
    final more = names.length > 3 ? ' +${names.length - 3}' : '';
    // The lamp says it; a sentence only where it adds something (a
    // field list of "not checked yet" lines read as a wall of text).
    final String? hears;
    if (l.twoWay) {
      hears = l.hearsUsSnr == null
          ? 'Hears you: answered a trace route'
          : 'Hears you at ${_snr(l.hearsUsSnr!)} SNR';
    } else if (l.traces > 0) {
      hears = '${l.traces} trace '
          'route${l.traces == 1 ? '' : 's'} got no answer';
    } else {
      hears = null;
    }
    return InkWell(
      key: ValueKey('network-link-${l.node}'),
      onTap: placed && onNode != null ? () => onNode!(l.node) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 2,
                    children: [
                      Text(networkNodeLabel(l.node, node),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: PanelText.legend(context, size: 18)),
                      Text(shortNodeId(l.node),
                          style: PanelText.silkscreen(context)
                              .copyWith(letterSpacing: 1)),
                      if (tag) _MeshTag(l.mesh),
                    ],
                  ),
                ),
                Lamp(
                  label: l.twoWay
                      ? 'Two-way'
                      : (l.traces > 0 ? 'No answer' : 'Heard only'),
                  on: l.twoWay,
                  color: l.twoWay ? c.ok : null,
                  semanticValue: l.twoWay
                      ? 'two-way link, it hears you'
                      : (l.traces > 0
                          ? 'heard only, trace routes got no answer'
                          : 'heard only, not checked yet'),
                ),
                if (placed && onNode != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(Icons.chevron_right,
                        color: c.silkscreen, semanticLabel: 'Show on the map'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                MiniMeter(
                  marginDb: MiniMeter.marginOfSnr(l.bestSnr),
                  reading: l.bestSnr == null ? '–' : _snr(l.bestSnr!),
                ),
                Text(
                    '${l.directPackets} '
                    'packet${l.directPackets == 1 ? '' : 's'}',
                    style: PanelText.legend(context, size: 12.5, color: c.body)
                        .copyWith(letterSpacing: 0.6)),
              ],
            ),
            if (l.brought.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(children: [
                  TextSpan(
                    text: 'Brought ${l.brought.length} '
                        'node${l.brought.length == 1 ? '' : 's'}',
                    style: PanelText.legend(context, size: 14, color: c.display)
                        .copyWith(letterSpacing: 0.6),
                  ),
                  TextSpan(text: ': $shown$more'),
                ]),
                style: PanelText.body(context).copyWith(fontSize: 14),
              ),
            ],
            if (hears != null) ...[
              const SizedBox(height: 4),
              Text(hears,
                  style: PanelText.body(context,
                      color: l.twoWay ? c.legend : c.silkscreen)),
            ],
          ],
        ),
      ),
    );
  }
}

/// "◆ MESHCORE": the mesh of a row on a map recorded with two nodes.
class _MeshTag extends StatelessWidget {
  const _MeshTag(this.mesh);
  final String mesh;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Row(
      key: ValueKey('network-mesh-tag-${mesh.isEmpty ? meshMeshtastic : mesh}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        MeshMarkIcon.of(mesh,
            size: 10, colour: c.silkscreen, border: c.silkscreen),
        const SizedBox(width: 4),
        Text(meshName(mesh).toUpperCase(),
            style: PanelText.silkscreen(context).copyWith(letterSpacing: 1)),
      ],
    );
  }
}

/// A coloured dot with a dark rim: a relay's colour on the map.
class _ColourDot extends StatelessWidget {
  const _ColourDot({required this.colour, this.size = 14});
  final Color colour;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colour,
          border: Border.all(color: Colors.black54, width: 1),
        ),
      );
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

  /// Node → its mesh (`sessions.protocol`): the tower stands on a round
  /// plate for Meshtastic (and a node not in it), a diamond for MeshCore,
  /// the same shapes as the map's cells.
  final Map<int, String> meshOf;

  const NetworkNodeMarkers(
      {super.key,
      required this.heard,
      required this.direct,
      required this.nodes,
      this.colours = const {},
      this.meshOf = const {},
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
              height: 58,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap != null
                    ? onTap!(node, direct.contains(n))
                    : showNetworkNodeSheet(context, node,
                        direct: direct.contains(n)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _NodePlate(
                      mark: MeshMark.of(meshOf[n]),
                      direct: direct.contains(n),
                      colour: _colour(n, scheme),
                      surface: scheme.surface,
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

/// A heard node's tower on its mesh's plate: filled in the node's colour
/// with a white tower when heard directly, hollow (a rim and a tower in
/// the colour) when only through a relay.
class _NodePlate extends StatelessWidget {
  const _NodePlate(
      {required this.mark,
      required this.direct,
      required this.colour,
      required this.surface});

  final MeshMark mark;
  final bool direct;
  final Color colour;
  final Color surface;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 30,
        height: 30,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // A light rim under the plate so it stands out on any map.
            MeshMarkIcon(
                mark: mark,
                size: 30,
                colour: direct ? colour : surface.withValues(alpha: 0.9),
                border: direct ? Colors.white : colour,
                borderWidth: 2),
            Icon(
              direct ? Icons.cell_tower : Icons.cell_tower_outlined,
              size: mark == MeshMark.diamond ? 15 : 18,
              color: direct ? Colors.white : colour,
            ),
          ],
        ),
      );
}

/// What we know about a node heard on a network map, as an instrument
/// card: the name big, how it was heard (lamp, hop dots), the relays that
/// brought it in their map colours and what it reports about itself.
Future<void> showNetworkNodeSheet(BuildContext context, Node node,
        {required bool direct,
        List<NodePath> paths = const [],
        Map<int, Color> relayColours = const {},
        ({int minHops, int maxHops, int? hopLimit})? hops,
        Future<List<NodeReadingRow>>? readings,
        NeighborLinks neighbors = NeighborLinks.empty,
        Map<int, Node> nodes = const {},
        Set<int> ownNodes = const {},
        bool imperial = false}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: PanelColors.of(context).face,
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
      builder: (context) => NetworkNodeCard(
        node: node,
        direct: direct,
        paths: paths,
        relayColours: relayColours,
        hops: hops,
        readings: readings,
        neighbors: neighbors,
        nodes: nodes,
        ownNodes: ownNodes,
        imperial: imperial,
      ),
    );

/// The body of [showNetworkNodeSheet].
class NetworkNodeCard extends StatelessWidget {
  const NetworkNodeCard({
    super.key,
    required this.node,
    required this.direct,
    this.paths = const [],
    this.relayColours = const {},
    this.hops,
    this.readings,
    this.neighbors = NeighborLinks.empty,
    this.nodes = const {},
    this.ownNodes = const {},
    this.imperial = false,
  });

  final Node node;
  final bool direct;
  final List<NodePath> paths;
  final Map<int, Color> relayColours;
  final ({int minHops, int maxHops, int? hopLimit})? hops;
  final Future<List<NodeReadingRow>>? readings;

  /// Neighbor Info reports heard on the map (Meshtastic): which nodes this
  /// one says it hears and which say they hear it. Nothing shown without.
  final NeighborLinks neighbors;

  /// Names for the nodes in [neighbors] and the relays in [paths].
  final Map<int, Node> nodes;

  /// Our own nodes, never the answer to a relay byte.
  final Set<int> ownNodes;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final hw = radioModelName(node.hwModel);
    String nameOf(int n) =>
        networkNodeLabel(n, n == node.nodeId ? node : nodes[n]);
    final hears = neighbors.hears(node.nodeId);
    final heardBy = neighbors.heardBy(node.nodeId);
    String relayLabel(int? b) {
      final named =
          b == null ? null : neighbors.nodeForRelayByte(b, exclude: ownNodes);
      return 'RELAY …${_relayId(b)}'
          '${named == null ? '' : ' · probably ${nameOf(named)}'}';
    }

    final relays = [
      for (final p in paths)
        if (!p.direct && p.relayByte != null) p
    ];
    final noId = paths
        .where((p) => !p.direct && p.relayByte == null)
        .fold(0, (n, p) => n + p.packets);
    Widget pathRow(Widget dot, String label, int packets, {Key? key}) =>
        Padding(
          key: key,
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              dot,
              const SizedBox(width: 12),
              Expanded(
                child: Text(label, style: PanelText.legend(context, size: 15)),
              ),
              Text('$packets',
                  style: PanelText.value(context, size: 17, color: c.legend)),
              const SizedBox(width: 4),
              Text(packets == 1 ? 'PACKET' : 'PACKETS',
                  style: PanelText.silkscreen(context)
                      .copyWith(fontSize: 10, letterSpacing: 1.2)),
            ],
          ),
        );
    final relayColour = relays.isEmpty
        ? null
        : relayColours[relays.first.relayByte] ?? relayedNodeColour;
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('network-node-sheet'),
        padding: const EdgeInsets.fromLTRB(panelGutter, 0, panelGutter, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(direct ? 'NODE · DIRECT' : 'NODE · VIA RELAY',
                      style: PanelText.silkscreen(context)),
                ),
                Text(shortNodeId(node.nodeId),
                    style: PanelText.silkscreen(context)
                        .copyWith(letterSpacing: 1)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (!direct) ...[
                  _ColourDot(
                      colour: relayColour ?? relayedNodeColour, size: 16),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(networkNodeLabel(node.nodeId, node),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: PanelText.legend(context, size: 22)
                          .copyWith(letterSpacing: 1)),
                ),
              ],
            ),
            if (_secondName(node) != null || hw.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                [
                  if (_secondName(node) case final n?) n,
                  if (hw.isNotEmpty) hw,
                ].join(' · '),
                style: PanelText.body(context).copyWith(fontSize: 15),
              ),
            ],
            if (readings != null)
              FutureBuilder<List<NodeReadingRow>>(
                future: readings,
                builder: (context, snap) {
                  final role = NodeReadingTiles.roleOf(
                      snap.data ?? const <NodeReadingRow>[]);
                  if (role == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: PanelTag(role, key: const ValueKey('node-role')),
                    ),
                  );
                },
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Lamp(
                  label: direct ? 'Heard directly' : 'Through relays',
                  on: direct,
                  color: direct ? c.ok : null,
                ),
                if (hops case final h? when h.maxHops > 0)
                  HopDots(minHops: h.minHops, maxHops: h.maxHops),
              ],
            ),
            if (hops case final h? when h.maxHops > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  [
                    h.minHops == h.maxHops
                        ? '${h.maxHops} hop${h.maxHops == 1 ? '' : 's'} away'
                        : '${h.minHops} to ${h.maxHops} hops away',
                    if (h.hopLimit case final l?)
                      'hop limit $l${l >= maxHopLimit ? ' (the maximum)' : ''}',
                  ].join(' · '),
                  key: const ValueKey('network-node-hops'),
                  style: PanelText.body(context, color: c.legend)
                      .copyWith(fontSize: 15),
                ),
              ),
            if (relays.isNotEmpty || noId > 0) ...[
              const SizedBox(height: 16),
              const Silkscreen('Came through'),
              const SizedBox(height: 6),
              for (final p in relays)
                pathRow(
                    _ColourDot(
                        colour: relayColours[p.relayByte] ?? relayedNodeColour),
                    relayLabel(p.relayByte),
                    p.packets,
                    key: ValueKey('network-node-path-${p.relayByte}')),
              if (noId > 0)
                pathRow(_ColourDot(colour: c.muted), 'RELAY NOT GIVEN', noId),
            ],
            if (hears.isNotEmpty || heardBy.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Silkscreen('Neighbor Info'),
              const SizedBox(height: 6),
              if (hears.isNotEmpty)
                Text(
                  '${nameOf(node.nodeId)} hears: '
                  '${neighborListText(hears, nameOf: nameOf, other: (l) => l.neighbor)}',
                  key: const ValueKey('network-node-hears'),
                  style: PanelText.body(context).copyWith(fontSize: 15),
                ),
              if (heardBy.isNotEmpty)
                Text(
                  'Heard by: '
                  '${neighborListText(heardBy, nameOf: nameOf, other: (l) => l.reporter)}',
                  key: const ValueKey('network-node-heard-by'),
                  style: PanelText.body(context).copyWith(fontSize: 15),
                ),
              const SizedBox(height: 4),
              Text(
                'What the nodes themselves report hearing, with the SNR '
                'they measured.',
                style: PanelText.body(context, color: c.silkscreen),
              ),
            ],
            if (readings != null)
              FutureBuilder<List<NodeReadingRow>>(
                future: readings,
                builder: (context, snap) {
                  final rows = snap.data ?? const <NodeReadingRow>[];
                  if (!NodeReadingTiles.hasAny(rows)) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Silkscreen('What it reports'),
                        const SizedBox(height: 10),
                        NodeReadingTiles(readings: rows, imperial: imperial),
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 16),
            Text(
              'Dots on the map: where you heard it. Marker: where it says '
              'it is.',
              style: PanelText.body(context, color: c.silkscreen),
            ),
          ],
        ),
      ),
    );
  }
}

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

/// The node's other name under the card's title (the title is
/// [networkNodeLabel], the long name when known): the short name, or the
/// long name when a label of the user's own is the title.
String? _secondName(Node node) {
  final title = networkNodeLabel(node.nodeId, node);
  for (final n in [node.longName, node.shortName]) {
    if (n.isNotEmpty && n != title) return n;
  }
  return null;
}
