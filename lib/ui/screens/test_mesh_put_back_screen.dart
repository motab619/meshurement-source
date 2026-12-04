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
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';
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
    final c = PanelColors.of(context);
    final hint = PanelText.body(context);
    final link = ref.watch(meshLinkStateProvider).valueOrNull;
    final radio = ref.watch(meshRadioProvider);
    final connectedNode =
        link == RadioConnectionState.ready ? radio.myNodeId : null;
    final recording = ref.watch(activeSessionProvider).valueOrNull != null;
    final entries = _entries;
    final allDone = entries != null &&
        entries.isNotEmpty &&
        entries.every((e) => e.restored);
    final left = entries?.where((e) => !e.restored).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Put the test mesh back')),
      body: PanelControlsTheme(
        child: PanelPage(
          children: [
            PanelSection(
              title: 'Test mesh',
              right: entries == null || entries.isEmpty
                  ? 'Put back'
                  : allDone
                      ? 'Done'
                      : '$left to go',
              dividers: false,
              children: [
                Gutter(Text(
                  'Connect to each node in turn over Bluetooth and put it '
                  'back the way it was before Node Setup. Its original '
                  'settings come from the backup made the first time it was '
                  'set up.',
                  style: hint,
                )),
                const SizedBox(height: 14),
                if (recording)
                  const Padding(
                    padding:
                        EdgeInsets.fromLTRB(panelGutter, 0, panelGutter, 12),
                    child: PanelNote(
                        kind: PanelNoteKind.caution,
                        text: 'End the recording session first.'),
                  ),
                if (entries == null)
                  const Center(child: CircularProgressIndicator())
                else if (entries.isEmpty)
                  Gutter(Text('No node is set up for testing on this phone.',
                      key: const ValueKey('put-back-empty'), style: hint))
                else
                  ProcedureList(steps: [
                    for (final (i, e) in entries.indexed)
                      _row(i + 1, e, connectedNode, recording),
                  ]),
                if (_log.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  for (var i = 0; i < _log.length; i++)
                    Gutter(StepLogRow(
                      number: i + 1,
                      text: _log[i],
                      state: i == _log.length - 1 && _busyNode != null
                          ? StepLogState.current
                          : i == _log.length - 1 && _error != null
                              ? StepLogState.failed
                              : StepLogState.done,
                    )),
                ],
                if (_busyNode != null)
                  const Gutter(vertical: 8, LinearProgressIndicator()),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        panelGutter, 8, panelGutter, 0),
                    child: PanelNote(
                        kind: PanelNoteKind.warning,
                        title: 'Failed',
                        text: _error!),
                  ),
                if (allDone)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        panelGutter, 16, panelGutter, 0),
                    child: Row(children: [
                      KeyLed(on: true, color: c.ok),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Every node is back the way it was.',
                            key: const ValueKey('put-back-all-done'),
                            style:
                                PanelText.legend(context, size: 14, color: c.ok)
                                    .copyWith(letterSpacing: 0.3)),
                      ),
                    ]),
                  ),
                if (entries != null && entries.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        panelGutter - 8, 8, panelGutter, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        key: const ValueKey('put-back-clear'),
                        onPressed: _busyNode == null ? _clear : null,
                        child: Text(
                            allDone ? 'Clear the list' : 'Start the list over'),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  ProcedureStep _row(
      int number, PutBackEntry e, int? connectedNode, bool recording) {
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
    if (e.restored || original == null) {
      action = null;
    } else if (connected) {
      action = Padding(
        padding: const EdgeInsets.only(top: 6),
        child: FilledButton(
          key: ValueKey('put-back-node-${e.nodeNum}'),
          onPressed: _busyNode != null || recording
              ? null
              : () => _putBack(e, original),
          child: const Text('Put back'),
        ),
      );
    } else {
      action = Padding(
        padding: const EdgeInsets.only(top: 6),
        child: OutlinedButton(
          key: ValueKey('put-back-connect-${e.nodeNum}'),
          onPressed: _busyNode != null
              ? null
              : () => showConnectDialog(context, askAboutBase: false),
          child: const Text('Connect'),
        ),
      );
    }
    final (word, kind) = e.restored
        ? ('OK', ProcedureStatus.ok)
        : original == null
            ? ('No backup', ProcedureStatus.fix)
            : connected
                ? ('Ready', ProcedureStatus.fix)
                : ('Connect', ProcedureStatus.wait);
    return ProcedureStep(
      key: ValueKey('put-back-row-${e.nodeNum}'),
      number: '$number',
      label: '${e.role.label}: '
          '${e.name.isEmpty ? shortNodeId(e.nodeNum) : e.name}',
      status: word,
      statusKind: kind,
      subtitle: connected && !e.restored ? '$status · connected' : status,
      action: action,
    );
  }
}
