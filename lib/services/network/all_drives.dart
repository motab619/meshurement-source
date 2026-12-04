// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:isolate';

import '../../data/database/app_database.dart';
import '../network_cells.dart';
import '../network_map_data.dart';
import '../network_paint.dart';
import 'network_drive_loader.dart';
import 'network_types.dart';

/// "All drives": every Survey drive of every Survey map on one map, with
/// a list of the nodes heard and where each one was heard. Read-only.
///
/// The paint rule (D2) is the one of a map, over a bigger set: a relay
/// byte resolves against the nodes heard directly anywhere on any drive of
/// its own mesh ([buildNetworkMapData] → `NetworkPaintable`). The two
/// meshes stay apart: a node is (mesh, number), never matched across.

/// A node of the all-drives list: one mesh's node.
typedef MeshNodeKey = ({String mesh, int node});

/// One node heard on the Survey drives.
class AllDrivesNode {
  /// `sessions.protocol` of the drives that heard it.
  final String mesh;
  final int nodeNum;

  /// Packets heard from it (it was the sender), relayed ones included.
  final int packets;

  /// Of those, heard straight from it (0 hops).
  final int direct;

  /// Best link margin (dB) of its own direct packets; null when never
  /// heard directly with a signal.
  final double? bestMarginDb;

  /// Packets of other nodes it relayed to us: the relay byte named it and
  /// only it ([NetworkReception.paintsFor]).
  final int relayed;

  /// Drives (sessions) that heard it, as a sender or as a relay.
  final Set<int> sessionIds;

  final DateTime lastHeard;

  const AllDrivesNode({
    required this.mesh,
    required this.nodeNum,
    required this.packets,
    required this.direct,
    required this.bestMarginDb,
    required this.relayed,
    required this.sessionIds,
    required this.lastHeard,
  });

  MeshNodeKey get key => (mesh: mesh, node: nodeNum);

  int get drives => sessionIds.length;
}

/// Where one node was heard: its own packets heard directly (filled
/// marks), its own packets through a relay (hollow, the relay's signal),
/// and other nodes' packets it relayed to us (a dotted hollow mark).
class AllDrivesSelection {
  final MeshNodeKey node;
  final List<NetworkCell> direct;
  final List<NetworkCell> viaRelay;
  final List<NetworkCell> relayedBy;

  /// Every reading position, for fitting the map.
  final List<(double, double)> points;

  const AllDrivesSelection({
    required this.node,
    required this.direct,
    required this.viaRelay,
    required this.relayedBy,
    required this.points,
  });

  bool get isEmpty => points.isEmpty;
}

/// Every Survey drive together.
class AllDrivesData {
  /// Cells, tracks and receptions of every drive, as one network map.
  final NetworkMapData map;

  /// The nodes heard, most packets first.
  final List<AllDrivesNode> nodes;

  /// Session → its coverage map (`sessions.coverage_map_id`).
  final Map<int, int> mapOf;

  /// The drives as [NetworkDrive]s (a node card's paths and hops).
  final List<NetworkDrive> drives;

  const AllDrivesData(
      {required this.map,
      required this.nodes,
      this.mapOf = const {},
      this.drives = const []});

  static const empty = AllDrivesData(map: NetworkMapData.empty, nodes: []);

  List<Session> get sessions => map.sessions;

  /// Maps the drives are on.
  int get mapCount => {...mapOf.values}.length;

  /// Packets heard (receptions, relayed ones included).
  int get packets => map.receptions.length;

  /// The meshes of the drives, Meshtastic first.
  List<String> get meshes => map.meshes;

  bool get isEmpty => map.isEmpty;

  /// The node of [key], or null.
  AllDrivesNode? node(MeshNodeKey key) {
    for (final n in nodes) {
      if (n.mesh == key.mesh && n.nodeNum == key.node) return n;
    }
    return null;
  }

  /// [nodes] whose label ([label]) or `!xxxxxxxx` contains [query]
  /// (case-insensitive); all of them for an empty query.
  List<AllDrivesNode> search(String query, String Function(int node) label) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return nodes;
    return [
      for (final n in nodes)
        if (label(n.nodeNum).toLowerCase().contains(q) ||
            hexNodeId(n.nodeNum).contains(q))
          n
    ];
  }

  /// Where [key] was heard ([AllDrivesSelection]), on [map]'s grid.
  AllDrivesSelection select(MeshNodeKey key) {
    final own = <NetworkReception>[], viaRelay = <NetworkReception>[];
    final relayedBy = <NetworkReception>[];
    for (final r in map.receptions) {
      if (r.mesh != key.mesh) continue;
      if (r.originNum == key.node) {
        if (r.hops == 0) {
          own.add(r);
        } else {
          // Hollow whatever its relay: the signal is the relay's, never
          // this node's.
          viaRelay.add(_unpainted(r));
        }
      } else if (r.paintsFor == key.node && r.hops > 0) {
        relayedBy.add(r);
      }
    }
    final grid = map.grid;
    List<NetworkCell> cells(List<NetworkReception> rs) =>
        rs.isEmpty ? const [] : aggregateNetworkCells(rs, grid: grid);
    return AllDrivesSelection(
      node: key,
      direct: cells(own),
      viaRelay: cells(viaRelay),
      relayedBy: cells(relayedBy),
      points: [
        for (final r in [...own, ...viaRelay, ...relayedBy]) (r.lat, r.lon)
      ],
    );
  }
}

/// [r] as a reception that paints for no one (a hollow mark in the
/// colour of the signal that reached us).
NetworkReception _unpainted(NetworkReception r) => NetworkReception(
      eventId: r.eventId,
      sessionId: r.sessionId,
      at: r.at,
      lat: r.lat,
      lon: r.lon,
      originNum: r.originNum,
      hops: r.hops,
      relayByte: r.relayByte,
      mesh: r.mesh,
      snr: r.snr,
      rssi: r.rssi,
      heardMarginDb: r.heardMarginDb,
    );

/// `!1a2b3c4d`.
String hexNodeId(int n) =>
    '!${(n & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0')}';

/// The node list of [receptions] (see [AllDrivesNode]), most packets
/// first, then most relayed, then most recently heard.
List<AllDrivesNode> allDrivesNodes(Iterable<NetworkReception> receptions) {
  final acc = <MeshNodeKey, _NodeAcc>{};
  _NodeAcc of(String mesh, int n) => acc[(mesh: mesh, node: n)] ??= _NodeAcc();
  for (final r in receptions) {
    final a = of(r.mesh, r.originNum)
      ..packets += 1
      ..seen(r);
    if (r.hops == 0) {
      a.direct += 1;
      final m = r.marginDb;
      if (m != null && (a.best == null || m > a.best!)) a.best = m;
    } else if (r.paintsFor != null) {
      of(r.mesh, r.paintsFor!)
        ..relayed += 1
        ..seen(r);
    }
  }
  final out = [
    for (final MapEntry(key: k, value: a) in acc.entries)
      AllDrivesNode(
        mesh: k.mesh,
        nodeNum: k.node,
        packets: a.packets,
        direct: a.direct,
        bestMarginDb: a.best,
        relayed: a.relayed,
        sessionIds: a.sessions,
        lastHeard: a.last!,
      ),
  ];
  out.sort((a, b) {
    if (a.packets != b.packets) return b.packets.compareTo(a.packets);
    if (a.relayed != b.relayed) return b.relayed.compareTo(a.relayed);
    return b.lastHeard.compareTo(a.lastHeard);
  });
  return out;
}

class _NodeAcc {
  int packets = 0, direct = 0, relayed = 0;
  double? best;
  DateTime? last;
  final Set<int> sessions = {};

  void seen(NetworkReception r) {
    sessions.add(r.sessionId);
    if (last == null || r.at.isAfter(last!)) last = r.at;
  }
}

/// [AllDrivesData] from every Survey drive's rows: [sessions] (Network
/// Mode sessions of any map), their [events] (relayed ones included) and
/// [trackPoints]. [own] are our own nodes (never painted, never listed).
AllDrivesData buildAllDrivesData(
  List<PacketEvent> events,
  List<Session> sessions, {
  Set<int> own = const {},
  List<TrackPoint> trackPoints = const [],
}) {
  final ids = {for (final s in sessions) s.id};
  final mine = [
    for (final e in events)
      if (ids.contains(e.sessionId)) e
  ];
  final track = [
    for (final p in trackPoints)
      if (ids.contains(p.sessionId)) p
  ];
  final map = buildNetworkMapData(mine, sessions, own: own, trackPoints: track);
  return AllDrivesData(
    map: map,
    nodes: allDrivesNodes(map.receptions),
    mapOf: {for (final s in sessions) s.id: s.coverageMapId},
    drives: networkDrivesFrom(
        sessions: sessions, events: mine, trackPoints: track, own: own),
  );
}

/// [buildAllDrivesData] off the UI isolate when the drives are big (the
/// same threshold as a map's analysis, [networkAnalysisIsolateAbove]).
Future<AllDrivesData> buildAllDrivesDataAsync(
  List<PacketEvent> events,
  List<Session> sessions, {
  Set<int> own = const {},
  List<TrackPoint> trackPoints = const [],
  bool? offThread,
}) {
  AllDrivesData run() =>
      buildAllDrivesData(events, sessions, own: own, trackPoints: trackPoints);
  if (offThread ??
      events.length + trackPoints.length > networkAnalysisIsolateAbove) {
    return Isolate.run(run);
  }
  return Future.value(run());
}
