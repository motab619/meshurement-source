// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../../services/radio_roles.dart';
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

/// Small buttons above the Live map's locate button: "I'm at this relay"
/// whenever the test mesh has relays (placing them comes before the walk),
/// and "Trace route now" while a Meshtastic session records.
class TestMeshFabs extends ConsumerWidget {
  const TestMeshFabs({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final relays = ref.watch(radioRolesProvider).relays;
    final session = ref.watch(activeSessionProvider).valueOrNull;
    final meshtasticSession =
        session != null && session.protocol == RadioProtocol.meshtastic.name;
    final meshCoreSession = session != null && !meshtasticSession;
    final tracer = ref.watch(traceRouteNowProvider);
    final buttons = <Widget>[
      if (relays.isNotEmpty && !meshCoreSession)
        FloatingActionButton.small(
          key: const ValueKey('im-at-relay'),
          heroTag: 'im-at-relay',
          tooltip: "I'm at this relay",
          onPressed: () => _pinRelay(context, ref, relays),
          child: const Icon(Icons.push_pin_outlined),
        ),
      if (meshtasticSession)
        FloatingActionButton.small(
          key: const ValueKey('trace-route-now'),
          heroTag: 'trace-route-now',
          tooltip: 'Trace route now',
          onPressed: tracer.running ? null : () => _trace(context, ref),
          child: tracer.running
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.route),
        ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final b in buttons) ...[b, const SizedBox(height: 8)],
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
