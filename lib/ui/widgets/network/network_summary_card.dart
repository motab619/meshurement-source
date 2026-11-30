// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../services/network/network_drive_loader.dart';
import '../../../services/network/network_summary.dart';
import '../../../services/network/network_types.dart';
import '../../../services/pro_entitlement.dart';
import '../../screens/pro_paywall_screen.dart';
import 'network_providers.dart';

/// Network Mode's summary card (Phase 4, D4; free): nodes per mile or km,
/// covered route with the unknown share, unique nodes, strongest node, hop
/// mix, duration and the hardware profile. One per drive, and the whole
/// map's in the map header.

/// "4.2 nodes per mi"; null under [minRouteForRateM] of route.
String? nodesPerUnitText(NetworkSummary s) {
  final r = s.nodesPerUnit;
  if (r == null) return null;
  return '${r < 10 ? r.toStringAsFixed(1) : r.round()} nodes per ${s.unitLabel}';
}

/// "12.4 mi" / "20.0 km" of route.
String routeLengthText(NetworkSummary s) {
  final v = s.routeM / (s.miles ? metresPerMile : 1000);
  return '${v < 100 ? v.toStringAsFixed(1) : v.round()} ${s.unitLabel}';
}

/// "Direct 62 % · 1 hop 30 % · 2 hops 6 % · 3+ hops 2 %" (empty hop
/// counts left out); null when nothing was heard.
String? hopMixText(HopMix m) {
  if (m.total == 0) return null;
  String label(int h) => switch (h) {
        0 => 'Direct',
        1 => '1 hop',
        3 => '3+ hops',
        _ => '$h hops',
      };
  return [
    for (var h = 0; h <= 3; h++)
      if (m.countFor(h) > 0) '${label(h)} ${m.percentFor(h).round()} %',
  ].join(' · ');
}

/// "1 h 12 min" / "8 min".
String durationText(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  return h > 0 ? '$h h $m min' : '${d.inMinutes} min';
}

/// "Solar · 9.5 dB SNR, direct"; null when nothing painted.
String? strongestText(NetworkSummary s) {
  final b = s.strongest;
  if (b == null) return null;
  final name = s.strongestName ?? shortNodeLabel(b.node);
  return '$name · ${b.snr.toStringAsFixed(1)} dB SNR, '
      '${b.direct ? 'direct' : 'as a relay'}';
}

String shortNodeLabel(int n) =>
    '!${(n & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0')}';

/// Tap-to-filter on [node] for [mapId] (Pro, D3): on when some drive of
/// the map may show it, else the paywall (and on after a purchase).
Future<void> filterNetworkMapOn(BuildContext context, WidgetRef ref, int mapId,
    int node, NetworkMapReport? report) async {
  if (report?.proAvailable ?? false) {
    ref.read(networkFilterProvider(mapId).notifier).state = node;
    return;
  }
  final ok = await showProPaywall(context, feature: ProFeature.networkFilter);
  if (ok) ref.read(networkFilterProvider(mapId).notifier).state = node;
}

/// Signal only / Signal + density for the network maps (Pro, D3).
Future<void> setNetworkDensity(BuildContext context, WidgetRef ref,
    NetworkMapReport? report, bool on) async {
  final state = ref.read(networkDensityOnProvider.notifier);
  if (!on || (report?.proAvailable ?? false)) {
    state.state = on;
    return;
  }
  final ok = await showProPaywall(context, feature: ProFeature.networkDensity);
  if (ok) state.state = true;
}

class NetworkSummaryCard extends ConsumerWidget {
  final String title;
  final NetworkSummary summary;

  /// Nodes heard directly / only through a relay.
  final ({int direct, int viaRelay})? nodeCounts;

  /// Hardware profile names (the drive's, or every drive's).
  final List<String> hardware;

  /// The map, for tap-to-filter on the strongest node (null = no tap).
  final int? mapId;
  final NetworkMapReport? report;

  const NetworkSummaryCard({
    super.key,
    required this.title,
    required this.summary,
    this.nodeCounts,
    this.hardware = const [],
    this.mapId,
    this.report,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dim = theme.colorScheme.onSurfaceVariant;
    final s = summary;
    final rate = nodesPerUnitText(s);
    final coverage = s.coverage.label;
    final strongest = strongestText(s);
    final hops = hopMixText(s.hopMix);
    Widget fact(String label, String value, {Key? key, VoidCallback? onTap}) =>
        InkWell(
          key: key,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                    width: 104,
                    child: Text(label,
                        style:
                            theme.textTheme.bodySmall?.copyWith(color: dim))),
                Expanded(child: Text(value)),
                if (onTap != null)
                  Icon(Icons.filter_alt_outlined, size: 16, color: dim),
              ],
            ),
          ),
        );
    final strongestNode = s.strongest?.node;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text(rate ?? 'Too short for nodes per ${s.unitLabel}',
                    key: const ValueKey('network-summary-rate'),
                    style: theme.textTheme.titleLarge),
                if (coverage != null)
                  Text(coverage,
                      key: const ValueKey('network-summary-coverage'),
                      style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 6),
            fact(
                'Nodes',
                [
                  // Everything heard: the directly heard nodes plus the
                  // ones that only came through a relay.
                  '${nodeCounts == null ? s.uniqueNodes : nodeCounts!.direct + nodeCounts!.viaRelay} heard',
                  // Counts nodes, not packets ("Packets by hops" below
                  // does): a node heard directly once counts as direct.
                  if (nodeCounts case final c?) ...[
                    if (c.viaRelay == 0)
                      'all directly'
                    else
                      '${c.direct} directly',
                    if (c.viaRelay > 0) '${c.viaRelay} only via a relay',
                  ],
                ].join(' · ')),
            if (strongest != null)
              fact('Strongest', strongest,
                  key: const ValueKey('network-summary-strongest'),
                  onTap: mapId == null || strongestNode == null
                      ? null
                      : () => filterNetworkMapOn(
                          context, ref, mapId!, strongestNode, report)),
            if (hops != null) fact('Packets', hops),
            fact(
                'Route',
                '${routeLengthText(s)} · ${durationText(s.duration)}'
                    '${s.stops.isEmpty ? '' : ' · ${s.stops.length} stop${s.stops.length == 1 ? '' : 's'}'}'),
            if (hardware.isNotEmpty) fact('Hardware', hardware.join(', ')),
          ],
        ),
      ),
    );
  }
}

/// Hardware profile names of [sessions], distinct, in order.
List<String> hardwareNames(
        Iterable<Session> sessions, String? Function(Session) nameOf) =>
    {
      for (final s in sessions)
        if (nameOf(s) case final n? when n.isNotEmpty) n
    }.toList();
