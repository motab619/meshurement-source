// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/network_queries.dart';
import '../../../data/radio/mesh_radio.dart';
import '../../../demo/demo_mode.dart';
import '../../../providers.dart';
import '../../../services/airtime_model.dart';
import '../../../services/network/network_probe_planner.dart';
import '../../../services/network/network_trace_runner.dart';
import '../../../services/network/repeater_discovery_planner.dart';
import '../../../utils/constants.dart';
import '../../protocol_text.dart' show presetForId;
import 'network_providers.dart';
import 'network_summary_card.dart';
import '../../panel/panel.dart';
import '../../panel_screens/start/start_kit.dart';

/// Network Mode's automatic trace routes in the start form and the session
/// panel (Phase 3), and the session panel's stats (items 1–5).

/// A session's trace route rows, live.
final networkTraceRowsProvider = StreamProvider.autoDispose
    .family<List<PacketEvent>, int>((ref, sessionId) =>
        ref.watch(databaseProvider).watchNetworkTraceRows(sessionId));

/// "Ask nearby nodes when it goes quiet" (Meshtastic: a zero-hop trace
/// route to everyone) with the quiet window and what it costs in airtime,
/// like the ping interval's explanation. [preset]: the
/// range setting the drive runs on (the connected node's before a start).
class NetworkTraceSettings extends ConsumerWidget {
  final RadioPreset? preset;

  /// The runner the switch and window act on; null = the main node's.
  final NetworkTraceRunner? tracer;

  /// Whose setting: Meshtastic = asking nearby nodes, MeshCore = asking
  /// nearby repeaters; null = the runner's own node's.
  final RadioProtocol? protocol;
  const NetworkTraceSettings(
      {super.key, this.preset, this.tracer, this.protocol});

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
    final runner =
        tracer ?? ref.watch<NetworkTraceRunner>(networkTraceRunnerProvider);
    final p = protocol ??
        (runner.asksRepeaters
            ? RadioProtocol.meshcore
            : RadioProtocol.meshtastic);
    if (p == RadioProtocol.meshcore) {
      return RepeaterDiscoverySettings(runner: runner);
    }
    final enabled = NetworkTraceRunner.enabledFor(
        ref.read(sharedPreferencesProvider), RadioProtocol.meshtastic);
    final automatic = NetworkTraceRunner.automaticQuietWindow(preset);
    final window = runner.quietWindowFor(preset);
    final custom = runner.quietOverride != null;
    // The request and one answer: about two ping-sized packets on air,
    // never repeated (no hops left); each further node in range adds one
    // answer.
    final traceMs = AirtimeModel.pingAirtimeMsFor(preset) * 2;
    final maxPercent =
        NetworkProbePlanner.maxTracesPerHour * traceMs / 3600000 * 100;
    final label = (preset ?? AirtimeModel.defaultPreset).displayName;
    return Column(
      key: const ValueKey('network-trace-settings'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelToggle(
          key: const ValueKey('network-auto-trace'),
          label: 'Ask nearby nodes when it goes quiet',
          detail: 'After ${AppConstants.formatSeconds(window.inSeconds)} '
              'with no node heard directly, sends one trace route request '
              'that only nodes in direct range hear (never passed on); each '
              'answers with how well it heard you, so it shows on the map. '
              'At most ${NetworkProbePlanner.maxTracesPerHour} an hour, '
              '${NetworkProbePlanner.minTraceGap.inMinutes} min apart and '
              'every ${RepeaterDiscoveryPlanner.minMoveM.round()} m, none '
              'without a GPS fix or while the channel is more than '
              '${AirtimeModel.channelPoliteLimitPercent.round()} % busy. '
              'Off: the node only listens.',
          value: enabled,
          onChanged: (v) => runner.setEnabledFor(RadioProtocol.meshtastic, v),
        ),
        if (enabled) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Quiet window: '
                  '${AppConstants.formatSeconds(window.inSeconds)}'
                  '${custom ? ' (yours)' : ' (automatic for $label)'}',
                  key: const ValueKey('network-quiet-window'),
                  style: PanelText.body(context),
                ),
              ),
              PanelButton(
                key: const ValueKey('network-quiet-change'),
                label: 'Change',
                onPressed: () => _pickWindow(context, runner, automatic),
              ),
            ],
          ),
          PanelLine(
            'A request and one answer: about ${traceMs.round()} ms of air '
            'on $label (never repeated; each other node in range adds an '
            'answer); ${NetworkProbePlanner.maxTracesPerHour} an hour is '
            '≈${maxPercent < 1 ? maxPercent.toStringAsFixed(1) : maxPercent.round()} % '
            'of the channel with one node answering. Automatic: 60 s on '
            'Long Fast, longer on slower settings, never under 30 s.',
            key: const ValueKey('network-trace-airtime'),
            small: true,
          ),
        ],
      ],
    );
  }
}

/// What the trace runner says for [session], in one sentence. The runner
/// only knows a session once the session manager has started it for that
/// drive; until then (and always in demo mode, which attaches its session
/// without starting traces) its "No drive is recording." would contradict
/// the recording on screen (audit bug 10), so it is worded from here. The
/// one wording for the details sheet's trace line and [NetworkTraceStatus].
String traceSummaryFor(NetworkTraceRunner runner, Session session) {
  if (!runner.enabled) return 'Off';
  if (runner.blocked == NetworkTraceBlock.noSession ||
      (runner.session != null && runner.session!.id != session.id)) {
    return DemoMode.enabled ? 'Demo mode sends nothing.' : 'Starting…';
  }
  return runner.decisionText;
}

/// "Ask nearby repeaters when it goes quiet" (MeshCore, on by default,
/// Andy 2026-11-29; docs/design/meshcore.md §11) and what it costs.
class RepeaterDiscoverySettings extends ConsumerWidget {
  final NetworkTraceRunner runner;
  const RepeaterDiscoverySettings({super.key, required this.runner});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = NetworkTraceRunner.enabledFor(
        ref.read(sharedPreferencesProvider), RadioProtocol.meshcore);
    return PanelToggle(
      key: const ValueKey('network-repeater-discovery'),
      label: 'Ask nearby repeaters when it goes quiet',
      detail: 'After '
          '${RepeaterDiscoveryPlanner.quietFor.inMinutes} min with no node '
          'heard directly, sends one short request that only repeaters in '
          'direct range hear (never passed on, never a flood); each answers '
          'with how well it heard you. At most once a minute and every '
          '${RepeaterDiscoveryPlanner.minMoveM.round()} m, '
          '${RepeaterDiscoveryPlanner.maxPerHour} an hour, none while the '
          'channel is more than '
          '${AirtimeModel.channelPoliteLimitPercent.round()} % busy. Off: '
          'the MeshCore node only listens, so a quiet mesh maps nothing.',
      value: enabled,
      onChanged: (v) => runner.setEnabledFor(RadioProtocol.meshcore, v),
    );
  }
}

/// The runners sending for a drive: the main node's, and the second
/// node's while it records.
List<({NetworkTraceRunner runner, bool second})> surveyRunners(
    WidgetRef ref, Session session) {
  final second = ref.watch(secondNodeProvider);
  return [
    (
      runner: ref.watch<NetworkTraceRunner>(networkTraceRunnerProvider),
      second: false
    ),
    if (second.traces case final t?) (runner: t, second: true),
  ];
}

/// One line per sending runner, for the details sheet's disclosure.
String surveySendingSummary(WidgetRef ref, Session session) => [
      for (final r in surveyRunners(ref, session))
        [
          traceSummaryFor(r.runner, session),
          if (r.runner.enabled) r.runner.hourCountText,
        ].join(' · '),
    ].join(' / ');

/// The disclosure's title: what the drive's nodes send.
String surveySendingTitle(WidgetRef ref, Session session) {
  final kinds = {
    for (final r in surveyRunners(ref, session)) r.runner.asksRepeaters
  };
  if (kinds.length == 2) return 'Asking nodes and repeaters';
  return kinds.contains(true) ? 'Asking repeaters' : 'Asking nearby nodes';
}

/// While a network drive records: per sending node, its setting, what it
/// is doing now and how many this hour.
class NetworkTraceStatus extends ConsumerWidget {
  final Session session;
  const NetworkTraceStatus({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final second = ref.watch(secondNodeProvider);
    final pc = PanelColors.of(context);
    final small =
        PanelText.body(context, color: pc.muted).copyWith(fontSize: 12);
    final runners = surveyRunners(ref, session);
    Widget one(NetworkTraceRunner runner, bool viaSecond) {
      final preset = viaSecond
          ? second.radio?.currentPreset
          : session.loraPreset.isEmpty
              ? ref.read(meshRadioProvider).currentPreset
              : presetForId(session.loraPreset);
      final asks = runner.asksRepeaters;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (viaSecond && runners.length > 1)
            Text('Your second node, ${second.name}:',
                key: const ValueKey('network-trace-second'), style: small),
          NetworkTraceSettings(preset: preset, tracer: runner),
          if (runner.enabled) ...[
            Text(traceSummaryFor(runner, session),
                key: ValueKey(asks
                    ? 'network-discovery-decision'
                    : 'network-trace-decision'),
                style: PanelText.body(context)),
            Text('Requests: ${runner.hourCountText}',
                key: ValueKey(
                    asks ? 'network-discovery-count' : 'network-trace-count'),
                style: small),
          ],
        ],
      );
    }

    return Column(
      key: const ValueKey('network-trace-status'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, r) in runners.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          one(r.runner, r.second),
        ],
      ],
    );
  }
}

/// The session panel's stats for a network drive (in a collapsed
/// section): 1 nodes heard (direct / via relay), 2 packets heard and hop
/// mix, 3 strongest node (tap to filter, Pro), 4 trace routes sent /
/// answered with the last path (drives from before 2026-11-29, whose
/// automatic traces were stored; hidden when there are none), 5 covered
/// route so far.
class NetworkStatsPanel extends ConsumerWidget {
  final Session session;
  const NetworkStatsPanel({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pc = PanelColors.of(context);
    final small =
        PanelText.body(context, color: pc.muted).copyWith(fontSize: 12);
    final report =
        ref.watch(networkReportProvider(session.coverageMapId)).valueOrNull;
    final summary = report?.summaryFor(session.id);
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
                    child: Text(label.toUpperCase(),
                        style: PanelText.silkscreen(context)
                            .copyWith(fontSize: 10.5, letterSpacing: 1.6))),
                Expanded(
                    child: Text(value,
                        style: PanelText.forNumber(
                            PanelText.value(context, size: 13), value))),
                if (onTap != null)
                  Icon(Icons.filter_alt_outlined,
                      size: 16, color: pc.silkscreen),
              ],
            ),
          ),
        );
    if (summary == null) {
      return Text('Working out the stats…', style: small);
    }
    final strongest = strongestText(summary);
    final node = summary.strongest?.node;
    return Column(
      key: const ValueKey('network-stats'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Nodes, packets and route are the tiles above it (Andy 2026-11-30:
        // the same figures twice, counted two ways, disagreed).
        row('Strongest', strongest ?? 'Nothing painted yet',
            key: const ValueKey('network-stats-strongest'),
            onTap: node == null
                ? null
                : () => filterNetworkMapOn(
                    context, ref, session.coverageMapId, node, report)),
        if (traces.isNotEmpty)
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

        // Not in the stats, but this is where people look when a drive
        // doesn't seem to hear much.
        if ((ref
                    .watch(meshRadioProvider)
                    .lastChannelStats
                    ?.channelUtilizationPercent ??
                0) >
            AirtimeModel.channelPoliteLimitPercent)
          Text('The channel is busy: requests to nearby nodes wait.',
              style: PanelText.body(context, color: pc.fix)),
      ],
    );
  }
}
