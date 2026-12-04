// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../data/radio/meshcore/meshcore_presets.dart';
import '../../data/radio/meshcore/meshcore_radio.dart';
import '../../utils/user_errors.dart';
import '../../data/radio/radio_types.dart' show formatFrequencyMHz;
import '../theme/app_theme.dart';

/// Ask where a MeshCore node is used and write that community setting
/// (frequency and modulation), as the MeshCore app does for a new node. A
/// node fresh out of the box or after a factory reset sits on the
/// firmware's own 869.618 MHz ([MeshCoreRadio.onFactoryRadioDefault]),
/// illegal in the Americas, and Node Setup would otherwise pick the 868
/// band's test frequency. No backup first: "put it back the way it was"
/// must never return a node to that frequency. Returns true once written;
/// the node then restarts and the app reconnects on its own.
Future<bool> showMeshCoreRegionDialog(
  BuildContext context,
  MeshCoreRadio radio, {
  bool newRadio = false,
}) async {
  final written = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _MeshCoreRegionDialog(radio: radio, newRadio: newRadio),
  );
  return written == true;
}

class _MeshCoreRegionDialog extends StatefulWidget {
  final MeshCoreRadio radio;
  final bool newRadio;

  const _MeshCoreRegionDialog({required this.radio, required this.newRadio});

  @override
  State<_MeshCoreRegionDialog> createState() => _MeshCoreRegionDialogState();
}

class _MeshCoreRegionDialogState extends State<_MeshCoreRegionDialog> {
  late MeshCorePreset _preset;
  bool _saving = false;
  String? _error;

  static final _offered = [
    for (final p in MeshCorePresets.all)
      if (!p.deprecated) p
  ];

  @override
  void initState() {
    super.initState();
    final current = MeshCorePresets.all
        .where((p) => !p.deprecated && p.title == widget.radio.regionName)
        .firstOrNull;
    _preset = (widget.newRadio ? null : current) ??
        MeshCorePresets.guessFor(
            WidgetsBinding.instance.platformDispatcher.locale.countryCode);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.radio.applyCommunityPreset(_preset);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = userMessage(e, doing: 'setting the region');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.radio.displayName;
    final theme = Theme.of(context);
    final muted =
        theme.textTheme.bodySmall?.copyWith(color: theme.status.muted);
    return AlertDialog(
      key: const ValueKey('meshcore-region-dialog'),
      title: Text(widget.newRadio ? 'Set up $name' : 'Region'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.newRadio
              ? 'This node is on MeshCore\'s factory setting '
                  '(869.618 MHz, a European frequency). Pick the setting '
                  'for where you are.'
              : 'Pick the setting for where you are.'),
          const SizedBox(height: 12),
          DropdownButtonFormField<MeshCorePreset>(
            key: const ValueKey('meshcore-region-pick'),
            initialValue: _preset,
            isExpanded: true,
            itemHeight: null,
            decoration: const InputDecoration(
              labelText: 'Region',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final p in _offered)
                DropdownMenuItem(
                  value: p,
                  child: Text('${p.title} '
                      '(${formatFrequencyMHz(p.frequencyMHz)} MHz)'),
                ),
            ],
            onChanged:
                _saving ? null : (p) => setState(() => _preset = p ?? _preset),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the MeshCore community settings. Using the wrong '
            'one can be illegal where you are. The node restarts after '
            'saving; Node Setup then moves it to the test frequency.',
            style: muted,
          ),
          if (_saving) ...[
            const SizedBox(height: 12),
            const Row(children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 8),
              Text('Saving — node will restart…'),
            ]),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(widget.newRadio ? 'Later' : 'Cancel'),
        ),
        FilledButton(
          key: const ValueKey('meshcore-region-save'),
          onPressed: _saving ? null : _save,
          child: const Text('Set region'),
        ),
      ],
    );
  }
}
