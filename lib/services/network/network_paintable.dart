// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'network_meshes.dart';
import 'network_types.dart';

/// What paints in Network Mode (`docs/design/network-mode.md` D2).
///
/// - A packet heard with 0 hops paints for its sender.
/// - A relayed packet (hops > 0) paints for its **relay** when `relay_node`
///   (the last byte of the relay's node number) matches exactly one node
///   heard directly (0 hops) in the map; its SNR is the relay's, never the
///   originator's.
/// - Anything else is stored but doesn't paint: no relay byte (firmware
///   before 2.6), no direct node with that byte, or more than one.
/// - Stricter, so a relayed packet's signal can never land on the wrong
///   node: a relay byte that is also the originator's last byte, or the
///   last byte of one of our own nodes ([NetworkPaintable.exclude]), is
///   ambiguous and doesn't paint. Our own nodes never paint, as sender or
///   as relay.
///
/// This is the one implementation of D2: `lib/services/network_paint.dart`
/// (map cells, exports) calls it over `PacketEvent` rows.

/// Two meshes (a two-node Survey) are resolved apart: a relay byte is only
/// matched against the nodes heard directly on the reception's own mesh
/// ([NetReception.mesh]), never the other mesh's.

/// The direct set of a map: every node heard with 0 hops in [receptions]
/// (all the map's drives), minus [exclude] (our own node). All meshes
/// together; [directlyHeardByMesh] keeps them apart.
Set<int> directlyHeardNodes(Iterable<NetReception> receptions,
    {Set<int> exclude = const {}}) {
  return {
    for (final r in receptions)
      if (r.direct && !exclude.contains(r.fromNodeNum)) r.fromNodeNum,
  };
}

/// [directlyHeardNodes] per mesh ([NetReception.mesh]).
Map<String, Set<int>> directlyHeardByMesh(Iterable<NetReception> receptions,
    {Set<int> exclude = const {}}) {
  final out = <String, Set<int>>{};
  for (final r in receptions) {
    if (r.direct && !exclude.contains(r.fromNodeNum)) {
      (out[r.mesh] ??= {}).add(r.fromNodeNum);
    }
  }
  return out;
}

/// Resolves receptions to the node they paint for, against a fixed direct
/// set per mesh (the whole map's, for maps, density and summaries).
class NetworkPaintable {
  /// Mesh → relay byte ([relayByteOfNode]) → the direct nodes with it.
  final Map<String, Map<int, List<int>>> _byLastByte = {};
  final Map<String, Set<int>> _direct = {};

  /// Nodes that never paint (our own): not as senders, not as relays.
  final Set<int> exclude;

  /// [directNodes] are the direct set of [mesh] ('' = one mesh, not
  /// named).
  NetworkPaintable(Iterable<int> directNodes,
      {this.exclude = const {}, String mesh = ''}) {
    for (final n in directNodes) {
      _add(n, mesh);
    }
  }

  /// One direct set per mesh.
  NetworkPaintable.byMesh(Map<String, Iterable<int>> direct,
      {this.exclude = const {}}) {
    for (final MapEntry(key: mesh, value: nodes) in direct.entries) {
      for (final n in nodes) {
        _add(n, mesh);
      }
    }
  }

  /// The direct sets built from [receptions] (see [directlyHeardByMesh]).
  factory NetworkPaintable.fromReceptions(Iterable<NetReception> receptions,
          {Set<int> exclude = const {}}) =>
      NetworkPaintable.byMesh(directlyHeardByMesh(receptions, exclude: exclude),
          exclude: exclude);

  bool _add(int node, String mesh) {
    if (exclude.contains(node)) return false;
    if (!(_direct[mesh] ??= {}).add(node)) return false;
    ((_byLastByte[mesh] ??= {})[relayByteOfNode(node, mesh)] ??= []).add(node);
    return true;
  }

  /// Every node heard directly, all meshes together.
  Set<int> get directNodes =>
      Set.unmodifiable({for (final s in _direct.values) ...s});

  /// The meshes with a direct node.
  Iterable<String> get meshes => _direct.keys;

  /// The nodes heard directly on [mesh].
  Set<int> directNodesOf(String mesh) =>
      Set.unmodifiable(_direct[mesh] ?? const <int>{});

  /// The direct node of [mesh] whose relay byte ([relayByteOfNode]: the
  /// number's last byte on Meshtastic, its first on MeshCore) is
  /// [relayByte], or null when
  /// none or more than one match. With [originNum] (the relayed packet's
  /// sender), a byte the originator ends in is ambiguous too, so the signal
  /// can't be put on the originator; so is a byte one of our own nodes ends
  /// in.
  int? relayFor(int relayByte, {int? originNum, String mesh = ''}) {
    final b = relayByte & 0xff;
    if (originNum != null && relayByteOfNode(originNum, mesh) == b) {
      return null;
    }
    if (exclude.any((n) => relayByteOfNode(n, mesh) == b)) return null;
    final m = _byLastByte[mesh]?[b];
    return (m != null && m.length == 1) ? m.single : null;
  }

  /// The node [r] paints for, or null when it doesn't paint.
  int? paintsFor(NetReception r) {
    if (exclude.contains(r.fromNodeNum)) return null;
    if (r.direct) return r.fromNodeNum;
    final relay = r.relayNode;
    return relay == null
        ? null
        : relayFor(relay, originNum: r.fromNodeNum, mesh: r.mesh);
  }
}

/// [NetworkPaintable] fed one reception at a time (live: the silence timer
/// of the auto-traceroute). A relayed packet heard before its relay was
/// heard directly doesn't paint yet; the map, built later from the whole
/// drive, may paint it.
class LiveNetworkPaintable extends NetworkPaintable {
  /// [seedDirect]: nodes heard directly on the map's earlier drives (of
  /// [mesh]).
  LiveNetworkPaintable(
      {Iterable<int> seedDirect = const [],
      super.exclude = const {},
      super.mesh = ''})
      : super(seedDirect);

  /// Learn from [r] (a direct sender joins its mesh's set) and return the
  /// node it paints for, or null.
  int? add(NetReception r) {
    if (r.direct) _add(r.fromNodeNum, r.mesh);
    return paintsFor(r);
  }
}

/// A reception with the node it paints for.
class PaintedReception {
  final NetReception reception;
  final int node;

  const PaintedReception(this.reception, this.node);

  /// The mesh the node is on.
  String get mesh => reception.mesh;

  /// The node was heard itself (0 hops), not as a relay.
  bool get direct => reception.direct;
}

/// The paintable subset of [receptions], each with its node.
List<PaintedReception> paintedReceptions(
    Iterable<NetReception> receptions, NetworkPaintable paintable) {
  final out = <PaintedReception>[];
  for (final r in receptions) {
    final n = paintable.paintsFor(r);
    if (n != null) out.add(PaintedReception(r, n));
  }
  return out;
}
