// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Files the app is opened with (AirDrop, Files, Mail, a share sheet): a
// `.meshlog` base log or a `.mabackup` node backup. The native side
// (AppDelegate.swift `OpenedFiles`, MainActivity.kt) copies each into its
// temp/cache directory and queues the path; `openedFile` on the
// `mesh_analyzer/app` channel hands them over one at a time (null when
// none is waiting), and `fileOpened` from native says one just arrived.
// Dart asks once at start (cold start) and again on every nudge, so a file
// is never lost whichever comes first.

import 'dart:async';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../utils/app_channel.dart';
import 'base_log/meshlog_file.dart';
import 'radio_backup_service.dart';

/// What an opened file is.
enum OpenedFileKind { baseLog, nodeBackup, unknown }

/// The kind of the file [name] with content [bytes]: by extension first,
/// then by content (a zip whose manifest says `meshurement-base-log`, or
/// a backup's JSON `format`), since a mail app or Android's Downloads may
/// rename it.
OpenedFileKind classifyOpenedFile(String name, List<int> bytes) {
  final ext = p.extension(name).toLowerCase();
  if (ext == '.$meshlogExtension') return OpenedFileKind.baseLog;
  if (ext == backupExtension) return OpenedFileKind.nodeBackup;
  if (bytes.length > 4 && bytes[0] == 0x50 && bytes[1] == 0x4b) {
    try {
      final zip = ZipDecoder().decodeBytes(bytes);
      final mf = zip.findFile('manifest.json');
      if (mf != null) {
        final j = jsonDecode(utf8.decode(mf.content as List<int>));
        if (j is Map && j['format'] == meshlogFormat) {
          return OpenedFileKind.baseLog;
        }
      }
    } catch (_) {
      // Not a readable zip.
    }
    return OpenedFileKind.unknown;
  }
  // JSON: skip leading whitespace, look for an object with our format.
  final start = bytes.indexWhere((b) => b > 0x20);
  if (start >= 0 && bytes[start] == 0x7b /* { */) {
    try {
      final j = jsonDecode(utf8.decode(bytes));
      if (j is Map && j['format'] == backupFormat) {
        return OpenedFileKind.nodeBackup;
      }
    } catch (_) {
      // Not JSON.
    }
  }
  return OpenedFileKind.unknown;
}

/// The paths of files the app was opened with, from the native side.
class OpenedFileSource {
  OpenedFileSource({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(AppChannel.name);

  final MethodChannel _channel;
  final _paths = StreamController<String>.broadcast();
  bool _started = false;
  bool _fetching = false;
  bool _again = false;

  /// Each opened file's local path, once.
  Stream<String> get paths => _paths.stream;

  /// Listen for `fileOpened` and collect what is already waiting (the file
  /// a cold start was opened with). Listen to [paths] before calling.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'fileOpened') await fetch();
      return null;
    });
    await fetch();
  }

  /// Ask native for every waiting file (also on app resume, in case a nudge
  /// was missed). A nudge during a fetch runs it once more afterwards.
  Future<void> fetch() async {
    if (_fetching) {
      _again = true;
      return;
    }
    _fetching = true;
    try {
      do {
        _again = false;
        await _drain();
      } while (_again);
    } finally {
      _fetching = false;
    }
  }

  Future<void> _drain() async {
    // Bounded: a native side that never says null can't spin forever.
    for (var i = 0; i < 20; i++) {
      final String? raw;
      try {
        raw = await _channel.invokeMethod<String>('openedFile');
      } on PlatformException {
        return;
      } on MissingPluginException {
        return; // tests, desktop
      }
      if (raw == null || raw.isEmpty) return;
      _paths.add(raw.startsWith('file:') ? Uri.parse(raw).toFilePath() : raw);
    }
  }

  void dispose() {
    if (_started) _channel.setMethodCallHandler(null);
    _paths.close();
  }
}

final openedFileSourceProvider = Provider<OpenedFileSource>((ref) {
  final s = OpenedFileSource();
  ref.onDispose(s.dispose);
  return s;
});
