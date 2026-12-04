// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../providers.dart';
import '../../services/csv_export_service.dart';
import '../../utils/user_errors.dart';
import '../../utils/app_info.dart';
import '../panel/panel.dart';
import '../panel_screens/coverage/coverage_panel_parts.dart';

enum ExportScope { session, map }

const exportPrivacyNote =
    'Exports include GPS positions; the base location is usually your home.';

Rect _originOf(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  return box == null
      ? const Rect.fromLTWH(0, 0, 1, 1)
      : box.localToGlobal(Offset.zero) & box.size;
}

/// iOS 26+ needs the share sheet's anchor, even on iPhone.
Future<void> _share(String path, String subject, Rect origin) =>
    Share.shareXFiles([XFile(path)],
        subject: subject, sharePositionOrigin: origin);

void _failed(BuildContext context, Object e) => ScaffoldMessenger.of(context)
    .showSnackBar(SnackBar(content: Text(userMessage(e, doing: 'exporting'))));

/// "Export…" dialog: pick a format and (when [sessionId] is given) the scope,
/// then share the file. On iOS the files are also kept in the Files app
/// (On My iPhone > Meshurement > Exports); on Android the app folder is
/// private, so the share sheet is the only way out.
Future<void> showExportDialog(
  BuildContext context,
  WidgetRef ref, {
  required int mapId,
  required String mapName,
  int? sessionId,
  String? sessionTitle,
}) async {
  final choice = await showDialog<(ExportFormat, ExportScope, Rect)>(
    context: context,
    builder: (_) => _ExportDialog(hasSession: sessionId != null),
  );
  if (choice == null || !context.mounted) return;
  final (format, scope, origin) = choice;
  try {
    final service = ref.read(csvExportServiceProvider);
    final session = scope == ExportScope.session && sessionId != null;
    final path = session
        ? await service.exportSession(sessionId, format: format)
        : await service.exportMap(mapId, format: format);
    await _share(path, session ? (sessionTitle ?? mapName) : mapName, origin);
  } catch (e) {
    if (context.mounted) _failed(context, e);
  }
}

/// Settings > Data > Export all data: one zip with everything.
Future<void> showExportAllDialog(BuildContext context, WidgetRef ref) async {
  final origin = await showDialog<Rect>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Export all data'),
      content: const Text(
          'A zip with every map and session: one CSV per session, one '
          'GeoJSON per map, and maps.json with the settings of each.\n\n'
          '$exportPrivacyNote'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        Builder(
          builder: (bctx) => FilledButton(
            onPressed: () => Navigator.pop(ctx, _originOf(bctx)),
            child: const Text('Export'),
          ),
        ),
      ],
    ),
  );
  if (origin == null || !context.mounted) return;
  try {
    final path = await ref.read(csvExportServiceProvider).exportAll();
    await _share(path, '${AppInfo.displayName} export', origin);
  } catch (e) {
    if (context.mounted) _failed(context, e);
  }
}

class _ExportDialog extends StatefulWidget {
  final bool hasSession;
  const _ExportDialog({required this.hasSession});

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  var _format = ExportFormat.csvV2;
  late var _scope = widget.hasSession ? ExportScope.session : ExportScope.map;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Dialog(
      backgroundColor: c.face,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: c.edge, width: 2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('EXPORT', style: PanelText.legend(context, size: 16)),
              const SizedBox(height: 14),
              if (widget.hasSession) ...[
                LedKeyGroup(
                  label: 'What',
                  expand: true,
                  minKeyWidth: 110,
                  keys: [
                    for (final (scope, label) in const [
                      (ExportScope.session, 'This session'),
                      (ExportScope.map, 'Whole map'),
                    ])
                      LedKey(
                        label: label,
                        selected: _scope == scope,
                        onPressed: () => setState(() => _scope = scope),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              const Silkscreen('Format'),
              const SizedBox(height: 8),
              for (final f in ExportFormat.values) ...[
                LedKey(
                  label: f.label,
                  caps: false,
                  selected: f == _format,
                  onPressed: () => setState(() => _format = f),
                ),
                const SizedBox(height: 6),
              ],
              const SizedBox(height: 8),
              const PanelNote(text: exportPrivacyNote),
              const SizedBox(height: 16),
              Row(
                children: [
                  PanelButton(
                    label: 'Cancel',
                    color: c.silkscreen,
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Builder(
                      builder: (bctx) => RecKey(
                        label: 'Export',
                        kind: RecKeyKind.neutral,
                        onPressed: () => Navigator.pop(
                            context, (_format, _scope, _originOf(bctx))),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
