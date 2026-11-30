// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// What the app does with a file it was opened with (`OpenedFileSource`):
// a base log goes through the base log import (confirm, Pro gate,
// duplicates, result), a node backup opens Node backups, which imports it, anything
// else gets one sentence. Wired once in MainScaffold; never in demo mode.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/radio_backup_service.dart';
import '../services/opened_file.dart';
import '../utils/app_info.dart';
import 'screens/base_logs_screen.dart';
import 'screens/radio_backups_screen.dart';

/// Start listening for opened files on behalf of [state]'s context, one
/// file at a time. Returns the subscription to cancel in dispose.
StreamSubscription<String> listenForOpenedFiles(
    ConsumerState state, WidgetRef ref) {
  final source = ref.read(openedFileSourceProvider);
  var chain = Future<void>.value();
  final sub = source.paths.listen((path) {
    chain = chain.then((_) async {
      // After the first frame, so the cold start's dialog has a navigator.
      await WidgetsBinding.instance.endOfFrame;
      if (!state.mounted) return;
      await handleOpenedFile(state.context, ref, path);
    });
  });
  unawaited(source.start());
  return sub;
}

/// The sentence for a file that is neither a base log nor a node backup.
const notOurFileMessage = 'That file isn\'t a ${AppInfo.displayName} base '
    'log or node backup, so there is nothing to import.';

/// Import the file at [path] (a copy the native side made for us).
/// [backups]: storage override for tests.
Future<void> handleOpenedFile(BuildContext context, WidgetRef ref, String path,
    {RadioBackupService? backups}) async {
  final messenger = ScaffoldMessenger.of(context);
  void say(String s) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
        SnackBar(key: const ValueKey('opened-file-result'), content: Text(s)));
  final List<int> bytes;
  try {
    bytes = await File(path).readAsBytes();
  } catch (e) {
    say('Could not open that file: $e');
    return;
  }
  if (!context.mounted) return;
  switch (classifyOpenedFile(path, bytes)) {
    case OpenedFileKind.baseLog:
      await importBaseLogBytes(context, ref, bytes, fromOutside: true);
    case OpenedFileKind.nodeBackup:
      // Node backups over whatever is showing; the screen imports the file
      // through the same path as its Import backup… button (kept as
      // imported, never a node's original) and says what happened.
      unawaited(Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => RadioBackupsScreen(service: backups, openedFile: path),
      )));
    case OpenedFileKind.unknown:
      say(notOurFileMessage);
  }
}
