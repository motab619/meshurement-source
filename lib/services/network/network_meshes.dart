// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'network_types.dart';

/// Two meshes on one map (live view 1.1, package D: "one map, two
/// meshes"). A two-node Survey records two sessions on the same map at the
/// same time, one per mesh, from the same phone GPS. Everything per mesh
/// stays per mesh (the paint rule matches relays on their own mesh,
/// [NetworkPaintable]); what is per *route* (the covered route, stops,
/// time) is counted once per group of drives recorded together, on the
/// group's route drive (the one that started first: the main node's).

/// Protocol names as `sessions.protocol` stores them.
const meshMeshtastic = 'meshtastic';
const meshMeshCore = 'meshcore';

/// The shape a mesh is drawn with on a map: round = Meshtastic (and a
/// mesh not named), diamond = MeshCore.
enum MeshMark {
  round,
  diamond;

  static MeshMark of(String? protocol) =>
      protocol == meshMeshCore ? diamond : round;
}

/// "Meshtastic" / "MeshCore" (a factual tag, never branding).
String meshName(String? protocol) =>
    protocol == meshMeshCore ? 'MeshCore' : 'Meshtastic';

/// The byte a relayed packet carries when [node] of [mesh] passed it on.
/// Meshtastic's `relay_node` is the last byte of the node number. A
/// MeshCore path entry is the first byte of the repeater's public key, and
/// a MeshCore node number is the key's first four bytes, so it is the
/// number's top byte. A mesh not named ('') is read as Meshtastic.
int relayByteOfNode(int node, String? mesh) =>
    mesh == meshMeshCore ? (node >> 24) & 0xff : node & 0xff;

/// The meshes in [protocols], Meshtastic first, '' (not named) folded into
/// Meshtastic.
List<String> orderedMeshes(Iterable<String?> protocols) {
  final set = {
    for (final p in protocols) (p == null || p.isEmpty) ? meshMeshtastic : p
  };
  return set.toList()
    ..sort((a, b) {
      if (a == b) return 0;
      if (a == meshMeshtastic) return -1;
      if (b == meshMeshtastic) return 1;
      return a.compareTo(b);
    });
}

/// Groups items recorded together: an item joins a group when it overlaps
/// a member in time and no member is on its mesh (a two-node Survey: one
/// session per mesh). Items with the same mesh never group (two drives of
/// one node are two drives). Oldest start first; the first of each group
/// is its route item. [end] null = still recording.
List<List<T>> networkRouteGroups<T>(
  Iterable<T> items, {
  required int Function(T) id,
  required String Function(T) protocol,
  required DateTime Function(T) start,
  required DateTime? Function(T) end,
}) {
  final sorted = [...items]..sort((a, b) {
      final c = start(a).compareTo(start(b));
      return c != 0 ? c : id(a).compareTo(id(b));
    });
  bool overlaps(T a, T b) {
    final ea = end(a), eb = end(b);
    return (eb == null || start(a).isBefore(eb)) &&
        (ea == null || start(b).isBefore(ea));
  }

  final groups = <List<T>>[];
  for (final x in sorted) {
    final p = protocol(x);
    List<T>? into;
    for (final g in groups) {
      if (g.any((m) => protocol(m) == p)) continue;
      if (g.any((m) => overlaps(m, x))) {
        into = g;
        break;
      }
    }
    if (into != null) {
      into.add(x);
    } else {
      groups.add([x]);
    }
  }
  return groups;
}

/// [networkRouteGroups] of drives.
List<List<NetworkDrive>> driveRouteGroups(Iterable<NetworkDrive> drives) =>
    networkRouteGroups<NetworkDrive>(drives,
        id: (d) => d.sessionId,
        protocol: (d) => d.protocol,
        start: (d) => d.start,
        end: (d) => d.end);

/// Session id → the session whose route stands for it (itself for a route
/// drive), from [groups].
Map<int, int> routeOwners<T>(List<List<T>> groups, int Function(T) id) => {
      for (final g in groups)
        for (final m in g) id(m): id(g.first),
    };

/// A group of drives recorded together as one drive for the route: the
/// route drive's track, stops and time, every member's receptions (each
/// keeps its mesh), and the phone ↔ node link counted as down only while
/// every member was down or not recording.
NetworkDrive mergedRouteDrive(List<NetworkDrive> group) {
  final route = group.first;
  if (group.length == 1) return route;
  var down = [...route.linkDown];
  for (final other in group.skip(1)) {
    down = subtractSpans(down, upSpans(other));
  }
  return NetworkDrive(
    sessionId: route.sessionId,
    protocol: route.protocol,
    start: route.start,
    end: route.end,
    track: route.track,
    receptions: [for (final d in group) ...d.receptions],
    linkDown: down,
  );
}

/// When [d] was recording with its link up.
List<TimeSpan> upSpans(NetworkDrive d) =>
    subtractSpans([TimeSpan(d.start, d.effectiveEnd)], d.linkDown);

/// [spans] minus every span of [minus].
List<TimeSpan> subtractSpans(List<TimeSpan> spans, List<TimeSpan> minus) {
  var out = [...spans];
  for (final m in minus) {
    final next = <TimeSpan>[];
    for (final s in out) {
      if (!m.start.isBefore(s.end) || !s.start.isBefore(m.end)) {
        next.add(s); // no overlap
        continue;
      }
      if (s.start.isBefore(m.start)) next.add(TimeSpan(s.start, m.start));
      if (m.end.isBefore(s.end)) next.add(TimeSpan(m.end, s.end));
    }
    out = next;
  }
  return out;
}
