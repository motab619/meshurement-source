// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/radio/mesh_radio.dart' show RadioConnectionState;
import '../../demo/demo_mode.dart';
import '../../providers.dart';
import '../../services/units.dart';
import '../../services/appearance.dart';
import '../../services/active_probe_service.dart';
import '../../services/airtime_model.dart';
import '../../services/data_erase_service.dart';
import '../../services/privacy_settings.dart';
import '../../services/screen_wake.dart';
import '../../services/session_manager.dart';
import '../../services/signal_colours_setting.dart';
import '../../services/terrain/terrain_settings.dart';
import '../../utils/constants.dart';
import '../protocol_text.dart';
import '../panel/panel.dart';
import '../theme/app_theme.dart';
import '../panel_screens/settings/panel_rows.dart';
import '../widgets/my_nodes_tiles.dart';
import '../widgets/export_dialog.dart';
import '../widgets/airtime_explainer.dart';
import '../widgets/connection_banner.dart' show showConnectDialog;
import 'about_screen.dart';
import 'base_logs_screen.dart';
import 'node_list_screen.dart';
import 'privacy_screen.dart';
import 'radio_backups_screen.dart';
import 'radio_setup_screen.dart';
import 'rig_profiles_screen.dart';
import '../../utils/user_errors.dart';
import '../../utils/app_info.dart';
import '../../services/base_logger_providers.dart';
import 'base_logger_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late SharedPreferences _prefs;
  bool _keepScreenOn = false;
  bool _showLegend = false;
  String _signalDirection = 'rx';
  String _colorMetric = 'snr';

  /// The slider's stored choice; null = never moved, the recommendation
  /// for the connected radio applies.
  int? _pingIntervalSec;

  int _outOfRangeTimeoutSec = AppConstants.defaultOutOfRangeTimeoutSec;
  late TerrainSettings _terrain;

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(sharedPreferencesProvider);
    _loadPrefs();
  }

  String _unitsSubtitle() {
    final units = ref.watch(distanceUnitsProvider);
    final miles = ref.watch(useMilesProvider);
    final which = miles ? 'miles and feet' : 'kilometres and metres';
    return units == DistanceUnits.automatic
        ? 'Following the phone\'s region: $which'
        : 'Distances in $which';
  }

  void _loadPrefs() {
    _keepScreenOn = _prefs.getBool(AppConstants.prefKeepScreenOn) ?? false;
    // On by default: the dot colours alone don't work for everyone.
    _showLegend = _prefs.getBool(AppConstants.prefShowSignalLegend) ?? true;
    _signalDirection =
        _prefs.getString(AppConstants.prefSignalDirection) ?? 'rx';
    _colorMetric = _prefs.getString(AppConstants.prefColorMetric) ?? 'snr';
    _pingIntervalSec = AppConstants.storedPingIntervalSec(_prefs);
    _outOfRangeTimeoutSec = AppConstants.outOfRangeTimeoutSec(_prefs);
    _terrain = TerrainSettings.load(_prefs);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild when the radio (and so its preset) changes.
    final linkState = ref.watch(meshLinkStateProvider).valueOrNull;
    final radio = ref.read(meshRadioProvider);
    final connected =
        linkState != null && linkState != RadioConnectionState.disconnected;
    final privacy = ref.watch(privacyProvider);
    final preset = radio.currentPreset;
    final presetName = (preset ?? AirtimeModel.defaultPreset).displayName;
    final protocol = radio.protocol;
    // Starts at the recommendation and never goes faster (Andy
    // 2026-11-30); slower is always allowed.
    final sessions = ref.read(sessionManagerProvider);
    final recommendedPing = sessions.recommendedPingIntervalSec();
    const step = 5;
    final lowest = sessions.lowestPingIntervalSec();
    final minPing = (lowest + step - 1) ~/ step * step;
    final pingSteps = (max(300, recommendedPing) - minPing) ~/ step;
    final maxPing = minPing + pingSteps * step;
    final requestedPing = _pingIntervalSec ?? recommendedPing;
    final belowMin = requestedPing < minPing;
    final shownPingSec = requestedPing.clamp(minPing, maxPing).toInt();

    final terrainFrequency = radio.regionFrequencyMHz;
    // The out-of-range window the app actually uses: the setting, but at
    // least three missed probes plus the reply wait.
    final minWindowSec = SessionManager.outOfRangeTimeoutSecFor(
      prefSec: 0,
      intervalSec: shownPingSec,
      replySec: ActiveProbeService.pingTimeoutSecFor(protocol, shownPingSec),
      beaconSec: 0,
    );

    final c = PanelColors.of(context);
    final loggerOn = ref.watch(baseLoggerProvider).isOn;
    final relaysEmpty = ref.watch(radioRolesProvider).relays.isEmpty;
    final intervalNote = [
      if (shownPingSec == recommendedPing)
        'Recommended for $presetName, and the fastest.',
      if (belowMin && shownPingSec != recommendedPing)
        'The shortest for $presetName.',
    ].join(' ');

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PanelPage(
        children: [
          // ─── My nodes ───
          PanelSection(
            title: 'My nodes',
            right: connected ? 'Link on' : 'No link',
            children: [
              // Connecting and switching live here as well as on the map
              // pill: testers looked for the switch in Settings (2026-11-01).
              PanelRow(
                key: const ValueKey('settings-connect-radio'),
                leading: KeyLed(on: connected, color: c.ok),
                title: connected
                    ? 'Connected: ${radio.displayName}'
                    : 'Connect a node',
                subtitle: connected
                    ? 'Tap to switch to your other node'
                    : 'Pick the mobile or the base over Bluetooth',
                onTap: () => showConnectDialog(context),
              ),
              const MyNodesTiles(),
              PanelRow(
                icon: Icons.router,
                title: 'Node Setup',
                subtitle: 'Private test channel and range setting for the '
                    'mobile and base nodes',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RadioSetupScreen()),
                ),
              ),
              // A second phone or iPad at the base (test mesh requirements
              // §4): answers the walker's pings with how the base heard them.
              PanelRow(
                key: const ValueKey('settings-base-logger'),
                icon: Icons.podcasts,
                title: 'Be the base logger',
                subtitle: loggerOn
                    ? 'On: this device answers pings at the base'
                    : 'On a second device at the base, so every ping shows '
                        'both directions',
                value: loggerOn ? 'ON' : 'OFF',
                valueColor: loggerOn ? c.accentInk : c.muted,
                onTap: () => BaseLoggerScreen.open(context),
              ),
              PanelRow(
                key: const ValueKey('settings-radio-backups'),
                icon: Icons.history,
                title: 'Node backups',
                subtitle: 'Saved before Node Setup changed a node; restore or '
                    'put a node back the way it was',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RadioBackupsScreen()),
                ),
              ),
              PanelRow(
                icon: Icons.device_hub_outlined,
                title: 'Heard nodes',
                subtitle: 'Nodes the app has heard; give one a nickname',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NodeListScreen()),
                ),
              ),
            ],
          ),

          // ─── Hardware ───
          PanelSection(
            title: 'Hardware',
            children: [
              PanelRow(
                icon: Icons.cell_tower,
                title: 'Hardware profiles',
                subtitle: 'Node, antenna and cable per setup, with net gain',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RigProfilesScreen()),
                ),
              ),
            ],
          ),

          // ─── Display ───
          PanelSection(
            title: 'Display',
            children: [
              PanelSwitchRow(
                title: 'Keep screen on',
                subtitle:
                    'On while a session records; this keeps it on all the time.',
                value: _keepScreenOn,
                onChanged: (value) async {
                  setState(() => _keepScreenOn = value);
                  await ref.read(screenWakeProvider).setAlwaysOn(value);
                },
              ),
              PanelControlRow(
                title: 'Signal direction',
                value: _signalDirection.toUpperCase(),
                subtitle: _directionLabel(_signalDirection),
                control: PanelSelector<String>(
                  values: const ['rx', 'tx', 'both'],
                  selected: _signalDirection,
                  label: (v) => switch (v) {
                    'rx' => 'Rx',
                    'tx' => 'Tx',
                    _ => 'Both',
                  },
                  onChanged: (v) async {
                    setState(() => _signalDirection = v);
                    await _prefs.setString(AppConstants.prefSignalDirection, v);
                  },
                ),
              ),
              PanelControlRow(
                title: 'Color metric',
                value: _colorMetric == 'snr' ? 'MARGIN' : 'RSSI',
                subtitle: _colorMetric == 'snr'
                    ? 'dB above the range setting\'s decode limit (RSSI '
                        'above sensitivity near the base, where SNR stops '
                        'rising). Strong 20+, Good 10 to 20, Weak 0 to 10, '
                        'Below limit under 0.'
                    : 'RSSI in dBm. Flattens near the noise floor (about '
                        '-105 dBm) at the edge of range, where SNR still '
                        'shows a difference.',
                control: PanelSelector<String>(
                  values: const ['snr', 'rssi'],
                  selected: _colorMetric,
                  label: (v) => v == 'snr' ? 'SNR' : 'RSSI',
                  onChanged: (v) async {
                    setState(() => _colorMetric = v);
                    await _prefs.setString(AppConstants.prefColorMetric, v);
                  },
                ),
              ),
              PanelSwitchRow(
                title: 'Show color key on the Live map',
                subtitle: 'Strong, Good, Weak and Below limit swatches, so '
                    'the dots read without telling colors apart.',
                value: _showLegend,
                onChanged: (value) async {
                  setState(() => _showLegend = value);
                  await _prefs.setBool(
                      AppConstants.prefShowSignalLegend, value);
                  ref.read(showSignalLegendProvider.notifier).state = value;
                },
              ),
              PanelSwitchRow(
                key: const ValueKey('settings-signal-colours-cvd'),
                title: 'Color-blind safe colors',
                subtitle: 'Signal colors run from blue (strong) to orange '
                    '(below limit) instead of green to red, so they read '
                    'with red-green color blindness.',
                value: ref.watch(signalColoursCvdProvider),
                onChanged: (on) =>
                    ref.read(signalColoursCvdProvider.notifier).set(on),
              ),
              PanelControlRow(
                title: 'Units',
                value: ref.watch(useMilesProvider) ? 'MI · FT' : 'KM · M',
                subtitle: _unitsSubtitle(),
                control: PanelSelector<DistanceUnits>(
                  key: const ValueKey('settings-units'),
                  values: DistanceUnits.values,
                  selected: ref.watch(distanceUnitsProvider),
                  label: (u) => u.label,
                  onChanged: (u) =>
                      ref.read(distanceUnitsProvider.notifier).set(u),
                ),
              ),
              PanelControlRow(
                title: 'Appearance',
                value: ref.watch(appearanceProvider).label.toUpperCase(),
                subtitle: 'Bright for sunlight, Night dims the map, '
                    'Automatic follows the phone. Also in the map\'s layers '
                    'button.',
                control: PanelSelector<Appearance>(
                  key: const ValueKey('settings-appearance'),
                  values: Appearance.values,
                  selected: ref.watch(appearanceProvider),
                  label: (a) => a.label,
                  onChanged: (a) =>
                      ref.read(appearanceProvider.notifier).set(a),
                ),
              ),
            ],
          ),

          // ─── Terrain ───
          PanelSection(
            title: 'Terrain',
            right: '${terrainFrequency.round()} MHz',
            children: [
              _heightTile(
                title: 'Base antenna height',
                value: _terrain.baseHeightM,
                onChanged: (v) {
                  setState(() => _terrain = TerrainSettings(
                      baseHeightM: v, mobileHeightM: _terrain.mobileHeightM));
                  TerrainSettings.saveBaseHeight(_prefs, v);
                },
              ),
              _heightTile(
                title: 'Mobile antenna height',
                value: _terrain.mobileHeightM,
                onChanged: (v) {
                  setState(() => _terrain = TerrainSettings(
                      baseHeightM: _terrain.baseHeightM, mobileHeightM: v));
                  TerrainSettings.saveMobileHeight(_prefs, v);
                },
              ),
              Gutter(
                vertical: 8,
                PanelNote(
                  text: 'Meters above ground, for the line-of-sight profile '
                      '(long-press a coverage map) and the terrain-aware '
                      'estimate. Frequency ${terrainFrequency.round()} MHz '
                      'from the radio\'s region. Elevation lookups are '
                      'switched in Privacy.',
                ),
              ),
            ],
          ),

          // ─── Active Probing ───
          PanelSection(
            title: 'Active probing',
            right: presetName,
            children: [
              PanelControlRow(
                title: '${probeNoun(protocol, capital: true)} interval',
                value: AppConstants.formatSeconds(shownPingSec),
                subtitle: intervalNote.isEmpty ? null : intervalNote,
                control: PanelSlider(
                  value: shownPingSec.toDouble(),
                  min: minPing.toDouble(),
                  max: maxPing.toDouble(),
                  divisions: pingSteps,
                  label: '${shownPingSec}s',
                  onChanged: (value) async {
                    setState(() => _pingIntervalSec = value.round());
                    await _prefs.setInt(
                        AppConstants.prefPingIntervalSec, value.round());
                  },
                ),
              ),
              if (_pingIntervalSec != null && shownPingSec != recommendedPing)
                Gutter(
                  vertical: 4,
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PanelButton(
                      key: const ValueKey('ping-interval-recommended'),
                      label: 'Use the recommended '
                          '${AppConstants.formatSeconds(recommendedPing)}',
                      onPressed: () async {
                        setState(() => _pingIntervalSec = null);
                        await _prefs.remove(AppConstants.prefPingIntervalSec);
                      },
                    ),
                  ),
                ),
              Gutter(
                vertical: 6,
                AirtimeExplainer.forRadio(preset, protocol: protocol),
              ),
            ],
          ),

          // ─── Notifications ───
          PanelSection(
            title: 'Notifications',
            children: [
              PanelControlRow(
                title: 'Out-of-range alert',
                value: AppConstants.formatSeconds(_outOfRangeTimeoutSec),
                subtitle: 'Alert after '
                    '${AppConstants.formatSeconds(_outOfRangeTimeoutSec)} '
                    'without hearing the base'
                    '${minWindowSec > _outOfRangeTimeoutSec ? '. At your ${probeNoun(protocol)} interval the app waits at least ${AppConstants.formatSeconds(minWindowSec)}, so three ${probeNoun(protocol, plural: true)} in a row go unanswered first.' : '.'}',
                control: PanelSlider(
                  value: _outOfRangeTimeoutSec.toDouble(),
                  min: 30,
                  max: 900,
                  divisions: 29, // 30 s steps
                  label: AppConstants.formatSeconds(_outOfRangeTimeoutSec),
                  onChanged: (value) async {
                    setState(() => _outOfRangeTimeoutSec = value.round());
                    await _prefs.setInt(
                        AppConstants.prefOutOfRangeTimeoutSec, value.round());
                  },
                ),
              ),
            ],
          ),

          // ─── Data ───
          PanelSection(
            title: 'Data',
            children: [
              PanelRow(
                icon: Icons.ios_share,
                title: 'Export all data',
                subtitle: 'Every map and session as CSV and GeoJSON in one '
                    'zip.',
                chevron: false,
                onTap: () => showExportAllDialog(context, ref),
              ),
              PanelRow(
                key: const ValueKey('settings-base-logs'),
                icon: Icons.cell_tower,
                title: 'Base logs',
                subtitle: 'Share a base log, or import one from the device '
                    'at the base to see what the base heard.',
                chevron: false,
                onTap: () => BaseLogsScreen.open(context),
              ),
              PanelRow(
                icon: Icons.device_hub_outlined,
                title: 'Clear nodes list',
                subtitle: 'Make your node forget the other nodes it has '
                    'heard. Your '
                    '${relaysEmpty ? 'base is' : 'base and relay nodes are'} '
                    'kept.',
                chevron: false,
                onTap: () => _erase(
                  title: 'Clear nodes list?',
                  body:
                      'Your connected node forgets every other node it has heard '
                      'except your base${ref.read(radioRolesProvider).relays.isEmpty ? '' : ' and relay nodes'}, then restarts (about 10 seconds; the '
                      'app reconnects by itself). The app also removes nodes no '
                      'saved map uses. Nodes you hear again will reappear.',
                  action: 'Clear',
                  run: (s) async {
                    final (:radioForgot, :baseKept, :removed, :kept) =
                        await s.clearNodes();
                    String nodes(int n) => '$n node${n == 1 ? '' : 's'}';
                    return [
                      if (radioForgot == null)
                        'No node connected over Bluetooth, so its list wasn\'t '
                            'cleared.'
                      else
                        'Your node forgot ${nodes(radioForgot)} and is '
                            'restarting${!baseKept ? '' : ref.read(radioRolesProvider).relays.isEmpty ? '; your base was kept' : '; your base and relay nodes were kept'}.',
                      if (removed > 0)
                        'Removed ${nodes(removed)} from the app.',
                      if (kept > 0)
                        '${nodes(kept)} kept in the app for your saved maps.',
                    ].join(' ');
                  },
                ),
              ),
              PanelRow(
                icon: Icons.layers_clear_outlined,
                title: 'Delete all sessions and maps',
                subtitle:
                    'Every coverage map, session, packet and ping result.',
                chevron: false,
                danger: true,
                onTap: () => _erase(
                  title: 'Delete all sessions and maps?',
                  body:
                      'Permanently deletes every coverage map and session with '
                      'all their packets, pings and saved comparisons. Export '
                      'anything you want to keep as CSV first. This can\'t be '
                      'undone.',
                  action: 'Delete',
                  run: (s) async {
                    await s.deleteSessionsAndMaps();
                    return 'All sessions and maps deleted';
                  },
                ),
              ),
              // The demo shares files and settings with the app outside it
              // (node backups, exports, preferences): erasing from the demo
              // would delete the real ones.
              PanelRow(
                key: const ValueKey('erase-all-data'),
                enabled: !DemoMode.enabled,
                icon: Icons.delete_forever_outlined,
                title: 'Erase all app data',
                danger: true,
                chevron: false,
                subtitle: DemoMode.enabled
                    ? 'Not available in the demo: it would also erase your own '
                        'node backups and settings.'
                    : 'Maps, sessions, nodes, hardware profiles, node backups, '
                        'exports, the diagnostics log, saved base locations, '
                        'cached terrain and settings.',
                onTap: () => _erase(
                  title: 'Erase all app data?',
                  body: 'Permanently deletes everything this app has stored on '
                      'this phone: maps, sessions, nodes, hardware profiles, exported '
                      'files, the diagnostics log, the base locations saved in '
                      'Node Setup, cached terrain and settings. That includes '
                      'the node backups, so you won\'t be able to restore your '
                      'nodes\' original settings from this app afterwards.\n\n'
                      'Kept: the MeshTest channel key and which node is the base '
                      'and which the mobile (your nodes stay paired with the '
                      'app), and your Pro purchase. Nothing on the nodes is '
                      'changed. This can\'t be undone.',
                  action: 'Erase',
                  run: (s) async {
                    await s.eraseEverything();
                    // "Keep screen on" is reset (a recording session still
                    // keeps the screen on).
                    await ref.read(screenWakeProvider).refresh();
                    ref.invalidate(privacyProvider);
                    if (mounted) setState(_loadPrefs);
                    return 'All app data erased';
                  },
                ),
              ),
            ],
          ),

          // ─── Privacy ───
          PanelSection(
            title: 'Privacy',
            children: [
              PanelRow(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy',
                subtitleWidget: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(spacing: 14, runSpacing: 6, children: [
                    Lamp(label: 'Map tiles', on: privacy.mapTiles),
                    Lamp(label: 'Ground height', on: privacy.terrain),
                    Lamp(label: 'AI analysis', on: privacy.aiConsent),
                  ]),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PrivacyScreen()),
                ),
              ),
            ],
          ),

          // ─── About ───
          PanelSection(
            title: 'About',
            children: [
              PanelRow(
                icon: Icons.info_outline,
                title: 'About ${AppInfo.displayName}',
                subtitle: 'Version, source code, licenses',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AboutScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Confirm, then run an erase job and report how it went.
  Future<void> _erase({
    required String title,
    required String body,
    required String action,
    required Future<String> Function(DataEraseService service) run,
  }) async {
    final service = ref.read(dataEraseServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    if (!service.canErase) {
      messenger.showSnackBar(
          const SnackBar(content: Text('End the current session first.')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.status.danger,
              foregroundColor: ctx.status.onDanger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final done = await run(service);
      messenger.showSnackBar(
          SnackBar(content: Text(done), duration: const Duration(seconds: 8)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    }
  }

  Widget _heightTile({
    required String title,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    const steps = 99; // 0.5 m steps over 0.5-50 m
    return PanelControlRow(
      title: title,
      value: '${value.toStringAsFixed(1)} m',
      control: SizedBox(
        width: double.infinity,
        child: PanelSlider(
          value: value.clamp(
              TerrainSettings.minHeightM, TerrainSettings.maxHeightM),
          min: TerrainSettings.minHeightM,
          max: TerrainSettings.maxHeightM,
          divisions: steps,
          label: '${value.toStringAsFixed(1)} m',
          onChanged: onChanged,
        ),
      ),
    );
  }

  String _directionLabel(String dir) {
    switch (dir) {
      case 'rx':
        return 'Received: the base\'s signal at the mobile';
      case 'tx':
        return 'Sent: whether the base heard the mobile';
      case 'both':
        return 'Both, overlaid';
      default:
        return dir;
    }
  }
}
