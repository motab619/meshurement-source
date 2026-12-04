// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../panel/panel.dart';

/// Short status for the map pill, e.g. "Nodes 62%" or "Pairing… 14s".
String connectProgressLabel(ConnectProgress? p, DateTime now) {
  if (p == null) return 'Connecting…';
  final secs = now.difference(p.stepStartedAt).inSeconds;
  final elapsed = secs >= 5 ? ' ${secs}s' : '';
  return switch (p.state) {
    RadioConnectionState.configuring when p.fraction != null =>
      'Nodes ${(p.fraction! * 100).round()}%',
    RadioConnectionState.configuring
        when p.detail != null && p.step == 'Downloading node list' =>
      'Nodes ${p.detail!.split(' ').first}',
    RadioConnectionState.configuring => 'Reading settings…$elapsed',
    RadioConnectionState.pairing => 'Pairing…$elapsed',
    RadioConnectionState.reconnecting => 'Reconnecting…',
    _ => 'Connecting…$elapsed',
  };
}

/// How long reading the node's settings may show no progress before the
/// note says another app may hold the node. Two apps on one phone share
/// the node's Bluetooth link and each takes part of what the node sends,
/// so neither finishes (field, 2026-12-03: stuck at 40 of 80 nodes with
/// the Meshtastic app open).
const connectStallAfter = Duration(seconds: 12);

/// Advice for a step that's taking a while; null when there's nothing to add.
/// [stalled]: reading settings has shown no progress for [connectStallAfter].
String? connectHint(ConnectProgress p, int secs, {bool stalled = false}) {
  switch (p.state) {
    case RadioConnectionState.connecting:
      return secs >= 8
          ? 'Make sure the node is on and nearby, and close any other app '
              'using it (such as the Meshtastic or MeshCore app).'
          : null;
    case RadioConnectionState.pairing:
      return 'If the phone asks for a PIN, type the one shown on the node\'s '
          'screen (no screen: 123456).';
    case RadioConnectionState.configuring:
      if (stalled) {
        return 'Another app may be using this node. Close the Meshtastic '
            'or MeshCore app (swipe it away) and try again.';
      }
      if (p.step == 'Downloading node list' && secs >= 10) {
        return 'Nodes that have heard many other nodes take longer. This happens '
            'once per connection.';
      }
      return null;
    case RadioConnectionState.reconnecting:
      return 'The app keeps trying until you disconnect.';
    default:
      return null;
  }
}

/// Notices when reading the node's settings stops making progress.
class ConnectStallWatch {
  String? _seen;
  DateTime? _at;

  /// True when [p] is the settings step and it has shown nothing new for
  /// [connectStallAfter]. Call on every rebuild.
  bool stalled(ConnectProgress? p, DateTime now) {
    if (p == null || p.state != RadioConnectionState.configuring) {
      _seen = null;
      _at = null;
      return false;
    }
    final seen = '${p.step}|${p.detail}|${p.fraction}';
    if (seen != _seen || _at == null) {
      _seen = seen;
      _at = now;
    }
    return now.difference(_at!) >= connectStallAfter;
  }
}

/// Live connect progress as a procedure: CONNECT, PAIR, READ SETTINGS
/// with OK / the current step's time / WAIT, the current step's words and
/// counts under it, a bar while the node list downloads, and a NOTE when a
/// step takes a while. While the app reconnects by itself the procedure
/// is one RECONNECTING step with the retry countdown. Ticks once a second.
class ConnectProgressView extends ConsumerStatefulWidget {
  const ConnectProgressView({super.key});

  @override
  ConsumerState<ConnectProgressView> createState() =>
      _ConnectProgressViewState();
}

class _ConnectProgressViewState extends ConsumerState<ConnectProgressView> {
  Timer? _tick;

  final _stall = ConnectStallWatch();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// The procedure's steps, in the order a connect goes through them.
  static const _steps = [
    (RadioConnectionState.connecting, 'Connect'),
    (RadioConnectionState.pairing, 'Pair'),
    (RadioConnectionState.configuring, 'Read settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(connectProgressProvider).valueOrNull;
    final now = DateTime.now();
    final c = PanelColors.of(context);

    if (p != null && p.state == RadioConnectionState.reconnecting) {
      final wait = p.retryAt?.difference(now).inSeconds;
      final status = p.retryAt == null
          ? '${p.step}…'
          : wait != null && wait > 0
              ? 'Lost the Bluetooth link to your node. Retry ${p.attempt} in '
                  '${wait}s'
              : 'Lost the Bluetooth link to your node. Retry ${p.attempt}…';
      final hint = connectHint(p, 0);
      return Column(
        key: const ValueKey('connect-progress'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProcedureList(padded: false, steps: [
            ProcedureStep(
              number: '1',
              label: 'Bluetooth link',
              status: 'Reconnecting',
              statusKind: ProcedureStatus.fix,
              subtitle: status,
            ),
          ]),
          if (hint != null) ...[
            const SizedBox(height: 10),
            PanelNote(text: hint),
          ],
        ],
      );
    }

    final current = p?.state ?? RadioConnectionState.connecting;
    final at = _steps.indexWhere((s) => s.$1 == current);
    final secs = p == null ? 0 : now.difference(p.stepStartedAt).inSeconds;
    final hint = p == null
        ? null
        : connectHint(p, secs, stalled: _stall.stalled(p, now));
    return Column(
      key: const ValueKey('connect-progress'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProcedureList(padded: false, steps: [
          for (var i = 0; i < _steps.length; i++)
            ProcedureStep(
              number: '${i + 1}',
              label: _steps[i].$2,
              status: i < at
                  ? 'OK'
                  : i == at
                      ? (p?.fraction != null
                          ? '${(p!.fraction! * 100).round()} %'
                          : '$secs s')
                      : 'Wait',
              statusKind: i < at
                  ? ProcedureStatus.ok
                  : i == at
                      ? ProcedureStatus.info
                      : ProcedureStatus.wait,
              subtitle: i == at
                  ? [
                      p == null ? 'Connecting…' : '${p.step}…',
                      if (p?.detail != null) p!.detail!,
                    ].join(' · ')
                  : null,
              action: i == at &&
                      p != null &&
                      current == RadioConnectionState.configuring
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(1),
                        child: LinearProgressIndicator(
                          value: p.fraction,
                          minHeight: 4,
                          color: c.display,
                          backgroundColor: c.hairline,
                        ),
                      ),
                    )
                  : null,
            ),
        ]),
        if (hint != null) ...[
          const SizedBox(height: 10),
          PanelNote(text: hint),
        ],
      ],
    );
  }
}
