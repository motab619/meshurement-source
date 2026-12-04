// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/radio/mesh_radio.dart';
import '../../../providers.dart';
import '../../../services/diag_log.dart';
import '../../../services/radio_profile_service.dart';
import '../../../data/database/network_queries.dart';
import '../../../utils/user_errors.dart';
import '../../screens/coverage_map_detail_screen.dart';
import '../../screens/network_map_detail_screen.dart';
import '../../theme/app_theme.dart';

// Ending a recording, shared by the details sheet's END SESSION key and
// the Live screen's END key (live view 1.1): one confirm dialog, one
// follow-up about the base's beacon, one "last session" report offer.

/// The Link test that was just ended on this phone: the start panel
/// offers its verdict and field report (`ended-session-report`) until a
/// new session starts or the offer is closed. Null = nothing to offer.
/// A Survey sets nothing (it has no base report).
final endedSessionIdProvider = StateProvider<int?>((ref) => null);

/// Opens a finished session's results over the Live screen: its map's
/// screen (a Survey map leads with the written summary; a Link test map
/// lists the session on top). Null = stay where you are (tests).
typedef SessionResultsOpener = void Function(
    NavigatorState navigator, CoverageMap map);

final sessionResultsOpenerProvider = Provider<SessionResultsOpener?>((ref) {
  return (navigator, map) {
    // Close the details sheet (or anything else over Live) first.
    navigator.popUntil((route) => route.isFirst);
    unawaited(navigator.push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'session-results'),
      builder: (_) => map.isNetwork
          ? NetworkMapDetailScreen(map: map)
          : CoverageMapDetailScreen(map: map),
    )));
  };
});

/// A session is being ended now (the END keys grey out meanwhile).
final endingSessionProvider = StateProvider<bool>((ref) => false);

/// Ask "End session?" and, on End, end the recording ([endSession]).
/// Returns true when the session was ended. Safe to call with no sheet
/// open: everything after the dialog goes through [ref] and the
/// [ScaffoldMessenger] found from [context] before the await.
Future<bool> confirmAndEndSession(BuildContext context, WidgetRef ref) async {
  if (ref.read(endingSessionProvider)) return false;
  final status = context.status;
  final end = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('End session?'),
      content: const Text('The session ends; its data is kept.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Continue session'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: status.danger,
            foregroundColor: status.onDanger,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('End'),
        ),
      ],
    ),
  );
  if (end != true || !context.mounted) return false;
  await endSession(context, ref);
  return true;
}

/// End the recording now, without asking: the session manager ends it,
/// a Link test becomes the [endedSessionIdProvider] offer, and when the
/// base keeps sending its beacon a snackbar offers to stop it (asked
/// again before anything is sent to the base).
Future<void> endSession(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final navigator = Navigator.maybeOf(context);
  final db = ref.read(databaseProvider);
  final open = ref.read(sessionResultsOpenerProvider);
  final service = ref.read(radioProfileServiceProvider);
  final beaconOn = ref.read(radioRolesProvider).baseBeacon;
  final meshCore =
      ref.read(meshRadioProvider).protocol == RadioProtocol.meshcore;
  final ending = ref.read(activeSessionProvider).valueOrNull;
  final endingId = ending?.id;
  // A network drive has no base: no base report, no beacon to stop.
  final network = ending?.isNetwork ?? false;
  final busy = ref.read(endingSessionProvider.notifier);
  final ended = ref.read(endedSessionIdProvider.notifier);
  busy.state = true;
  try {
    await ref.read(sessionManagerProvider).endSession();
    if (!network) ended.state = endingId;
  } finally {
    busy.state = false;
  }
  // A finished test opens its results (Andy, 2026-12-01: "after I
  // complete a test I expect to see a summary"): the Survey map with its
  // written summary, or the Link test's map with the session on top.
  final mapId = ending?.coverageMapId;
  if (mapId != null && navigator != null && navigator.mounted) {
    final map = await db.getCoverageMap(mapId);
    if (map != null && navigator.mounted) open?.call(navigator, map);
  }
  if (network) return;
  // The base keeps sending (airtime, battery) until told to stop. A
  // pulled beacon (MeshCore) stops with the session.
  if (!meshCore &&
      beaconOn != null &&
      beaconOn.kind != BeaconKind.none &&
      beaconOn.kind != BeaconKind.trace &&
      beaconOn.intervalSec > 0) {
    _showTimed(
      messenger,
      SnackBar(
        duration: const Duration(seconds: 12),
        showCloseIcon: true,
        content: const Text('The base is still sending its beacon.'),
        action: SnackBarAction(
          label: 'Stop beacon…',
          onPressed: () => _confirmStopBaseBeacon(messenger, service),
        ),
      ),
    );
  }
}

/// Show [bar] and make sure it goes away after its duration. With an
/// action, Flutter keeps a snackbar up for ever when iOS accessibility
/// navigation is on (VoiceOver, Switch Control, Full Keyboard Access),
/// and a stuck "Stop it" bar covers the Settings rows.
void _showTimed(ScaffoldMessengerState? messenger, SnackBar bar) {
  final shown = messenger?.showSnackBar(bar);
  if (shown == null) return;
  Future<void>.delayed(bar.duration, shown.close);
}

/// "Stop it" on a passing snackbar read like "dismiss this" and switched
/// the base's beacon off with one tap (bench, 2026-10-26: the next
/// sessions then ran with no beacon and nothing said so). Ask first.
Future<void> _confirmStopBaseBeacon(
    ScaffoldMessengerState? messenger, RadioProfileService service) async {
  final ctx = messenger?.context;
  if (ctx == null || !ctx.mounted) return;
  final stop = await showDialog<bool>(
    context: ctx,
    builder: (ctx) => AlertDialog(
      title: const Text('Stop the base beacon?'),
      content: const Text(
          'The base keeps sending its beacon until told to stop. Stopping '
          'saves its battery and airtime, but the next session records '
          'nothing from the base until the beacon is started again '
          '(Node Setup, or the beacon card when connected to the base).'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep it on')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Stop beacon')),
      ],
    ),
  );
  if (stop == true) await _stopBaseBeacon(messenger, service);
}

/// Stop the base's beacon over a temporary connection to it. The error,
/// if any, stays up long enough to read and offers a retry (the usual
/// cause is the base being out of Bluetooth range).
Future<void> _stopBaseBeacon(
    ScaffoldMessengerState? messenger, RadioProfileService service) async {
  try {
    await service.stopBaseBeacon();
    messenger
        ?.showSnackBar(const SnackBar(content: Text('Base beacon stopped.')));
  } catch (e) {
    DiagLog.instance.log('beacon', 'stop base beacon failed: $e');
    _showTimed(
      messenger,
      SnackBar(
        duration: const Duration(seconds: 15),
        showCloseIcon: true,
        content: Text('Couldn\'t stop the base beacon: ${userMessage(e)} '
            'The phone needs to be within Bluetooth range of the base.'),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: () => _stopBaseBeacon(messenger, service),
        ),
      ),
    );
  }
}
