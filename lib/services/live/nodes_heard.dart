// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../providers.dart';
import '../network/network_meshes.dart' show relayByteOfNode;
import '../network/network_types.dart';
import '../radio_roles.dart';
import 'live_queries.dart';
import 'second_node_status.dart';

// The one "nodes heard" count (Andy, 2026-11-27; live view Step 0).
//
// - Every node a packet was RECEIVED FROM counts, heard directly (0 hops)
//   or through a relay. `direct` = those heard with 0 hops at least once.
// - A relay known only by the last byte of its number (`relay_node`) that
//   never sent us a packet itself is not a node we can name: it is not
//   counted, it goes in `relayOnly` (one per distinct byte per mesh).
//   A byte that one of the counted senders (or one of our own nodes) ends
//   in is taken to be that node and is not in `relayOnly`.
// - Our own nodes (the connected node(s), Node Setup's mobile) never count.
// - Rows counted: received over the air (not MQTT), a signal at the phone
//   (not `SourceKind.notSamples`: misses, log-only, trace routes, late
//   replies), with a sender number; the same rows as `NetReception`.
// - Two meshes (a two-node Survey, or a map recorded with two nodes) are
//   counted apart and added up: a Meshtastic node number and a MeshCore
//   key prefix are different identities even when the numbers happen to
//   be equal, so nothing is ever merged across meshes. `byMesh` keeps the
//   per-mesh counts (keyed by `sessions.protocol`).

/// How many nodes were heard: "17 nodes (5 direct)".
class NodesHeard {
  /// Every node a packet was received from (direct or via a relay).
  final int total;

  /// Of [total], those heard directly (0 hops) at least once.
  final int direct;

  /// Relays seen only by a partial id (a relay byte) that never sent a
  /// packet themselves: not in [total].
  final int relayOnly;

  /// Per mesh (`sessions.protocol` value: "meshtastic" / "meshcore"); empty
  /// when the count was not split by mesh. The sum of its values is this.
  final Map<String, NodesHeard> byMesh;

  const NodesHeard({
    this.total = 0,
    this.direct = 0,
    this.relayOnly = 0,
    this.byMesh = const {},
  });

  static const none = NodesHeard();

  /// Heard only through a relay (never directly).
  int get viaRelay => total - direct;

  bool get isEmpty => total == 0;

  /// "17 nodes (5 direct)", "1 node (1 direct)", "3 nodes (0 direct)";
  /// "0 nodes" when none, which callers word as listening instead
  /// ("listening 10:04 · 2.1 mi"), never as an empty zero.
  String get label => total == 0
      ? '0 nodes'
      : '$total ${total == 1 ? 'node' : 'nodes'} ($direct direct)';

  /// Two counts added up (different meshes; never the same mesh twice).
  NodesHeard operator +(NodesHeard o) => NodesHeard(
        total: total + o.total,
        direct: direct + o.direct,
        relayOnly: relayOnly + o.relayOnly,
        byMesh: {...byMesh, ...o.byMesh},
      );

  /// One mesh's count from its senders ([senders]: node → heard directly
  /// at least once) and the relay bytes seen on relayed packets.
  /// [mesh] (`sessions.protocol`) says which byte of a node number a relay
  /// byte is ([relayByteOfNode]).
  factory NodesHeard.ofMesh(Map<int, bool> senders, Iterable<int> relayBytes,
      {Set<int> exclude = const {}, String mesh = ''}) {
    var total = 0, direct = 0;
    final known = <int>{for (final n in exclude) relayByteOfNode(n, mesh)};
    for (final e in senders.entries) {
      if (exclude.contains(e.key)) continue;
      total++;
      if (e.value) direct++;
      known.add(relayByteOfNode(e.key, mesh));
    }
    final unknown = {
      for (final b in relayBytes)
        if (!known.contains(b & 0xff)) b & 0xff
    };
    return NodesHeard(total: total, direct: direct, relayOnly: unknown.length);
  }

  /// One mesh's count from receptions (`NetReception`s of one mesh).
  factory NodesHeard.ofReceptions(Iterable<NetReception> receptions,
      {Set<int> exclude = const {}, String? mesh}) {
    final senders = <int, bool>{};
    final relays = <int>{};
    for (final r in receptions) {
      senders[r.fromNodeNum] = (senders[r.fromNodeNum] ?? false) || r.direct;
      if (!r.direct && r.relayNode != null) relays.add(r.relayNode!);
      mesh ??= r.mesh;
    }
    return NodesHeard.ofMesh(senders, relays,
        exclude: exclude, mesh: mesh ?? '');
  }

  /// The count of [rows] ([LiveQueries.watchHeardRows]), split by mesh and
  /// added up.
  factory NodesHeard.fromRows(Iterable<HeardRow> rows,
      {Set<int> exclude = const {}}) {
    final senders = <String, Map<int, bool>>{};
    final relays = <String, Set<int>>{};
    for (final r in rows) {
      if (r.node != null) {
        final m = senders.putIfAbsent(r.protocol, () => {});
        m[r.node!] = (m[r.node!] ?? false) || r.direct;
      } else if (r.relayByte != null) {
        relays.putIfAbsent(r.protocol, () => {}).add(r.relayByte!);
      }
    }
    final meshes = {...senders.keys, ...relays.keys}.toList()..sort();
    var sum = NodesHeard.none;
    final byMesh = <String, NodesHeard>{};
    for (final p in meshes) {
      final n = NodesHeard.ofMesh(senders[p] ?? const {}, relays[p] ?? const {},
          exclude: exclude, mesh: p);
      byMesh[p] = n;
      sum = sum + n;
    }
    return NodesHeard(
        total: sum.total,
        direct: sum.direct,
        relayOnly: sum.relayOnly,
        byMesh: byMesh);
  }

  @override
  bool operator ==(Object other) =>
      other is NodesHeard &&
      other.total == total &&
      other.direct == direct &&
      other.relayOnly == relayOnly;

  @override
  int get hashCode => Object.hash(total, direct, relayOnly);

  @override
  String toString() => 'NodesHeard($label, relayOnly $relayOnly)';
}

/// Our own nodes, which never count as heard: the connected node, the
/// second node of a two-node Survey and Node Setup's mobile.
final liveOwnNodeNumsProvider = Provider<Set<int>>((ref) {
  final mobile = ref.watch(radioRolesProvider).nodeOf(RadioRole.mobile);
  final main = ref.watch(meshRadioProvider).myNodeId;
  final second = ref.watch(secondNodeStatusProvider).radio?.myNodeId;
  return {
    if (mobile != null) mobile,
    if (main != null) main,
    if (second != null) second,
  };
});

/// The sessions recording now: the main node's and, in a two-node Survey,
/// the second node's. Empty while idle.
final recordingSessionsProvider = Provider<List<Session>>((ref) {
  final main = ref.watch(activeSessionProvider).valueOrNull;
  final second = ref.watch(secondNodeStatusProvider).session;
  return [
    if (main != null) main,
    if (second != null && second.id != main?.id) second,
  ];
});

/// Nodes heard by the recording now (both sessions of a two-node Survey,
/// each mesh counted apart and added up), live; null while idle.
final nodesHeardProvider = StreamProvider.autoDispose<NodesHeard?>((ref) {
  final ids = [for (final s in ref.watch(recordingSessionsProvider)) s.id];
  if (ids.isEmpty) return Stream.value(null);
  final own = ref.watch(liveOwnNodeNumsProvider);
  return ref
      .watch(databaseProvider)
      .watchHeardRows(sessionIds: ids)
      .map((rows) => NodesHeard.fromRows(rows, exclude: own));
});

/// Nodes heard in one session (a drive or a walk), live.
final sessionNodesHeardProvider =
    StreamProvider.autoDispose.family<NodesHeard, int>((ref, sessionId) {
  final own = ref.watch(liveOwnNodeNumsProvider);
  return ref.watch(databaseProvider).watchHeardRows(sessionIds: [
    sessionId
  ]).map((rows) => NodesHeard.fromRows(rows, exclude: own));
});

/// Nodes heard on every session of a map, live (each mesh counted apart).
final mapNodesHeardProvider =
    StreamProvider.autoDispose.family<NodesHeard, int>((ref, mapId) {
  final own = ref.watch(liveOwnNodeNumsProvider);
  return ref
      .watch(databaseProvider)
      .watchHeardRows(mapId: mapId)
      .map((rows) => NodesHeard.fromRows(rows, exclude: own));
});
