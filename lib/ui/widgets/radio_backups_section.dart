// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/radio/mesh_radio.dart';
import '../../demo/demo_mode.dart';
import '../../data/radio/meshtastic/meshtastic_contacts.dart';
import '../../providers.dart';
import '../../services/backup_import.dart';
import '../../services/radio_backup_service.dart';
import '../protocol_text.dart' show protocolLabel;
import '../../services/radio_roles.dart';
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';
import '../../utils/user_errors.dart';
import 'connection_banner.dart' show showConnectDialog;

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Oct 12" in the phone's time zone.
String backupDay(DateTime d) {
  final t = d.toLocal();
  return '${_months[t.month - 1]} ${t.day}';
}

const _keyWarning = 'This includes the channel keys. Only share it with '
    'people who should be on those channels.';

class _RestoreResult {
  final bool cancelled;
  final String? error;
  const _RestoreResult({this.cancelled = false, this.error});
}

/// Confirm (with a current -> after diff) and run a restore of [backup] onto
/// the connected radio. For the original, also forget the radio's role.
Future<_RestoreResult> _restoreFlow({
  required BuildContext context,
  required WidgetRef ref,
  required RadioBackupService service,
  required RadioBackup backup,
  required void Function(String) onStep,
  required bool putBack,
}) async {
  if (ref.read(activeSessionProvider).valueOrNull != null) {
    return const _RestoreResult(
        error: 'End the recording session before restoring a node.');
  }
  final radio = ref.read(meshRadioProvider);
  if (!RadioBackupService.supports(radio)) {
    return const _RestoreResult(
        error: 'Connect a Meshtastic or MeshCore node first');
  }
  if (radio.protocol != backup.protocol) {
    return _RestoreResult(
        error: 'This backup is from a ${protocolLabel(backup.protocol)} '
            'node; connect one to restore it');
  }
  final reboots = backup.protocol == RadioProtocol.meshtastic;
  // A base that holds the mobile radio's key from Radio Setup: the
  // restore takes it out (a backup with admin keys puts its own list
  // back; an older one has the mobile's key removed from the current
  // list).
  // A relay holds the same kind of grant, recorded on the relay.
  final roles = ref.read(radioRolesProvider);
  final relay = roles.relayOfNode(backup.nodeNum);
  final isBase = roles.nodeOf(RadioRole.base) == backup.nodeNum;
  final grantedTo =
      relay != null ? relay.remoteAdminNode : roles.remoteAdminGrantedNode;
  final holdsGrant = isBase || relay != null;
  final mobileKey = holdsGrant && grantedTo != null && reboots
      ? MeshtasticContacts(ref.read(sharedPreferencesProvider))
          .get(grantedTo)
          ?.publicKey
      : null;
  final grantHeld = holdsGrant && grantedTo != null && reboots;
  List<BackupDiffLine> diff = const [];
  try {
    diff = restoreDiff(await service.snapshot(radio), backup);
  } catch (_) {
    // Settings not read yet: restore itself will say so.
  }
  if (!context.mounted) return const _RestoreResult(cancelled: true);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(putBack
          ? 'Put ${backup.ownerName} back the way it was?'
          : 'Restore ${backup.ownerName}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Settings saved ${backupDay(backup.savedAt)}.'),
            const SizedBox(height: 8),
            for (final (i, l) in diff.indexed) ...[
              if (i > 0) const Divider(height: 1),
              _DiffRow(l),
            ],
            if (diff.isEmpty) Text(backup.summary),
            const SizedBox(height: 8),
            Text('${putBack ? 'Pings and sessions stop working on this node '
                    'until you run Node Setup on it again. ' : ''}'
                '${grantHeld ? 'It also removes the mobile node\'s admin '
                    'access to this ${relay != null ? 'relay' : 'base'}. ' : ''}'
                '${reboots ? 'The node reboots and the app reconnects.' : 'The node takes the settings without restarting.'}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(putBack ? 'Put back' : 'Restore'),
        ),
      ],
    ),
  );
  if (ok != true) return const _RestoreResult(cancelled: true);
  // Set once the restore reports progress, i.e. it got past its checks and
  // may have written part of the settings.
  var started = false;
  try {
    final outcome = await service.restore(radio, backup, onStep: (step) {
      started = true;
      onStep(step);
    }, removeAdminKeys: [
      if (mobileKey != null && mobileKey.length == 32) mobileKey
    ]);
    final revoked = mobileKey != null && outcome.removed(mobileKey);
    if (revoked && isBase) await roles.clearRemoteAdmin();
    if (putBack) await roles.clearNode(backup.nodeNum);
    // The base runs at the backup's TX power now, which the app doesn't
    // track: unknown until Node Setup or a remote change sets it.
    if (isBase) await roles.clearBaseTxPower();
    if (grantHeld && !revoked) {
      return const _RestoreResult(
          error: 'Restored, but the mobile node may still be able to change '
              'this node from a distance: its key is still in the admin '
              'list, or the list could not be read. Restore the original '
              'settings, or remove the key in the node\'s own app.');
    }
    return const _RestoreResult();
  } catch (e) {
    // Part of the backup may be on the base now.
    if (started && isBase) await roles.clearBaseTxPower();
    var why = userMessage(e, doing: 'restoring the node');
    if (!RegExp(r'[.!?]$').hasMatch(why)) why = '$why.';
    return _RestoreResult(
        error: started
            ? 'Restore failed: $why The node may have only some of these '
                'settings now: restore again once it\'s connected.'
            : 'Restore failed: $why');
  }
}

/// "Put this node back the way it was" for [backup] (an original) on the
/// connected node, as the backups screen does: confirm with the diff,
/// restore, forget the node's role. For the test mesh put-back checklist.
Future<({bool cancelled, String? error})> putBackConnectedNode({
  required BuildContext context,
  required WidgetRef ref,
  required RadioBackupService service,
  required RadioBackup backup,
  required void Function(String) onStep,
}) async {
  final r = await _restoreFlow(
      context: context,
      ref: ref,
      service: service,
      backup: backup,
      onStep: onStep,
      putBack: true);
  return (cancelled: r.cancelled, error: r.error);
}

/// One setting in the restore preview: its name, then now → after. Rows
/// the restore won't change are dimmed.
class _DiffRow extends StatelessWidget {
  final BackupDiffLine line;
  const _DiffRow(this.line);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dim = theme.colorScheme.onSurfaceVariant;
    return Opacity(
      opacity: line.changed ? 1 : 0.55,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(line.label,
                style: theme.textTheme.labelMedium?.copyWith(color: dim)),
            const SizedBox(height: 2),
            if (line.changed)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  Text(line.from, style: TextStyle(color: dim)),
                  Icon(Icons.arrow_forward, size: 16, color: dim),
                  Text(line.to,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              )
            else
              Text('${line.to} · no change'),
          ],
        ),
      ),
    );
  }
}

/// The connected radio and its newest-first backups, for UI that offers
/// "put this radio back".
RadioBackup? _originalFor(List<RadioBackup> all, int? node) => node == null
    ? null
    : RadioBackup.originalOf(all.where((b) => b.nodeNum == node));

/// "Put this node back the way it was": restores the connected radio's
/// original backup. Hidden unless the connected radio has one (and, with
/// [onlyWhen], the predicate holds, e.g. "is on the MeshTest channel").
class RestoreOriginalButton extends ConsumerStatefulWidget {
  final RadioBackupService? service;
  final bool Function(MeshRadio radio)? onlyWhen;
  final VoidCallback? onRestored;

  /// A quiet text link instead of the filled button (Radio Setup, where
  /// applying is the main action).
  final bool asLink;
  const RestoreOriginalButton(
      {super.key,
      this.service,
      this.onlyWhen,
      this.onRestored,
      this.asLink = false});

  @override
  ConsumerState<RestoreOriginalButton> createState() =>
      RestoreOriginalButtonState();
}

class RestoreOriginalButtonState extends ConsumerState<RestoreOriginalButton> {
  late final RadioBackupService _service =
      widget.service ?? RadioBackupService();
  RadioBackup? _original;
  int? _loadedFor;
  bool _busy = false;
  final List<String> _log = [];
  String? _error;

  Future<void> reload() async {
    // Scheduled from build as a microtask: the button can be gone by then
    // (Node Setup switching to the other node, field test 2026-11-23:
    // 'Cannot use "ref" after the widget was disposed').
    if (!mounted) return;
    final radio = ref.read(meshRadioProvider);
    final node = radio.myNodeId;
    final all = await _service.list();
    if (mounted) {
      setState(() {
        _loadedFor = node;
        _original = _originalFor(all, node);
      });
    }
  }

  Future<void> _go() async {
    final b = _original!;
    setState(() {
      _busy = true;
      _error = null;
      _log.clear();
    });
    final r = await _restoreFlow(
      context: context,
      ref: ref,
      service: _service,
      backup: b,
      putBack: true,
      onStep: (s) {
        if (mounted) setState(() => _log.add(s));
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = r.error;
    });
    if (!r.cancelled && r.error == null) widget.onRestored?.call();
  }

  @override
  Widget build(BuildContext context) {
    final link = ref.watch(meshLinkStateProvider).valueOrNull;
    final radio = ref.read(meshRadioProvider);
    final node = radio.myNodeId;
    if (_loadedFor != node) {
      _loadedFor = node;
      Future.microtask(reload);
    }
    final recording = ref.watch(activeSessionProvider).valueOrNull != null;
    final show = link == RadioConnectionState.ready &&
        !radio.isDemo &&
        _original != null &&
        (widget.onlyWhen?.call(radio) ?? true);
    if (!show && !_busy && _log.isEmpty && _error == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (show && widget.asLink)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('put-back-link'),
                onPressed: _busy || recording ? null : _go,
                icon: const Icon(Icons.history),
                label: const Text('Put this node back the way it was'),
              ),
            )
          else if (show)
            FilledButton.icon(
              onPressed: _busy || recording ? null : _go,
              icon: const Icon(Icons.history),
              label: const Text('Put this node back the way it was'),
            ),
          if (show && recording)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('End the recording session first',
                  style: PanelText.body(context,
                      color: PanelColors.of(context).fix)),
            ),
          for (var i = 0; i < _log.length; i++)
            StepLogRow(
              number: i + 1,
              text: _log[i],
              state: i < _log.length - 1 || !_busy
                  ? (i == _log.length - 1 && _error != null
                      ? StepLogState.failed
                      : StepLogState.done)
                  : StepLogState.current,
            ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PanelNote(
                  kind: PanelNoteKind.warning, title: 'Failed', text: _error!),
            ),
        ],
      ),
    );
  }
}

/// Saved radio settings, grouped per radio: made automatically before Radio
/// Setup changes a radio, or on demand. The first save for a radio is pinned
/// as its original settings.
class RadioBackupsSection extends ConsumerStatefulWidget {
  /// Storage override for tests.
  final RadioBackupService? service;

  /// The "Backups" heading (off on its own screen, whose app bar names it).
  final bool showHeading;

  /// A backup file opened from outside the app (Mail, Files, AirDrop):
  /// imported once when the section first shows, like Import backup….
  final String? openedFile;
  const RadioBackupsSection(
      {super.key, this.service, this.showHeading = true, this.openedFile});

  @override
  ConsumerState<RadioBackupsSection> createState() =>
      RadioBackupsSectionState();
}

class RadioBackupsSectionState extends ConsumerState<RadioBackupsSection> {
  late final RadioBackupService _service =
      widget.service ?? RadioBackupService();
  final _putBackKey = GlobalKey<RestoreOriginalButtonState>();
  List<RadioBackup>? _backups;
  bool _busy = false;
  final List<String> _log = [];
  String? _error;
  final Set<int> _showAll = {};

  @override
  void initState() {
    super.initState();
    final opened = widget.openedFile;
    if (opened != null) {
      unawaited(_importFile(File(opened), deleteAfter: true));
    } else {
      reload();
    }
  }

  /// Re-read the backup files (call after Radio Setup made a new one).
  Future<void> reload() async {
    final list = await _service.list();
    if (mounted) setState(() => _backups = list);
    _putBackKey.currentState?.reload();
  }

  Future<void> _backUpNow() async {
    final radio = ref.read(meshRadioProvider);
    if (!RadioBackupService.supports(radio)) {
      _snack('Connect a Meshtastic or MeshCore node first');
      return;
    }
    try {
      final b = await _service.save(radio, reason: backupReasonByHand);
      _snack(b.unchanged
          ? 'Nothing changed since ${backupDay(b.savedAt)}; that backup '
              'still matches ${b.radioName}'
          : 'Saved ${b.radioName} (${b.summary})');
      await reload();
    } catch (e) {
      _snack(
          'Could not back up: ${userMessage(e, doing: 'backing up the node')}');
    }
  }

  Future<void> _import() async {
    if (DemoMode.enabled) return;
    final String? path;
    try {
      final picked = await FilePicker.platform.pickFiles();
      path = picked?.files.single.path;
    } catch (e) {
      _snack(
          'Could not import: ${userMessage(e, doing: 'importing the backup')}');
      return;
    }
    if (path == null) return;
    await _importFile(File(path));
  }

  /// Import [file] (picked, or opened from another app) and say how it
  /// went. Only adds to the list; nothing is written to a node.
  /// [deleteAfter]: the file is the app's own temporary copy.
  Future<void> _importFile(File file, {bool deleteAfter = false}) async {
    if (DemoMode.enabled) {
      // The demo shows the real backups folder: nothing is added to it.
      await reload();
      return;
    }
    final result = await importBackupFile(_service, file);
    if (deleteAfter) {
      try {
        await file.delete();
      } catch (_) {
        // Already gone, or the system's to clean up.
      }
    }
    await reload();
    _snack(result.message);
  }

  Future<void> _restore(RadioBackup b) async {
    setState(() {
      _busy = true;
      _error = null;
      _log.clear();
    });
    final r = await _restoreFlow(
      context: context,
      ref: ref,
      service: _service,
      backup: b,
      putBack: false,
      onStep: (s) {
        if (mounted) setState(() => _log.add(s));
      },
    );
    if (mounted) {
      setState(() {
        _busy = false;
        _error = r.error;
      });
    }
  }

  Future<void> _share(RadioBackup b, BuildContext rowContext) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Share backup file?'),
        content: const Text(_keyWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Share'),
          ),
        ],
      ),
    );
    if (ok != true || !rowContext.mounted) return;
    final box = rowContext.findRenderObject() as RenderBox?;
    final origin = box == null
        ? const Rect.fromLTWH(0, 0, 1, 1)
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      await Share.shareXFiles(
        [XFile(b.path)],
        subject: 'Node settings: ${b.radioName}',
        sharePositionOrigin: origin,
      );
    } catch (e) {
      _snack('Share failed: ${userMessage(e, doing: 'sharing the backup')}');
    }
  }

  Future<void> _delete(RadioBackup b) async {
    if (DemoMode.enabled) return;
    final isOriginal = b.original ||
        RadioBackup.originalOf(
                (_backups ?? []).where((x) => x.nodeNum == b.nodeNum))?.path ==
            b.path;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            isOriginal ? 'Delete the original settings?' : 'Delete backup?'),
        content: Text(isOriginal
            ? 'This is the only copy of how ${b.ownerName} was set up before '
                'Node Setup. It cannot be recovered.'
            : '${b.ownerName}, saved ${backupDay(b.savedAt)}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _service.delete(b);
    await reload();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final linkState = ref.watch(meshLinkStateProvider).valueOrNull;
    final radio = ref.read(meshRadioProvider);
    final roles = ref.watch(radioRolesProvider);
    final ready = linkState == RadioConnectionState.ready && !radio.isDemo;
    final connectedNode = ready ? radio.myNodeId : null;
    // Restore usually puts the radio back on its old (often public)
    // channels and reboots it: not while a session is recording.
    final recording = ref.watch(activeSessionProvider).valueOrNull != null;
    final backups = _backups;

    // Group by node; the connected radio's group first, then the rest by
    // newest backup.
    final byNode = <int, List<RadioBackup>>{};
    for (final b in backups ?? const <RadioBackup>[]) {
      byNode.putIfAbsent(b.nodeNum, () => []).add(b);
    }
    final nodes = byNode.keys.toList()
      ..sort((a, b) {
        if (a == connectedNode) return -1;
        if (b == connectedNode) return 1;
        return byNode[b]!.first.savedAt.compareTo(byNode[a]!.first.savedAt);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeading) ...[
          const Silkscreen('Backups'),
          const SizedBox(height: 10),
        ],
        Text(
          "Node Setup saves each node's settings before changing them, so "
          'you can restore them here.',
          style: PanelText.body(context),
        ),
        const SizedBox(height: 4),
        Text(
          'Meshtastic: name, channels, radio and base beacon settings. '
          'MeshCore: name, frequency, range setting, power, relaying and '
          'channels.',
          style: PanelText.body(context, color: PanelColors.of(context).muted)
              .copyWith(fontSize: 12.5),
        ),
        const SizedBox(height: 12),
        RestoreOriginalButton(
            key: _putBackKey, service: _service, onRestored: reload),
        LayoutBuilder(builder: (context, box) {
          final backUp = OutlinedButton.icon(
            onPressed: ready && !_busy && RadioBackupService.supports(radio)
                ? _backUpNow
                : null,
            icon: const Icon(Icons.save_alt),
            label:
                Text('Back up ${ready ? radio.displayName : 'this node'} now'),
          );
          // The demo shares the backups folder with the app outside it:
          // no importing or deleting the real files from there.
          final import = OutlinedButton.icon(
            key: const ValueKey('import-backup'),
            onPressed: _busy || DemoMode.enabled ? null : _import,
            icon: const Icon(Icons.file_open_outlined),
            label: const Text('Import backup…'),
          );
          // Side by side only where both fit on one line.
          if (box.maxWidth < MediaQuery.textScalerOf(context).scale(520)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [backUp, const SizedBox(height: 10), import],
            );
          }
          return Row(children: [
            Expanded(child: backUp),
            const SizedBox(width: 10),
            import,
          ]);
        }),
        if (backups != null && backups.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('No backups yet.',
                style: PanelText.body(context,
                    color: PanelColors.of(context).muted)),
          ),
        for (final node in nodes)
          _RadioGroup(
            key: ValueKey('group-$node'),
            backups: byNode[node]!,
            connected: node == connectedNode,
            role: roles.roleOfNode(node),
            recording: recording,
            busy: _busy,
            showAll: _showAll.contains(node),
            onToggleAll: () => setState(() {
              if (!_showAll.remove(node)) _showAll.add(node);
            }),
            onRestore: _restore,
            onShare: _share,
            onDelete: _delete,
          ),
        if (_log.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (var i = 0; i < _log.length; i++)
            StepLogRow(
              number: i + 1,
              text: _log[i],
              state: i == _log.length - 1 && _busy
                  ? StepLogState.current
                  : i == _log.length - 1 && _error != null
                      ? StepLogState.failed
                      : StepLogState.done,
            ),
        ],
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PanelNote(
                kind: PanelNoteKind.warning, title: 'Failed', text: _error!),
          ),
      ],
    );
  }
}

/// All backups of one radio. The connected radio's group is open; others
/// are one line ("MeshTest Base · original settings saved Oct 12 · Connect
/// to restore") that expands.
class _RadioGroup extends StatelessWidget {
  final List<RadioBackup> backups; // newest first
  final bool connected;
  final RadioRole? role;
  final bool recording;
  final bool busy;
  final bool showAll;
  final VoidCallback onToggleAll;
  final void Function(RadioBackup) onRestore;
  final void Function(RadioBackup, BuildContext) onShare;
  final void Function(RadioBackup) onDelete;

  const _RadioGroup({
    super.key,
    required this.backups,
    required this.connected,
    required this.role,
    required this.recording,
    required this.busy,
    required this.showAll,
    required this.onToggleAll,
    required this.onRestore,
    required this.onShare,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final oldest = backups.last;
    final original = RadioBackup.originalOf(backups);
    final others = backups.where((b) => b.path != original?.path).toList();
    final shown = showAll ? others : others.take(3).toList();
    final name = oldest.ownerName;
    final model = oldest.hardwareLabel;
    final title = '$name  ${oldest.nodeId}${model == null ? '' : ' · $model'}';
    final roleLabel = role?.label;
    final String? disabledReason = connected
        ? (recording ? 'End the recording session first' : null)
        : 'Connect to $name to restore';

    Widget row(RadioBackup b, {required bool pinned}) => _BackupRow(
          backup: b,
          pinned: pinned,
          canRestore: disabledReason == null && !busy,
          disabledReason: disabledReason,
          onRestore: () => onRestore(b),
          onShare: (ctx) => onShare(b, ctx),
          onDelete: () => onDelete(b),
        );

    final header = Row(
      children: [
        KeyLed(on: true, color: PanelColors.of(context).ok),
        const SizedBox(width: 8),
        Flexible(
          child: Text(title,
              style: PanelText.legend(context, size: 14)
                  .copyWith(letterSpacing: 0.3)),
        ),
        if (roleLabel != null) ...[
          const SizedBox(width: 8),
          _RoleBadge(roleLabel),
        ],
      ],
    );

    if (!connected) {
      final saved = original == null
          ? 'settings saved ${backupDay(oldest.savedAt)}'
          : 'original settings saved ${backupDay(original.savedAt)}';
      return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        leading: const KeyLed(on: false),
        title: Text(
          '$name${roleLabel == null ? '' : ' ($roleLabel)'} · $saved · '
          'Connect to restore',
          style: PanelText.body(context),
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                    '${oldest.nodeId}${model == null ? '' : ' · $model'}',
                    style: PanelReadoutStyle.small(context)),
              ),
              // Restore needs this radio connected: offer the switch here
              // instead of sending people back up to "Change".
              TextButton.icon(
                key: ValueKey('connect-$name'),
                onPressed: () =>
                    showConnectDialog(context, askAboutBase: false),
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: const Text('Connect…'),
              ),
            ],
          ),
          if (original != null) row(original, pinned: true),
          for (final b in shown) row(b, pinned: false),
          if (others.length > 3) _showAllButton(others.length),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (original != null) row(original, pinned: true),
          for (final b in shown) row(b, pinned: false),
          if (others.length > 3) _showAllButton(others.length),
        ],
      ),
    );
  }

  Widget _showAllButton(int n) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: onToggleAll,
          child: Text(showAll ? 'Show fewer' : 'Show all ($n)'),
        ),
      );
}

class _BackupRow extends StatelessWidget {
  final RadioBackup backup;
  final bool pinned;
  final bool canRestore;
  final String? disabledReason;
  final VoidCallback onRestore;
  final void Function(BuildContext) onShare;
  final VoidCallback onDelete;

  const _BackupRow({
    required this.backup,
    required this.pinned,
    required this.canRestore,
    required this.disabledReason,
    required this.onRestore,
    required this.onShare,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final b = backup;
    final confirmed = b.lastConfirmedAt.toLocal();
    final sameUntil = backupDay(confirmed) != backupDay(b.savedAt)
        ? ' · same until ${backupDay(confirmed)}'
        : '';
    return Builder(
      builder: (rowContext) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
                top: BorderSide(color: PanelColors.of(context).hairline)),
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (pinned)
                    Padding(
                      padding: const EdgeInsets.only(right: 8, top: 2),
                      child: Icon(Icons.push_pin,
                          size: 16, color: PanelColors.of(context).accentInk),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (pinned)
                          Text('Original settings',
                              style: PanelText.legend(context,
                                      size: 13,
                                      color: PanelColors.of(context).accentInk)
                                  .copyWith(letterSpacing: 0.4)),
                        Text(b.summary,
                            style: PanelReadoutStyle.value(context)),
                        Text(
                            '${b.imported ? 'Imported · ' : ''}'
                            '${pinned ? 'Saved ' : ''}${backupDay(b.savedAt)}'
                            '${b.savedName == null ? '' : ' · ${b.savedName}'}'
                            '$sameUntil',
                            style: PanelText.body(context,
                                    color: PanelColors.of(context).muted)
                                .copyWith(fontSize: 12.5)),
                        if (disabledReason != null)
                          Text(disabledReason!,
                              style: PanelText.body(context,
                                      color: PanelColors.of(context).fix)
                                  .copyWith(fontSize: 12.5)),
                      ],
                    ),
                  ),
                ]),
                // Under the text, so a narrow window keeps the summary
                // readable.
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  TextButton.icon(
                    onPressed: canRestore ? onRestore : null,
                    icon: const Icon(Icons.restore, size: 18),
                    label: const Text('Restore'),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    icon: const Icon(Icons.more_horiz),
                    onSelected: (v) {
                      switch (v) {
                        case 'share':
                          onShare(rowContext);
                        case 'delete':
                          onDelete();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                          value: 'share', child: Text('Share file')),
                      if (!DemoMode.enabled)
                        const PopupMenuItem(
                            value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A role tag ("Mobile", "Base") in the panel's boxed-tag look, with the
/// role's own wording.
class _RoleBadge extends StatelessWidget {
  const _RoleBadge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context).display;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(border: Border.all(color: c, width: 1.2)),
      child: Text(text,
          style: PanelText.legend(context, size: 11, color: c)
              .copyWith(letterSpacing: 1.2)),
    );
  }
}

/// Mono styles for backup summaries and ids.
abstract final class PanelReadoutStyle {
  static TextStyle value(BuildContext context) =>
      PanelText.value(context, size: 13, color: PanelColors.of(context).display)
          .copyWith(fontWeight: FontWeight.w400, height: 1.35);

  static TextStyle small(BuildContext context) => PanelText.silkscreen(context)
      .copyWith(letterSpacing: 0.8, fontSize: 11.5);
}
