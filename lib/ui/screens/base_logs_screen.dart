// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Base logs on this device (test mesh T4): the list with Share and Delete
// (on the logger device and on the walker), importing a `.meshlog` (Pro),
// and the merged base report of a session (reachable from the map
// detail's session tile).

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/database/app_database.dart';
import '../../data/database/base_log_queries.dart';
import '../../providers.dart';
import '../../services/base_log/base_log_merge.dart';
import '../../services/base_log/base_log_providers.dart';
import '../../services/base_log/meshlog_file.dart';
import '../../services/base_logger_providers.dart' show installIdOf;
import '../../services/pro_entitlement.dart';
import '../layout/window_class.dart';
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';
import '../widgets/pro_tag.dart';
import 'pro_paywall_screen.dart';

String _hm(DateTime t) {
  final l = t.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:'
      '${l.minute.toString().padLeft(2, '0')}';
}

String _day(DateTime t) {
  final l = t.toLocal();
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[l.month - 1]} ${l.day}, ${l.year}';
}

String _span(Duration d) => d.inMinutes < 120
    ? '${d.inMinutes} min'
    : '${(d.inMinutes / 60).toStringAsFixed(1)} h';

/// "MeshTest Base" or "!00000020".
String baseLogNodeName(BaseLog l) => (l.nodeName?.isNotEmpty ?? false)
    ? l.nodeName!
    : l.nodeNum == null
        ? 'Unknown node'
        : '!${l.nodeNum!.toRadixString(16).padLeft(8, '0')}';

/// Import a `.meshlog` (Pro) picked with the file picker. Shows what
/// happened in a snack bar.
Future<void> importBaseLogFlow(BuildContext context, WidgetRef ref) async {
  final pro = ref.read(proEntitlementProvider);
  if (!pro.canCreate(ProFeature.baseLogImport) &&
      !await showProPaywall(context, feature: ProFeature.baseLogImport)) {
    return;
  }
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final picked = await FilePicker.platform.pickFiles();
    final path = picked?.files.single.path;
    if (path == null) return;
    final bytes = await File(path).readAsBytes();
    if (!context.mounted) return;
    await importBaseLogBytes(context, ref, bytes);
  } catch (e) {
    _say(messenger, 'Could not import: $e');
  }
}

void _say(ScaffoldMessengerState messenger, String s) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(
      key: const ValueKey('base-log-import-result'), content: Text(s)));

/// Import [bytes] as a base log and say what happened (duplicates: the
/// same log again replaces the earlier copy, this device's own is refused).
///
/// [fromOutside]: the app was opened with the file (AirDrop, Files, Mail;
/// `OpenedFileSource`), so first say whose log it is and ask, then the Pro
/// gate (the paywall, continuing when bought there). The file picker's
/// flow has already passed the gate and the user chose the file.
Future<void> importBaseLogBytes(
    BuildContext context, WidgetRef ref, List<int> bytes,
    {bool fromOutside = false}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    if (fromOutside) {
      final c = decodeMeshlog(bytes);
      if (!await _confirmOpened(context, c)) return;
      if (!context.mounted) return;
      final pro = ref.read(proEntitlementProvider);
      if (!pro.canCreate(ProFeature.baseLogImport) &&
          !await showProPaywall(context, feature: ProFeature.baseLogImport)) {
        return;
      }
    }
    final r = await importMeshlog(ref.read(databaseProvider), bytes,
        installId: installIdOf(ref.read(sharedPreferencesProvider)));
    _say(
        messenger,
        '${r.replaced ? 'Updated' : 'Imported'} the base log of '
        '${r.nodeName ?? 'the base node'}. Sessions it overlaps show what '
        'the base heard.');
  } on FormatException catch (e) {
    _say(messenger, 'Could not import: ${e.message}');
  } catch (e) {
    _say(messenger, 'Could not import: $e');
  }
}

Future<bool> _confirmOpened(BuildContext context, MeshlogContents c) async {
  final name = c.nodeName ?? 'a base node';
  final started = c.log.startedAt.value;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('base-log-open-confirm'),
      title: const Text('Import this base log?'),
      content: Text('The base log of $name from ${_day(started)}, '
          '${_hm(started)} (${c.rowCount} rows). Sessions it overlaps will '
          'show what the base heard.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel')),
        FilledButton(
            key: const ValueKey('base-log-open-import'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Import')),
      ],
    ),
  );
  return ok ?? false;
}

/// Share base log [logId] as a `.meshlog` file (free).
Future<void> shareBaseLog(BuildContext context, WidgetRef ref, int logId,
    {Rect? origin}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final db = ref.read(databaseProvider);
    final data = await db.getBaseLogData(logId);
    final bytes = encodeMeshlog(data, appVersion: data.log.appVersion);
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, meshlogFileName(data.log)));
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: meshlogMimeType)],
      subject: 'Base log: ${baseLogNodeName(data.log)}',
      sharePositionOrigin: origin ?? const Rect.fromLTWH(0, 0, 1, 1),
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Share failed: $e')));
  }
}

/// The base logs on this device, each with Share and Delete.
class BaseLogList extends ConsumerWidget {
  /// The log being recorded now (no Delete for it).
  final int? recordingId;
  const BaseLogList({super.key, this.recordingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(baseLogsProvider).valueOrNull;
    final dim = PanelText.body(context, color: PanelColors.of(context).muted);
    if (logs == null) return const SizedBox.shrink();
    if (logs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('No base logs yet.',
            key: const ValueKey('base-logs-empty'), style: dim),
      );
    }
    return Column(
      key: const ValueKey('base-log-list'),
      children: [
        for (var i = 0; i < logs.length; i++) ...[
          if (i > 0)
            Container(height: 1, color: PanelColors.of(context).hairline),
          _row(context, ref, logs[i]),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, BaseLogSummary s) {
    final l = s.log;
    final recording = l.id == recordingId;
    final end = l.endedAt;
    final what = [
      _day(l.startedAt),
      '${_hm(l.startedAt)}–${end == null ? (recording ? 'now' : '?') : _hm(end)}',
      if (end != null) _span(end.difference(l.startedAt)),
      '${s.packets} packets',
      if (s.probes > 0) '${s.probes} pings',
    ].join(' · ');
    final c = PanelColors.of(context);
    return ListTile(
      key: ValueKey('base-log-${l.id}'),
      contentPadding: EdgeInsets.zero,
      leading: recording
          ? Semantics(
              label: 'Recording',
              child: KeyLed(on: true, color: c.danger),
            )
          : Icon(l.imported ? Icons.download_done : Icons.cell_tower,
              color: c.silkscreen),
      title: Text(baseLogNodeName(l), style: panelRowTitle(context)),
      subtitle: Text(
          style: PanelText.body(context),
          [
            what,
            if (l.imported) 'imported',
            if (recording) 'recording',
            if (l.stopReason != null) l.stopReason!,
          ].join(' · ')),
      isThreeLine: l.stopReason != null,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Builder(
          builder: (bc) => IconButton(
            key: ValueKey('base-log-share-${l.id}'),
            tooltip: 'Share',
            icon: const Icon(Icons.ios_share),
            onPressed: () {
              final box = bc.findRenderObject() as RenderBox?;
              shareBaseLog(context, ref, l.id,
                  origin: box == null
                      ? null
                      : box.localToGlobal(Offset.zero) & box.size);
            },
          ),
        ),
        IconButton(
          key: ValueKey('base-log-delete-${l.id}'),
          tooltip: recording ? 'Stop the logger to delete' : 'Delete',
          icon: const Icon(Icons.delete_outline),
          onPressed: recording ? null : () => _delete(context, ref, l),
        ),
      ]),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, BaseLog l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this base log?'),
        content: Text(l.imported
            ? 'Removes the imported log of ${baseLogNodeName(l)}. Your '
                'sessions stay as they are; they just no longer show what '
                'the base heard. You can import the file again.'
            : 'Permanently deletes everything this device logged at '
                '${baseLogNodeName(l)} in this run. Share it first if '
                'anyone needs it. This can\'t be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              key: const ValueKey('base-log-delete-confirm'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await ref.read(databaseProvider).deleteBaseLog(l.id);
  }
}

/// Settings → Data → Base logs: import (Pro) and the list.
class BaseLogsScreen extends ConsumerWidget {
  const BaseLogsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const BaseLogsScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pro = ref.watch(isProProvider).valueOrNull ??
        ref.read(proEntitlementProvider).isPro;
    return Scaffold(
      appBar: AppBar(title: const Text('Base logs')),
      body: PanelControlsTheme(
        child: PanelPage(
          children: [
            PanelSection(
              title: 'Base logs',
              right: 'Import',
              dividers: false,
              children: [
                Gutter(Text(
                  'A base log is what a second device at the base recorded: '
                  'every packet the base node heard, the pings it answered '
                  'and how busy the frequency was. Import its .meshlog file '
                  'here: each session it overlaps then shows, for every '
                  'lost ping, whether the base heard it.',
                  style: PanelText.body(context),
                )),
                const SizedBox(height: 14),
                Gutter(Row(children: [
                  Flexible(
                    child: FilledButton.icon(
                      key: const ValueKey('base-log-import'),
                      onPressed: () => importBaseLogFlow(context, ref),
                      icon: const Icon(Icons.file_open_outlined),
                      label: const Text('Import a base log…'),
                    ),
                  ),
                  if (!pro) ...[
                    const SizedBox(width: 10),
                    const ProTag(),
                  ],
                ])),
              ],
            ),
            const PanelSection(
              title: 'On this device',
              dividers: false,
              children: [Gutter(BaseLogList())],
            ),
          ],
        ),
      ),
    );
  }
}

/// The session tile's line when an imported base log overlaps the session:
/// opens the merged base report.
class BaseLogSessionLink extends ConsumerWidget {
  final Session session;
  const BaseLogSessionLink({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(sessionMergeProvider(session.id)).valueOrNull;
    if (m == null) return const SizedBox.shrink();
    final n = m.lost.length;
    final label = n == 0
        ? 'Base log'
        : 'Base log: the base heard ${m.baseHeard} of $n lost';
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        key: ValueKey('base-log-link-${session.id}'),
        style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        onPressed: () => BaseLogReportScreen.open(context, session),
        icon: const Icon(Icons.cell_tower, size: 16),
        label: Text(label),
      ),
    );
  }
}

/// The merged base report of one session (Pro: it exists only for an
/// imported log; logs already imported stay viewable after Pro lapses).
class BaseLogReportScreen extends ConsumerWidget {
  final Session session;
  const BaseLogReportScreen({super.key, required this.session});

  static Future<void> open(BuildContext context, Session s) =>
      Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => BaseLogReportScreen(session: s)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final merge = ref.watch(sessionMergeProvider(session.id));
    return Scaffold(
      appBar: AppBar(title: const Text('Base log report')),
      body: WideColumn(
        child: merge.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(16),
            child: Text('The base log could not be read: $e'),
          ),
          data: (m) => m == null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'No imported base log overlaps this session. Import '
                    'the .meshlog from the device that logged at the base '
                    '(Settings → Data → Base logs).',
                    key: const ValueKey('base-report-none'),
                    style: PanelText.body(context),
                  ),
                )
              : _Report(session: session, m: m),
        ),
      ),
    );
  }
}

class _Report extends StatelessWidget {
  final Session session;
  final SessionMerge m;
  const _Report({required this.session, required this.m});

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final dim =
        PanelText.body(context, color: c.muted).copyWith(fontSize: 12.5);
    final from = m.coverFrom!, to = m.coverTo!;
    final sessionMin = m.sessionEnd.difference(m.sessionStart).inMinutes;
    final coverMin = to.difference(from).inMinutes;
    final cover = m.coversAll
        ? 'The base log covers the whole session.'
        : 'The base log covers ${_hm(from)}–${_hm(to)} of this session '
            '($coverMin of $sessionMin min)'
            '${m.lostOutside == 0 ? '.' : '; ${m.lostOutside} lost '
                'ping${m.lostOutside == 1 ? ' falls' : 's fall'} outside it.'}';
    final logs = m.logs
        .map((l) => '${baseLogNodeName(l)}, ${_day(l.startedAt)} '
            '${_hm(l.startedAt)}–${l.endedAt == null ? '?' : _hm(l.endedAt!)}')
        .join('; ');
    String pct(double v) => '${v.toStringAsFixed(v < 10 ? 1 : 0)} %';
    final busy = m.busyMedianPct == null
        ? 'The log has no channel figures for this time.'
        : 'Median ${pct(m.busyMedianPct!)}, at most ${pct(m.busyMaxPct!)}';
    final unreadable = m.unreadableShare == null
        ? 'Not enough counter data to say (the node reports its counters '
            'every 15 minutes; it needs two readings and 30 packets).'
        : '${(m.unreadableShare! * 100).round()} % of what the base '
            'received it couldn\'t read (damaged, or another group\'s '
            'nodes on this frequency).';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PanelSurface(
          headerLeft: 'Base log report',
          headerRight: _day(session.startedAt),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: panelGutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  session.name.isNotEmpty
                      ? session.name
                      : 'Session ${_day(session.startedAt)} ${_hm(session.startedAt)}',
                  style: panelRowTitle(context),
                ),
                const SizedBox(height: 2),
                Text('Base log: $logs', style: dim),
                const SizedBox(height: 14),
                Text(m.sentence,
                    key: const ValueKey('base-report-sentence'),
                    style: PanelText.legend(context, size: 16)
                        .copyWith(letterSpacing: 0.3, height: 1.3)),
                const SizedBox(height: 8),
                Text(cover,
                    key: const ValueKey('base-report-cover'),
                    style: PanelText.body(context)),
                const SizedBox(height: 16),
                const Silkscreen('Lost pings'),
                const SizedBox(height: 10),
                TileGrid(
                  children: [
                    _Cell(
                      key: const ValueKey('base-report-heard'),
                      label: 'Base heard it, answer lost',
                      value: '${m.baseHeard}',
                    ),
                    _Cell(
                      key: const ValueKey('base-report-never'),
                      label: 'Base never heard it',
                      value: '${m.baseNeverHeard}',
                    ),
                    if (m.lostOutside + m.lostUnmatched > 0)
                      _Cell(
                        label: 'Outside the log or can\'t tell',
                        value: '${m.lostOutside + m.lostUnmatched}',
                      ),
                  ],
                ),
                if (m.lostUnmatched > 0 && session.protocol == 'meshcore')
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Link checks on MeshCore already carry both directions, '
                      'so the base log can\'t add to them; it shows the '
                      'frequency.',
                      style: dim,
                    ),
                  ),
                const SizedBox(height: 18),
                const Silkscreen('At the base, over that time'),
                const SizedBox(height: 8),
                _Line(
                    key: const ValueKey('base-report-busy'),
                    label: 'Frequency busy',
                    value: busy),
                _Line(
                    key: const ValueKey('base-report-strangers'),
                    label: 'Strangers heard',
                    value: m.strangers == 0
                        ? 'None: only your own nodes, as far as the logger knew'
                        : '${m.strangers} node${m.strangers == 1 ? '' : 's'} '
                            'outside your test mesh'),
                _Line(
                    key: const ValueKey('base-report-unreadable'),
                    label: 'Unreadable',
                    value: unreadable),
                if (m.noiseFloorDbm != null)
                  _Line(
                      key: const ValueKey('base-report-noise'),
                      label: 'Noise floor',
                      value: '${m.noiseFloorDbm} dBm'),
                const SizedBox(height: 14),
                const PanelNote(
                  text: 'Lost pings the base heard show on the map as a '
                      'hollow dot with a dot in the middle. Your recorded '
                      'session is unchanged: delete the base log and this '
                      'report goes with it.',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  final String label;
  final String value;
  const _Cell({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => ReadoutTile(label: label, value: value);
}

class _Line extends StatelessWidget {
  final String label;
  final String value;
  const _Line({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: PanelText.silkscreen(context)
                  .copyWith(fontSize: 10.5, letterSpacing: 1.8)),
          const SizedBox(height: 2),
          Text(value,
              style: PanelText.body(context,
                  color: PanelColors.of(context).legend)),
        ],
      ),
    );
  }
}

/// The tap readout's extra for a lost ping an imported log explains.
String lostPingReadoutSuffix(LostPingExplained e) {
  if (e.kind == LostPingKind.baseNeverHeard) {
    return 'The base never heard it (base log)';
  }
  final snr = e.uplinkSnr;
  final hops = e.uplinkHopCount;
  final path = hops == null
      ? ''
      : hops == 0
          ? ' direct'
          : ' via ${hops == 1 ? '1 hop' : '$hops hops'}';
  return 'The base heard it'
      '${snr == null ? '' : ' at ${snr.round()} dB'}$path; its answer was '
      'lost on the way back (base log)';
}
