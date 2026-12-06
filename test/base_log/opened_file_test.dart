// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Opening the app with a file (AirDrop, Files, Mail): the channel hands
// over the cold start's file and later ones, a base log goes through the
// import (confirm, Pro gate, result), anything else gets one sentence; and
// the iOS / Android declarations that make the OS offer the app.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/base_log_queries.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_log/meshlog_file.dart';
import 'package:mesh_analyzer/services/opened_file.dart';
import 'package:mesh_analyzer/services/pro_entitlement.dart';
import 'package:mesh_analyzer/ui/opened_file_handler.dart';
import 'package:mesh_analyzer/ui/screens/pro_paywall_screen.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/utils/app_channel.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../layout/window_sizes.dart';
import '../pro_entitlement_test.dart' show FakeStore;
import 'log_seed.dart';

/// The native side of `mesh_analyzer/app`: a queue `openedFile` drains,
/// and [nudge] for `fileOpened`.
class FakeNative {
  FakeNative() {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'openedFile') {
        asked++;
        return queue.isEmpty ? null : queue.removeAt(0);
      }
      return null;
    });
  }

  static const channel = MethodChannel(AppChannel.name);
  final queue = <String>[];
  var asked = 0;

  TestDefaultBinaryMessenger get messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// A file arrived while running.
  Future<void> nudge(String path) async {
    queue.add(path);
    await messenger.handlePlatformMessage(
        AppChannel.name,
        const StandardMethodCodec()
            .encodeMethodCall(const MethodCall('fileOpened')),
        (_) {});
  }

  void dispose() => messenger.setMockMethodCallHandler(channel, null);
}

class _Host extends ConsumerStatefulWidget {
  const _Host();
  @override
  ConsumerState<_Host> createState() => _HostState();
}

class _HostState extends ConsumerState<_Host> {
  @override
  void initState() {
    super.initState();
    listenForOpenedFiles(this, ref);
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('home'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late List<int> meshlog;
  late AppDatabase walker;
  late FakeNative native;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
        appName: 'Meshurement',
        packageName: 'x',
        version: '1.0.0',
        buildNumber: '1',
        buildSignature: '');
    dir = await Directory.systemTemp.createTemp('opened');
    final logger = AppDatabase.forTesting(NativeDatabase.memory());
    final id = await seedLog(logger);
    meshlog =
        encodeMeshlog(await logger.getBaseLogData(id), appVersion: '1.0.0+9');
    await logger.close();
    walker = AppDatabase.forTesting(NativeDatabase.memory());
    native = FakeNative();
  });

  tearDown(() async {
    native.dispose();
    await walker.close();
    await dir.delete(recursive: true);
  });

  String write(String name, List<int> bytes) {
    final f = File('${dir.path}/$name')..writeAsBytesSync(bytes);
    return f.path;
  }

  group('classifyOpenedFile', () {
    test('by extension, and by content when renamed', () {
      expect(classifyOpenedFile('a.meshlog', meshlog), OpenedFileKind.baseLog);
      expect(classifyOpenedFile('A.MESHLOG', [1, 2]), OpenedFileKind.baseLog);
      expect(classifyOpenedFile('attachment.zip', meshlog),
          OpenedFileKind.baseLog);
      expect(
          classifyOpenedFile('opened-file', meshlog), OpenedFileKind.baseLog);
      expect(classifyOpenedFile('b.mabackup', []), OpenedFileKind.nodeBackup);
      expect(
          classifyOpenedFile('b.json',
              utf8.encode(' {"format": "mesh-analyzer-radio-backup"}')),
          OpenedFileKind.nodeBackup);
    });

    test('anything else is unknown', () {
      final otherZip = ZipEncoder().encode(Archive()
        ..addFile(ArchiveFile.bytes('manifest.json', utf8.encode('{}'))));
      expect(classifyOpenedFile('x.zip', otherZip), OpenedFileKind.unknown);
      expect(classifyOpenedFile('x.txt', utf8.encode('hello')),
          OpenedFileKind.unknown);
      expect(classifyOpenedFile('x.json', utf8.encode('{"a": 1}')),
          OpenedFileKind.unknown);
      expect(classifyOpenedFile('x', []), OpenedFileKind.unknown);
    });
  });

  group('OpenedFileSource', () {
    test('the cold start file, then a later one on the nudge', () async {
      native.queue.add('/tmp/opened/a/first.meshlog');
      final s = OpenedFileSource();
      final got = <String>[];
      s.paths.listen(got.add);
      await s.start();
      expect(got, ['/tmp/opened/a/first.meshlog']);
      expect(native.asked, 2); // asks until null

      await native.nudge('file:///tmp/opened/b/second%20one.meshlog');
      await Future<void>.delayed(Duration.zero);
      expect(got.last, '/tmp/opened/b/second one.meshlog');
      s.dispose();
    });

    test('nothing waiting: nothing emitted', () async {
      final s = OpenedFileSource();
      final got = <String>[];
      s.paths.listen(got.add);
      await s.start();
      expect(got, isEmpty);
      s.dispose();
    });
  });

  group('handling an opened file', () {
    Future<void> pump(WidgetTester tester, {required bool pro}) async {
      await setWindow(tester, phone);
      final prefs = await SharedPreferences.getInstance();
      final e =
          ProEntitlement(prefs: prefs, store: FakeStore(), proOverride: pro);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWithValue(walker),
          proEntitlementProvider.overrideWithValue(e),
          isProProvider.overrideWith((ref) => Stream.value(pro)),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const _Host()),
      ));
    }

    /// Let real file and database work finish between frames. With [until],
    /// keeps going (up to about 6 s) until it shows: on a loaded machine the
    /// file work can take longer than the six rounds.
    Future<void> settle(WidgetTester tester, {Finder? until}) async {
      for (var i = 0; i < (until == null ? 6 : 200); i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump();
        if (until != null && i >= 5 && until.evaluate().isNotEmpty) break;
      }
    }

    testWidgets('cold start: asks, imports, says so', (tester) async {
      native.queue.add(write('MeshTest-Base-2026-11-20.meshlog', meshlog));
      await pump(tester, pro: true);
      await settle(tester,
          until: find.byKey(const ValueKey('base-log-open-confirm')));
      expect(
          find.byKey(const ValueKey('base-log-open-confirm')), findsOneWidget);
      expect(find.textContaining('MeshTest Base'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('base-log-open-import')));
      await settle(tester,
          until: find.byKey(const ValueKey('base-log-import-result')));
      expect(
          find.byKey(const ValueKey('base-log-import-result')), findsOneWidget);
      expect(find.textContaining('Imported the base log of MeshTest Base'),
          findsOneWidget);
      final logs =
          await tester.runAsync(() => walker.getBaseLogByUuid('log-1'));
      expect(logs?.imported, isTrue);
    });

    testWidgets('a later file while running; the same log again updates',
        (tester) async {
      await pump(tester, pro: true);
      await settle(tester);
      expect(find.byKey(const ValueKey('base-log-open-confirm')), findsNothing);

      for (final word in ['Imported', 'Updated']) {
        await tester
            .runAsync(() => native.nudge(write('$word.meshlog', meshlog)));
        await settle(tester,
            until: find.byKey(const ValueKey('base-log-open-import')));
        await tester.tap(find.byKey(const ValueKey('base-log-open-import')));
        await settle(tester, until: find.textContaining('$word the base log'));
        expect(find.textContaining('$word the base log'), findsOneWidget);
      }
    });

    testWidgets('a file that is not a base log: one sentence', (tester) async {
      native.queue.add(write('notes.txt', utf8.encode('hello')));
      await pump(tester, pro: true);
      await settle(tester, until: find.text(notOurFileMessage));
      expect(find.byKey(const ValueKey('base-log-open-confirm')), findsNothing);
      expect(find.text(notOurFileMessage), findsOneWidget);
    });

    testWidgets('a damaged base log says why', (tester) async {
      native.queue.add(write('broken.meshlog', [1, 2, 3]));
      await pump(tester, pro: true);
      await settle(tester,
          until: find.textContaining('Could not import: Not a base log file'));
      expect(find.textContaining('Could not import: Not a base log file'),
          findsOneWidget);
    });

    testWidgets('without Pro the paywall follows the confirmation',
        (tester) async {
      native.queue.add(write('a.meshlog', meshlog));
      await pump(tester, pro: false);
      await settle(tester,
          until: find.byKey(const ValueKey('base-log-open-import')));
      await tester.tap(find.byKey(const ValueKey('base-log-open-import')));
      await settle(tester, until: find.byType(ProPaywallScreen));
      expect(find.byType(ProPaywallScreen), findsOneWidget);
      final logs =
          await tester.runAsync(() => walker.getBaseLogByUuid('log-1'));
      expect(logs, isNull);
    });
  });

  group('declarations', () {
    test('iOS exports the .meshlog type and lets the app open it', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      const uti = 'com.plateaunerd.meshurement.base-log';
      // Declared once as a type, once as a document type the app owns.
      expect(uti.allMatches(plist).length, 2);
      final decl =
          plist.substring(plist.indexOf('<key>UTExportedTypeDeclarations'));
      expect(decl, contains('<string>meshlog</string>'));
      expect(decl, contains('<string>$meshlogMimeType</string>'));
      // The .mabackup type keeps its old identifier (never renamed).
      expect(plist, contains('com.plateaunerd.mesh-analyzer.radio-backup'));
    });

    test('Android opens .meshlog by name and by its MIME type', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains(r'android:pathPattern=".*\\.meshlog"'));
      expect(
          manifest, contains('<data android:mimeType="$meshlogMimeType" />'));
      // Never claims every zip.
      expect(manifest, isNot(contains('"application/zip"')));
    });
  });
}
