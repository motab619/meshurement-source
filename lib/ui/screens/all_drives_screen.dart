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
import '../../services/network/all_drives.dart';
import '../../services/network/neighbor_links.dart';
import '../../services/network/network_links.dart';
import '../../services/network/network_meshes.dart';
import '../../utils/constants.dart';
import '../../utils/link_margin.dart';
import '../../utils/signal_color_mapper.dart';
import '../../utils/user_errors.dart';
import '../layout/window_class.dart';
import '../panel/panel.dart';
import '../panel_screens/coverage/coverage_panel_parts.dart';
import '../panel_screens/survey-map/survey_panel_parts.dart';
import '../widgets/base_map_layers.dart';
import '../widgets/network/all_drives_providers.dart';
import '../widgets/network/mesh_mark.dart';
import '../widgets/network/network_links_card.dart';
import '../widgets/network/network_map_layers.dart';
import '../widgets/network/network_providers.dart';
import 'network_map_detail_screen.dart' show NetworkMapTag;

/// "All drives": every Survey drive of every Survey map on one map, drawn
/// as a Survey map is (50 m squares by link margin, round = Meshtastic,
/// diamond = MeshCore, hollow = only through a relay we can't name), the
/// routes faint under them, and every node heard in a list, most heard
/// first. Tap a node to see only where it was heard: directly (filled),
/// through a relay (hollow) and where packets it relayed reached you
/// (hollow with a dotted rim). Read-only. Showing one node follows the
/// Survey map's tap-to-filter rule (D3): free with Pro, or when every
/// drive was recorded with Pro.
class AllDrivesScreen extends ConsumerStatefulWidget {
  const AllDrivesScreen({super.key});

  @override
  ConsumerState<AllDrivesScreen> createState() => _AllDrivesScreenState();
}

class _AllDrivesScreenState extends ConsumerState<AllDrivesScreen> {
  final _mapController = MapController();
  final _sheet = DraggableScrollableController();
  final _search = TextEditingController();
  String _query = '';
  MeshNodeKey? _selected;
  bool _fitted = false;

  /// The phone's sheet height as a share of the body (its notifications).
  double _sheetExtent = _sheetStart;

  /// The phone's list sheet: how much of the screen it takes.
  static const _sheetMin = 0.12, _sheetStart = 0.42, _sheetMax = 0.92;

  @override
  void dispose() {
    _search.dispose();
    _sheet.dispose();
    super.dispose();
  }

  bool get _compact => !WindowClass.of(context).isWide;

  /// Room the map keeps clear at the bottom when fitting (the phone's
  /// sheet covers it).
  EdgeInsets get _fitPadding {
    // Clear of the keys at the top (the node's chip and key when one is
    // shown).
    final top = _selected == null ? 72.0 : 150.0;
    if (!_compact) return EdgeInsets.fromLTRB(48, top, 48, 48);
    final h = MediaQuery.sizeOf(context).height;
    final sheet = _sheet.isAttached ? _sheet.size : _sheetStart;
    return EdgeInsets.fromLTRB(40, top, 40, 24 + h * sheet);
  }

  void _fit(Iterable<(double, double)> points, {double maxZoom = 15}) {
    final list = [for (final (lat, lon) in points) LatLng(lat, lon)];
    if (list.isEmpty) return;
    if (list.length == 1) {
      _mapController.move(list.first, 14);
      return;
    }
    _mapController.fitCamera(CameraFit.coordinates(
      coordinates: list,
      padding: _fitPadding,
      minZoom: 3,
      maxZoom: maxZoom,
    ));
  }

  List<(double, double)> _allPoints(AllDrivesData data) => [
        for (final t in data.map.tracks.values) ...t,
        for (final r in data.map.receptions) (r.lat, r.lon),
      ];

  void _fitOnce(AllDrivesData data) {
    if (_fitted || data.isEmpty) return;
    _fitted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fit(_allPoints(data), maxZoom: 16);
    });
  }

  /// Show only [key] (free, 2026-11-30).
  Future<void> _select(AllDrivesData data, MeshNodeKey key) async {
    if (!mounted) return;
    setState(() => _selected = key);
    final selection = data.select(key);
    // After the frame: the tap that picked the row still holds the
    // sheet's list until it ends.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (_compact && _sheet.isAttached && _sheet.size > _sheetStart) {
        await _sheet.animateTo(_sheetStart,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
      if (mounted) _fit(selection.points);
    });
  }

  void _clear(AllDrivesData data) {
    setState(() => _selected = null);
    _fit(_allPoints(data), maxZoom: 16);
  }

  /// A node row of a square's popover: [node] on the square's mesh.
  void _selectNum(AllDrivesData data, int node) {
    final match = [
      for (final n in data.nodes)
        if (n.nodeNum == node) n
    ];
    if (match.isNotEmpty) _select(data, match.first.key);
  }

  void _openCard(AllDrivesData data, AllDrivesNode n, Node node) {
    showNetworkNodeSheet(context, node,
        direct: n.direct > 0,
        paths: nodePaths(data.drives, n.nodeNum),
        hops: nodeHops(data.drives, n.nodeNum),
        readings: ref.read(databaseProvider).nodeReadingsForSurveys(n.nodeNum),
        neighbors: ref.read(allDrivesNeighborLinksProvider).valueOrNull ??
            NeighborLinks.empty,
        nodes: {
          for (final x in ref.read(nodesProvider).valueOrNull ?? const <Node>[])
            x.nodeId: x
        },
        ownNodes: ref.read(ownNodeNumsProvider),
        imperial: ref.read(useMilesProvider));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(allDrivesProvider);
    final data = async.valueOrNull ?? AllDrivesData.empty;
    // Watched so a node's card finds it loaded.
    ref.watch(allDrivesNeighborLinksProvider);
    final nodes = {
      for (final n in ref.watch(nodesProvider).valueOrNull ?? const <Node>[])
        n.nodeId: n
    };
    _fitOnce(data);
    final window = WindowClass.of(context);
    final selected = _selected == null ? null : data.node(_selected!);
    final selection = selected == null ? null : data.select(selected.key);
    String label(int n) => networkNodeLabel(n, nodes[n]);

    final mapStack = _MapView(
      sheetExtent: window.isWide ? 0 : _sheetExtent,
      controller: _mapController,
      data: data,
      selection: selection,
      selectedLabel: selected == null ? null : label(selected.nodeNum),
      compact: !window.isWide,
      onTapAt: (p) => showNetworkCellAt(context, data.map, p,
          onNode: (n) => _selectNum(data, n),
          toleranceM: 22 *
              NetworkCellDots.metresPerPixel(
                  p.latitude, _mapController.camera.zoom)),
      onClear: () => _clear(data),
      onFitAll: () => _fit(_allPoints(data), maxZoom: 16),
    );

    Widget list(ScrollController? controller) => _NodeList(
          controller: controller,
          data: data,
          loading: async.isLoading && !async.hasValue,
          error: async.hasError ? async.error : null,
          search: _search,
          query: _query,
          onQuery: (q) => setState(() => _query = q),
          selected: selected?.key,
          label: label,
          nodes: nodes,
          onSelect: (k) => _select(data, k),
          onClear: () => _clear(data),
          onCard: (n, node) => _openCard(data, n, node),
          grabber: controller != null,
        );

    final Widget body;
    if (window.hasSidePanel) {
      body = Row(children: [
        Expanded(child: mapStack),
        SizedBox(
          width: 400,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: PanelColors.of(context).face,
              border: Border(
                  left: BorderSide(
                      color: PanelColors.of(context).edge, width: 1.5)),
            ),
            child: list(null),
          ),
        ),
      ]);
    } else if (window.isWide) {
      body = Column(children: [
        Expanded(flex: 3, child: mapStack),
        Expanded(
          flex: 2,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: PanelColors.of(context).face,
              border: Border(
                  top: BorderSide(
                      color: PanelColors.of(context).edge, width: 1.5)),
            ),
            child: list(null),
          ),
        ),
      ]);
    } else {
      body = Stack(children: [
        Positioned.fill(child: mapStack),
        NotificationListener<DraggableScrollableNotification>(
          onNotification: (n) {
            if ((n.extent - _sheetExtent).abs() > 0.005) {
              setState(() => _sheetExtent = n.extent);
            }
            return false;
          },
          child: DraggableScrollableSheet(
            key: const ValueKey('all-drives-sheet'),
            controller: _sheet,
            initialChildSize: _sheetStart,
            minChildSize: _sheetMin,
            maxChildSize: _sheetMax,
            snap: true,
            snapSizes: const [_sheetStart],
            builder: (context, controller) {
              final c = PanelColors.of(context);
              return Material(
                color: c.face,
                elevation: 6,
                shape: RoundedRectangleBorder(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(14)),
                  side: BorderSide(color: c.edge, width: 1.5),
                ),
                clipBehavior: Clip.antiAlias,
                child: list(controller),
              );
            },
          ),
        ),
      ]);
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Flexible(
                child: Text('All drives', overflow: TextOverflow.ellipsis)),
            if (MediaQuery.sizeOf(context).width >= 360) ...[
              const SizedBox(width: 8),
              const NetworkMapTag(),
            ],
          ],
        ),
      ),
      body: body,
    );
  }
}

/// The map: every drive's route faint, the squares (or one node's), the
/// keys.
class _MapView extends StatelessWidget {
  const _MapView({
    required this.sheetExtent,
    required this.controller,
    required this.data,
    required this.selection,
    required this.selectedLabel,
    required this.compact,
    required this.onTapAt,
    required this.onClear,
    required this.onFitAll,
  });

  /// Share of the map's height the phone's list sheet covers (0 when the
  /// list is docked).
  final double sheetExtent;
  final MapController controller;
  final AllDrivesData data;
  final AllDrivesSelection? selection;
  final String? selectedLabel;
  final bool compact;
  final ValueChanged<LatLng> onTapAt;
  final VoidCallback onClear;
  final VoidCallback onFitAll;

  @override
  Widget build(BuildContext context) {
    final map = data.map;
    final sel = selection;
    final routeColour =
        sel == null ? const Color(0x803987E5) : const Color(0x553987E5);
    return LayoutBuilder(
        builder: (context, box) => Stack(
              children: [
                FlutterMap(
                  mapController: controller,
                  options: MapOptions(
                    interactionOptions: northUpInteraction,
                    initialCenter: const LatLng(
                        AppConstants.defaultMapLat, AppConstants.defaultMapLon),
                    initialZoom: AppConstants.defaultMapZoom,
                    onTap: (_, p) => onTapAt(p),
                  ),
                  children: [
                    const BaseMapLayers(),
                    PolylineLayer(
                      key: const ValueKey('all-drives-routes'),
                      polylines: [
                        for (final MapEntry(key: id, value: t)
                            in map.tracks.entries)
                          if (t.length >= 2 && map.drawsTrack(id))
                            Polyline(
                              points: [
                                for (final (lat, lon) in t) LatLng(lat, lon)
                              ],
                              strokeWidth: 2,
                              color: routeColour,
                            ),
                      ],
                    ),
                    if (sel == null) ...[
                      PolygonLayer(
                        key: const ValueKey('all-drives-cells'),
                        simplificationTolerance: 0,
                        polygons: networkCellMarks(
                            map.allCells, networkCurrentOpacity,
                            rim: true),
                      ),
                      NetworkCellDots(cells: map.allCells),
                    ] else ...[
                      PolygonLayer(
                        key: const ValueKey('all-drives-node-cells'),
                        simplificationTolerance: 0,
                        polygons: [
                          ...networkRelayedByMarks(sel.relayedBy),
                          ...networkCellMarks([
                            ...sel.viaRelay,
                            ...sel.direct
                          ], networkCurrentOpacity, rim: true),
                        ],
                      ),
                      NetworkCellDots(cells: sel.relayedBy, relayedBy: true),
                      NetworkCellDots(cells: [...sel.viaRelay, ...sel.direct]),
                    ],
                  ],
                ),
                Positioned(
                  left: 8,
                  top: 8,
                  right: 64,
                  bottom: compact ? null : 40,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (sel != null && selectedLabel != null) ...[
                          MapFocusKey(
                            key: const ValueKey('all-drives-focus-chip'),
                            icon: Icons.place,
                            label: selectedLabel!,
                            clearTooltip: 'Show all nodes',
                            onClear: onClear,
                          ),
                          const SizedBox(height: 6),
                          const _SelectionKey(),
                        ] else if (!map.isEmpty)
                          Flexible(
                            child: NetworkLegend(
                                collapsible: true, meshes: map.meshes),
                          ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const MapStyleButton(),
                      const SizedBox(height: 8),
                      MapKey(
                        key: const ValueKey('all-drives-fit'),
                        tooltip: 'Show every drive',
                        padding: EdgeInsets.zero,
                        onTap: onFitAll,
                        child: Icon(Icons.zoom_out_map,
                            color: PanelColors.of(context).legend),
                      ),
                    ],
                  ),
                ),
                // The tiles' credit, just above the phone's sheet.
                Positioned(
                  right: 8,
                  left: 8,
                  bottom: 8 + box.maxHeight * sheetExtent,
                  child: const Align(
                      alignment: Alignment.bottomRight, child: MapCreditChip()),
                ),
              ],
            ));
  }
}

/// What the marks mean while one node is shown.
class _SelectionKey extends StatelessWidget {
  const _SelectionKey();

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final body = PanelText.body(context, color: c.legend)
        .copyWith(fontSize: 12.5, height: 1.3);
    Widget row(Widget mark, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 1.5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 14, child: Center(child: mark)),
            const SizedBox(width: 6),
            Flexible(child: Text(text, style: body)),
          ]),
        );
    return Container(
      key: const ValueKey('all-drives-selection-key'),
      padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
      decoration: mapKeyDecoration(c),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row(MeshMarkIcon(mark: MeshMark.round, size: 12, colour: c.legend),
              'Heard directly'),
          row(
              MeshMarkIcon(
                  mark: MeshMark.round,
                  size: 12,
                  colour: c.legend,
                  filled: false),
              'Heard through a relay'),
          row(RelayedByMark(mark: MeshMark.round, size: 12, colour: c.legend),
              'It relayed a packet to you'),
        ],
      ),
    );
  }
}

/// The node list: a summary, the search field, "All nodes" and a row per
/// node.
class _NodeList extends StatelessWidget {
  const _NodeList({
    required this.controller,
    required this.data,
    required this.loading,
    required this.error,
    required this.search,
    required this.query,
    required this.onQuery,
    required this.selected,
    required this.label,
    required this.nodes,
    required this.onSelect,
    required this.onClear,
    required this.onCard,
    required this.grabber,
  });

  final ScrollController? controller;
  final AllDrivesData data;
  final bool loading;
  final Object? error;
  final TextEditingController search;
  final String query;
  final ValueChanged<String> onQuery;
  final MeshNodeKey? selected;
  final String Function(int) label;
  final Map<int, Node> nodes;
  final ValueChanged<MeshNodeKey> onSelect;
  final VoidCallback onClear;
  final void Function(AllDrivesNode, Node) onCard;

  /// Draw the sheet's grab handle (phone).
  final bool grabber;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final shown = data.search(query, label);
    final drives = data.sessions.length;
    final maps = data.mapCount;
    final twoMeshes = data.meshes.length > 1;
    final head = <Widget>[
      if (grabber)
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: 8, bottom: 6),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: c.silkscreen, borderRadius: BorderRadius.circular(2)),
          ),
        ),
      if (error != null) ...[
        PanelNote(
            kind: PanelNoteKind.warning,
            text: userMessage(error!, doing: 'loading the drives')),
        const SizedBox(height: 10),
      ],
      if (grabber)
        Text(
          key: const ValueKey('all-drives-summary'),
          [
            loading
                ? '–'
                : '${data.nodes.length} '
                    '${data.nodes.length == 1 ? 'node' : 'nodes'}',
            '$drives drive${drives == 1 ? '' : 's'}',
            '$maps map${maps == 1 ? '' : 's'}',
            '${data.packets} packets',
          ].join(' · ').toUpperCase(),
          style: PanelText.silkscreen(context, color: c.display).copyWith(
              fontSize: 12.5, letterSpacing: 1.2, fontWeight: FontWeight.w700),
        )
      else
        LcdReadout(
          key: const ValueKey('all-drives-summary'),
          big: loading ? '–' : '${data.nodes.length}',
          bigUnit: data.nodes.length == 1 ? 'NODE HEARD' : 'NODES HEARD',
          semanticLabel: loading
              ? 'Loading the drives'
              : '${data.nodes.length} nodes heard on $drives '
                  'drive${drives == 1 ? '' : 's'}',
          lines: [
            LcdLine('Drives', '$drives'),
            LcdLine('Maps', '$maps'),
            LcdLine('Packets', '${data.packets}'),
          ],
        ),
      const SizedBox(height: 8),
      if (!loading && data.sessions.isEmpty)
        Text('No Survey drives yet. Start a Survey on the Live tab.',
            style: PanelText.body(context))
      else
        Row(
          children: [
            Expanded(
              child: Text(
                'Tap a node to see where it was heard.',
                style: PanelText.body(context, color: c.silkscreen)
                    .copyWith(fontSize: 13),
              ),
            ),
          ],
        ),
      const SizedBox(height: 10),
      TextField(
        key: const ValueKey('all-drives-search'),
        controller: search,
        onChanged: onQuery,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          isDense: true,
          prefixIcon: const Icon(Icons.search),
          hintText: 'Find a node (name or !id)',
          border: const OutlineInputBorder(),
          suffixIcon: query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    search.clear();
                    onQuery('');
                  },
                ),
        ),
      ),
      const SizedBox(height: 10),
      PanelRowFrame(
        key: const ValueKey('all-drives-all-nodes'),
        highlight: selected == null,
        onTap: onClear,
        child: Row(children: [
          Icon(Icons.select_all, color: c.legend),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ALL NODES', style: PanelText.legend(context, size: 15)),
                Text(
                  '${data.nodes.length} nodes · ${data.packets} packets heard',
                  style: PanelText.body(context, color: c.silkscreen)
                      .copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      if (query.isNotEmpty && shown.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child:
              Text('No node matches "$query".', style: PanelText.body(context)),
        ),
    ];
    return ListView.builder(
      key: const ValueKey('all-drives-list'),
      controller: controller,
      padding:
          clearOfSystemBar(context, const EdgeInsets.fromLTRB(12, 4, 12, 24)),
      itemCount: head.length + shown.length,
      itemBuilder: (context, i) {
        if (i < head.length) return head[i];
        final n = shown[i - head.length];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _NodeRow(
            node: n,
            name: label(n.nodeNum),
            known: nodes[n.nodeNum],
            showMesh: twoMeshes,
            selected: selected == n.key,
            onTap: () => onSelect(n.key),
            onCard: nodes[n.nodeNum] == null
                ? null
                : () => onCard(n, nodes[n.nodeNum]!),
          ),
        );
      },
    );
  }
}

/// One node: its mark in its best margin's colour (hollow when never
/// heard directly), its name, mesh and id, and a line of counts.
class _NodeRow extends StatelessWidget {
  const _NodeRow({
    required this.node,
    required this.name,
    required this.known,
    required this.showMesh,
    required this.selected,
    required this.onTap,
    required this.onCard,
  });

  final AllDrivesNode node;
  final String name;
  final Node? known;
  final bool showMesh;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onCard;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final n = node;
    final m = n.bestMarginDb;
    String plural(int k, String w) => '$k $w${k == 1 ? '' : 's'}';
    final counts = [
      '${n.packets} heard',
      '${n.direct} direct',
      if (m != null) 'best ${m >= 0 ? '+' : ''}${m.toStringAsFixed(1)} dB',
      if (n.relayed > 0) 'relayed ${n.relayed}',
      plural(n.drives, 'drive'),
    ];
    final id = hexNodeId(n.nodeNum);
    return PanelRowFrame(
      key: ValueKey('all-drives-node-${n.mesh}-${n.nodeNum}'),
      highlight: selected,
      padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
      onTap: onTap,
      child: Row(
        children: [
          Semantics(
            label: m == null
                ? 'Never heard directly'
                : 'Best link ${MarginBand.of(m).label}',
            child: MeshMarkIcon.of(n.mesh,
                size: 16,
                colour: m == null
                    ? SignalColorMapper.noData
                    : SignalColorMapper.fromMargin(m),
                filled: n.direct > 0,
                borderWidth: n.direct > 0 ? 1 : 2),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PanelText.legend(context, size: 15)),
                Text(
                  [
                    if (showMesh) meshName(n.mesh).toUpperCase(),
                    if (name != id) id,
                  ].join(' · '),
                  style: PanelText.silkscreen(context),
                ),
                const SizedBox(height: 2),
                Text(counts.join(' · '),
                    style: PanelText.body(context, color: c.display)
                        .copyWith(fontSize: 13)),
              ],
            ),
          ),
          if (onCard != null)
            IconButton(
              key: ValueKey('all-drives-card-${n.nodeNum}'),
              tooltip: 'Node card',
              icon: Icon(Icons.info_outline, color: c.legend),
              onPressed: onCard,
            )
          else
            const SizedBox(width: 12),
        ],
      ),
    );
  }
}

/// Open the all-drives view.
void openAllDrives(BuildContext context) => Navigator.push(
    context, MaterialPageRoute<void>(builder: (_) => const AllDrivesScreen()));
