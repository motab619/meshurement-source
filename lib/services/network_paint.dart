// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../data/database/app_database.dart';
import '../utils/link_margin.dart';
import 'network/network_paintable.dart' as paint;
import 'network/network_types.dart';

/// One packet a Network Mode drive heard over the air, and whose link it
/// measures (`docs/design/network-mode.md` D2).
class NetworkReception {
  final int eventId;
  final int sessionId;
  final DateTime at;
  final double lat;
  final double lon;

  /// The packet's sender (`from`), as it carried it.
  final int originNum;

  /// Hops it travelled (0 = heard straight from [originNum]).
  final int hops;

  /// Last byte of the node we heard it from (`relay_node`), when relayed.
  final int? relayByte;

  /// Signal of the transmission we heard: the sender's when [hops] is 0,
  /// else the relay's. Never the originator's when relayed.
  final double? snr;
  final int? rssi;

  /// Mesh number of the node whose link to us this reading measures: the
  /// sender for a direct packet, the relay for a relayed one when its byte
  /// names exactly one node heard directly on the map. Null: stored, but it
  /// doesn't paint.
  final int? paintsFor;

  /// Link margin (dB) of the painted link on the session's range setting;
  /// null when it doesn't paint or carried no signal.
  final double? marginDb;

  const NetworkReception({
    required this.eventId,
    required this.sessionId,
    required this.at,
    required this.lat,
    required this.lon,
    required this.originNum,
    required this.hops,
    this.relayByte,
    this.snr,
    this.rssi,
    this.paintsFor,
    this.marginDb,
  });

  bool get paints => paintsFor != null;

  /// Painted for a relay (the packet came from someone else).
  bool get viaRelay => paints && hops > 0;
}

/// A row that can be a reception ([NetReception.fromEvent]: received over
/// the air, not MQTT, with the sender's number, a coverage sample) with a
/// position, as a [NetReception]; null otherwise.
NetReception? _reception(PacketEvent e) {
  final r = NetReception.fromEvent(e);
  return r == null || !r.hasPosition ? null : r;
}

/// Mesh numbers heard directly (hops 0, over the air) anywhere in [events]:
/// pass every event of the map, so a relay heard directly on an earlier
/// drive resolves a relayed packet on this one.
/// Our own nodes ([own]) are never in it. (D2's one implementation:
/// `network/network_paintable.dart`.)
Set<int> directlyHeardNodes(Iterable<PacketEvent> events,
        {Set<int> own = const {}}) =>
    paint.directlyHeardNodes(
        [for (final e in events) NetReception.fromEvent(e)].nonNulls,
        exclude: own);

/// The node a relayed packet's `relay_node` byte stands for: the one node
/// in [direct] whose number ends in [relayByte], or null when none or
/// several do. The originator itself never counts: if its number ends in the
/// same byte the packet is ambiguous and doesn't paint, so a relayed
/// packet's signal can never land on its originator. Nor on our own node
/// ([own]): a byte that could be ours is ambiguous too.
int? resolveRelay(int relayByte, Set<int> direct,
        {required int originNum, Set<int> own = const {}}) =>
    paint.NetworkPaintable(direct, exclude: own)
        .relayFor(relayByte, originNum: originNum);

/// Network Mode's paint rule (D2) over a map's rows: every reception, with
/// whose link it paints ([paint.NetworkPaintable.paintsFor]).
///
/// - `hops == 0`: paints for its sender.
/// - `hops > 0`: paints for its relay when `relay_node` resolves to exactly
///   one node heard directly on this map ([resolveRelay]); otherwise it is
///   kept (popover, exports) but doesn't paint.
///
/// [events] are the map's rows with relayed ones included
/// (`NetworkQueries.watchNetworkEventsForMap`). [scales] gives each
/// session's margin scale (its range setting); the default scale otherwise.
/// [direct] defaults to [directlyHeardNodes] of [events]. [own] are our
/// own nodes (the mobile, and what Node Setup knows): they never paint,
/// neither as sender nor as relay, and their packets are not receptions.
List<NetworkReception> classifyReceptions(
  Iterable<PacketEvent> events, {
  Map<int, MarginScale> scales = const {},
  Set<int>? direct,
  Set<int> own = const {},
}) {
  final list = events.toList();
  final resolver = paint.NetworkPaintable(
      direct ?? directlyHeardNodes(list, own: own),
      exclude: own);
  final out = <NetworkReception>[];
  for (final e in list) {
    final r = _reception(e);
    if (r == null || own.contains(r.fromNodeNum)) continue;
    final paintsFor = resolver.paintsFor(r);
    final scale = scales[e.sessionId] ?? MarginScale.fallback;
    out.add(NetworkReception(
      eventId: e.id,
      sessionId: e.sessionId,
      at: e.timestamp,
      lat: r.lat!,
      lon: r.lon!,
      originNum: r.fromNodeNum,
      hops: r.hops,
      relayByte: r.hops > 0 ? r.relayNode : null,
      snr: r.snr,
      rssi: r.rssi,
      paintsFor: paintsFor,
      marginDb: paintsFor == null
          ? null
          : scale.marginDb(snr: e.rxSnr, rssi: e.rxRssi),
    ));
  }
  return out;
}

/// Only the receptions that paint (see [classifyReceptions]).
List<NetworkReception> paintableReceptions(
  Iterable<PacketEvent> events, {
  Map<int, MarginScale> scales = const {},
  Set<int>? direct,
  Set<int> own = const {},
}) =>
    [
      for (final r in classifyReceptions(events,
          scales: scales, direct: direct, own: own))
        if (r.paints) r
    ];

/// Ids of [events] that are relayed receptions which paint: the rows a
/// network session's GeoJSON/KML export keeps beside its direct ones.
Set<int> paintableRelayedEventIds(
  Iterable<PacketEvent> events, {
  Set<int>? direct,
  Set<int> own = const {},
}) =>
    {
      for (final r in classifyReceptions(events, direct: direct, own: own))
        if (r.viaRelay) r.eventId
    };
