// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// What the two-way probe needs from a radio beyond [MeshRadio]
// (docs/design/test-mesh/requirements.md §4–§5): sending the 0x13 / 0x14
// frames of hop_probe.dart as direct messages without a receipt, at an
// exact hop limit, and the radio settings a ping and a pong carry. Received
// frames need nothing extra: they arrive on [MeshRadio.packets] with
// `PacketType.hopPing` / `hopPong` and their payload, which
// [HopPing.decode] / [HopPong.decode] read.
//
// Meshtastic only (`MeshtasticRadio`); MeshCore link checks are traces and
// already carry both legs. Services reach it with
// `radioAs<HopProbeRadio>(radio)`, so the abstract [MeshRadio] (and every
// test fake of it) stays as it was.

import 'dart:async';

import 'mesh_radio.dart';

/// A hop frame our own radio refused to send (a routing NAK from our node
/// for its packet id): nothing went on air. [reason] is the firmware's
/// Routing_Error name, e.g. `PKI_SEND_FAIL_PUBLIC_KEY`, `DUTY_CYCLE_LIMIT`.
class HopSendFailure {
  final int packetId;
  final String reason;

  const HopSendFailure(this.packetId, this.reason);

  @override
  String toString() => 'HopSendFailure($packetId, $reason)';
}

/// A radio that can send the hop-test frames (see the file comment).
abstract interface class HopProbeRadio implements MeshRadio {
  /// Send [frame] (a [HopPing] or [HopPong] encoding) to [to] as a direct
  /// message on the private-app port, with no receipt asked for and the hop
  /// limit set to exactly [hopLimit] (0..7: 0 = never relayed). [beforeSend]
  /// gets the packet id before anything is transmitted, so the caller can
  /// record it first. Returns the packet id. Throws [StateError] when the
  /// radio isn't ready, is a demo radio or is on the public channel, and
  /// whatever the link throws when the write fails.
  Future<int> sendHopFrame(
    int to,
    List<int> frame, {
    required int hopLimit,
    int channel = 0,
    FutureOr<void> Function(int packetId)? beforeSend,
  });

  /// Our own radio refusing a hop frame after [sendHopFrame] returned (a
  /// missing public key, the duty-cycle limit). A refusal for a missing key
  /// also re-adds the saved key and resends our NodeInfo, as for a ping.
  Stream<HopSendFailure> get hopSendFailures;

  /// Hop limit the classic receipt ping ([MeshRadio.ping]) goes out with,
  /// 1..7 (the firmware replaces 0 on a packet that asks for a receipt).
  /// 1 unless set: the probe raises it to the number of relays.
  int get classicPingHopLimit;
  set classicPingHopLimit(int hops);

  /// The radio's configured hop limit (its own packets' default), or null
  /// before its settings are known.
  int? get configuredHopLimit;

  /// The radio's device role code (Meshtastic `Config.DeviceConfig.Role`),
  /// or null before its settings are known.
  int? get deviceRole;

  /// The name of device role [code] ("CLIENT", "ROUTER", …), or null when
  /// the code is unknown.
  String? deviceRoleName(int code);
}

/// Hops [p] travelled, as the hop test counts them (shared spec §2):
/// `hop_start − hop_limit`, unknown (null) when `hop_start` is 0. One
/// exception: a packet sent with no hops left (hop limit 0, "Direct only")
/// can't have been relayed, and its `relay_node` being the sender's own
/// last byte (firmware 2.6+) says so, so that reads 0. A protocol without
/// the raw fields gives its own [ReceivedPacket.hops].
int? hopsTravelled(ReceivedPacket p) {
  final start = p.hopStart;
  if (start == null) return p.hops;
  if (start > 0) {
    final left = p.hopLimit ?? 0;
    return start > left ? start - left : 0;
  }
  if (p.hopLimit == 0 && p.relayNode == (p.from & 0xFF)) return 0;
  return null;
}

/// The hop limit a base logger answers [ping] with: the ping's own
/// `hop_start` when known (the walker's choice, so both legs may take the
/// same number of hops), 0 for a ping sent with no hops left (Direct
/// only), else [configured] (the radio's own hop limit), else 3.
///
/// A Direct-only ping arrives with `hop_start` 0 and `hop_limit` 0 and,
/// on firmware 2.7.26 at least, no `relay_node` (bench 2026-11-23), so
/// [hopsTravelled] can't count it; but every node on the test channel runs
/// 2.5+ firmware, which always fills in `hop_start`, so 0/0 can only mean
/// it was sent with hop limit 0.
int pongHopLimitFor(ReceivedPacket ping, {int? configured}) {
  final start = ping.hopStart;
  if (start != null && start > 0) return start.clamp(0, 7);
  if (start == 0 && (ping.hopLimit ?? 0) == 0) return 0;
  if (hopsTravelled(ping) == 0) return 0;
  return (configured ?? 3).clamp(0, 7);
}
