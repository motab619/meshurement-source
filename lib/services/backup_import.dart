// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:io';

import 'package:path/path.dart' as p;

import '../utils/app_info.dart';
import '../utils/user_errors.dart';
import 'radio_backup_service.dart';

/// Node backups are a few kilobytes; anything far bigger is not one (and
/// is not read into memory).
const maxBackupFileBytes = 1024 * 1024;

/// What importing one file gave: the stored backup, or why not, and the
/// sentence to show either way.
class BackupImportResult {
  final RadioBackup? backup;
  final String message;
  const BackupImportResult._(this.backup, this.message);

  bool get ok => backup != null;
}

/// Add [file] to the node backups: the one import path, used by the
/// "Import backup…" button and by files opened from Mail, Files or AirDrop.
///
/// [RadioBackupService.import] applies the safety rules (the backup is kept
/// as "Imported", never a node's original, Meshtastic admin keys dropped).
/// Nothing is written to a node. Never throws.
Future<BackupImportResult> importBackupFile(
    RadioBackupService service, File file) async {
  try {
    if (await file.length() > maxBackupFileBytes) {
      return const BackupImportResult._(null, 'Could not import: $notABackup');
    }
    final b = await service.import(file);
    final name = b.ownerName.trim().isNotEmpty
        ? b.ownerName.trim()
        : p.basename(file.path);
    // The same settings as the newest backup of that node: nothing added.
    if (b.unchanged) {
      return BackupImportResult._(b, 'Already in your node backups: $name');
    }
    return BackupImportResult._(b, 'Backup imported: $name');
  } on FormatException catch (e) {
    return BackupImportResult._(null, 'Could not import: ${_formatText(e)}');
  } catch (e) {
    return BackupImportResult._(null,
        'Could not import: ${userMessage(e, doing: 'importing the backup')}');
  }
}

const notABackup = 'This is not a ${AppInfo.displayName} backup file.';

/// [RadioBackupService.import]'s [FormatException]s in words.
String _formatText(FormatException e) {
  final m = e.message;
  if (m.startsWith('Not a ')) return notABackup;
  if (m.startsWith('Unsupported backup version') ||
      m.startsWith('Unknown radio protocol')) {
    return 'This backup was made by a newer version of '
        '${AppInfo.displayName}. Update the app, then try again.';
  }
  return 'This backup file is damaged and can\'t be read.';
}
