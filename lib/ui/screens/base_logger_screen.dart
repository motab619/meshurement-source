// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../../services/base_logger.dart';
import '../../services/base_logger_providers.dart';
import 'base_logs_screen.dart';
import '../../services/link_asymmetry.dart' show formatDb;
import '../../services/radio_roles.dart';
import '../layout/window_class.dart';
import '../theme/app_theme.dart';
import '../widgets/connection_banner.dart' show showConnectDialog;

/// "Be the base logger" (test mesh requirements §4): this device, connected
/// to the base node, answers every walker's two-way ping with how the base
/// heard it. Works on iPhone, iPad and Android; free.
class BaseLoggerScreen extends ConsumerStatefulWidget {
  const BaseLoggerScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const BaseLoggerScreen()));

  @override
  ConsumerState<BaseLoggerScreen> createState() => _BaseLoggerScreenState();
}

class _BaseLoggerScreenState extends ConsumerState<BaseLoggerScreen> {
  /// Why the last Start was refused.
  String? _refused;
  bool _busy = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Keep "14 s ago" fresh.
    _ticker = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _start(BaseLogger logger) async {
    setState(() => _busy = true);
    final why = await logger.start();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _refused = why;
    });
  }

  @override
  Widget build(BuildContext context) {
    final logger = ref.watch(baseLoggerProvider);
    ref.watch(meshLinkStateProvider); // rebuild on link changes
    final radio = ref.watch(meshRadioProvider);
    final stats = ref.watch(radioChannelStatsProvider).valueOrNull;
    final theme = Theme.of(context);
    final status = context.status;
    final on = logger.isOn;
    final waiting = logger.waitingReason;
    final rows = logger.heard.reversed.take(30).toList();

    final listener = logger.listenerOnly;
    final rec = logger.recorder;
    final recording = on && (rec?.recording ?? false);
    final String stateLine;
    final Color stateColor;
    if (!on) {
      stateLine = 'Off';
      stateColor = theme.colorScheme.onSurfaceVariant;
    } else if (waiting != null) {
      stateLine = 'On, not ${listener ? 'logging' : 'answering'}: $waiting';
      stateColor = status.warning;
    } else if (listener) {
      stateLine = 'Logging what the base hears (listening only)';
      stateColor = status.ok;
    } else {
      stateLine = 'Answering pings';
      stateColor = status.ok;
    }
    final strangers = recording ? rec!.strangersLastHour() : null;
    final unreadable = recording ? rec!.unreadableNow() : null;
    final noise = recording ? rec!.noiseFloorDbm : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Base logger')),
      body: WideColumn(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Leave this device at the base, connected to the base node. '
              'It answers each ping from the walker\'s phone with how the '
              'base heard it, so every ping shows both directions: out '
              '(you → base) and back (base → you). It sends nothing else. '
              'While on, it also keeps a base log: every packet the base '
              'hears and how busy the frequency is, to share as a .meshlog '
              'file.',
              style: theme.textTheme.bodyMedium,
            ),
            if (listener)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'MeshCore node: the logger only listens. A link check '
                  'already measures both directions, so it answers nothing '
                  'and sends nothing; it records what the base hears and the '
                  'node\'s own counters.',
                  key: const ValueKey('logger-listener'),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.power, size: 18, color: status.warning),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Keep this device plugged in: the screen stays on while '
                    'the logger runs.',
                    key: const ValueKey('logger-plug-in'),
                    style: TextStyle(color: status.warning),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                  radio.isReady ? Icons.bluetooth_connected : Icons.bluetooth),
              title: Text(radio.isReady
                  ? 'Node: ${radio.displayName}'
                  : 'No node connected'),
              subtitle: Text(radio.isReady
                  ? _nodeRoleLine(ref, radio)
                  : 'Connect to the base node over Bluetooth'),
              trailing: TextButton(
                onPressed: () => showConnectDialog(context),
                child: Text(radio.isReady ? 'Switch' : 'Connect'),
              ),
            ),
            Text(
              stateLine,
              key: const ValueKey('logger-state'),
              style: theme.textTheme.titleMedium?.copyWith(color: stateColor),
            ),
            const SizedBox(height: 8),
            if (on)
              OutlinedButton.icon(
                key: const ValueKey('logger-stop'),
                onPressed: () => logger.stop(),
                icon: const Icon(Icons.stop),
                label: const Text('Stop'),
              )
            else
              FilledButton.icon(
                key: const ValueKey('logger-start'),
                onPressed: _busy ? null : () => _start(logger),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start'),
              ),
            if (!on && logger.stoppedBecause != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  logger.stoppedBecause!,
                  key: const ValueKey('logger-stopped-because'),
                  style: TextStyle(color: status.warning),
                ),
              ),
            if (!on && _refused != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _refused!,
                  key: const ValueKey('logger-refused'),
                  style: TextStyle(color: status.warning),
                ),
              ),
            const Divider(height: 24),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              children: [
                if (!listener)
                  _Stat(
                    key: const ValueKey('logger-answered'),
                    label: 'Pings answered',
                    value: '${logger.answered}',
                  ),
                _Stat(
                  key: const ValueKey('logger-busy'),
                  label: 'Frequency busy',
                  value: stats == null
                      ? '–'
                      : '${stats.channelUtilizationPercent.toStringAsFixed(1)}%',
                ),
                _Stat(
                  key: const ValueKey('logger-strangers'),
                  label: 'Strangers, last hour',
                  value: strangers == null ? '–' : '$strangers',
                ),
                _Stat(
                  key: const ValueKey('logger-unreadable'),
                  label: 'Unreadable',
                  value: unreadable == null
                      ? '–'
                      : '${(unreadable * 100).round()}%',
                ),
                if (noise != null)
                  _Stat(
                    key: const ValueKey('logger-noise'),
                    label: 'Noise floor',
                    value: '$noise dBm',
                  ),
                _Stat(
                  label: 'Base position',
                  value: switch (logger.basePosition?.source.code) {
                    1 => 'this device',
                    2 => 'node GPS',
                    _ => 'unknown',
                  },
                ),
              ],
            ),
            if (recording)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Strangers: nodes heard that aren\'t your test mesh\'s, as '
                  'far as this device knows. Unreadable: the share of what '
                  'the node received that it couldn\'t read, from its own '
                  'counters (about every 15 minutes).',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 16),
            if (!listener)
              Row(
                children: [
                  Expanded(
                    child:
                        Text('Pings heard', style: theme.textTheme.titleSmall),
                  ),
                  if (rows.isNotEmpty)
                    TextButton(
                      onPressed: () => logger.clear(),
                      child: const Text('Clear'),
                    ),
                ],
              ),
            if (rows.isEmpty && !listener)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  on
                      ? 'None yet. Start a session on the walker\'s phone: '
                          'it finds the logger by itself.'
                      : 'None yet.',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            for (final r in listener ? const <LoggedPing>[] : rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  heardPingLine(r,
                      nameOf: (n) => _nodeName(radio, n),
                      relayName: (b) => _relayName(radio, b),
                      now: DateTime.now()),
                  style: theme.readout.value.copyWith(
                    fontSize: 13,
                    color: r.answered ? null : status.warning,
                  ),
                ),
              ),
            const Divider(height: 32),
            Row(
              children: [
                Expanded(
                  child: Text('Base logs', style: theme.textTheme.titleSmall),
                ),
                DropdownButton<int>(
                  key: const ValueKey('logger-size-limit'),
                  value: baseLogLimitMb(ref.read(sharedPreferencesProvider)),
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final mb in baseLogLimitChoicesMb)
                      DropdownMenuItem(
                        value: mb,
                        child: Text(mb >= 1000
                            ? 'Limit ${mb ~/ 1000} GB'
                            : 'Limit $mb MB'),
                      ),
                  ],
                  onChanged: (v) async {
                    if (v == null) return;
                    await ref
                        .read(sharedPreferencesProvider)
                        .setInt(baseLogLimitPref, v);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
            Text(
              'A log stops by itself at its size limit or when this device '
              'has under 1 GB free; nothing is deleted for you. Share a log '
              'to the walker\'s phone (AirDrop or the share sheet) and '
              'import it there.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            BaseLogList(recordingId: recording ? rec!.logId : null),
          ],
        ),
      ),
    );
  }

  String _nodeRoleLine(WidgetRef ref, MeshRadio radio) {
    final role = ref.read(radioRolesProvider).roleOfNode(radio.myNodeId);
    return switch (role) {
      RadioRole.base => 'The base node of your test mesh',
      RadioRole.mobile => 'This is your mobile node, not the base: connect '
          'to the base node',
      _ => 'Make sure this is the node standing at the base',
    };
  }

  static String _nodeName(MeshRadio radio, int num) {
    final n = radio.nodes[num];
    if (n != null && n.longName.isNotEmpty) return n.longName;
    if (n != null && n.shortName.isNotEmpty) return n.shortName;
    return '!${num.toRadixString(16).padLeft(8, '0')}';
  }

  /// The node whose number ends in [byte], when exactly one known node
  /// does (shared spec §2), else null.
  static String? _relayName(MeshRadio radio, int byte) {
    final matches = [
      for (final n in radio.nodes.values)
        if ((n.num & 0xFF) == byte && n.num != radio.myNodeId) n
    ];
    if (matches.length != 1) return null;
    return _nodeName(radio, matches.single.num);
  }
}

/// "#12 from MeshTest Mobile · 2 hops via …3f · SNR −3 dB · 14 s ago".
String heardPingLine(
  LoggedPing r, {
  required String Function(int node) nameOf,
  String? Function(int relayByte)? relayName,
  required DateTime now,
}) {
  final hops = r.hops;
  final String path;
  if (hops == null) {
    path = 'hops unknown';
  } else if (hops == 0) {
    path = 'direct';
  } else {
    final relay = r.relay;
    final via = relay == null
        ? ''
        : ' via ${relayName?.call(relay) ?? '…${relay.toRadixString(16).padLeft(2, '0')}'}';
    path = '$hops hop${hops == 1 ? '' : 's'}$via';
  }
  final ago = now.difference(r.at);
  final when = ago.inSeconds < 60
      ? '${ago.inSeconds.clamp(0, 59)} s ago'
      : ago.inMinutes < 60
          ? '${ago.inMinutes} min ago'
          : '${ago.inHours} h ago';
  return [
    '#${r.seq} from ${nameOf(r.from)}',
    path,
    if (r.snr != null) 'SNR ${formatDb(r.snr!)}',
    when,
    if (!r.answered) 'not answered${r.error == null ? '' : ' (${r.error})'}',
  ].join(' · ');
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        Text(value, style: theme.readout.value),
      ],
    );
  }
}
