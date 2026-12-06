// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/database/app_database.dart';
import '../../data/database/network_queries.dart';
import '../../providers.dart';
import '../../services/network/network_drive_loader.dart';
import '../../services/live/nodes_heard.dart';
import '../../services/network/neighbor_links.dart';
import '../../services/network/network_links.dart';
import '../../services/network/network_meshes.dart';
import '../../services/network/network_types.dart';
import '../../services/network_map_data.dart';
import '../../services/rig_math.dart';
import '../../utils/constants.dart';
import '../../utils/user_errors.dart';
import '../layout/window_class.dart';
import '../panel/panel.dart';
import '../panel_screens/survey-map/survey_panel_parts.dart';
import '../protocol_text.dart';
import '../widgets/base_map_layers.dart';
import '../widgets/export_dialog.dart';
import '../widgets/network/mesh_mark.dart';
import '../widgets/network/network_links_card.dart';
import '../widgets/network/network_map_layers.dart';
import '../widgets/network/network_providers.dart';
import '../widgets/network/network_share_sheet.dart';
import '../widgets/network/network_ai_card.dart';
import '../widgets/network/network_summary_card.dart';
import 'all_drives_screen.dart';
import 'coverage_map_list_screen.dart' show deleteMapConfirmed;

/// A network map (Network Mode drives, `docs/design/network-mode.md`
/// phases 2 and 4): no base, so no base marker, distances from the base or
/// pings layer. 50 m cells coloured by the best link heard there; the
/// newest drive over the earlier ones; tap a cell for the nodes heard in
/// it. The route shows covered / not covered / unknown stretches and the
/// stops; the summary card heads the drives. Signal + density and
/// tap-to-filter are Pro (D3: drives recorded with Pro keep them).
class NetworkMapDetailScreen extends ConsumerStatefulWidget {
  final CoverageMap map;
  const NetworkMapDetailScreen({super.key, required this.map});

  @override
  ConsumerState<NetworkMapDetailScreen> createState() =>
      _NetworkMapDetailScreenState();
}

class _NetworkMapDetailScreenState
    extends ConsumerState<NetworkMapDetailScreen> {
  final _mapController = MapController();
  bool _fitted = false;
  bool _showEarlier = true;

  void _fitOnce(NetworkMapData data) {
    if (_fitted) return;
    final points = [
      for (final t in data.tracks.values)
        for (final (lat, lon) in t) LatLng(lat, lon),
    ];
    if (points.isEmpty) return;
    _fitted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (points.length == 1) {
        _mapController.move(points.first, 16);
      } else {
        _mapController.fitCamera(CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.all(40),
          minZoom: 8,
          maxZoom: 17,
        ));
      }
    });
  }

  /// Centre the map on a heard node's reported position, keeping the
  /// drive in view when that isn't too far out.
  /// The node the map was moved to from its row (chip with a way back).
  int? _nodeShown;

  void _showNode(Node node, {List<LatLng>? heardAt}) {
    if (node.lastLat == null || node.lastLon == null) return;
    setState(() {
      _nodeShown = node.nodeId;
      _relayShown = null;
    });
    final at = LatLng(node.lastLat!, node.lastLon!);
    final track = [
      for (final t in ref
              .read(networkMapDataProvider(widget.map.id))
              .valueOrNull
              ?.tracks
              .values ??
          const <List<(double, double)>>[])
        for (final (lat, lon) in t) LatLng(lat, lon),
    ];
    // From a marker: the node and where it was heard; from a row: the
    // node and the drive.
    if (heardAt != null && heardAt.isNotEmpty) {
      _mapController.fitCamera(CameraFit.coordinates(
        coordinates: [at, ...heardAt],
        padding: const EdgeInsets.fromLTRB(56, 56, 56, 120),
        minZoom: 5,
        maxZoom: 15,
      ));
      return;
    }
    if (track.isEmpty) {
      _mapController.move(at, 13);
      return;
    }
    _mapController.fitCamera(CameraFit.coordinates(
      coordinates: [at, ...track],
      padding: const EdgeInsets.all(48),
      minZoom: 5,
      maxZoom: 15,
    ));
  }

  void _backToDrive() => setState(() {
        _relayShown = null;
        _nodeShown = null;
        _fitted = false;
      });

  /// Fit the map to everywhere an unnamed relay was heard from.
  /// Phone layout: the results list is slid away (map full screen).
  bool _resultsHidden = false;

  /// The details' share of the room under the app bar on a phone; the
  /// caret strip drags it (pull up and the details cover most of the map).
  double _detailsShare = _detailsShareDefault;
  static const _detailsShareDefault = 0.4;
  static const _detailsShareMax = 0.85;

  /// Dragged below this height the details hide, as a tap on the strip does.
  static const _detailsHideBelow = 72.0;

  void _dragDetails(double dy, double room) {
    if (room <= 0) return;
    final from = _resultsHidden ? 0.0 : _detailsShare;
    final share = (from - dy / room).clamp(0.0, _detailsShareMax);
    setState(() {
      _resultsHidden = false;
      _detailsShare = share;
    });
  }

  void _dragDetailsEnd(double room) {
    if (_detailsShare * room >= _detailsHideBelow) return;
    setState(() {
      _resultsHidden = true;
      _detailsShare = _detailsShareDefault;
    });
  }

  /// The unnamed relay drawn on the map (its row was tapped), by id byte.
  int? _relayShown;

  void _showRelay(UnnamedRelay u) {
    final points = [for (final h in u.heardAt) LatLng(h.lat, h.lon)];
    if (points.isEmpty) return;
    setState(() {
      _relayShown = u.relayByte;
      _nodeShown = null;
    });
    if (points.length == 1) {
      _mapController.move(points.first, 14);
      return;
    }
    _mapController.fitCamera(CameraFit.coordinates(
      coordinates: points,
      padding: const EdgeInsets.all(56),
      minZoom: 5,
      maxZoom: 15,
    ));
  }

  /// Zoom out to every heard node that reported a position (with the
  /// drive), or back to the drive.
  bool _nodesInView = false;
  void _toggleNodes(Iterable<Node> placed, NetworkMapData data) {
    final track = [
      for (final t in data.tracks.values)
        for (final (lat, lon) in t) LatLng(lat, lon),
    ];
    final points = [
      ...track,
      if (!_nodesInView)
        for (final n in placed) LatLng(n.lastLat!, n.lastLon!),
    ];
    if (points.isEmpty) return;
    setState(() => _nodesInView = !_nodesInView);
    if (points.length == 1) {
      _mapController.move(points.first, 14);
      return;
    }
    _mapController.fitCamera(CameraFit.coordinates(
      coordinates: points,
      padding: const EdgeInsets.all(48),
      minZoom: 4,
      maxZoom: 17,
    ));
  }

  Future<void> _rename(CoverageMap map) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(initial: map.name),
    );
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == map.name) return;
    await ref.read(databaseProvider).renameCoverageMap(map.id, trimmed);
  }

  Future<void> _delete(CoverageMap map) async {
    final navigator = Navigator.of(context);
    if (await deleteMapConfirmed(context, ref, map)) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final mapId = widget.map.id;
    final async = ref.watch(networkMapDataProvider(mapId));
    final data = async.valueOrNull ?? NetworkMapData.empty;
    final report = ref.watch(networkReportProvider(mapId)).valueOrNull;
    // Watched, not read on the tap: on a map with two meshes this is the
    // main node's own report, which nothing else keeps alive, so a read
    // found it still loading and the menu item did nothing (field test
    // 2026-11-27).
    final shareReport =
        ref.watch(networkShareReportProvider(mapId)).valueOrNull;
    final densityOn = ref.watch(networkDensityOnProvider) &&
        (report?.densityAvailable ?? false);
    final blue = ref.watch(networkDensityBlueProvider);
    final filterNode = ref.watch(networkFilterProvider(mapId));
    // Watched so the node sheet finds it loaded (rarely any: see the
    // provider).
    final neighbors = ref.watch(neighborLinksProvider(mapId)).valueOrNull ??
        NeighborLinks.empty;
    final nodes = {
      for (final n in ref.watch(nodesProvider).valueOrNull ?? const <Node>[])
        n.nodeId: n
    };
    final map = (ref.watch(coverageMapsProvider).valueOrNull ?? const [])
            .where((m) => m.id == mapId)
            .firstOrNull ??
        widget.map;
    _fitOnce(data);
    // Both meshes of a map recorded with two nodes, on the one map.
    final meshOf = {
      for (final e
          in (report?.nodeMeshes ?? const <int, Set<String>>{}).entries)
        e.key: e.value.first,
    };
    final heard = meshOf.keys.toSet();
    final direct = report?.analysis.paintable.directNodes ?? const <int>{};
    final placed = [
      for (final n in heard)
        if (nodes[n] case final node?
            when node.lastLat != null && node.lastLon != null)
          node,
    ];
    final links = ref.watch(networkLinksProvider(mapId));
    final side = WindowClass.of(context).hasSidePanel;
    void onNode(int n) => filterNetworkMapOn(context, ref, mapId, n, report);

    UnnamedRelay? shownRelay;
    for (final u in report?.unnamed ?? const <UnnamedRelay>[]) {
      if (_relayShown != null && u.relayByte == _relayShown) shownRelay = u;
    }

    final mapStack = Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            interactionOptions: northUpInteraction,
            initialCenter: const LatLng(
                AppConstants.defaultMapLat, AppConstants.defaultMapLon),
            initialZoom: AppConstants.defaultMapZoom,
            onTap: (_, p) => showNetworkCellAt(context, data, p,
                onNode: onNode,
                // A fingertip (22 px) around the tap, in metres.
                toleranceM: 22 *
                    NetworkCellDots.metresPerPixel(
                        p.latitude, _mapController.camera.zoom)),
          ),
          children: [
            const BaseMapLayers(),
            ...networkMapLayers(data,
                showEarlier: _showEarlier,
                options: NetworkLayerOptions(
                  report: report,
                  density: densityOn,
                  blue: blue,
                  filterNode: filterNode,
                )),
            // Outlines under the markers: a polygon on top takes the taps
            // (K6NL inside a circle couldn't be tapped, 2026-11-26).
            if (shownRelay != null)
              ...networkRelayAreaLayers(context, shownRelay,
                  rank: report!.unnamed
                      .where((u) => u.relayByte != null && u.likelyArea != null)
                      .toList()
                      .indexOf(shownRelay)
                      .clamp(0, 99))
            else if (filterNode == null &&
                _nodeShown == null &&
                (report?.unnamed.isNotEmpty ?? false))
              NetworkRelayOutlines(relays: report!.unnamed),
            if (_nodeShown != null && report != null)
              networkHeardDots(
                  context,
                  [
                    for (final d in report.drives)
                      for (final r in d.receptions)
                        if (r.fromNodeNum == _nodeShown) r,
                  ],
                  relayColours: relayByteColours(report.unnamed)),
            if (placed.isNotEmpty)
              NetworkNodeMarkers(
                heard: heard,
                direct: direct,
                nodes: nodes,
                meshOf: meshOf,
                colours: relayedNodeColours(report?.unnamed ?? const []),
                onTap: (node, isDirect) {
                  _showNode(node, heardAt: [
                    for (final d in report?.drives ?? const <NetworkDrive>[])
                      for (final r in d.receptions)
                        if (r.fromNodeNum == node.nodeId && r.hasPosition)
                          LatLng(r.lat!, r.lon!),
                  ]);
                  showNetworkNodeSheet(context, node,
                      direct: isDirect,
                      paths: nodePaths(report?.drives ?? const <NetworkDrive>[],
                          node.nodeId),
                      relayColours:
                          relayByteColours(report?.unnamed ?? const []),
                      hops: nodeHops(report?.drives ?? const <NetworkDrive>[],
                          node.nodeId),
                      readings: ref
                          .read(databaseProvider)
                          .nodeReadingsForMap(mapId, node.nodeId),
                      neighbors: neighbors,
                      nodes: nodes,
                      ownNodes: ref.read(ownNodeNumsProvider),
                      imperial: ref.read(useMilesProvider));
                },
              ),
          ],
        ),
        if (filterNode != null)
          Positioned(
            left: 8,
            top: 8,
            child: NetworkFilterChip(
              label: networkNodeLabel(filterNode, nodes[filterNode]),
              onClear: () =>
                  ref.read(networkFilterProvider(mapId).notifier).state = null,
            ),
          ),
        if ((shownRelay != null || _nodeShown != null) && filterNode == null)
          Positioned(
            left: 8,
            top: 8,
            child: MapFocusKey(
              key: const ValueKey('network-focus-chip'),
              icon: shownRelay != null ? Icons.wifi_tethering : Icons.place,
              label: shownRelay != null
                  ? 'Heard …'
                      '${shownRelay.relayByte!.toRadixString(16).padLeft(2, '0')}'
                  : networkNodeLabel(_nodeShown!, nodes[_nodeShown]),
              // Back to the whole drive.
              clearTooltip: 'Back to the whole drive',
              onClear: _backToDrive,
            ),
          ),
        const Positioned(right: 8, bottom: 52, child: MapStyleButton()),
        if (placed.isNotEmpty)
          Positioned(
            right: 8,
            bottom: 108,
            child: MapKey(
              key: const ValueKey('network-fit-nodes'),
              tooltip: _nodesInView
                  ? 'Back to the drive'
                  : 'Zoom out to the nodes you heard',
              padding: EdgeInsets.zero,
              onTap: () => _toggleNodes(placed, data),
              child: Icon(_nodesInView ? Icons.route : Icons.cell_tower,
                  color: PanelColors.of(context).legend),
            ),
          ),
        const Positioned(
          left: 8,
          right: 8,
          bottom: 8,
          child:
              Align(alignment: Alignment.centerRight, child: MapCreditChip()),
        ),
        if (data.allCells.isNotEmpty || data.tracks.isNotEmpty)
          Positioned(
            left: 8,
            // Clear of the layers key on the right, so the legend's keys
            // wrap instead of running off a small phone.
            right: 58,
            bottom: 40,
            // Below the chips at the top: an open key taller than this
            // scrolls inside itself.
            top: 64,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: NetworkLegend(
                collapsible: true,
                meshes: data.meshes,
                hasEarlier: _showEarlier &&
                    data.earlierCells.isNotEmpty &&
                    filterNode == null,
                density: densityOn,
                blue: blue,
                densityMax: report?.density.maxCount ?? 0,
                hasRoute:
                    report?.combined.coverage.segments.isNotEmpty ?? false,
                densityLocked: !(report?.proAvailable ?? false),
                // Offered only where some square holds several nodes.
                onDensity: (report?.densityUseful ?? false)
                    ? (on) => setNetworkDensity(context, ref, report, on)
                    : null,
              ),
            ),
          ),
      ],
    );

    final results = _Results(
      map: map,
      data: data,
      report: report,
      error: async.hasError ? async.error : null,
      showEarlier: _showEarlier,
      onShowEarlier: (v) => setState(() => _showEarlier = v),
      links: links,
      nodes: nodes,
      onNode: (n) {
        final node = nodes[n];
        if (node != null) _showNode(node);
      },
      onRelay: _showRelay,
      miles: ref.watch(useMilesProvider),
    );

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(child: Text(map.name, overflow: TextOverflow.ellipsis)),
            // The details panel says SURVEY too: on a small phone the name
            // gets the room.
            if (MediaQuery.sizeOf(context).width >= 360) ...[
              const SizedBox(width: 8),
              const NetworkMapTag(),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Export',
            icon: const Icon(Icons.ios_share),
            onPressed: () => showExportDialog(context, ref,
                mapId: map.id, mapName: map.name),
          ),
          PopupMenuButton<String>(
            key: const ValueKey('network-map-menu'),
            tooltip: 'More',
            onSelected: (v) {
              switch (v) {
                case 'card':
                  // The card is about one mesh, as before both meshes
                  // shared the map: the main node's.
                  if (shareReport != null) {
                    // Only that mesh's drives (its range setting, its
                    // hardware), not the other node's.
                    final inReport = {
                      for (final d in shareReport.drives) d.sessionId
                    };
                    showNetworkShareCard(context,
                        report: shareReport,
                        sessions: [
                          for (final s in data.sessions)
                            if (inReport.contains(s.id)) s
                        ],
                        nodeNames: {
                          for (final n in nodes.values)
                            if (n.shortName.isNotEmpty) n.nodeId: n.shortName
                        });
                  }
                case 'all':
                  openAllDrives(context);
                case 'rename':
                  _rename(map);
                case 'blue':
                  ref.read(networkDensityBlueProvider.notifier).state = !blue;
                case 'delete':
                  _delete(map);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                  key: const ValueKey('network-map-share-card'),
                  value: 'card',
                  enabled: shareReport != null && data.sessions.isNotEmpty,
                  child: const Text('Share drive report…')),
              const PopupMenuItem(
                  key: ValueKey('network-map-all-drives'),
                  value: 'all',
                  child: Text('Show all drives')),
              const PopupMenuItem(
                  key: ValueKey('network-map-rename'),
                  value: 'rename',
                  child: Text('Rename…')),
              CheckedPopupMenuItem(
                value: 'blue',
                checked: blue,
                child: const Text('Density in shades of blue'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                  key: ValueKey('network-map-delete'),
                  value: 'delete',
                  child: Text('Delete map…')),
            ],
          ),
        ],
      ),
      body: side
          ? Row(
              children: [
                Expanded(child: mapStack),
                SizedBox(width: 400, child: results),
              ],
            )
          : LayoutBuilder(builder: (context, box) {
              final room = box.maxHeight - _DetailsCaret.height;
              return Column(
                children: [
                  Expanded(child: mapStack),
                  // The caret slides the results away so the map has the
                  // whole screen, and brings them back; dragging it sets
                  // how much of the screen the details take.
                  _DetailsCaret(
                    hidden: _resultsHidden,
                    onTap: () =>
                        setState(() => _resultsHidden = !_resultsHidden),
                    onDrag: (dy) => _dragDetails(dy, room),
                    onDragEnd: () => _dragDetailsEnd(room),
                  ),
                  if (!_resultsHidden)
                    SizedBox(
                      height: (_detailsShare * room).clamp(0.0, room),
                      child: results,
                    ),
                ],
              );
            }),
    );
  }
}

/// The caret strip between the map and the details on a phone: slides
/// the details away so the map has the whole screen, and back.
class _DetailsCaret extends StatelessWidget {
  const _DetailsCaret({
    required this.hidden,
    required this.onTap,
    required this.onDrag,
    required this.onDragEnd,
  });
  final bool hidden;
  final VoidCallback onTap;

  /// A vertical drag on the strip, in pixels (up is negative).
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;

  static const height = 48.0;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return GestureDetector(
      onVerticalDragUpdate: (d) => onDrag(d.delta.dy),
      onVerticalDragEnd: (_) => onDragEnd(),
      child: Material(
        color: c.faceTop,
        child: InkWell(
          key: const ValueKey('network-results-toggle'),
          onTap: onTap,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              border: Border.symmetric(
                  horizontal: BorderSide(color: c.edge, width: 1.5)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                    hidden
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 24,
                    color: c.accentInk),
                const SizedBox(width: 6),
                Text(hidden ? 'SHOW DETAILS' : 'HIDE DETAILS',
                    semanticsLabel: hidden ? 'Show details' : 'Hide details',
                    style: PanelText.legend(context, size: 13)
                        .copyWith(letterSpacing: 2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The "Survey" tag on a network map (map list, map detail).
class NetworkMapTag extends StatelessWidget {
  const NetworkMapTag({super.key});

  @override
  Widget build(BuildContext context) =>
      const PanelTag('Survey', key: ValueKey('network-map-tag'));
}

class _Results extends ConsumerWidget {
  final CoverageMap map;
  final NetworkMapData data;
  final NetworkMapReport? report;
  final Object? error;
  final bool showEarlier;
  final ValueChanged<bool> onShowEarlier;
  final List<MeshLink> links;
  final Map<int, Node> nodes;
  final ValueChanged<int> onNode;
  final ValueChanged<UnnamedRelay> onRelay;
  final bool miles;

  const _Results({
    required this.onRelay,
    required this.miles,
    required this.links,
    required this.nodes,
    required this.onNode,
    required this.map,
    required this.data,
    required this.report,
    required this.error,
    required this.showEarlier,
    required this.onShowEarlier,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = data.sessions.reversed.toList(); // newest first
    // The one count (live view 1.1): every node heard on every drive and
    // mesh, "17 nodes (5 direct)".
    final heard =
        ref.watch(mapNodesHeardProvider(map.id)).valueOrNull ?? NodesHeard.none;
    final all = heard.total;
    final gap = WindowClass.of(context).isWide ? 24.0 : 20.0;
    return ListView(
      key: const ValueKey('network-results'),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
      children: [
        if (error != null) ...[
          PanelNote(
              kind: PanelNoteKind.warning,
              text: userMessage(error!, doing: 'loading the map')),
          const SizedBox(height: 12),
        ],
        if (report case final r? when sessions.isNotEmpty)
          NetworkSummaryCard(
            key: const ValueKey('network-summary-card'),
            // A two-node drive is two sessions (one per mesh) and one
            // drive, as the summary's own sentence counts it.
            title: _driveCount(r) == 1
                ? 'This drive'
                : 'All ${_driveCount(r)} drives',
            summary: r.combined,
            nodeCounts: r.mapNodeCounts,
            hardware: hardwareNames(
                data.sessions, (s) => RigSpec.decode(s.mobileRigJson)?.name),
            mapId: map.id,
            report: r,
            headline: true,
            drives: _driveCount(r),
            footer: 'Tap a square or a tower on the map',
          )
        else
          PanelSurface(
            headerLeft: 'Survey',
            headerRight: sessions.isEmpty ? 'No drives yet' : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: panelGutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LcdReadout(
                    key: const ValueKey('network-summary'),
                    big: '$all',
                    bigUnit: all == 1 ? 'NODE HEARD' : 'NODES HEARD',
                    semanticLabel: sessions.isEmpty
                        ? 'No drives yet'
                        : '${heard.label} heard on '
                            '${sessions.length} '
                            'drive${sessions.length == 1 ? '' : 's'}',
                    lines: [
                      if (all > 0) LcdLine('Direct', '${heard.direct}'),
                      LcdLine('Drives', '${sessions.length}'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    sessions.isEmpty
                        ? 'Start a Survey on the Live tab and choose this map '
                            'to continue it.'
                        : 'Working out the coverage…',
                    style: PanelText.body(context).copyWith(fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
        if (report != null && sessions.isNotEmpty) ...[
          SizedBox(height: gap),
          NetworkAiCard(mapId: map.id, sessions: data.sessions),
        ],
        if (data.notPainted > 0 && (report?.unnamed.isEmpty ?? true)) ...[
          const SizedBox(height: 12),
          PanelNote(
            key: const ValueKey('network-not-painted'),
            text: '${data.notPainted} relayed packet'
                '${data.notPainted == 1 ? '' : 's'} came through a relay that '
                "couldn't be named: kept, not drawn.",
          ),
        ],
        if (links.isNotEmpty || (report?.unnamed.isNotEmpty ?? false)) ...[
          SizedBox(height: gap),
          NetworkLinksCard(
            key: const ValueKey('network-links-card'),
            links: links,
            unnamed: report?.unnamed ?? const [],
            bestConnected: report?.bestConnected,
            hopLimits: report?.hopLimits ?? (atMax: 0, known: 0),
            onRelay: onRelay,
            miles: miles,
            nodes: nodes,
            onNode: onNode,
            neighbors: ref.watch(neighborLinksProvider(map.id)).valueOrNull ??
                NeighborLinks.empty,
            ownNodes: ref.watch(ownNodeNumsProvider),
          ),
        ],
        if (sessions.isNotEmpty) ...[
          SizedBox(height: gap),
          PanelSurface(
            headerLeft: 'Drives',
            headerRight: '${sessions.length}',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: panelGutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (data.sessions.length > 1) ...[
                    PanelSwitchRow(
                      key: const ValueKey('network-show-earlier'),
                      title: 'Show earlier drives',
                      subtitle: 'Faint, under the newest drive',
                      value: showEarlier,
                      onChanged: onShowEarlier,
                    ),
                    const PanelRule(),
                  ],
                  for (final (i, s) in sessions.indexed) ...[
                    if (i > 0) const PanelRule(),
                    _DriveTile(
                      session: s,
                      mesh: data.twoMeshes ? s.protocol : null,
                      current: s.id == data.currentSessionId,
                      mapId: map.id,
                      report: report,
                      onShareCard: report == null
                          ? null
                          : () => showNetworkShareCard(context,
                              report: report!,
                              sessions: data.sessions,
                              sessionId: s.id),
                      onExport: () => showExportDialog(context, ref,
                          mapId: map.id,
                          mapName: map.name,
                          sessionId: s.id,
                          sessionTitle: driveTitle(s)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// "Drive · Nov 20, 09:14" or the session's name.
String driveTitle(Session s) {
  if (s.name.isNotEmpty) return s.name;
  final t = s.startedAt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return 'Drive ${t.year}-${two(t.month)}-${two(t.day)} '
      '${two(t.hour)}:${two(t.minute)}';
}

/// One drive as a row of the DRIVES panel: a lamp (lit = recording),
/// its name, a line of readouts, the drive's menu, and a caret that opens
/// its own summary.
class _DriveTile extends ConsumerStatefulWidget {
  final Session session;

  /// The drive's mesh, on a map recorded with two nodes (null: one mesh,
  /// nothing to tell apart).
  final String? mesh;
  final bool current;
  final int mapId;
  final NetworkMapReport? report;
  final VoidCallback onExport;
  final VoidCallback? onShareCard;

  const _DriveTile({
    required this.session,
    this.mesh,
    required this.current,
    required this.mapId,
    required this.report,
    required this.onExport,
    required this.onShareCard,
  });

  @override
  ConsumerState<_DriveTile> createState() => _DriveTileState();
}

class _DriveTileState extends ConsumerState<_DriveTile> {
  bool _open = false;

  Future<void> _delete(BuildContext context) async {
    final session = widget.session;
    if (session.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Stop the drive first: it is recording.')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this drive?'),
        content: const Text('Permanently deletes its packets, route and '
            "trace routes. This can't be undone; export it first to keep a "
            'copy.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(databaseProvider).deleteSessions([session.id]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final s = widget.session;
    final end = s.endedAt ?? (s.isActive ? DateTime.now() : null);
    final minutes = end?.difference(s.startedAt).inMinutes;
    final rig = RigSpec.decode(s.mobileRigJson);
    final channel = s.channelName == null
        ? null
        : (s.channelName!.isEmpty ? 'Default channel' : s.channelName!);
    final summary = widget.report?.summaryFor(s.id);
    final heard = ref.watch(sessionNodesHeardProvider(s.id)).valueOrNull ??
        NodesHeard.none;
    final mesh = widget.mesh;
    final readout = [
      heard.label,
      if (minutes != null) '$minutes min',
      if (s.isActive) 'rec' else if (widget.current) 'on top',
    ].join(' · ');
    final setting = [
      if (channel != null) channel,
      if (s.loraPreset.isNotEmpty) anyPresetDisplayName(s.loraPreset),
      if (rig != null) 'Hardware: ${rig.name}',
    ].join(' · ');
    return Column(
      key: ValueKey('network-drive-${s.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4, right: 10),
                  child: Semantics(
                    label: s.isActive
                        ? 'Recording'
                        : (widget.current ? 'Drawn on top' : 'Earlier drive'),
                    child: KeyLed(
                        on: s.isActive || widget.current,
                        color: s.isActive ? c.danger : null),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(driveTitle(s).toUpperCase(),
                          style: PanelText.legend(context, size: 15)),
                      if (mesh != null)
                        Padding(
                          key: ValueKey('network-drive-mesh-${s.id}'),
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(children: [
                            MeshMarkIcon.of(mesh,
                                size: 10,
                                colour: c.silkscreen,
                                border: c.silkscreen),
                            const SizedBox(width: 5),
                            Text(meshName(mesh).toUpperCase(),
                                style: PanelText.silkscreen(context)
                                    .copyWith(letterSpacing: 1)),
                          ]),
                        ),
                      const SizedBox(height: 3),
                      Text(readout,
                          style: PanelText.value(context,
                              size: 15, color: c.display)),
                      if (setting.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(setting,
                            style:
                                PanelText.body(context, color: c.silkscreen)),
                      ],
                    ],
                  ),
                ),
                Icon(_open ? Icons.expand_less : Icons.expand_more,
                    color: c.silkscreen,
                    semanticLabel: _open ? 'Hide summary' : 'Show summary'),
                PopupMenuButton<String>(
                  tooltip: 'Drive actions',
                  icon: Icon(Icons.more_vert, color: c.legend),
                  onSelected: (v) {
                    if (v == 'card') widget.onShareCard?.call();
                    if (v == 'export') widget.onExport();
                    if (v == 'delete') _delete(context);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                        key: ValueKey('network-drive-share-card-${s.id}'),
                        value: 'card',
                        enabled: widget.onShareCard != null && summary != null,
                        child: const Text('Share drive report…')),
                    const PopupMenuItem(
                        value: 'export', child: Text('Export this drive…')),
                    const PopupMenuItem(
                        value: 'delete', child: Text('Delete this drive…')),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: summary != null
                ? NetworkSummaryCard(
                    key: ValueKey('network-summary-card-${s.id}'),
                    sessionId: s.id,
                    title: 'This drive',
                    summary: summary,
                    nodeCounts: widget.report?.nodeCounts[s.id],
                    hardware: [if (rig != null) rig.name],
                    mapId: widget.mapId,
                    report: widget.report,
                    framed: false,
                  )
                : Text('Analysing…', style: PanelText.body(context)),
          ),
      ],
    );
  }
}

/// Rename a network map (owns its text controller, so it is disposed
/// with the dialog, after its closing animation).
class _RenameDialog extends StatefulWidget {
  final String initial;
  const _RenameDialog({required this.initial});

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Rename map'),
        content: TextField(
          key: const ValueKey('network-rename-field'),
          controller: _controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              key: const ValueKey('network-rename-save'),
              onPressed: () => Navigator.pop(context, _controller.text),
              child: const Text('Save')),
        ],
      );
}

/// The drives of [r], a two-node drive (one session per mesh) counted once.
int _driveCount(NetworkMapReport r) {
  final n = driveRouteGroups(r.drives).length;
  return n == 0 ? 1 : n;
}
