// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/radio/mesh_radio.dart';
import '../../../providers.dart';
import '../../../services/gps_service.dart';
import '../../../utils/link_margin.dart';
import '../../panel/panel.dart';
import '../../widgets/connection_banner.dart' show showConnectDialog;

/// The start panel's display: the connected node's frequency (when known),
/// name, channel and range setting, Bluetooth and GPS lamps, and an
/// S-meter of the last packet heard.
class NodeLcd extends ConsumerWidget {
  const NodeLcd({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radio = ref.watch(meshRadioProvider);
    final linkReady = ref.watch(meshLinkStateProvider).valueOrNull ==
        RadioConnectionState.ready;
    final gps = ref.watch(gpsStatusProvider).valueOrNull ??
        ref.read(gpsServiceProvider).state;
    final gpsOn = gps.status == GpsStatus.fix;
    final lamps = [
      Lamp(
          label: 'BLE',
          on: linkReady,
          semanticValue: linkReady ? 'connected' : 'not connected'),
      Lamp(label: 'GPS', on: gpsOn, semanticValue: gpsOn ? 'fix' : 'no fix'),
    ];
    if (!linkReady) {
      // With no node, the display itself is the way to connect one (Andy
      // 2026-11-30: a separate key was more than it needs).
      return Semantics(
        button: true,
        label: 'No node. Connect a node',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('start-connect-node'),
          behavior: HitTestBehavior.opaque,
          onTap: () => showConnectDialog(context),
          child: LcdReadout(
            key: const ValueKey('start-node-lcd'),
            big: 'No node',
            lines: const [LcdLine('Tap', 'to connect')],
            lamps: lamps,
          ),
        ),
      );
    }
    final meshCore = radio.protocol == RadioProtocol.meshcore;
    final freq = radio.radioSettings?.frequencyMHz;
    final channelName = radio.primaryChannelName;
    final channel = meshCore
        ? (radio.regionName.isEmpty ? 'MeshCore' : radio.regionName)
        : (channelName.isEmpty ? 'Default' : channelName);
    final preset = radio.currentPreset?.displayName;
    final event = ref.watch(liveSignalProvider).valueOrNull;
    final margin = event == null
        ? null
        : MarginScale.of(radio.currentPreset)
            .marginDb(snr: event.rxSnr, rssi: event.rxRssi);
    return LcdReadout(
      key: const ValueKey('start-node-lcd'),
      big: freq == null ? null : formatFrequencyMHz(freq),
      bigUnit: freq == null ? null : 'MHz',
      lines: [
        LcdLine('Node', radio.displayName),
        LcdLine('Ch', [channel, if (preset != null) preset].join(' · ')),
      ],
      lamps: lamps,
      child: SMeter.margin(
        marginDb: margin,
        semanticLabel: margin == null
            ? 'Last packet: none yet'
            : 'Last packet: ${margin.round()} dB margin',
      ),
    );
  }
}
