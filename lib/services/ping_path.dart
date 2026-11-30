// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../data/database/app_database.dart';
import '../utils/constants.dart';
import '../utils/link_margin.dart';

// Test mesh T2 (`docs/design/test-mesh/requirements.md` §6): which way each
// ping went (direct, through one of the session's relays, or not at all),
// the margin of each leg, the tap readout and the session's one-sentence
// summary. Pure Dart: the map detail, the session panel and the tests read
// the same numbers.

/// How a ping reached the base and back.
enum PingPathKind {
  /// Both legs direct (as far as we know: a Meshtastic receipt only tells
  /// the back leg's hops).
  direct,

  /// At least one leg went through a relay.
  viaRelay,

  /// No answer from the base: a timeout, or only a relay heard passing the
  /// ping on (an implicit ACK proves the relay heard us, not the base).
  lost,

  /// Never on air: the radio refused it (NAK) or held it back (duty cycle).
  notOnAir,

  /// Still waiting for its answer.
  pending,
}

/// One ping's path.
class PingPath {
  final PingPathKind kind;

  /// For [PingPathKind.viaRelay]: the relay the path went through, when the
  /// relay byte names exactly one of the session's relays (null = "a
  /// relay"). For an implicit ACK ([PingPathKind.lost]): the relay heard
  /// passing the ping on, when known.
  final SessionRelay? relay;

  /// The one-byte relay id the reply carried (null when none).
  final int? relayByte;

  /// Which legs went through a relay, and how many relays each passed
  /// (null when the protocol didn't say).
  final bool outRelayed, backRelayed;
  final int? outHops, backHops;

  const PingPath(
    this.kind, {
    this.relay,
    this.relayByte,
    this.outRelayed = false,
    this.backRelayed = false,
    this.outHops,
    this.backHops,
  });

  /// Counted in the summary: it went on air and its fate is known.
  bool get onAir =>
      kind == PingPathKind.direct ||
      kind == PingPathKind.viaRelay ||
      kind == PingPathKind.lost;
}

/// The relay a one-byte id ([byte], the last byte of a node number, as
/// Meshtastic's `relay_node` carries it) names among [relays]: the one relay
/// whose node number ends in it, or null when none or several do.
SessionRelay? resolveRelay(int? byte, Iterable<SessionRelay> relays) {
  if (byte == null) return null;
  final hits = [
    for (final r in relays)
      if ((r.nodeNum & 0xFF) == (byte & 0xFF)) r,
  ];
  return hits.length == 1 ? hits.single : null;
}

/// Classify one ping from its correlation row, its reply row ([ack], null
/// when none) and the relays its session recorded. [pending] = still
/// inside its reply window.
PingPath pingPathOf(
  PingCorrelation c,
  PacketEvent? ack,
  List<SessionRelay> relays, {
  bool pending = false,
}) {
  if (pending) return const PingPath(PingPathKind.pending);
  final status = c.ackStatus;
  if (AckStatus.isNoReply(status)) return const PingPath(PingPathKind.lost);
  if (status == AckStatus.implicit) {
    // The responder is the relay heard passing the ping on.
    SessionRelay? heard;
    for (final r in relays) {
      if (ack?.fromNodeNum != null && r.nodeNum == ack!.fromNodeNum) heard = r;
    }
    heard ??= resolveRelay(ack?.relayNode, relays);
    return PingPath(PingPathKind.lost, relay: heard, relayByte: ack?.relayNode);
  }
  if (status != AckStatus.received) {
    return const PingPath(PingPathKind.notOnAir);
  }
  if (ack == null) return const PingPath(PingPathKind.direct);
  final backHops = ack.hopCount;
  final outHops = ack.uplinkHopCount;
  final backRelayed = backHops > 0;
  final outRelayed = (outHops ?? 0) > 0;
  if (!backRelayed && !outRelayed) {
    return PingPath(PingPathKind.direct, backHops: backHops, outHops: outHops);
  }
  // Name the relay by the back leg's byte (our own radio heard it), else
  // the out leg's (the base logger's).
  final byte = backRelayed ? ack.relayNode : ack.uplinkRelay;
  return PingPath(
    PingPathKind.viaRelay,
    relay: resolveRelay(byte, relays),
    relayByte: byte,
    outRelayed: outRelayed,
    backRelayed: backRelayed,
    outHops: outHops,
    backHops: backHops,
  );
}

// ─── Leg margins ─────────────────────────────────────────

/// Which leg colours a ping dot when both are known.
enum LegChoice {
  weaker('Weaker'),
  out('Out'),
  back('Back');

  final String label;
  const LegChoice(this.label);
}

/// Link margin (dB) of the back leg (base → you), when the reply came
/// directly and carried a signal. A relayed reply's signal is the relay's,
/// so it has no margin here.
double? backMarginDb(PacketEvent? ack, MarginScale scale) {
  if (ack == null || ack.hopCount > 0) return null;
  // Like for like: a MeshCore trace measures the out leg as SNR only (no
  // RSSI), and SNR flattens near +10 dB, so close to the base the out
  // margin stops at about the decode limit + 13 dB while the back leg's
  // RSSI lead keeps growing (field test 2026-11-23, nodes side by side:
  // "Out +21 dB · Back +110 dB · about the same"). When the out leg has
  // no RSSI, the back leg of the same reply is read from SNR alone too.
  final outIsSnrOnly = ack.uplinkSnr != null &&
      ack.uplinkRssi == null &&
      (ack.uplinkHopCount ?? 0) == 0;
  return scale.marginDb(snr: ack.rxSnr, rssi: outIsSnrOnly ? null : ack.rxRssi);
}

/// Link margin (dB) of the out leg (you → base) as the base heard it, when
/// the protocol measured it (MeshCore trace, base logger) and it came
/// directly.
double? outMarginDb(PacketEvent? ack, MarginScale scale) {
  if (ack == null || ack.uplinkSnr == null) return null;
  if ((ack.uplinkHopCount ?? 0) > 0) return null;
  return scale.marginDb(snr: ack.uplinkSnr, rssi: ack.uplinkRssi);
}

/// Both legs of [ack] carry a base margin.
bool hasBothLegs(PacketEvent? ack, MarginScale scale) =>
    outMarginDb(ack, scale) != null && backMarginDb(ack, scale) != null;

/// The margin a ping dot is coloured by: [choice]'s leg, the weaker of the
/// two for [LegChoice.weaker]; with one leg known, that leg whatever the
/// choice is for weaker, and null for a leg that wasn't measured.
double? pingMarginDb(PacketEvent? ack, MarginScale scale, LegChoice choice) {
  final out = outMarginDb(ack, scale), back = backMarginDb(ack, scale);
  switch (choice) {
    case LegChoice.out:
      return out;
    case LegChoice.back:
      return back;
    case LegChoice.weaker:
      if (out != null && back != null) return out < back ? out : back;
      return out ?? back;
  }
}

// ─── Words ───────────────────────────────────────────────

/// A relay's name for text: its recorded name, else its node id.
String relayName(SessionRelay r) => r.name.trim().isNotEmpty
    ? r.name.trim()
    : '!${(r.nodeNum & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0')}';

/// Whole dB with a real minus sign: "6 dB", "−3 dB".
String wholeDb(double v) {
  final r = v.round();
  return r < 0 ? '−${-r} dB' : '$r dB';
}

String _hops(int n) => n == 1 ? '1 hop' : '$n hops';

/// The tap readout of one ping on the map detail: "Out −3 dB via Solar
/// (1 hop) · Back 6 dB direct · 3.1 s", with whatever parts are known. A
/// relayed leg's signal is the last link's and says so ("2 dB from Solar"),
/// never the base's. [probeNoun] is "ping" or "link check".
String pingPathReadout(
  PingPath path,
  PacketEvent? ack, {
  int? roundTripMs,
  String? status,
}) {
  switch (path.kind) {
    case PingPathKind.pending:
      return 'Waiting for the reply';
    case PingPathKind.notOnAir:
      if (status == AckStatus.throttled) {
        return 'Held back by radio (not sent)';
      }
      final reason =
          status != null && status.contains(':') ? status.split(':').last : '';
      return reason.isEmpty ? 'Refused (not sent)' : 'Refused ($reason)';
    case PingPathKind.lost:
      if (status == AckStatus.implicit) {
        final who = path.relay == null ? 'a relay' : relayName(path.relay!);
        return 'Heard by $who passing it on · no reply from the base';
      }
      return 'No reply';
    case PingPathKind.direct:
    case PingPathKind.viaRelay:
      break;
  }
  final via = path.relay == null ? 'a relay' : relayName(path.relay!);
  final from = path.relay == null ? 'the relay' : relayName(path.relay!);
  String leg(
      String name, bool relayed, int? hops, double? baseSnr, double? relaySnr) {
    if (!relayed) {
      return baseSnr == null
          ? '$name direct'
          : '$name ${wholeDb(baseSnr)} direct';
    }
    final h = hops != null && hops > 0 ? ' (${_hops(hops)})' : '';
    final sig = relaySnr == null ? '' : ', ${wholeDb(relaySnr)} from $from';
    return '$name via $via$h$sig';
  }

  final parts = <String>[];
  // The out leg only when something measured it (Meshtastic classic pings
  // don't): a MeshCore trace or a base logger.
  if (ack != null && (ack.uplinkSnr != null || ack.uplinkHopCount != null)) {
    parts.add(path.outRelayed
        ? leg('Out', true, path.outHops, null, ack.uplinkSnr)
        : leg('Out', false, null, ack.uplinkSnr, null));
  }
  parts.add(path.backRelayed
      ? leg('Back', true, path.backHops, null, ack?.relayRxSnr)
      : leg('Back', false, null, ack?.rxSnr, null));
  if (roundTripMs != null) {
    parts.add('${(roundTripMs / 1000).toStringAsFixed(1)} s');
  }
  return parts.join(' · ');
}

// ─── Session summary ─────────────────────────────────────

/// Shares of a session's pings on air (NAK'd and held-back pings never
/// were): direct, through each relay, and no contact.
class RelayPathShares {
  final int onAir;
  final int direct;

  /// Pings that reached the base only through a relay, by relay (null key
  /// = a relay none of the session's relays could be matched to), in the
  /// order the relays were recorded.
  final Map<SessionRelay?, int> viaRelay;
  final int lost;

  const RelayPathShares({
    required this.onAir,
    required this.direct,
    required this.viaRelay,
    required this.lost,
  });

  int get viaAnyRelay => viaRelay.values.fold(0, (a, b) => a + b);
}

/// Count [paths] (one per ping) into shares; [relays] decides the order of
/// the per-relay counts.
RelayPathShares relayPathShares(
    Iterable<PingPath> paths, List<SessionRelay> relays) {
  var direct = 0, lost = 0, onAir = 0;
  final via = <SessionRelay?, int>{};
  for (final p in paths) {
    if (!p.onAir) continue;
    onAir++;
    switch (p.kind) {
      case PingPathKind.direct:
        direct++;
      case PingPathKind.viaRelay:
        via[p.relay] = (via[p.relay] ?? 0) + 1;
      default:
        lost++;
    }
  }
  final ordered = <SessionRelay?, int>{
    for (final r in relays)
      if (via[r] case final n?) r: n,
    if (via[null] case final n?) null: n,
  };
  return RelayPathShares(
      onAir: onAir, direct: direct, viaRelay: ordered, lost: lost);
}

/// Whole percentages of [counts] that add up to 100 (largest remainder).
List<int> wholePercents(List<int> counts) {
  final total = counts.fold(0, (a, b) => a + b);
  if (total == 0) return [for (final _ in counts) 0];
  final exact = [for (final c in counts) c * 100 / total];
  final out = [for (final e in exact) e.floor()];
  var left = 100 - out.fold(0, (a, b) => a + b);
  final order = List.generate(counts.length, (i) => i)
    ..sort((a, b) => (exact[b] - out[b]).compareTo(exact[a] - out[a]));
  for (final i in order) {
    if (left <= 0) break;
    out[i]++;
    left--;
  }
  return out;
}

/// "Direct on 62 % of the route, only through Solar on 21 %, no contact on
/// 17 %." Percentages of the pings that went on air, adding up to 100;
/// several relays read "only through Solar on 12 % and Roof on 9 %"; parts
/// at 0 % are left out (direct always says how much). Null when no ping
/// went on air.
String? relayPathSummary(RelayPathShares s) {
  if (s.onAir == 0) return null;
  final relays = s.viaRelay.entries.toList();
  final counts = [s.direct, for (final e in relays) e.value, s.lost];
  final whole = wholePercents(counts);
  // A share that rounds to nothing but happened reads "under 1 %".
  final pct = [
    for (var i = 0; i < counts.length; i++)
      whole[i] == 0 && counts[i] > 0 ? 'under 1' : '${whole[i]}',
  ];
  final viaParts = <String>[
    for (var i = 0; i < relays.length; i++)
      if (relays[i].value > 0)
        '${relays[i].key == null ? 'a relay' : relayName(relays[i].key!)} '
            'on ${pct[i + 1]} %',
  ];
  final parts = <String>['Direct on ${pct.first} % of the route'];
  if (viaParts.isNotEmpty) {
    final joined = viaParts.length == 1
        ? viaParts.single
        : '${viaParts.sublist(0, viaParts.length - 1).join(', ')} and '
            '${viaParts.last}';
    parts.add('only through $joined');
  }
  if (s.lost > 0) parts.add('no contact on ${pct.last} %');
  return '${parts.join(', ')}.';
}

/// [relayPathSummary] of one session: its [pings] (with their reply rows
/// in [eventsById]) and the relays it recorded. Null when the session had
/// no relays or nothing went on air. [isPending] tells pings still waiting.
String? sessionRelaySummary({
  required List<SessionRelay> relays,
  required Iterable<PingResult> pings,
  required Map<int, PacketEvent> eventsById,
  bool Function(PingResult)? isPending,
}) {
  if (relays.isEmpty) return null;
  final paths = [
    for (final p in pings)
      pingPathOf(
        p.correlation,
        p.correlation.ackEventId == null
            ? null
            : eventsById[p.correlation.ackEventId!],
        relays,
        pending: isPending?.call(p) ?? false,
      ),
  ];
  return relayPathSummary(relayPathShares(paths, relays));
}
