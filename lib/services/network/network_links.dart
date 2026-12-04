// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'network_paintable.dart';
import 'network_types.dart';

/// One trace route sent to a node during a network drive.
class LinkTrace {
  final int node;
  final DateTime time;

  /// The node answered.
  final bool answered;

  /// How well the node heard us (dB SNR), when it answered and said so.
  final double? outSnr;

  const LinkTrace({
    required this.node,
    required this.time,
    required this.answered,
    this.outSnr,
  });
}

/// A node heard directly on a network map: one of our links into the mesh.
class MeshLink {
  final int node;

  /// The mesh the link is on (`sessions.protocol`; '' when not said).
  final String mesh;

  /// Packets of its own heard directly, and the best SNR among them.
  final int directPackets;
  final double? bestSnr;

  /// Packets of other nodes it passed on to us, and whose they were.
  final int relayedPackets;
  final Set<int> brought;

  /// Trace routes sent to it and how many it answered.
  final int traces;
  final int tracesAnswered;

  /// How well it heard us on the newest answered trace (dB SNR).
  final double? hearsUsSnr;

  const MeshLink({
    required this.node,
    this.mesh = '',
    required this.directPackets,
    required this.bestSnr,
    required this.relayedPackets,
    required this.brought,
    required this.traces,
    required this.tracesAnswered,
    required this.hearsUsSnr,
  });

  /// A trace was answered: the link works in both directions.
  bool get twoWay => tracesAnswered > 0;
}

/// The links into the mesh of [drives]: every node heard directly, with
/// the nodes whose packets it relayed to us (the same rule as the map,
/// [paintable]) and what the [traces] to it said. Most useful first: the
/// one that brought the most nodes, then two-way links, then the
/// strongest.
List<MeshLink> meshLinks(
  Iterable<NetworkDrive> drives,
  NetworkPaintable paintable, {
  Iterable<LinkTrace> traces = const [],
}) {
  // Keyed by (mesh, node): two meshes' numbers are never merged.
  final direct = <(String, int), int>{};
  final best = <(String, int), double>{};
  final relayed = <(String, int), int>{};
  final brought = <(String, int), Set<int>>{};
  for (final d in drives) {
    for (final r in d.receptions) {
      final n = paintable.paintsFor(r);
      if (n == null) continue;
      final k = (r.mesh, n);
      if (r.direct) {
        direct[k] = (direct[k] ?? 0) + 1;
        final s = r.snr;
        if (s != null && (best[k] == null || s > best[k]!)) best[k] = s;
      } else {
        relayed[k] = (relayed[k] ?? 0) + 1;
        (brought[k] ??= {}).add(r.fromNodeNum);
      }
    }
  }
  // Trace routes are Meshtastic only and carry no mesh: they count for the
  // node number on whichever mesh has it.
  final sent = <int, int>{}, answered = <int, int>{};
  final hears = <int, LinkTrace>{};
  for (final t in traces) {
    sent[t.node] = (sent[t.node] ?? 0) + 1;
    if (!t.answered) continue;
    answered[t.node] = (answered[t.node] ?? 0) + 1;
    final old = hears[t.node];
    if (t.outSnr != null && (old == null || t.time.isAfter(old.time))) {
      hears[t.node] = t;
    }
  }
  final out = [
    for (final m in paintable.meshes)
      for (final n in paintable.directNodesOf(m))
        MeshLink(
          node: n,
          mesh: m,
          directPackets: direct[(m, n)] ?? 0,
          bestSnr: best[(m, n)],
          relayedPackets: relayed[(m, n)] ?? 0,
          brought: brought[(m, n)] ?? const {},
          traces: sent[n] ?? 0,
          tracesAnswered: answered[n] ?? 0,
          hearsUsSnr: hears[n]?.outSnr,
        ),
  ];
  out.sort((a, b) {
    final byBrought = b.brought.length.compareTo(a.brought.length);
    if (byBrought != 0) return byBrought;
    if (a.twoWay != b.twoWay) return a.twoWay ? -1 : 1;
    final bySnr = (b.bestSnr ?? -999).compareTo(a.bestSnr ?? -999);
    if (bySnr != 0) return bySnr;
    return a.node.compareTo(b.node);
  });
  return out;
}

/// A relay we heard passing packets on but never heard sending one of its
/// own, so it can't be named: only the last byte of its node number is
/// known ([relayByte]; null when the packet carried none).
class UnnamedRelay {
  final int? relayByte;

  /// The mesh it relayed on ('' when not said).
  final String mesh;
  final int packets;
  final Set<int> brought;
  final double? bestSnr;

  /// Where we were each time we heard it (receptions with a GPS fix).
  final List<RelayHeardAt> heardAt;

  const UnnamedRelay({
    required this.relayByte,
    this.mesh = '',
    required this.packets,
    required this.brought,
    required this.bestSnr,
    this.heardAt = const [],
  });

  /// Where it was strongest (RSSI, else SNR): the relay is probably
  /// nearer to this spot than to the others, no more than that.
  RelayHeardAt? get strongest {
    RelayHeardAt? best;
    for (final h in heardAt) {
      if (best == null || h._strength > best._strength) best = h;
    }
    return best;
  }

  /// A rough area the relay is probably in: around the strongest third of
  /// the places it was heard from (at least 3), with a margin, since a
  /// drive only samples one line and can't tell which side of the road it
  /// is on. Null when heard from fewer than 3 places.
  ({double lat, double lon, double radiusM})? get likelyArea {
    if (heardAt.length < 3) return null;
    final sorted = [...heardAt]
      ..sort((a, b) => b._strength.compareTo(a._strength));
    final top = sorted.take(math.max(3, (sorted.length / 3).ceil())).toList();
    final lat = top.fold(0.0, (s, h) => s + h.lat) / top.length;
    final lon = top.fold(0.0, (s, h) => s + h.lon) / top.length;
    final centre = RelayHeardAt(lat: lat, lon: lon);
    var far = 0.0;
    for (final h in top) {
      far = math.max(far, _metres(centre, h));
    }
    return (lat: lat, lon: lon, radiusM: far + 3000);
  }

  /// The longest distance (m) between two places it was heard from.
  double get spanM {
    var span = 0.0;
    for (var i = 0; i < heardAt.length; i++) {
      for (var j = i + 1; j < heardAt.length; j++) {
        final d = _metres(heardAt[i], heardAt[j]);
        if (d > span) span = d;
      }
    }
    return span;
  }
}

/// One place an [UnnamedRelay] was heard from, with its signal there.
class RelayHeardAt {
  final double lat, lon;
  final double? snr;
  final int? rssi;
  const RelayHeardAt(
      {required this.lat, required this.lon, this.snr, this.rssi});

  double get _strength => rssi?.toDouble() ?? ((snr ?? -30) - 130);
}

double _metres(RelayHeardAt a, RelayHeardAt b) {
  const r = 6371000.0, rad = math.pi / 180;
  final dLat = (b.lat - a.lat) * rad, dLon = (b.lon - a.lon) * rad;
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(a.lat * rad) *
          math.cos(b.lat * rad) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(h)));
}

/// The relays of [drives] that [paintable] couldn't name, the one that
/// brought the most nodes first. They are links into the mesh too: every
/// relayed packet was heard from one of them.
List<UnnamedRelay> unnamedRelays(
    Iterable<NetworkDrive> drives, NetworkPaintable paintable) {
  // Keyed by (mesh, byte): a byte on one mesh is not the other's relay.
  final packets = <(String, int), int>{};
  final brought = <(String, int), Set<int>>{};
  final best = <(String, int), double>{};
  final at = <(String, int), List<RelayHeardAt>>{};
  for (final d in drives) {
    for (final r in d.receptions) {
      if (r.direct || paintable.exclude.contains(r.fromNodeNum)) continue;
      if (paintable.paintsFor(r) != null) continue;
      final relay = r.relayNode;
      // Byte 0 = "not said" (older firmware).
      final k =
          (r.mesh, relay == null || relay & 0xff == 0 ? -1 : relay & 0xff);
      packets[k] = (packets[k] ?? 0) + 1;
      (brought[k] ??= {}).add(r.fromNodeNum);
      final s = r.snr;
      if (s != null && (best[k] == null || s > best[k]!)) best[k] = s;
      if (r.hasPosition) {
        (at[k] ??= []).add(
            RelayHeardAt(lat: r.lat!, lon: r.lon!, snr: r.snr, rssi: r.rssi));
      }
    }
  }
  final out = [
    for (final k in packets.keys)
      UnnamedRelay(
          relayByte: k.$2 < 0 ? null : k.$2,
          mesh: k.$1,
          packets: packets[k]!,
          brought: brought[k]!,
          bestSnr: best[k],
          heardAt: at[k] ?? const []),
  ];
  out.sort((a, b) {
    if ((a.relayByte == null) != (b.relayByte == null)) {
      return a.relayByte == null ? 1 : -1;
    }
    final byBrought = b.brought.length.compareTo(a.brought.length);
    return byBrought != 0 ? byBrought : b.packets.compareTo(a.packets);
  });
  return out;
}

/// One way a node's packets reached us: heard from the node itself
/// ([direct]) or passed on by a relay whose id ends in [relayByte] (null:
/// the packet didn't say).
class NodePath {
  final bool direct;
  final int? relayByte;
  final int packets;
  const NodePath(
      {required this.direct, required this.relayByte, required this.packets});
}

int? _relayByteOf(NetReception r) {
  final b = r.relayNode;
  return b == null || b & 0xff == 0 ? null : b & 0xff;
}

/// The ways [node]'s packets reached us in [drives], most packets first
/// (the direct one before the relays).
List<NodePath> nodePaths(Iterable<NetworkDrive> drives, int node) {
  var direct = 0;
  final via = <int, int>{}; // -1 = no relay id
  for (final d in drives) {
    for (final r in d.receptions) {
      if (r.fromNodeNum != node) continue;
      if (r.direct) {
        direct++;
      } else {
        final b = _relayByteOf(r) ?? -1;
        via[b] = (via[b] ?? 0) + 1;
      }
    }
  }
  final relays = [
    for (final e in via.entries)
      NodePath(
          direct: false, relayByte: e.key < 0 ? null : e.key, packets: e.value),
  ]..sort((a, b) {
      if ((a.relayByte == null) != (b.relayByte == null)) {
        return a.relayByte == null ? 1 : -1;
      }
      return b.packets.compareTo(a.packets);
    });
  return [
    if (direct > 0) NodePath(direct: true, relayByte: null, packets: direct),
    ...relays,
  ];
}

/// The node whose packets reached us through the most different relays
/// (by relay id; at least two), with that count: the best-connected node
/// heard. Null when no node came through two. [exclude]: our own nodes.
({int node, int relays})? bestConnectedNode(Iterable<NetworkDrive> drives,
    {Set<int> exclude = const {}}) {
  final via = <int, Set<int>>{};
  for (final d in drives) {
    for (final r in d.receptions) {
      if (r.direct || exclude.contains(r.fromNodeNum)) continue;
      final b = _relayByteOf(r);
      if (b != null) (via[r.fromNodeNum] ??= {}).add(b);
    }
  }
  ({int node, int relays})? best;
  for (final e in via.entries) {
    final n = e.value.length;
    if (n < 2) continue;
    if (best == null ||
        n > best.relays ||
        (n == best.relays && e.key < best.node)) {
      best = (node: e.key, relays: n);
    }
  }
  return best;
}

/// How far away a node was on the mesh, from its packets in [drives]: the
/// fewest and most relays they passed, and the hop limit it sends with
/// (the largest seen). Null when nothing of it was heard.
({int minHops, int maxHops, int? hopLimit})? nodeHops(
    Iterable<NetworkDrive> drives, int node) {
  int? lo, hi, limit;
  for (final d in drives) {
    for (final r in d.receptions) {
      if (r.fromNodeNum != node) continue;
      if (lo == null || r.hops < lo) lo = r.hops;
      if (hi == null || r.hops > hi) hi = r.hops;
      final h = r.hopStart;
      if (h != null && h > 0 && (limit == null || h > limit)) limit = h;
    }
  }
  return lo == null ? null : (minHops: lo, maxHops: hi!, hopLimit: limit);
}

/// Meshtastic's largest hop limit; the project recommends 3.
const maxHopLimit = 7;

/// How many of the nodes heard send with the maximum hop limit
/// ([maxHopLimit]), out of those whose hop limit is known. [exclude]: our
/// own nodes.
({int atMax, int known}) hopLimitUse(Iterable<NetworkDrive> drives,
    {Set<int> exclude = const {}}) {
  final limit = <int, int>{};
  for (final d in drives) {
    for (final r in d.receptions) {
      final h = r.hopStart;
      if (h == null || h <= 0 || exclude.contains(r.fromNodeNum)) continue;
      final old = limit[r.fromNodeNum];
      if (old == null || h > old) limit[r.fromNodeNum] = h;
    }
  }
  return (
    atMax: limit.values.where((h) => h >= maxHopLimit).length,
    known: limit.length
  );
}
