// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/backup_import.dart';
import 'package:mesh_analyzer/services/radio_backup_service.dart';
import 'package:mesh_analyzer/ui/opened_file_handler.dart';
import 'package:mesh_analyzer/ui/screens/radio_backups_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_mesh_radio.dart';
import 'radio_backups_ui_test.dart' show backup;

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('opened_file'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// A file as the native side leaves it: the app's own temporary copy.
  File openedCopy(String name, String content) =>
      File('${dir.path}/$name')..writeAsStringSync(content);

  String validBackup() =>
      jsonEncode((backup(10, 'Shared', DateTime.utc(2026, 10, 20, 15)).toJson())
        // Whatever the file claims, an import is never the original.
        ..['original'] = true);

  group('importBackupFile', () {
    test('imports as Imported, never the original', () async {
      final svc = RadioBackupService(directory: Directory('${dir.path}/b'));
      final r = await importBackupFile(
          svc, openedCopy('Shared.mabackup', validBackup()));
      expect(r.ok, isTrue);
      expect(r.message, 'Backup imported: Shared');
      final listed = (await svc.list()).single;
      expect(listed.imported, isTrue);
      expect(listed.original, isFalse);
    });

    test('junk is not a backup, in words, and adds nothing', () async {
      final svc = RadioBackupService(directory: Directory('${dir.path}/b'));
      final r =
          await importBackupFile(svc, openedCopy('junk.mabackup', 'nope'));
      expect(r.ok, isFalse);
      expect(r.message,
          'Could not import: This is not a Meshurement backup file.');
      expect(await svc.list(), isEmpty);
    });
  });

  group('opening a file shows Node backups and imports it', () {
    late RadioBackupService svc;

    /// A home screen; [open] hands it a file as MainScaffold's listener
    /// does (`listenForOpenedFiles` → [handleOpenedFile]).
    late Future<void> Function(String path) open;

    Future<void> pump(WidgetTester tester, {String? pending}) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      svc = RadioBackupService(directory: Directory('${dir.path}/b'));
      final radio = FakeMeshRadio(myNodeId: 10);
      await radio.connect(const RadioDescriptor(id: 'A', name: 'a'));
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          meshRadioProvider.overrideWithValue(radio),
          activeSessionProvider
              .overrideWith((ref) => Stream<Session?>.value(null)),
        ],
        child: MaterialApp(
          home: Consumer(builder: (context, ref, _) {
            open = (path) async {
              await tester.runAsync(
                  () => handleOpenedFile(context, ref, path, backups: svc));
            };
            return const Scaffold(body: Text('home'));
          }),
        ),
      ));
      await tester.pump();
      if (pending != null) await open(pending);
      await settle(tester);
    }

    testWidgets('an opened backup is imported, with a snackbar',
        (tester) async {
      final file = openedCopy('Shared.mabackup', validBackup());
      await pump(tester, pending: file.path);
      expect(find.byType(RadioBackupsScreen), findsOneWidget);
      expect(find.text('Backup imported: Shared'), findsOneWidget);
      expect(find.text('Imported · Oct 20 · Shared'), findsOneWidget);
      final listed = (await tester.runAsync(svc.list))!.single;
      expect(listed.imported, isTrue);
      expect(listed.original, isFalse);
      // The app's temporary copy is gone once imported.
      expect(file.existsSync(), isFalse);
    });

    testWidgets('a file opened while the app runs is imported', (tester) async {
      await pump(tester);
      expect(find.byType(RadioBackupsScreen), findsNothing);
      await open(openedCopy('Shared.mabackup', validBackup()).path);
      await settle(tester);
      expect(find.byType(RadioBackupsScreen), findsOneWidget);
      expect(find.text('Backup imported: Shared'), findsOneWidget);
      expect((await tester.runAsync(svc.list))!, hasLength(1));
    });

    testWidgets('junk says so and adds nothing', (tester) async {
      await pump(tester, pending: openedCopy('junk.mabackup', '{}').path);
      expect(find.byType(RadioBackupsScreen), findsOneWidget);
      expect(
          find.text('Could not import: This is not a Meshurement backup '
              'file.'),
          findsOneWidget);
      expect((await tester.runAsync(svc.list))!, isEmpty);
    });
  });
}

/// Let file reads and writes finish between frames (until a snackbar is
/// up, or long enough that one would be).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 80 && find.byType(SnackBar).evaluate().isEmpty; i++) {
    await tester
        .runAsync(() => Future.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 500));
}
