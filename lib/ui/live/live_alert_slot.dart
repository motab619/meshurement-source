// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// OWNER: package B (Live screen shell).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;

import '../../providers.dart';
import '../../services/diag_log.dart';
import '../../services/live/live_alert.dart';
import '../../utils/user_errors.dart';
import '../panel/panel.dart';
import '../panel_screens/live/live_chrome.dart';
import '../screens/radio_setup_screen.dart';
import 'shell/live_shell_state.dart';

/// The Live screen's one alert slot: the highest-priority [LiveAlert]
/// ([liveAlertProvider]) as one card, nothing at all (zero height) when
/// all is well. The level word leads its title (WARNING red, CAUTION
/// amber, NOTE neutral), then one sentence and the alert's keys. When
/// more alerts are active a "+N" key opens the list ([liveAlertsProvider]).
///
/// It replaces the Live map's separate banners (settings differ, old key,
/// another node, base logger stopped, base moving with you, Bluetooth link
/// lost); every key they had is here.
class LiveAlertSlot extends ConsumerWidget {
  const LiveAlertSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alert = ref.watch(liveAlertProvider);
    if (alert == null) return const SizedBox.shrink();
    final more = ref.watch(liveAlertsProvider).length - 1;
    return LiveAlertCard(
      alert: alert,
      more: more > 0 ? more : 0,
      onMore: more > 0 ? () => showLiveAlertList(context) : null,
    );
  }
}

/// The level word the slot puts before an alert's title.
String liveAlertWord(LiveAlertLevel level) => switch (level) {
      LiveAlertLevel.red => 'Warning',
      LiveAlertLevel.amber => 'Caution',
      LiveAlertLevel.neutral => 'Note',
    };

/// One alert as a card: level word + title, the sentence, its keys
/// (wired with [runLiveAlertAction]) and, for a dismissible one, a close
/// key. [more] > 0 adds the "+N" key ([onMore]).
class LiveAlertCard extends ConsumerWidget {
  const LiveAlertCard({
    super.key,
    required this.alert,
    this.more = 0,
    this.onMore,
  });

  final LiveAlert alert;
  final int more;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final keys = [
      for (final a in alert.actions)
        if (a != LiveAlertAction.dismiss)
          PanelButton(
            key: ValueKey('live-alert-${a.name}'),
            label: liveAlertActionLabel(alert, a),
            // The main key in the accent ink, the others plain.
            color: a == alert.action ? null : c.body,
            onPressed: () => runLiveAlertAction(context, ref, alert, a),
          ),
      if (onMore != null)
        PanelButton(
          key: const ValueKey('live-alert-more'),
          label: '+$more more',
          color: c.body,
          onPressed: onMore,
        ),
    ];
    // Red and amber boxed like the kit's WARNING / CAUTION notes; a NOTE
    // is neutral (silkscreen ink, no box): it is news, not trouble.
    final (Color colour, bool boxed) = switch (alert.level) {
      LiveAlertLevel.red => (c.danger, true),
      LiveAlertLevel.amber => (c.accentInk, true),
      LiveAlertLevel.neutral => (c.silkscreen, false),
    };
    final dismissible = alert.actions.contains(LiveAlertAction.dismiss);
    final caption =
        '${liveAlertWord(alert.level)} · ${alert.title}'.toUpperCase();
    final note = Semantics(
      liveRegion: true,
      child: MergeSemantics(
        child: Container(
          decoration: BoxDecoration(
            color: boxed ? colour.withValues(alpha: 0.07) : null,
            border: Border(
              left: BorderSide(color: colour, width: 3),
              top: boxed ? BorderSide(color: colour) : BorderSide.none,
              right: boxed ? BorderSide(color: colour) : BorderSide.none,
              bottom: boxed ? BorderSide(color: colour) : BorderSide.none,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(11, 7, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(caption,
                  style: PanelText.silkscreen(context, color: colour).copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2)),
              const SizedBox(height: 3),
              Text(alert.text, style: PanelText.body(context)),
            ],
          ),
        ),
      ),
    );
    return LiveStrip(
      key: ValueKey('live-alert-${alert.id.name}'),
      padding: const EdgeInsets.all(6),
      frame: alert.level == LiveAlertLevel.red ? c.danger : c.edge,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: note),
              if (dismissible) ...[
                const SizedBox(width: 6),
                LiveHardKey(
                  key: const ValueKey('live-alert-close'),
                  semanticLabel: 'Dismiss',
                  tooltip: 'Dismiss',
                  onPressed: () => dismissLiveAlert(ref.read, alert),
                  child: Icon(Icons.close, size: 18, color: c.body),
                ),
              ],
            ],
          ),
          if (keys.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: keys,
              ),
            ),
        ],
      ),
    );
  }
}

/// What a key of [alert] says.
String liveAlertActionLabel(LiveAlert alert, LiveAlertAction a) => switch (a) {
      LiveAlertAction.openNodeSetup => alert.id == LiveAlertId.settingsDiffer
          ? 'Fix in Node Setup'
          : 'Open Node Setup',
      LiveAlertAction.stopAndTrim => 'Stop & trim',
      LiveAlertAction.stopOnly => 'Stop only',
      LiveAlertAction.keepGoing => 'Keep going',
      LiveAlertAction.dismiss => 'Dismiss',
      LiveAlertAction.retryConnect => 'Reconnect',
      LiveAlertAction.openLocationSettings => 'Location settings',
      LiveAlertAction.switchBaseToTelemetry => 'Switch to telemetry beacon',
    };

/// Do [action] of [alert]: navigation for Node Setup and the location
/// settings, the ride-along stop with its snackbar (and the map's dots
/// redrawn after a trim), everything else through
/// [performLiveAlertAction].
Future<void> runLiveAlertAction(BuildContext context, WidgetRef ref,
    LiveAlert alert, LiveAlertAction action) async {
  switch (action) {
    case LiveAlertAction.openNodeSetup:
      await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const RadioSetupScreen()));
      return;
    case LiveAlertAction.openLocationSettings:
      await Geolocator.openLocationSettings();
      return;
    case LiveAlertAction.stopAndTrim:
    case LiveAlertAction.stopOnly:
      final trim = action == LiveAlertAction.stopAndTrim;
      final messenger = ScaffoldMessenger.maybeOf(context);
      final sessionId = ref.read(sessionManagerProvider).activeSession?.id;
      final reload = ref.read(liveDotsReloadProvider.notifier);
      DiagLog.instance.log('rideAlong', trim ? 'stop & trim' : 'stop only');
      final dropped = await endRideAlongSession(ref.read, trim: trim);
      if (!trim || sessionId == null) {
        messenger
            ?.showSnackBar(const SnackBar(content: Text('Session stopped')));
        return;
      }
      DiagLog.instance.log('rideAlong', 'trimmed ($dropped received)');
      reload.state = sessionId;
      messenger?.showSnackBar(SnackBar(
          content: Text('Session stopped; '
              '${dropped == 1 ? '1 point' : '$dropped points'} dropped')));
      return;
    case LiveAlertAction.switchBaseToTelemetry:
      // Over Bluetooth to the base: works only near it.
      final messenger = ScaffoldMessenger.maybeOf(context);
      String text;
      try {
        await performLiveAlertAction(ref.read, alert, action);
        text = 'Done. The base restarts and the beacon returns shortly.';
      } catch (e) {
        text = '${userMessage(e)} Try again when you are back at the base.';
      }
      messenger?.showSnackBar(SnackBar(content: Text(text)));
      return;
    default:
      await performLiveAlertAction(ref.read, alert, action);
  }
}

/// Every active alert, highest first, in a sheet (the slot's "+N").
Future<void> showLiveAlertList(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PanelColors.of(context).face,
      builder: (_) => const _AlertList(),
    );

class _AlertList extends ConsumerWidget {
  const _AlertList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(liveAlertsProvider);
    return SafeArea(
      child: ListView(
        key: const ValueKey('live-alert-list'),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
        children: [
          Silkscreen(
              alerts.length == 1 ? '1 alert' : '${alerts.length} alerts'),
          const SizedBox(height: 10),
          if (alerts.isEmpty)
            Text('All clear.', style: PanelText.body(context)),
          for (final a in alerts) ...[
            LiveAlertCard(alert: a),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
