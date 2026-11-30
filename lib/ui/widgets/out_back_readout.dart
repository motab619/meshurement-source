// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/radio/hop_probe.dart' show ProbeMode;
import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../../services/active_probe_service.dart';
import '../../services/base_logger_providers.dart';
import '../../services/link_asymmetry.dart' show formatDb;
import '../../utils/constants.dart';
import '../../utils/link_margin.dart';
import '../../utils/signal_color_mapper.dart';
import '../theme/app_theme.dart';

/// The latest ping a base logger answered this session (both legs known),
/// for the Live HUD; null before the first, and again for a new session.
final lastTwoWayPingProvider = Provider<PingSample?>((ref) {
  ref.listen(activeSessionProvider, (prev, next) {
    if (prev?.valueOrNull?.id != next.valueOrNull?.id) ref.state = null;
  });
  ref.listen(pingSampleProvider, (_, next) {
    final s = next.valueOrNull;
    if (s != null && s.hopProbe && s.status == AckStatus.received) {
      ref.state = s;
    }
  });
  return null;
});

/// How long the HUD keeps showing Out and Back after the last answer.
const outBackShownFor = Duration(minutes: 3);

/// The two-way sample the HUD should show now: a base logger answers and
/// its last answer is recent. Null otherwise (single readout).
PingSample? outBackSampleNow(WidgetRef ref, {DateTime? now}) {
  if (ref.watch(probeModeProvider) != ProbeMode.hop) return null;
  final s = ref.watch(lastTwoWayPingProvider);
  if (s == null) return null;
  final age = (now ?? DateTime.now()).difference(s.answeredAt);
  return age > outBackShownFor ? null : s;
}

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

/// The HUD's two-way view: Out (you → base, as the base logger heard you)
/// and Back (base → you) side by side, each coloured by its link margin.
class OutBackReadout extends ConsumerWidget {
  final PingSample sample;

  const OutBackReadout({super.key, required this.sample});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radio = ref.watch(meshRadioProvider);
    final scale = MarginScale.of(radio.currentPreset);
    return Row(
      key: const ValueKey('out-back'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Leg(
          key: const ValueKey('leg-out'),
          label: 'Out',
          snr: sample.uplinkSnr,
          margin:
              scale.marginDb(snr: sample.uplinkSnr, rssi: sample.uplinkRssi),
          path: legPath(sample.uplinkHops, sample.uplinkRelay, radio),
        ),
        const SizedBox(width: 14),
        _Leg(
          key: const ValueKey('leg-back'),
          label: 'Back',
          snr: sample.snr,
          margin: scale.marginDb(snr: sample.snr, rssi: sample.rssi),
          path: legPath(sample.hops, sample.relayByte, radio),
        ),
      ],
    );
  }
}

class _Leg extends StatelessWidget {
  final String label;
  final double? snr;
  final double? margin;
  final String path;

  const _Leg({
    super.key,
    required this.label,
    required this.snr,
    required this.margin,
    required this.path,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chrome = theme.mapChrome;
    final m = margin;
    final color =
        m == null ? chrome.onOverlayMuted : SignalColorMapper.fromMargin(m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: theme.readout.label.copyWith(color: chrome.onOverlayMuted)),
        Text(
          snr == null ? '–' : formatDb(snr!),
          style: theme.readout.value.copyWith(color: color),
        ),
        Text(
          path,
          style:
              theme.textTheme.bodySmall?.copyWith(color: chrome.onOverlayMuted),
        ),
      ],
    );
  }
}
