// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/database/network_queries.dart';
import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../../services/radio_roles.dart';
import '../panel/panel.dart';
import '../panel_screens/live/live_chrome.dart';
import 'ping_dots.dart';

// The Live map's test mesh controls (requirements §2, §3, §5): the relays'
// pins, "I'm at this relay" and "Trace route now".

/// Pin colour of the relay at [i] in Node Setup's list (the order sessions
/// record them in, so the map detail uses the same colours).
Color relayPinColour(int i) => relayPalette[i % relayPalette.length];

/// The relays of the test mesh where they were last placed (their own GPS
/// or a pin).
class RelayPinsLayer extends ConsumerWidget {
  const RelayPinsLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final relays = ref.watch(radioRolesProvider).relays;
    return MarkerLayer(markers: [
      for (final (i, r) in relays.indexed)
        if (r.hasPosition)
          relayPinMarker(
            key: ValueKey('live-relay-pin-${r.nodeNum}'),
            at: LatLng(r.lat!, r.lon!),
            name: r.name.isNotEmpty ? r.name : r.label,
            colour: relayPinColour(i),
          ),
    ]);
  }
}

/// Link test keys above the Live map's locate key: "I'm at this relay"
/// whenever the test mesh has relays (placing them comes before the walk)
/// and no Survey or MeshCore session records, and "Trace route now" while a
/// Meshtastic Link test session records. A Survey shows neither: it has no
/// base node to trace to and no test mesh relays (audit bug 4).
///
/// Panel hard keys with a label, like the other Live keys.
class TestMeshFabs extends ConsumerWidget {
  const TestMeshFabs({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final relays = ref.watch(radioRolesProvider).relays;
    final session = ref.watch(activeSessionProvider).valueOrNull;
    final linkTest = session != null && !session.isNetwork;
    final meshtasticLinkTest =
        linkTest && session.protocol == RadioProtocol.meshtastic.name;
    // Before a session the relays can be placed; once one records, only a
    // Meshtastic Link test has test mesh relays.
    final relaysApply = session == null || meshtasticLinkTest;
    final tracer = ref.watch(traceRouteNowProvider);
    final c = PanelColors.of(context);
    final buttons = <Widget>[
      if (relays.isNotEmpty && relaysApply)
        _LabelledKey(
          key: const ValueKey('im-at-relay'),
          label: 'AT RELAY',
          tooltip: "I'm at this relay",
          icon: const Icon(Icons.push_pin_outlined),
          onPressed: () => _pinRelay(context, ref, relays),
        ),
      if (meshtasticLinkTest)
        _LabelledKey(
          key: const ValueKey('trace-route-now'),
          label: 'TRACE',
          tooltip: 'Trace route now',
          led: tracer.running,
          onPressed: tracer.running ? null : () => _trace(context, ref),
          icon: tracer.running
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: c.legend))
              : const Icon(Icons.route),
        ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final b in buttons) ...[b, const SizedBox(height: 10)],
      ],
    );
  }

  /// Drop a pin for the relay the phone is standing at (asks which one when
  /// there are several).
  Future<void> _pinRelay(
      BuildContext context, WidgetRef ref, List<RelayNode> relays) async {
    final messenger = ScaffoldMessenger.of(context);
    final fix = ref.read(gpsServiceProvider).lastPosition;
    if (fix == null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('No GPS fix yet. Wait for the blue dot, then try '
              'again.')));
      return;
    }
    final relay = relays.length == 1
        ? relays.single
        : await showModalBottomSheet<RelayNode>(
            context: context,
            showDragHandle: true,
            builder: (sheet) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ListTile(
                    title: Text('Which relay are you standing at?'),
                    subtitle: Text("Its pin goes where you are now."),
                  ),
                  for (final (i, r) in relays.indexed)
                    ListTile(
                      key: ValueKey('pick-relay-${r.nodeNum}'),
                      leading: Icon(Icons.settings_input_antenna,
                          color: relayPinColour(i)),
                      title: Text(r.name.isNotEmpty ? r.name : r.label),
                      subtitle:
                          Text(r.positionSource == RelayPositionSource.nodeGps
                              ? 'Placed by its own GPS'
                              : r.hasPosition
                                  ? 'Pinned'
                                  : 'Not placed yet'),
                      onTap: () => Navigator.of(sheet).pop(r),
                    ),
                ],
              ),
            ),
          );
    if (relay == null) return;
    await ref
        .read(sessionRelayTrackerProvider)
        .pinHere(relay.nodeNum, fix.latitude, fix.longitude);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(
              'Pinned ${relay.name.isNotEmpty ? relay.name : relay.label} here.')));
  }

  Future<void> _trace(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final session = ref.read(activeSessionProvider).valueOrNull;
    final tracer = ref.read(traceRouteNowProvider);
    final why = tracer.blocker(session);
    if (why != null) {
      messenger.showSnackBar(SnackBar(content: Text(why)));
      return;
    }
    final run = await tracer.run(session!);
    if (!context.mounted) return;
    if (run == null) {
      messenger.showSnackBar(
          const SnackBar(content: Text('This session has no base node.')));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Trace route', style: Theme.of(sheet).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(run.text, key: const ValueKey('trace-route-result')),
              const SizedBox(height: 8),
              Text(
                  'Each number is how well that node heard the one before '
                  'it. Saved with the session.',
                  style: Theme.of(sheet).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// A Live hard key with an icon and a short panel label under it (56 pt,
/// the Live screen's key size).
class _LabelledKey extends StatelessWidget {
  const _LabelledKey({
    super.key,
    required this.label,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.led,
  });

  final String label;
  final String tooltip;
  final Widget icon;
  final VoidCallback? onPressed;
  final bool? led;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return LiveHardKey(
      semanticLabel: tooltip,
      tooltip: tooltip,
      onPressed: onPressed,
      led: led,
      minSize: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      // One width for every labelled key, so the column lines up.
      child: SizedBox(
        width: 60,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: PanelText.silkscreen(context, color: c.legend)
                      .copyWith(fontSize: 9, letterSpacing: 0.8, height: 1)),
            ),
          ],
        ),
      ),
    );
  }
}
