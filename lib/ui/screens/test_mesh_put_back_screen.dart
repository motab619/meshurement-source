// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../../services/radio_backup_service.dart';
import '../../services/test_mesh_put_back.dart';
import '../../utils/user_errors.dart';
import '../layout/window_class.dart';
import '../theme/app_theme.dart';
import '../widgets/connection_banner.dart' show showConnectDialog;
import '../widgets/radio_backups_section.dart'
    show backupDay, putBackConnectedNode;

/// "Put the test mesh back" (test mesh requirements §3, R2.5): every node
/// that had a role (mobile, base, relays), whether this phone holds its
/// original settings, and whether they have been put back. Connect to a
/// node over Bluetooth and tap Put back: its original backup is restored
/// and its role forgotten. Restoring from a distance is not offered (v1).
class TestMeshPutBackScreen extends ConsumerStatefulWidget {
  /// Storage override for tests.
  final RadioBackupService? service;

  const TestMeshPutBackScreen({super.key, this.service});

  @override
  ConsumerState<TestMeshPutBackScreen> createState() =>
      _TestMeshPutBackScreenState();
}

class _TestMeshPutBackScreenState extends ConsumerState<TestMeshPutBackScreen> {
  late final RadioBackupService _service =
      widget.service ?? RadioBackupService();
  List<PutBackEntry>? _entries;

  /// Nodes that hold a role in Node Setup now.
  Set<int> _inMesh = const {};
  List<RadioBackup> _backups = const [];
  int? _busyNode;
  final List<String> _log = [];
  String? _error;

  TestMeshPutBack get _store =>
      TestMeshPutBack(ref.read(sharedPreferencesProvider));

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _nameOf(int nodeNum) {
    final name = ref.read(meshRadioProvider).nodes[nodeNum]?.longName ?? '';
    return name.isEmpty ? shortNodeId(nodeNum) : name;
  }

  Future<void> _load() async {
    final roles = ref.read(radioRolesProvider);
    final entries = await _store.sync(roles, nameOf: _nameOf);
    final inMesh = {
      for (final e in TestMeshPutBack.fromRoles(roles)) e.nodeNum,
    };
    List<RadioBackup> backups = const [];
    try {
      backups = await _service.list();
    } catch (_) {
      // No backups folder yet: every row says so.
    }
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _inMesh = inMesh;
      _backups = backups;
    });
  }

  Future<void> _putBack(PutBackEntry e, RadioBackup original) async {
    setState(() {
      _busyNode = e.nodeNum;
      _error = null;
      _log.clear();
    });
    final r = await putBackConnectedNode(
      context: context,
      ref: ref,
      service: _service,
      backup: original,
      onStep: (s) {
        if (mounted) setState(() => _log.add(s));
      },
    );
    if (!r.cancelled && r.error == null) {
      await _store.markRestored(e.nodeNum);
    }
    if (!mounted) return;
    setState(() {
      _busyNode = null;
      _error = r.error;
    });
    await _load();
  }

  Future<void> _clear() async {
    await _store.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hint = theme.textTheme.bodyMedium
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final link = ref.watch(meshLinkStateProvider).valueOrNull;
    final radio = ref.watch(meshRadioProvider);
    final connectedNode =
        link == RadioConnectionState.ready ? radio.myNodeId : null;
    final recording = ref.watch(activeSessionProvider).valueOrNull != null;
    final entries = _entries;
    final allDone =
        entries != null && entries.isNotEmpty && entries.every((e) => e.restored);
    return Scaffold(
      appBar: AppBar(title: const Text('Put the test mesh back')),
      body: WideColumn(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Connect to each node in turn over Bluetooth and put it back '
              'the way it was before Node Setup. Its original settings come '
              'from the backup made the first time it was set up.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            if (recording)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('End the recording session first.',
                    style: TextStyle(color: theme.status.warning)),
              ),
            if (entries == null)
              const Center(child: CircularProgressIndicator())
            else if (entries.isEmpty)
              Text('No node is set up for testing on this phone.',
                  key: const ValueKey('put-back-empty'), style: hint)
            else
              for (final e in entries)
                _row(e, connectedNode, recording, theme, hint),
            for (final line in _log) Text('• $line'),
            if (_busyNode != null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!,
                    style: TextStyle(color: theme.colorScheme.error)),
              ),
            if (allDone)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text('Every node is back the way it was.',
                    key: const ValueKey('put-back-all-done'),
                    style: TextStyle(color: theme.status.ok)),
              ),
            if (entries != null && entries.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('put-back-clear'),
                  onPressed: _busyNode == null ? _clear : null,
                  child: Text(allDone ? 'Clear the list' : 'Start the list over'),
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _row(PutBackEntry e, int? connectedNode, bool recording,
      ThemeData theme, TextStyle? hint) {
    final original = TestMeshPutBack.originalFor(_backups, e.nodeNum);
    final connected = connectedNode == e.nodeNum;
    // A node that lost its role without being ticked here was forgotten
    // or restored elsewhere: it may or may not still be on MeshTest.
    final where = _inMesh.contains(e.nodeNum)
        ? 'Still on MeshTest'
        : 'No longer in Node Setup';
    final status = e.restored
        ? 'Put back'
        : original == null
            ? '$where · no original backup on this phone'
            : '$where · original saved ${backupDay(original.savedAt)}';
    final Widget? action;
    if (e.restored) {
      action = Icon(Icons.check_circle, color: theme.status.ok);
    } else if (original == null) {
      action = null;
    } else if (connected) {
      action = FilledButton(
        key: ValueKey('put-back-node-${e.nodeNum}'),
        onPressed: _busyNode != null || recording
            ? null
            : () => _putBack(e, original),
        child: const Text('Put back'),
      );
    } else {
      action = OutlinedButton(
        key: ValueKey('put-back-connect-${e.nodeNum}'),
        onPressed: _busyNode != null
            ? null
            : () => showConnectDialog(context, askAboutBase: false),
        child: const Text('Connect'),
      );
    }
    return ListTile(
      key: ValueKey('put-back-row-${e.nodeNum}'),
      contentPadding: EdgeInsets.zero,
      leading: Icon(switch (e.role) {
        TestMeshRole.mobile => Icons.directions_walk,
        TestMeshRole.base => Icons.cell_tower,
        TestMeshRole.relay => Icons.alt_route,
      }),
      title: Text('${e.role.label}: '
          '${e.name.isEmpty ? shortNodeId(e.nodeNum) : e.name}'),
      subtitle: Text(connected && !e.restored ? '$status · connected' : status,
          style: e.restored ? TextStyle(color: theme.status.ok) : hint),
      trailing: action,
    );
  }
}
