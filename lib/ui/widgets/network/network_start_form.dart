// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../theme/app_theme.dart';
import '../radio_backups_section.dart';
import 'network_providers.dart';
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
    final theme = Theme.of(context);
    final status = theme.status;
    final dim = theme.colorScheme.onSurfaceVariant;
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

    final ready = nodeStatus == NetworkNodeStatus.ready;
    final restartWarning = Text(
      'The node restarts and reconnects by itself.',
      style: theme.textTheme.bodySmall?.copyWith(color: dim),
    );

    return Column(
      key: const ValueKey('network-start-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Drive through the mesh and map which nodes you hear where. '
          '${meshCore || !ref.watch(networkTraceRunnerProvider).enabled ? 'Listening only: nothing is sent.' : 'It listens, and sends a trace route when the mesh goes quiet (below).'}',
          style: theme.textTheme.bodyMedium?.copyWith(color: dim),
        ),
        const SizedBox(height: 12),
        switch (nodeStatus) {
          NetworkNodeStatus.notConnected => Text(
              'Connect to your node first (tap Connect a node at the top of '
              'the map).',
              key: const ValueKey('network-not-connected'),
              style: TextStyle(color: status.warning),
            ),
          NetworkNodeStatus.noRegion => Text(
              'Your node has no region yet, so it hears nothing. Set it in '
              'Settings → Node Setup.',
              key: const ValueKey('network-no-region'),
              style: TextStyle(color: status.warning),
            ),
          NetworkNodeStatus.onTestChannel => Column(
              key: const ValueKey('network-on-meshtest'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Your node is on the private MeshTest channel, so it '
                  "can't hear the mesh. Put it back on the mesh first:",
                  style: TextStyle(color: status.warning),
                ),
                const SizedBox(height: 8),
                RestoreOriginalButton(
                  service: ref.read(radioBackupServiceProvider),
                  onlyWhen: (r) =>
                      r.primaryChannelName == RadioProfileService.channelName,
                ),
                OutlinedButton.icon(
                  key: const ValueKey('network-public-default'),
                  onPressed: _busy || recording ? null : _publicDefault,
                  icon: const Icon(Icons.public),
                  label: const Text('Public default (Long Fast)'),
                ),
                restartWarning,
                for (final line in _log) Text('• $line'),
              ],
            ),
          NetworkNodeStatus.ready => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Listening on: ${networkChannelSummary(radio)}',
                  key: const ValueKey('network-channel'),
                ),
                if (meshCore) ...[
                  Text(
                    'MeshCore: the drive listens on whatever your node is '
                    'set to now.',
                    key: const ValueKey('network-meshcore-note'),
                    style: theme.textTheme.bodySmall?.copyWith(color: dim),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('network-meshcore-change'),
                    onPressed: _busy || recording ? null : _meshSettings,
                    icon: const Icon(Icons.tune),
                    label: const Text('Change to a mesh\'s settings…'),
                  ),
                  for (final line in _log) Text('• $line'),
                ],
              ],
            ),
        },
        const SizedBox(height: 12),
        if (maps.isNotEmpty)
          SegmentedButton<bool>(
            key: const ValueKey('network-map-choice'),
            segments: const [
              ButtonSegment(value: false, label: Text('Start from scratch')),
              ButtonSegment(
                  value: true, label: Text('Continue a previous drive')),
            ],
            selected: {_continue},
            onSelectionChanged: (v) => setState(() => _continue = v.first),
          ),
        const SizedBox(height: 8),
        if (_continue && maps.isNotEmpty)
          DropdownButtonFormField<int>(
            key: const ValueKey('network-map-pick'),
            initialValue: _continueMapId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Network map'),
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
              labelText: 'New network map (optional name)',
              hintText: SessionManager.defaultNetworkMapName(DateTime.now()),
            ),
          ),
        const SizedBox(height: 8),
        TextField(
          controller: _name,
          decoration: const InputDecoration(
            labelText: 'Drive name (optional)',
            hintText: 'e.g., Valley loop',
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<int?>(
          key: ValueKey('network-rig-$_mobileRigId-${rigs.length}'),
          initialValue: _mobileRigId,
          isExpanded: true,
          decoration: const InputDecoration(
              labelText: 'Mobile hardware profile (optional)'),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('None')),
            for (final r in rigs)
              if (r.role == rigRoleMobile ||
                  r.role == rigRoleEither ||
                  r.id == _mobileRigId)
                DropdownMenuItem<int?>(
                  value: r.id,
                  child: Text('${r.name} (${formatGainDb(netGainDb(r))})'),
                ),
          ],
          onChanged: (v) => setState(() => _mobileRigId = v),
        ),
        if (!meshCore) ...[
          const SizedBox(height: 8),
          NetworkTraceSettings(preset: radio.currentPreset),
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const ValueKey('network-start'),
          onPressed: ready && !_busy ? _start : null,
          icon: const Icon(Icons.fiber_manual_record),
          label: const Text('Start drive'),
        ),
        if (_error case final e?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(e,
                key: const ValueKey('network-start-error'),
                style: TextStyle(color: status.warning)),
          ),
      ],
    );
  }
}
