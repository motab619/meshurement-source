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
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';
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
    final c = PanelColors.of(context);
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
      stateColor = c.muted;
    } else if (waiting != null) {
      stateLine = 'On, not ${listener ? 'logging' : 'answering'}: $waiting';
      stateColor = c.fix;
    } else if (listener) {
      stateLine = 'Logging what the base hears (listening only)';
      stateColor = c.ok;
    } else {
      stateLine = 'Answering pings';
      stateColor = c.ok;
    }
    final strangers = recording ? rec!.strangersLastHour() : null;
    final unreadable = recording ? rec!.unreadableNow() : null;
    final noise = recording ? rec!.noiseFloorDbm : null;

    Widget tile(Key? key, String label, String value) =>
        ReadoutTile(key: key, label: label, value: value, lcd: on);

    return Scaffold(
      appBar: AppBar(title: const Text('Base logger')),
      body: PanelControlsTheme(
        child: PanelPage(
          children: [
            PanelSection(
              title: 'Base logger',
              right: !on
                  ? 'Off'
                  : waiting != null
                      ? 'Waiting'
                      : 'On',
              dividers: false,
              children: [
                Gutter(Text(
                  'Leave this device at the base, connected to the base '
                  'node. It answers each ping from the walker\'s phone with '
                  'how the base heard it, so every ping shows both '
                  'directions: out (you → base) and back (base → you). It '
                  'sends nothing else, and keeps a base log of what the base '
                  'hears, to share as a .meshlog file.',
                  style: PanelText.body(context),
                )),
                if (listener)
                  const Padding(
                    padding:
                        EdgeInsets.fromLTRB(panelGutter, 10, panelGutter, 0),
                    child: KeyedNote(
                      textKey: ValueKey('logger-listener'),
                      title: 'MeshCore',
                      text: 'MeshCore node: the logger only listens. A link '
                          'check already measures both directions, so it '
                          'answers nothing and sends nothing; it records what '
                          'the base hears and the node\'s own counters.',
                    ),
                  ),
                const SizedBox(height: 12),
                const Gutter(KeyedNote(
                  textKey: ValueKey('logger-plug-in'),
                  kind: PanelNoteKind.caution,
                  text: 'Keep this device plugged in: the screen stays on '
                      'while the logger runs.',
                )),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: panelGutter),
                  leading: KeyLed(on: radio.isReady, color: c.ok),
                  title: Text(
                      radio.isReady
                          ? 'Node: ${radio.displayName}'
                          : 'No node connected',
                      style: panelRowTitle(context)),
                  subtitle: Text(
                      radio.isReady
                          ? _nodeRoleLine(ref, radio)
                          : 'Connect to the base node over Bluetooth',
                      style: PanelText.body(context)),
                  trailing: TextButton(
                    onPressed: () => showConnectDialog(context),
                    child: Text(radio.isReady ? 'Switch' : 'Connect'),
                  ),
                ),
                Gutter(Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: KeyLed(on: on, color: stateColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        stateLine,
                        key: const ValueKey('logger-state'),
                        style: PanelText.legend(context,
                                size: 16, color: on ? stateColor : c.legend)
                            .copyWith(letterSpacing: 0.4),
                      ),
                    ),
                  ],
                )),
                const SizedBox(height: 14),
                Gutter(on
                    ? OutlinedButton.icon(
                        key: const ValueKey('logger-stop'),
                        onPressed: () => logger.stop(),
                        icon: const Icon(Icons.stop),
                        label: const Text('Stop'),
                      )
                    : FilledButton.icon(
                        key: const ValueKey('logger-start'),
                        onPressed: _busy ? null : () => _start(logger),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Start'),
                      )),
                if (!on && logger.stoppedBecause != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        panelGutter, 10, panelGutter, 0),
                    child: KeyedNote(
                      textKey: const ValueKey('logger-stopped-because'),
                      kind: PanelNoteKind.caution,
                      title: 'Stopped',
                      text: logger.stoppedBecause!,
                    ),
                  ),
                if (!on && _refused != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        panelGutter, 10, panelGutter, 0),
                    child: KeyedNote(
                      textKey: const ValueKey('logger-refused'),
                      kind: PanelNoteKind.caution,
                      title: 'Not started',
                      text: _refused!,
                    ),
                  ),
              ],
            ),
            PanelSection(
              title: 'Readouts',
              dividers: false,
              children: [
                Gutter(TileGrid(
                  children: [
                    if (!listener)
                      tile(const ValueKey('logger-answered'), 'Pings answered',
                          '${logger.answered}'),
                    tile(
                        const ValueKey('logger-busy'),
                        'Frequency busy',
                        stats == null
                            ? '–'
                            : '${stats.channelUtilizationPercent.toStringAsFixed(1)}%'),
                    tile(
                        const ValueKey('logger-strangers'),
                        'Strangers, last hour',
                        strangers == null ? '–' : '$strangers'),
                    tile(
                        const ValueKey('logger-unreadable'),
                        'Unreadable',
                        unreadable == null
                            ? '–'
                            : '${(unreadable * 100).round()}%'),
                    if (noise != null)
                      tile(const ValueKey('logger-noise'), 'Noise floor',
                          '$noise dBm'),
                    tile(
                        null,
                        'Base position',
                        switch (logger.basePosition?.source.code) {
                          1 => 'this device',
                          2 => 'node GPS',
                          _ => 'unknown',
                        }),
                  ],
                )),
                if (recording)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        panelGutter, 10, panelGutter, 0),
                    child: Text(
                      'Strangers: nodes heard that aren\'t your test mesh\'s, '
                      'as far as this device knows. Unreadable: the share of '
                      'what the node received that it couldn\'t read, from '
                      'its own counters (about every 15 minutes).',
                      style: PanelText.body(context, color: c.muted)
                          .copyWith(fontSize: 12.5),
                    ),
                  ),
              ],
            ),
            if (!listener)
              PanelSection(
                title: 'Pings heard',
                right: rows.isEmpty ? null : '${rows.length}',
                dividers: false,
                children: [
                  if (rows.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: panelGutter - 8),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => logger.clear(),
                          child: const Text('Clear'),
                        ),
                      ),
                    ),
                  if (rows.isEmpty)
                    Gutter(Text(
                      on
                          ? 'None yet. Start a session on the walker\'s phone: '
                              'it finds the logger by itself.'
                          : 'None yet.',
                      style: PanelText.body(context, color: c.muted),
                    )),
                  for (final r in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: panelGutter, vertical: 3),
                      child: Text(
                        heardPingLine(r,
                            nameOf: (n) => _nodeName(radio, n),
                            relayName: (b) => _relayName(radio, b),
                            now: DateTime.now()),
                        style: PanelText.value(context,
                                size: 12.5,
                                color: r.answered ? c.display : c.fix)
                            .copyWith(fontWeight: FontWeight.w400),
                      ),
                    ),
                ],
              ),
            PanelSection(
              title: 'Base logs',
              dividers: false,
              children: [
                Gutter(Row(
                  children: [
                    Expanded(
                        child:
                            Text('Size limit', style: panelRowTitle(context))),
                    DropdownButton<int>(
                      key: const ValueKey('logger-size-limit'),
                      value:
                          baseLogLimitMb(ref.read(sharedPreferencesProvider)),
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final mb in baseLogLimitChoicesMb)
                          DropdownMenuItem(
                            value: mb,
                            child: Text(
                                mb >= 1000
                                    ? 'Limit ${mb ~/ 1000} GB'
                                    : 'Limit $mb MB',
                                style: PanelText.value(context, size: 13)),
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
                )),
                Gutter(Text(
                  'A log stops by itself at its size limit or when this '
                  'device has under 1 GB free; nothing is deleted for you. '
                  'Share a log to the walker\'s phone (AirDrop or the share '
                  'sheet) and import it there.',
                  style: PanelText.body(context, color: c.muted)
                      .copyWith(fontSize: 12.5),
                )),
                Gutter(BaseLogList(recordingId: recording ? rec!.logId : null)),
              ],
            ),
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
