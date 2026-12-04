// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../connection_banner.dart' show showConnectDialog;
import '../../../services/network/network_trace_runner.dart';
import '../../../services/network/survey_quiet.dart';
import '../../../data/radio/mesh_radio.dart';
import '../../../data/radio/meshcore/meshcore_presets.dart';
import '../../../data/radio/meshcore/meshcore_radio.dart';
import '../../../data/radio/meshtastic/meshtastic_radio.dart';
import '../../../data/radio/switchable_radio.dart';
import '../../../providers.dart';
import '../../../services/gps_service.dart';
import '../../../services/radio_backup_service.dart';
import '../../../services/radio_profile_service.dart';
import '../../../services/rig_math.dart';
import '../../../services/session_manager.dart';
import '../../../utils/constants.dart';
import '../../../utils/user_errors.dart';
import '../../protocol_text.dart' show protocolLabel;
import '../../panel/panel.dart';
import '../../panel_screens/start/start_kit.dart';
import '../radio_backups_section.dart';
import 'network_providers.dart';
import 'second_node_row.dart';
import 'network_trace_panel.dart';

/// How the connected node stands for Network Mode (D5).
enum NetworkNodeStatus {
  /// No node, or its settings aren't known yet.
  notConnected,

  /// On our private MeshTest channel: it can't hear the mesh.
  onTestChannel,

  /// No region chosen yet: the firmware won't receive or transmit.
  noRegion,

  /// On a mesh channel: a drive can start.
  ready,
}

NetworkNodeStatus networkNodeStatus(MeshRadio radio) {
  if (!radio.isReady) return NetworkNodeStatus.notConnected;
  // MeshCore listens on whatever it is on (no channel switching here).
  if (radio.protocol == RadioProtocol.meshcore) return NetworkNodeStatus.ready;
  if (radio.primaryChannelName == RadioProfileService.channelName) {
    return NetworkNodeStatus.onTestChannel;
  }
  final region = radio.regionName;
  if (region.isEmpty || region == 'UNSET') return NetworkNodeStatus.noRegion;
  return NetworkNodeStatus.ready;
}

/// "LongFast (public) · Long Fast · US": what the node listens on.
/// One node of the Survey's pair: "Main node: Pocket · Meshtastic · ready".
String nodePairLine(
        String role, String name, RadioProtocol protocol, String state) =>
    '$role node: $name · ${protocolLabel(protocol)} · $state';

String networkChannelSummary(MeshRadio radio) {
  final name = radio.primaryChannelName;
  final channel = name.isEmpty ? 'Default channel' : name;
  return [
    radio.onPublicChannel ? '$channel (public)' : channel,
    if (radio.currentPreset?.displayName case final p?) p,
    if (radio.regionName.isNotEmpty) radio.regionName,
  ].join(' · ');
}

/// The Network side of the start sheet (D5): what the node listens on,
/// which map (continue a drive or start from scratch), the mobile's
/// hardware profile, Start. On MeshTest, Start is off and the two ways back
/// onto the mesh are offered, each with its restart warning.
class NetworkStartForm extends ConsumerStatefulWidget {
  const NetworkStartForm({super.key});

  @override
  ConsumerState<NetworkStartForm> createState() => _NetworkStartFormState();
}

class _NetworkStartFormState extends ConsumerState<NetworkStartForm> {
  final _name = TextEditingController();
  final _mapName = TextEditingController();

  /// The network map to continue; null = start from scratch.
  int? _continueMapId;
  bool _continue = false;
  int? _mobileRigId;
  bool _rigLoaded = false;
  bool _busy = false;
  String? _error;
  final List<String> _log = [];

  @override
  void dispose() {
    _name.dispose();
    _mapName.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionManagerProvider).startNetworkSession(
            coverageMapId: _continue ? _continueMapId : null,
            newMapName: _mapName.text,
            name: _name.text.trim(),
            mobileRigId: _mobileRigId,
          );
      final prefs = ref.read(sharedPreferencesProvider);
      if (_mobileRigId == null) {
        await prefs.remove(AppConstants.prefLastMobileRig);
      } else {
        await prefs.setInt(AppConstants.prefLastMobileRig, _mobileRigId!);
      }
      if (!mounted) return;
      if (ref.read(gpsServiceProvider).state.status != GpsStatus.fix) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
          content: Text('Recording, but GPS has no fix yet. Packets get a '
              'position once it does.'),
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = switch (e) {
              SessionStartError() => e.message,
              _ => userMessage(e, doing: 'starting the drive'),
            });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publicDefault() async {
    final radio = radioAs<MeshtasticRadio>(ref.read(meshRadioProvider));
    if (radio == null) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Put the node on the public default?'),
        content: Text(
            'Long Fast on the default public channel, in your node\'s '
            'region (${radio.regionName}). The MeshTest channel is replaced, '
            'so run Node Setup again before a Base session. The node '
            'restarts and reconnects by itself.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Restart on public default')),
        ],
      ),
    );
    if (go != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _log.clear();
    });
    try {
      await radio.applyPublicDefault(
          onStep: (s) => mounted ? setState(() => _log.add(s)) : null);
    } catch (e) {
      if (mounted) {
        setState(
            () => _error = userMessage(e, doing: 'writing the public default'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// MeshCore: pick a mesh's own settings ("USA - Southern California")
  /// and write them, so the drive hears that mesh. A backup is saved first.
  Future<void> _meshSettings() async {
    final live = ref.read(meshRadioProvider);
    final radio = radioAs<MeshCoreRadio>(live);
    if (radio == null) return;
    final current = live.regionName;
    final pick = await showDialog<MeshCorePreset>(
      context: context,
      builder: (ctx) => SimpleDialog(
        key: const ValueKey('network-meshcore-presets'),
        title: const Text('Which mesh?'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Your node moves to that mesh\'s frequency and '
                'range setting and restarts. Its name and channels stay.'),
          ),
          for (final p in MeshCorePresets.all)
            if (!p.deprecated)
              ListTile(
                key: ValueKey('network-meshcore-preset-${p.id}'),
                dense: true,
                title: Text(p.title),
                subtitle: Text('${formatFrequencyMHz(p.frequencyMHz)} MHz · '
                    'SF${p.spreadingFactor} · '
                    '${p.bandwidthKHz} kHz'),
                trailing: p.title == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(ctx, p),
              ),
        ],
      ),
    );
    if (pick == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _log.clear();
    });
    try {
      final backups = ref.read(radioBackupServiceProvider);
      if (RadioBackupService.supports(live)) {
        setState(() => _log.add('Saving a backup of the node first'));
        await backups.save(live, reason: 'Before ${pick.title}');
      }
      await radio.applyCommunityPreset(pick,
          onStep: (s) => mounted ? setState(() => _log.add(s)) : null);
    } catch (e) {
      if (mounted) {
        setState(
            () => _error = userMessage(e, doing: 'writing the mesh settings'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    ref.watch(meshLinkStateProvider);
    final radio = ref.watch(meshRadioProvider);
    final nodeStatus = networkNodeStatus(radio);
    final meshCore = radio.protocol == RadioProtocol.meshcore;
    final recording = ref.watch(activeSessionProvider).valueOrNull != null;
    final maps = ref.watch(networkMapsProvider);
    if (_continueMapId != null && !maps.any((m) => m.id == _continueMapId)) {
      _continueMapId = null;
    }
    _continueMapId ??= maps.isNotEmpty ? maps.last.id : null;
    if (maps.isEmpty) _continue = false;

    final rigs = ref.watch(rigProfilesProvider).valueOrNull ?? const [];
    if (!_rigLoaded) {
      _rigLoaded = true;
      _mobileRigId = ref
          .read(sharedPreferencesProvider)
          .getInt(AppConstants.prefLastMobileRig);
    }
    if (ref.read(rigProfilesProvider).hasValue &&
        !rigs.any((r) => r.id == _mobileRigId)) {
      _mobileRigId = null;
    }
    final gps = ref.watch(gpsStatusProvider).valueOrNull ??
        ref.read(gpsServiceProvider).state;
    // Asking nearby nodes needs a Meshtastic node, asking nearby repeaters
    // a MeshCore one: the main node or the second.
    final second = ref.watch(secondNodeProvider);
    ref.watch(networkTraceRunnerProvider); // the switches below
    final prefs = ref.read(sharedPreferencesProvider);
    final traces = !meshCore || second.willTrace;
    final asks = meshCore || second.willAskRepeaters;
    final traceOn = traces &&
        NetworkTraceRunner.enabledFor(prefs, RadioProtocol.meshtastic);
    final askOn =
        asks && NetworkTraceRunner.enabledFor(prefs, RadioProtocol.meshcore);

    final connected = nodeStatus != NetworkNodeStatus.notConnected;
    final ready = nodeStatus == NetworkNodeStatus.ready;
    final log = [
      for (final line in _log) PanelLine('• $line', small: true),
    ];

    final nodeStep = ProcedureStep(
      number: '1',
      label: 'Node connected',
      status: connected ? 'OK' : 'Fix',
      statusKind: connected ? ProcedureStatus.ok : ProcedureStatus.fix,
      action: connected
          // Main and second node as a pair, one line each in the same form
          // (Andy 2026-11-30), then the second node's controls.
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                PanelLine(
                  nodePairLine('Main', radio.displayName, radio.protocol,
                      'ready'),
                  key: const ValueKey('network-main-node'),
                ),
                SecondNodeControl(enabled: !_busy),
              ],
            )
          // Andy 2026-11-30: say where to tap; the map's key is behind
          // this sheet, the No node display is at its top.
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                PanelLine(
                  'Connect your node first: tap No node at the top of this '
                  'screen, or the key below.',
                  key: const ValueKey('network-not-connected'),
                  color: c.fix,
                ),
                PanelButton(
                  key: const ValueKey('network-connect'),
                  label: 'Connect a node',
                  onPressed: () => showConnectDialog(context),
                ),
              ],
            ),
    );

    final channelStep = switch (nodeStatus) {
      NetworkNodeStatus.notConnected => const ProcedureStep(
          number: '2',
          label: 'Channel',
          status: 'Wait',
          statusKind: ProcedureStatus.wait,
          subtitle: 'Shown once a node is connected.',
        ),
      NetworkNodeStatus.noRegion => const ProcedureStep(
          key: ValueKey('network-no-region'),
          number: '2',
          label: 'Region',
          status: 'Fix',
          statusKind: ProcedureStatus.fix,
          subtitle: 'Your node has no region yet, so it hears nothing. Set it '
              'in Settings → Node Setup.',
        ),
      NetworkNodeStatus.onTestChannel => ProcedureStep(
          key: const ValueKey('network-on-meshtest'),
          number: '2',
          label: 'Channel',
          status: 'Fix',
          statusKind: ProcedureStatus.fix,
          subtitle: "On your private MeshTest channel. It can't hear the "
              'mesh. Put it back on the mesh first:',
          action: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 4),
              RestoreOriginalButton(
                service: ref.read(radioBackupServiceProvider),
                onlyWhen: (r) =>
                    r.primaryChannelName == RadioProfileService.channelName,
              ),
              PanelButton(
                key: const ValueKey('network-public-default'),
                label: 'Public default (Long Fast)',
                onPressed: _busy || recording ? null : _publicDefault,
              ),
              const PanelLine('The node restarts and reconnects by itself.',
                  small: true),
              ...log,
            ],
          ),
        ),
      NetworkNodeStatus.ready => ProcedureStep(
          number: '2',
          label: 'Channel',
          status: 'OK',
          statusKind: ProcedureStatus.ok,
          action: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // One line per node when both meshes record (Andy 2026-11-30).
              PanelLine(
                '${protocolLabel(radio.protocol)}: '
                '${networkChannelSummary(radio)}',
                key: const ValueKey('network-channel'),
              ),
              if (ref.watch(secondNodeProvider) case final second
                  when second.isReady && second.radio != null)
                PanelLine(
                  '${protocolLabel(second.radio!.protocol)}: '
                  '${networkChannelSummary(second.radio!)}',
                  key: const ValueKey('network-channel-second'),
                ),
              if (meshCore) ...[
                const PanelLine(
                  'MeshCore: the drive listens on whatever your node is set '
                  'to now.',
                  key: ValueKey('network-meshcore-note'),
                  small: true,
                ),
                PanelButton(
                  key: const ValueKey('network-meshcore-change'),
                  label: 'Change to a mesh\'s settings…',
                  onPressed: _busy || recording ? null : _meshSettings,
                ),
                ...log,
              ],
            ],
          ),
        ),
    };

    final gpsLine = gpsStatusLine(gps);
    final gpsStep = ProcedureStep(
      number: '3',
      label: 'GPS fix',
      status: switch (gps.status) {
        GpsStatus.fix => gpsLine.problem ? 'Check' : 'OK',
        GpsStatus.searching || GpsStatus.unknown => 'Wait',
        GpsStatus.notAsked => 'Ask',
        GpsStatus.denied || GpsStatus.off => 'Fix',
      },
      statusKind: switch (gps.status) {
        GpsStatus.fix =>
          gpsLine.problem ? ProcedureStatus.fix : ProcedureStatus.ok,
        GpsStatus.searching ||
        GpsStatus.unknown ||
        GpsStatus.notAsked =>
          ProcedureStatus.wait,
        GpsStatus.denied || GpsStatus.off => ProcedureStatus.fix,
      },
      subtitle: gpsStepText(gpsLine.text),
    );

    final defaultMapName = SessionManager.defaultNetworkMapName(DateTime.now());
    final mapStep = ProcedureStep(
      number: '4',
      label: 'Map',
      status: _continue ? 'Continue' : 'New',
      subtitle: _continue
          ? 'Add this drive to an earlier one.'
          : maps.isEmpty
              ? 'A new survey map: $defaultMapName'
              : 'A new survey map, or continue an earlier one.',
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 6),
          if (maps.isNotEmpty) ...[
            PanelChoice<bool>(
              key: const ValueKey('network-map-choice'),
              options: const [
                (false, 'New map', ValueKey('network-map-new')),
                (true, 'Continue', ValueKey('network-map-continue')),
              ],
              selected: _continue,
              onChanged: (v) => setState(() => _continue = v),
            ),
            const SizedBox(height: 10),
          ],
          if (_continue && maps.isNotEmpty)
            DropdownButtonFormField<int>(
              key: const ValueKey('network-map-pick'),
              initialValue: _continueMapId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Survey map'),
              items: [
                for (final m in maps.reversed)
                  DropdownMenuItem(value: m.id, child: Text(m.name)),
              ],
              onChanged: (v) => setState(() => _continueMapId = v),
            )
          else
            TextField(
              key: const ValueKey('network-new-map-name'),
              controller: _mapName,
              decoration: InputDecoration(
                labelText: 'New map name (optional)',
                hintText: defaultMapName,
              ),
            ),
        ],
      ),
    );

    String rigLabel(int? id) =>
        rigs.where((r) => r.id == id).map((r) => r.name).firstOrNull ?? 'None';

    // Required: a node on a mesh channel. GPS, map and profile never
    // block (a drive without a fix records once one comes).
    final reason = switch (nodeStatus) {
      NetworkNodeStatus.notConnected => 'Step 1 must read OK: connect a node.',
      NetworkNodeStatus.noRegion ||
      NetworkNodeStatus.onTestChannel =>
        'Step 2 must read OK: put the node on a mesh channel.',
      NetworkNodeStatus.ready => null,
    };

    return PanelSurface(
      key: const ValueKey('network-start-form'),
      headerLeft: 'Survey',
      headerRight: 'Procedure 1 · Pre-survey',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProcedureList(steps: [
            nodeStep,
            channelStep,
            gpsStep,
            mapStep,
          ]),
          const SizedBox(height: 14),
          gutter(PanelDisclosure(
            key: const ValueKey('network-options'),
            title: 'Options',
            summary: [
              'Name',
              'Hardware: ${rigLabel(_mobileRigId)}',
              if (traces) 'Asking nodes ${traceOn ? 'on' : 'off'}',
              if (asks) 'Asking repeaters ${askOn ? 'on' : 'off'}',
            ].join(' · '),
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Drive name (optional)',
                  hintText: 'e.g., Valley loop',
                ),
              ),
              if (ref.read(meshRadioProvider).protocol ==
                  RadioProtocol.meshtastic)
                SwitchListTile(
                  key: const ValueKey('network-silence-node'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Silence the node during the drive'),
                  subtitle: const Text('Its buzzer is switched off while '
                      'recording and put back when the drive ends.'),
                  value:
                      SurveyQuiet.enabled(ref.read(sharedPreferencesProvider)),
                  onChanged: (v) async {
                    await ref
                        .read(sharedPreferencesProvider)
                        .setBool(SurveyQuiet.enabledPrefKey, v);
                    if (mounted) setState(() {});
                  },
                ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int?>(
                key: ValueKey('network-rig-$_mobileRigId-${rigs.length}'),
                initialValue: _mobileRigId,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Mobile hardware profile (optional)'),
                items: [
                  const DropdownMenuItem<int?>(
                      value: null, child: Text('None')),
                  for (final r in rigs)
                    if (r.role == rigRoleMobile ||
                        r.role == rigRoleEither ||
                        r.id == _mobileRigId)
                      DropdownMenuItem<int?>(
                        value: r.id,
                        child:
                            Text('${r.name} (${formatGainDb(netGainDb(r))})'),
                      ),
                ],
                onChanged: (v) => setState(() => _mobileRigId = v),
              ),
              if (traces) ...[
                const SizedBox(height: 6),
                NetworkTraceSettings(
                    protocol: RadioProtocol.meshtastic,
                    preset: meshCore
                        ? second.radio?.currentPreset
                        : radio.currentPreset),
              ],
              if (asks) ...[
                const SizedBox(height: 6),
                const NetworkTraceSettings(protocol: RadioProtocol.meshcore),
              ],
            ],
          )),
          const SizedBox(height: 12),
          gutter(PanelNote(
            text: switch ((traceOn, askOn)) {
              (true, true) => 'Survey listens; when a mesh goes quiet it '
                  'asks the nodes in direct range to answer (Meshtastic) and '
                  'the nearby repeaters (MeshCore).',
              (true, false) => 'Survey listens, and asks the nodes in '
                  'direct range to answer when the mesh goes quiet.',
              (false, true) => 'Survey listens, and asks nearby repeaters '
                  'to answer when the mesh goes quiet.',
              (false, false) => 'Survey only listens: nothing is sent.',
            },
          )),
          const SizedBox(height: 18),
          gutter(RecKey(
            key: const ValueKey('network-start'),
            legend: 'Rec',
            label: 'Start survey',
            onPressed: ready && !_busy ? _start : null,
          )),
          if (reason != null && !_busy)
            gutter(Center(
              child: PanelLine(reason,
                  key: const ValueKey('network-start-reason'), small: true),
            )),
          if (_error case final e?)
            gutter(PanelLine(e,
                key: const ValueKey('network-start-error'), color: c.fix)),
        ],
      ),
    );
  }
}
