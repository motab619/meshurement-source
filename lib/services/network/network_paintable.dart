// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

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

/// The direct set of a map: every node heard with 0 hops in [receptions]
/// (all the map's drives), minus [exclude] (our own node).
Set<int> directlyHeardNodes(Iterable<NetReception> receptions,
    {Set<int> exclude = const {}}) {
  return {
    for (final r in receptions)
      if (r.direct && !exclude.contains(r.fromNodeNum)) r.fromNodeNum,
  };
}

/// Resolves receptions to the node they paint for, against a fixed direct
/// set (the whole map's, for maps, density and summaries).
class NetworkPaintable {
  /// Last byte → the direct nodes ending in it.
  final Map<int, List<int>> _byLastByte = {};
  final Set<int> _direct = {};

  /// Nodes that never paint (our own): not as senders, not as relays.
  final Set<int> exclude;

  NetworkPaintable(Iterable<int> directNodes, {this.exclude = const {}}) {
    for (final n in directNodes) {
      _add(n);
    }
  }

  /// The direct set built from [receptions] (see [directlyHeardNodes]).
  factory NetworkPaintable.fromReceptions(Iterable<NetReception> receptions,
          {Set<int> exclude = const {}}) =>
      NetworkPaintable(directlyHeardNodes(receptions, exclude: exclude),
          exclude: exclude);

  bool _add(int node) {
    if (exclude.contains(node)) return false;
    if (!_direct.add(node)) return false;
    (_byLastByte[node & 0xff] ??= []).add(node);
    return true;
  }

  Set<int> get directNodes => Set.unmodifiable(_direct);

  /// The direct node whose last byte is [relayByte], or null when none or
  /// more than one match. With [originNum] (the relayed packet's sender),
  /// a byte the originator ends in is ambiguous too, so the signal can't be
  /// put on the originator; so is a byte one of our own nodes ends in.
  int? relayFor(int relayByte, {int? originNum}) {
    final b = relayByte & 0xff;
    if (originNum != null && (originNum & 0xff) == b) return null;
    if (exclude.any((n) => (n & 0xff) == b)) return null;
    final m = _byLastByte[b];
    return (m != null && m.length == 1) ? m.single : null;
  }

  /// The node [r] paints for, or null when it doesn't paint.
  int? paintsFor(NetReception r) {
    if (exclude.contains(r.fromNodeNum)) return null;
    if (r.direct) return r.fromNodeNum;
    final relay = r.relayNode;
    return relay == null ? null : relayFor(relay, originNum: r.fromNodeNum);
  }
}

/// [NetworkPaintable] fed one reception at a time (live: the silence timer
/// of the auto-traceroute). A relayed packet heard before its relay was
/// heard directly doesn't paint yet; the map, built later from the whole
/// drive, may paint it.
class LiveNetworkPaintable extends NetworkPaintable {
  /// [seedDirect]: nodes heard directly on the map's earlier drives.
  LiveNetworkPaintable(
      {Iterable<int> seedDirect = const [], super.exclude = const {}})
      : super(seedDirect);

  /// Learn from [r] (a direct sender joins the set) and return the node it
  /// paints for, or null.
  int? add(NetReception r) {
    if (r.direct) _add(r.fromNodeNum);
    return paintsFor(r);
  }
}

/// A reception with the node it paints for.
class PaintedReception {
  final NetReception reception;
  final int node;

  const PaintedReception(this.reception, this.node);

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
