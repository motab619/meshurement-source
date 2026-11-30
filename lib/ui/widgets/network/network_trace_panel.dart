// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/network_queries.dart';
import '../../../data/radio/mesh_radio.dart';
import '../../../providers.dart';
import '../../../services/airtime_model.dart';
import '../../../services/network/network_probe_planner.dart';
import '../../../services/network/network_trace_runner.dart';
import '../../../utils/constants.dart';
import '../../protocol_text.dart' show presetForId;
import '../../theme/app_theme.dart';
import 'network_providers.dart';
import 'network_summary_card.dart';

/// Network Mode's automatic trace routes in the start form and the session
/// panel (Phase 3), and the session panel's stats (items 1–5).

/// A session's trace route rows, live.
final networkTraceRowsProvider = StreamProvider.autoDispose
    .family<List<PacketEvent>, int>((ref, sessionId) =>
        ref.watch(databaseProvider).watchNetworkTraceRows(sessionId));

/// "Trace routes when it goes quiet" with the quiet window and what it
/// costs in airtime, like the ping interval's explanation. [preset]: the
/// range setting the drive runs on (the connected node's before a start).
class NetworkTraceSettings extends ConsumerWidget {
  final RadioPreset? preset;
  const NetworkTraceSettings({super.key, this.preset});

  static const _choices = [30, 45, 60, 90, 120, 180, 300];

  Future<void> _pickWindow(BuildContext context, NetworkTraceRunner runner,
      Duration automatic) async {
    final current = runner.quietOverride?.inSeconds;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Quiet window'),
        children: [
          RadioGroup<int>(
            groupValue: current ?? 0,
            onChanged: (v) => Navigator.pop(ctx, v),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile<int>(
                  key: const ValueKey('network-quiet-auto'),
                  value: 0,
                  title: Text('Automatic '
                      '(${AppConstants.formatSeconds(automatic.inSeconds)})'),
                ),
                for (final s in _choices)
                  RadioListTile<int>(
                    key: ValueKey('network-quiet-$s'),
                    value: s,
                    title: Text(AppConstants.formatSeconds(s)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null) return;
    await runner.setQuietWindow(picked == 0 ? null : Duration(seconds: picked));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(networkTraceRunnerProvider);
    final theme = Theme.of(context);
    final dim = theme.colorScheme.onSurfaceVariant;
    final automatic = NetworkTraceRunner.automaticQuietWindow(preset);
    final window = runner.quietWindowFor(preset);
    final custom = runner.quietOverride != null;
    // A trace and its answer: about two ping-sized packets on air, each
    // repeated by a relay on the way.
    final traceMs = AirtimeModel.pingAirtimeMsFor(preset) * 2;
    final maxPercent =
        NetworkProbePlanner.maxTracesPerHour * traceMs / 3600000 * 100;
    final label = (preset ?? AirtimeModel.defaultPreset).displayName;
    return Column(
      key: const ValueKey('network-trace-settings'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          key: const ValueKey('network-auto-trace'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Trace routes when it goes quiet'),
          subtitle: Text(
              'When nothing has been heard for '
              '${AppConstants.formatSeconds(window.inSeconds)}, sends a trace '
              'route (one hop at most) to the strongest node heard directly in '
              'the last 5 min: it shows how well that node hears you. At most '
              '${NetworkProbePlanner.maxTracesPerHour} an hour, '
              '${NetworkProbePlanner.minTraceGap.inMinutes} min apart, none while the '
              'channel is more than '
              '${AirtimeModel.channelPoliteLimitPercent.round()} % busy.',
              style: theme.textTheme.bodySmall?.copyWith(color: dim)),
          value: runner.enabled,
          onChanged: (v) => runner.setEnabled(v),
        ),
        if (runner.enabled) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Quiet window: '
                  '${AppConstants.formatSeconds(window.inSeconds)}'
                  '${custom ? ' (yours)' : ' (automatic for $label)'}',
                  key: const ValueKey('network-quiet-window'),
                ),
              ),
              TextButton(
                key: const ValueKey('network-quiet-change'),
                onPressed: () => _pickWindow(context, runner, automatic),
                child: const Text('Change'),
              ),
            ],
          ),
          Text(
            'On $label a trace and its answer take about '
            '${traceMs.round()} ms of air (each relay repeats it); '
            '${NetworkProbePlanner.maxTracesPerHour} an hour is at most '
            '≈${maxPercent < 1 ? maxPercent.toStringAsFixed(1) : maxPercent.round()} % '
            'of the channel. The automatic window is 60 s on Long Fast, '
            'longer on slower settings; never under 30 s.',
            key: const ValueKey('network-trace-airtime'),
            style: theme.textTheme.bodySmall?.copyWith(color: dim),
          ),
        ],
      ],
    );
  }
}

/// While a network drive records: the trace setting, what the planner is
/// doing now, traces in the last hour and the last answer.
class NetworkTraceStatus extends ConsumerWidget {
  final Session session;
  const NetworkTraceStatus({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(networkTraceRunnerProvider);
    final theme = Theme.of(context);
    final dim = theme.colorScheme.onSurfaceVariant;
    final meshCore = session.protocol != RadioProtocol.meshtastic.name;
    if (meshCore) {
      return Text(
          'Listening only: automatic trace routes are for Meshtastic '
          'nodes.',
          key: const ValueKey('network-trace-meshcore'),
          style: theme.textTheme.bodySmall?.copyWith(color: dim));
    }
    final preset = session.loraPreset.isEmpty
        ? ref.read(meshRadioProvider).currentPreset
        : presetForId(session.loraPreset);
    return Column(
      key: const ValueKey('network-trace-status'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NetworkTraceSettings(preset: preset),
        if (runner.enabled) ...[
          Text(runner.decisionText,
              key: const ValueKey('network-trace-decision'),
              style: theme.textTheme.bodyMedium),
          Text(
              'Traces in the last hour: ${runner.tracesInLastHour} of '
              '${NetworkProbePlanner.maxTracesPerHour}',
              key: const ValueKey('network-trace-count'),
              style: theme.textTheme.bodySmall?.copyWith(color: dim)),
          if (runner.lastText case final t?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Last trace: $t',
                  key: const ValueKey('network-trace-last'),
                  style: theme.textTheme.bodySmall),
            ),
        ],
      ],
    );
  }
}

/// The session panel's stats for a network drive (in a collapsed
/// section): 1 nodes heard (direct / via relay), 2 packets heard and hop
/// mix, 3 strongest node (tap to filter, Pro), 4 traces sent / answered
/// with the last path, 5 covered route so far.
class NetworkStatsPanel extends ConsumerWidget {
  final Session session;
  const NetworkStatsPanel({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dim = theme.colorScheme.onSurfaceVariant;
    final report =
        ref.watch(networkReportProvider(session.coverageMapId)).valueOrNull;
    final summary = report?.summaryFor(session.id);
    final counts = report?.nodeCounts[session.id];
    final traces =
        ref.watch(networkTraceRowsProvider(session.id)).valueOrNull ??
            const <PacketEvent>[];
    final answered = traces.where((t) => t.traceError == null).length;
    final last = traces.isEmpty ? null : traces.last;
    Widget row(String label, String value, {Key? key, VoidCallback? onTap}) =>
        InkWell(
          key: key,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                    width: 110,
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
    if (summary == null) {
      return Text('Working out the stats…',
          style: theme.textTheme.bodySmall?.copyWith(color: dim));
    }
    final strongest = strongestText(summary);
    final node = summary.strongest?.node;
    return Column(
      key: const ValueKey('network-stats'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row(
            'Nodes heard',
            counts == null
                ? '${summary.uniqueNodes}'
                : '${counts.direct} direct · ${counts.viaRelay} only via a '
                    'relay',
            key: const ValueKey('network-stats-nodes')),
        row(
            'Packets heard',
            [
              '${summary.hopMix.total}',
              if (hopMixText(summary.hopMix) case final h?) h,
            ].join(' · '),
            key: const ValueKey('network-stats-packets')),
        row('Strongest', strongest ?? 'Nothing painted yet',
            key: const ValueKey('network-stats-strongest'),
            onTap: node == null
                ? null
                : () => filterNetworkMapOn(
                    context, ref, session.coverageMapId, node, report)),
        row(
            'Trace routes',
            [
              '${traces.length} sent · $answered answered',
              if (last != null)
                last.traceError == null
                    ? (last.routeOut ?? '')
                    : 'last: no answer (${last.traceError})',
            ].where((e) => e.isNotEmpty).join('\n'),
            key: const ValueKey('network-stats-traces')),
        row(
            'Route so far',
            [
              routeLengthText(summary),
              summary.coverage.label ?? 'no route yet',
            ].join(' · '),
            key: const ValueKey('network-stats-route')),
        if (report != null && !report.proAvailable)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Tap a node to see only where you heard it (Pro).',
              style: theme.textTheme.bodySmall?.copyWith(color: dim),
            ),
          ),
        // Not in the stats, but this is where people look when a drive
        // doesn't seem to hear much.
        if ((ref
                    .watch(meshRadioProvider)
                    .lastChannelStats
                    ?.channelUtilizationPercent ??
                0) >
            AirtimeModel.channelPoliteLimitPercent)
          Text('The channel is busy: trace routes wait.',
              style: TextStyle(color: theme.status.warning)),
      ],
    );
  }
}
