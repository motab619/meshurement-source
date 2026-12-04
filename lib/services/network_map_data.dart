// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../data/database/app_database.dart';
import '../utils/link_margin.dart';
import 'network/network_meshes.dart';
import 'network_cells.dart';
import 'network_paint.dart';

/// Everything a network map draws (map detail and the Live map during a
/// network session): the current drive's cells over the earlier drives'
/// cells, every drive's track, and the cells of all drives for the tap
/// popover.
class NetworkMapData {
  /// The map's sessions, oldest first.
  final List<Session> sessions;

  /// The drive drawn on top: the one recording into the map, else the
  /// newest. Null when the map has no sessions.
  final int? currentSessionId;

  /// The current drive and the drives recorded with it (a two-node
  /// Survey: the other mesh's drive over the same time), drawn bright.
  final Set<int> currentSessionIds;

  /// Cells of the current drive(s) (drawn bright).
  final List<NetworkCell> currentCells;

  /// Cells of the earlier drives (the base layer, drawn faint).
  final List<NetworkCell> earlierCells;

  /// Cells of every drive together (the popover reads these).
  final List<NetworkCell> allCells;

  /// Each session's track: its positioned rows in time order, as
  /// (lat, lon).
  final Map<int, List<(double, double)>> tracks;

  /// Distinct nodes whose link painted somewhere: per session, and in all.
  final Map<int, int> nodesHeardBySession;
  final int nodesHeard;

  /// Receptions stored that don't paint (relay unknown or ambiguous).
  final int notPainted;

  /// Session → the session whose track stands for its route: a two-node
  /// Survey's two drives share the phone's track, drawn once (from the
  /// main node's). Missing = its own.
  final Map<int, int> routeOf;

  /// Every reception the cells were made from, with what it paints for
  /// (the all-drives view's node list and selection read these).
  final List<NetworkReception> receptions;

  /// The grid the cells sit on (null without receptions): a layer built
  /// later from [receptions] uses it so its squares sit on these.
  final NetworkGrid? grid;

  const NetworkMapData({
    required this.sessions,
    required this.currentSessionId,
    this.currentSessionIds = const {},
    required this.currentCells,
    required this.earlierCells,
    required this.allCells,
    required this.tracks,
    required this.nodesHeardBySession,
    required this.nodesHeard,
    required this.notPainted,
    this.routeOf = const {},
    this.receptions = const [],
    this.grid,
  });

  /// The meshes of the map's sessions, Meshtastic first.
  List<String> get meshes =>
      orderedMeshes([for (final s in sessions) s.protocol]);

  /// Cells of more than one mesh can be on the map.
  bool get twoMeshes => meshes.length > 1;

  /// [sessionId]'s track is drawn (it is its own route).
  bool drawsTrack(int sessionId) =>
      (routeOf[sessionId] ?? sessionId) == sessionId;

  static const empty = NetworkMapData(
    sessions: [],
    currentSessionId: null,
    currentCells: [],
    earlierCells: [],
    allCells: [],
    tracks: {},
    nodesHeardBySession: {},
    nodesHeard: 0,
    notPainted: 0,
  );

  bool get isEmpty => allCells.isEmpty && tracks.values.every((t) => t.isEmpty);
}

/// Build [NetworkMapData] from a network map's rows ([events], relayed ones
/// included) and its [sessions]. [activeSessionId] is the session recording
/// now, when it is on this map. [own] are our own nodes (never painted).
NetworkMapData buildNetworkMapData(
  List<PacketEvent> events,
  List<Session> sessions, {
  int? activeSessionId,
  Set<int> own = const {},
  List<TrackPoint> trackPoints = const [],
}) {
  final ordered = [...sessions]
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  final ids = {for (final s in ordered) s.id};
  final current = activeSessionId != null && ids.contains(activeSessionId)
      ? activeSessionId
      : (ordered.isEmpty ? null : ordered.last.id);
  final scales = {
    for (final s in ordered) s.id: MarginScale.forPresetId(s.loraPreset),
  };
  // Each mesh's relays are matched on that mesh only; cells are per mesh.
  final routeOf = routeOwners(
      networkRouteGroups<Session>(ordered,
          id: (s) => s.id,
          protocol: (s) => s.protocol,
          start: (s) => s.startedAt,
          end: (s) => s.isActive ? null : s.endedAt),
      (s) => s.id);
  final currentIds = current == null
      ? const <int>{}
      : {
          for (final s in ordered)
            if (routeOf[s.id] == routeOf[current]) s.id
        };
  final receptions = classifyReceptions(events,
      scales: scales,
      own: own,
      meshOf: {for (final s in ordered) s.id: s.protocol});
  final painted = [
    for (final r in receptions)
      if (r.paints) r
  ];
  // One grid for every layer, so a cell of the current drive sits exactly
  // over the same cell of an earlier one.
  final grid = painted.isNotEmpty
      ? NetworkGrid(refLat: painted.first.lat)
      : receptions.isEmpty
          ? null
          : NetworkGrid(refLat: receptions.first.lat);

  List<NetworkCell> cellsOf(bool Function(NetworkReception) keep) =>
      grid == null
          ? const []
          : aggregateNetworkCells(receptions.where(keep), grid: grid);

  // Tracks: the recorded GPS track (schema v15) where a session has one,
  // else the positions of what it heard.
  final tracks = <int, List<(double, double)>>{};
  final sortedPoints = [...trackPoints]
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  for (final p in sortedPoints) {
    (tracks[p.sessionId] ??= []).add((p.lat, p.lon));
  }
  final withTrack = tracks.keys.toSet();
  final sortedEvents = [...events]
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  for (final e in sortedEvents) {
    if (e.rxLat == null || e.rxLon == null) continue;
    if (withTrack.contains(e.sessionId)) continue;
    (tracks[e.sessionId] ??= []).add((e.rxLat!, e.rxLon!));
  }

  final bySession = <int, Set<int>>{};
  for (final r in painted) {
    (bySession[r.sessionId] ??= {}).add(r.paintsFor!);
  }

  return NetworkMapData(
    sessions: ordered,
    currentSessionId: current,
    currentSessionIds: currentIds,
    currentCells: cellsOf((r) => currentIds.contains(r.sessionId)),
    earlierCells: cellsOf((r) => !currentIds.contains(r.sessionId)),
    allCells: cellsOf((_) => true),
    tracks: tracks,
    nodesHeardBySession: {
      for (final e in bySession.entries) e.key: e.value.length,
    },
    nodesHeard: paintedNodeCount(painted),
    notPainted: receptions.length - painted.length,
    routeOf: routeOf,
    receptions: receptions,
    grid: grid,
  );
}
