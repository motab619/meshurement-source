// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The second-node picker closes without "Cannot use ref after the widget
// was disposed" (field log 2026-11-27, B2): after a pick and on Cancel.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/out_of_range_monitor.dart';
import 'package:mesh_analyzer/services/range_test_detector.dart';
import 'package:mesh_analyzer/services/second_node.dart';
import 'package:mesh_analyzer/ui/widgets/network/second_node_row.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/ble/radio_scanner.dart';

/// The real refusal rules, but connecting only records the pick (the
/// recording side is covered by test/second_node_test.dart).
class _PickRecorder extends SecondNode {
  _PickRecorder({
    required super.db,
    required super.primary,
    required super.prefs,
    required super.outOfRangeMonitor,
  }) : super(
          gps: GpsService(),
          factory: (_) => FakeMeshRadio(protocol: RadioProtocol.meshcore),
          rangeTestDetector: RangeTestDetector(),
          sessions: const Stream<Session?>.empty(),
          activeSession: () => null,
        );

  final picked = <RadioDescriptor>[];

  @override
  Future<void> connect(RadioDescriptor d) async {
    final why = whyNot(d);
    if (why != null) throw StateError(why);
    picked.add(d);
  }
}

/// "Finds" [found] on a scan that keeps running until it is stopped (as a
/// Bluetooth scan does), and counts the stops.
class _Scanner extends RadioScanner {
  _Scanner(this.found) : super(demo: true);
  final List<RadioDescriptor> found;
  int stops = 0;

  @override
  Stream<List<RadioDescriptor>> scan({
    required List<String> serviceUuids,
    Duration timeout = const Duration(seconds: 15),
  }) {
    late final StreamController<List<RadioDescriptor>> c;
    c = StreamController<List<RadioDescriptor>>(onListen: () => c.add(found));
    return c.stream;
  }

  @override
  Future<void> stopScan() async => stops++;
}

void main() {
  const core = RadioDescriptor(
      id: 'core', name: 'Heltec 9C', protocol: RadioProtocol.meshcore);

  late AppDatabase db;
  late FakeMeshRadio primary;
  late OutOfRangeMonitor monitor;
  late SharedPreferences prefs;
  late _PickRecorder node;
  late _Scanner scanner;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    primary = FakeMeshRadio(myNodeId: 1)
      ..descriptor = const RadioDescriptor(id: 'tastic', name: 'T1000');
    monitor = OutOfRangeMonitor(
        notifications: FlutterLocalNotificationsPlugin(), radio: primary);
    scanner = _Scanner(const [core]);
    node = _PickRecorder(
        db: db, primary: primary, prefs: prefs, outOfRangeMonitor: monitor);
  });

  tearDown(() async {
    monitor.dispose();
    await primary.dispose();
    await db.close();
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        radioScannerProvider.overrideWithValue(scanner),
        secondNodeProvider.overrideWith((ref) => node),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSecondNodePicker(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('second-node-picker')), findsOneWidget);
  }

  testWidgets('picking a node closes the picker without an exception',
      (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('second-node-pick-core')));
    // A stream subscription's cancel completes on the real event loop.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('second-node-picker')), findsNothing);
    expect(tester.takeException(), isNull);
    expect(node.picked, [core]);
    expect(scanner.stops, greaterThanOrEqualTo(2),
        reason: 'stopped on the pick and again when the picker went');
  });

  testWidgets('Cancel closes the picker without an exception', (tester) async {
    await open(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('second-node-picker')), findsNothing);
    expect(tester.takeException(), isNull);
    expect(node.picked, isEmpty);
    expect(scanner.stops, 1, reason: 'the scan stops when the picker goes');
  });
}
