// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/radio/hop_probe.dart' show ProbeMode;
import '../../../data/radio/mesh_radio.dart';
import '../../../providers.dart';
import '../../../services/base_logger_providers.dart';
import '../../../services/gps_service.dart';
import '../../../services/live_activity_service.dart';
import '../../../services/ping_tries.dart';
import '../../../services/pro_entitlement.dart';
import '../../../services/rig_math.dart';
import '../../../services/session_radio_settings.dart';
import '../../../utils/app_info.dart';
import '../../../utils/constants.dart';
import '../../../utils/platform_text.dart';
import '../../layout/window_class.dart';
import '../../panel/panel.dart';
import '../../panel_screens/start/start_kit.dart';
import '../../protocol_text.dart';
import '../../screens/pro_paywall_screen.dart';
import '../../theme/app_theme.dart';
import '../../widgets/radio_stats_readout.dart';
import '../../widgets/session_radios.dart';
import '../../widgets/session_stats_grid.dart';
import '../../widgets/signal_charts_panel.dart';
import 'details_parts.dart';
import 'live_details_content.dart' show LiveDetailsFocus, LiveDetailsFocusScope;

/// The pref that keeps the Signal section open or shut.
const signalSectionPrefKey = 'live_details_signal_open';

/// "16:08".
String hhmm(DateTime t) {
  final l = t.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:'
      '${l.minute.toString().padLeft(2, '0')}';
}

/// Mesh node number of a recording session's base node: its own, else
/// (sessions from before schema v8) its map's.
int? sessionBaseNum(WidgetRef ref, Session session) {
  final maps = ref.watch(coverageMapsProvider).valueOrNull ?? const [];
  final nodes = ref.watch(nodesProvider).valueOrNull ?? const [];
  final localId = session.baseNodeId ??
      maps
          .where((m) => m.id == session.coverageMapId)
          .map((m) => m.baseNodeId)
          .firstOrNull;
  return nodes.where((n) => n.id == localId).map((n) => n.nodeId).firstOrNull;
}

/// The details sheet's body for a recording Link test, sections 2 to 8:
/// this session's totals, the signal charts, airtime and channel, the
/// nodes, "Trace route now" results and the folded setup. No last-signal
/// readout, no "base heard" lamp and no status (pings paused, beacon off,
/// beacon timed out): those are the Live screen's alert slot's.
class LinkTestDetails extends ConsumerWidget {
  const LinkTestDetails({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final meshCore = sessionProtocol(session) == RadioProtocol.meshcore;
    final maps = ref.watch(coverageMapsProvider).valueOrNull ?? const [];
    final mapName = maps
            .where((m) => m.id == session.coverageMapId)
            .map((m) => m.name)
            .firstOrNull ??
        '';
    final gps = ref.watch(gpsStatusProvider).valueOrNull ??
        ref.read(gpsServiceProvider).state;
    final baseNum = sessionBaseNum(ref, session);
    final liveActivityProblem = LiveActivityService.deviceSupported &&
        ref.watch(liveActivityProblemProvider).valueOrNull != null;
    final wide = WindowClass.of(context).isWide;

    Widget line(String text, {bool problem = false, Key? key, Color? color}) =>
        PanelLine(text, key: key, color: color ?? (problem ? c.fix : c.muted));

    // Our estimate charges one send per ping; say so when they retry.
    final tries = session.pingIntervalSec > 0
        ? sessionPingTries(
            session,
            ref
                    .watch(sessionPingsProvider(
                        (mapId: session.coverageMapId, sessionId: session.id)))
                    .valueOrNull ??
                const <PingResult>[])
        : null;

    // ── 2. This session ──
    final lines = <Widget>[
      // The GPS tile says "No fix"; the line says why.
      if (gps.status != GpsStatus.fix || gps.approximate)
        () {
          final l = gpsStatusLine(gps);
          return line(l.text,
              problem: l.problem,
              color: gpsStateColor(context.status, gps),
              key: const ValueKey('gps-status'));
        }(),
      if (_rangeEventsLine(ref) case (final text, final problem))
        line(text, problem: problem, key: const ValueKey('range-events')),
      if (ref.watch(notificationsAllowedProvider).valueOrNull == false)
        line('Notifications are off, so out-of-range alerts won\'t reach '
            'the lock screen (${PlatformText.appNotifications}).'),
      if (liveActivityProblem)
        if (_liveActivityLine(context, ref) case final l?) l,
    ];

    final thisSession = DetailsSection(
      key: const ValueKey('recording-panel'),
      title: 'This session',
      headerRight: 'Since ${hhmm(session.startedAt)}',
      children: [
        if (session.name.isNotEmpty) ...[
          Text(session.name, style: PanelText.legend(context, size: 15)),
          const SizedBox(height: 10),
        ],
        SessionStatsGrid(session: session),
        ...lines,
      ],
    );

    // ── 3. Signal ──
    final signal = DetailsSection(
      key: const ValueKey('details-signal'),
      children: [
        RememberedDisclosure(
          key: const ValueKey('details-signal-toggle'),
          prefKey: signalSectionPrefKey,
          title: 'Signal',
          summary:
              'SNR, RSSI and ${probeNoun(sessionProtocol(session), plural: true)} '
              'over the last minutes',
          // Room on a wide window: open until the user shuts it.
          defaultOpen: wide,
          openNow: LiveDetailsFocusScope.of(context) == LiveDetailsFocus.signal,
          children: const [
            SizedBox(height: 320, child: SignalChartsPanel()),
          ],
        ),
      ],
    );

    // ── 4. Airtime and channel ──
    final airtime = DetailsSection(
      title: 'Airtime and channel',
      children: [AirtimeChannelTiles(retriedNote: retriedNote(tries))],
    );

    // ── 8. Setup ──
    final setup = <Widget>[
      SessionRadios(baseNodeNum: baseNum),
      const SizedBox(height: 6),
      _fact(context, 'Map: $mapName'),
      if (RigSpec.decode(session.mobileRigJson) case final r?)
        _fact(context,
            'Mobile hardware: ${r.name} (${formatGainDb(r.netGainDb)})'),
      if (RigSpec.decode(session.baseRigJson) case final r?)
        _fact(
            context, 'Base hardware: ${r.name} (${formatGainDb(r.netGainDb)})'),
      _fact(context, 'Started: ${hhmm(session.startedAt)}'),
      if (session.loraPreset.isNotEmpty)
        _fact(context,
            'Range setting: ${anyPresetDisplayName(session.loraPreset)}'),
      if (session.radioSettingsLine case final l when l.isNotEmpty)
        _fact(context, l),
      if (BeaconKind.fromDb(session.beaconKind) case final k
          when k != BeaconKind.none)
        _fact(
            context,
            'Base beacon: ${_beaconWords(k)}'
            '${session.beaconIntervalSec > 0 ? ' every ${AppConstants.formatSeconds(session.beaconIntervalSec)}' : ''}'),
      _fact(
          context,
          session.pingIntervalSec > 0
              ? '${meshCore ? 'Checking the link to the base every ' : 'Pinging the base node every '}'
                  '${AppConstants.formatSeconds(session.pingIntervalSec)}'
              : meshCore
                  ? 'Passive (no link checks)'
                  : 'Passive (no pings)'),
      if (session.pingIntervalSec > 0 && session.packetAirtimeMs > 0)
        _fact(
            context,
            '≈${session.packetAirtimeMs.round()} ms of airtime per '
            '${meshCore ? 'check' : 'ping'}'),
      if (!meshCore && session.pingIntervalSec > 0)
        if (_probeModeLine(context, ref) case final l?) l,
      if (!liveActivityProblem)
        if (_liveActivityLine(context, ref) case final l?) l,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        thisSession,
        signal,
        airtime,
        LiveNodesSection(session: session, baseNodeNum: baseNum),
        TraceRouteNowList(session: session),
        DetailsSection(children: [
          PanelDisclosure(
            key: const ValueKey('session-setup'),
            title: 'Setup',
            summary: [
              if (mapName.isNotEmpty) mapName,
              if (session.loraPreset.isNotEmpty)
                anyPresetDisplayName(session.loraPreset),
            ].join(' · '),
            children: setup,
          ),
        ]),
      ],
    );
  }

  static String _beaconWords(BeaconKind k) => switch (k) {
        BeaconKind.telemetry => 'device telemetry',
        BeaconKind.rangeTest => 'numbered test messages',
        BeaconKind.trace => 'pulled by link checks',
        BeaconKind.none => 'off',
      };

  static Widget _fact(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(text, style: PanelText.body(context)),
      );

  /// What the out-of-range monitor did this session, e.g.
  /// "Range: out 12:32 → back 12:37", so a missed alert still shows; and
  /// whether the last change is a problem. Null without a change.
  (String, bool)? _rangeEventsLine(WidgetRef ref) {
    final events = ref.watch(rangeEventsProvider).valueOrNull ?? const [];
    final shown = events
        .where((e) =>
            e.state == RangeState.outOfRange ||
            e.state == RangeState.radioLost ||
            e.state == RangeState.inRange)
        .toList();
    // Skip the initial "in range": only transitions worth knowing about.
    if (shown.isEmpty || shown.every((e) => e.state == RangeState.inRange)) {
      return null;
    }
    final parts = <String>[];
    for (final e in shown) {
      final word = switch (e.state) {
        RangeState.outOfRange => 'out',
        RangeState.radioLost => 'Bluetooth lost',
        RangeState.inRange => parts.isEmpty ? null : 'back',
        RangeState.unknown => null,
      };
      if (word != null) parts.add('$word ${hhmm(e.at)}');
    }
    final tail = parts.length > 6 ? parts.sublist(parts.length - 6) : parts;
    return (
      'Range: ${tail.join(' → ')}',
      shown.last.state != RangeState.inRange
    );
  }

  /// Whether a base logger answers the pings (two-way probe), in words;
  /// with "Direct only" on and no logger, that it can't work.
  Widget? _probeModeLine(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(probeModeProvider);
    final directOnly = ref.watch(probeDirectOnlyProvider);
    final c = PanelColors.of(context);
    const key = ValueKey('probe-mode');
    return switch (mode) {
      null => null,
      ProbeMode.detecting =>
        PanelLine('Looking for a base logger…', key: key, color: c.muted),
      ProbeMode.hop => PanelLine(
          'Base logger answering: each ping shows out (you → base) and '
          'back (base → you)${directOnly ? ', direct only' : ''}.',
          key: key,
          color: context.status.ok),
      ProbeMode.classic => PanelLine(
          directOnly
              ? 'No base logger answering. Direct only needs one: with a '
                  'bare base node, pings may still go through a relay (the '
                  'firmware ignores hop limit 0 on a ping that asks for a '
                  'receipt).'
              : 'No base logger answering: pings measure the round trip. '
                  'Start "Be the base logger" on a device at the base to '
                  'see both directions.',
          key: key,
          color: directOnly ? c.fix : c.muted),
    };
  }

  /// Live Activity state, iOS only ([problem] from LiveActivityService).
  Widget? _liveActivityLine(BuildContext context, WidgetRef ref) {
    if (!LiveActivityService.deviceSupported) return null;
    final c = PanelColors.of(context);
    final problem = ref.watch(liveActivityProblemProvider).valueOrNull;
    if (problem == null) {
      return PanelLine(
          'Live Activity: shows on the lock screen and Dynamic Island once '
          'you leave the app.',
          color: c.muted);
    }
    if (problem == 'pro') {
      // No paywall unasked: a line saying what Pro adds, and a link.
      return Row(
        key: const ValueKey('live-activity-pro'),
        children: [
          Expanded(
            child: PanelLine(
                'Live Activity (the recording on the lock screen and '
                'Dynamic Island) comes with ${AppInfo.proName}.',
                color: c.muted),
          ),
          PanelButton(
            label: 'See Pro',
            onPressed: () =>
                showProPaywall(context, feature: ProFeature.liveActivity),
          ),
        ],
      );
    }
    final text = switch (problem) {
      'disabled' =>
        'Live Activity is off for ${AppInfo.displayName}. Turn it on in '
            'iOS Settings → ${AppInfo.displayName} → Live Activities, then '
            'start a new session.',
      'unsupported' =>
        'Live Activity could not start (needs iOS 16.2 or later).',
      'background' => 'Live Activity starts next time the app is in front.',
      _ => 'Live Activity could not start '
          '(${problem.startsWith('error: ') ? problem.substring(7) : problem}).',
    };
    return PanelLine(text, color: c.fix);
  }
}
