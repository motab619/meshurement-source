// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../../data/radio/mesh_radio.dart';
import '../../services/active_probe_service.dart';
import '../../services/link_asymmetry.dart' show formatDb;

/// Name of the node whose number ends in [byte] when exactly one known
/// node does (shared spec §2), else "…3f".
String relayLabel(MeshRadio radio, int byte) {
  final matches = [
    for (final n in radio.nodes.values)
      if ((n.num & 0xFF) == byte && n.num != radio.myNodeId) n
  ];
  if (matches.length == 1) {
    final n = matches.single;
    if (n.longName.isNotEmpty) return n.longName;
    if (n.shortName.isNotEmpty) return n.shortName;
  }
  return '…${byte.toRadixString(16).padLeft(2, '0')}';
}

/// One leg's path in words: "direct", "1 hop via Solar", "hops unknown".
String legPath(int? hops, int? relayByte, MeshRadio radio) {
  if (hops == null) return 'hops unknown';
  if (hops == 0) return 'direct';
  final via = relayByte == null ? '' : ' via ${relayLabel(radio, relayByte)}';
  return '$hops hop${hops == 1 ? '' : 's'}$via';
}

/// "Out −3.0 dB via Solar (1 hop) · Back 6.0 dB direct": a two-way ping's
/// legs, for tap readouts. A relayed leg's SNR is the relay's, so it is
/// named as such and left out.
String outBackText(PingSample s, MeshRadio radio) {
  String leg(String name, double? snr, int? hops, int? relay) {
    final path = legPath(hops, relay, radio);
    if ((hops ?? 0) > 0) return '$name $path';
    return snr == null ? '$name $path' : '$name ${formatDb(snr)} $path';
  }

  return [
    leg('Out', s.uplinkSnr, s.uplinkHops, s.uplinkRelay),
    leg('Back', s.snr, s.hops, s.relayByte),
  ].join(' · ');
}
