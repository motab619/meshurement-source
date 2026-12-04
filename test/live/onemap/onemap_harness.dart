// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Test harness for "one map, two meshes" (live view 1.1, package D): the
// demo's Survey map ("Cove drive", Meshtastic) with an optional MeshCore
// drive recorded alongside its newest drive by a second node, fonts,
// windows and PNG output (env LIVE_RENDER_DIR).

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/demo/demo_mesh_screens.dart';
import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/demo/demo_seeder.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/services/radio_profile_service.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const phone = Size(390, 844);
const narrow = Size(320, 640);
const ipad = Size(1024, 1366);

final renderDir = Platform.environment['LIVE_RENDER_DIR'];

Future<void> settle(WidgetTester tester, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

bool _fontsLoaded = false;
Future<void> loadFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  Future<void> font(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      final f = File(p);
      if (!f.existsSync()) continue;
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await loader.load();
  }

  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/develop/flutter';
  final material = '$flutterRoot/bin/cache/artifacts/material_fonts';
  await font('B612', [
    'assets/fonts/B612-Regular.ttf',
    'assets/fonts/B612-Bold.ttf',
    'assets/fonts/B612-Italic.ttf',
    'assets/fonts/B612-BoldItalic.ttf',
  ]);
  await font('B612Mono',
      ['assets/fonts/B612Mono-Regular.ttf', 'assets/fonts/B612Mono-Bold.ttf']);
  await font(
      'Roboto', ['$material/Roboto-Regular.ttf', '$material/Roboto-Bold.ttf']);
  await font('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
}

const _channels = [
  'plugins.flutter.io/path_provider',
  'dev.fluttercommunity.plus/wakelock_plus',
  'flutter.baseflow.com/geolocator',
  'mesh_analyzer/app',
  'mesh_analyzer/live_activity',
];

final shotKey = GlobalKey();

Future<void> png(WidgetTester tester, String name) async {
  final dir = renderDir;
  if (dir == null || dir.isEmpty) return;
  final boundary =
      shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> window(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  addTearDown(tester.view.reset);
  await tester.runAsync(loadFonts);
}

Widget app(Widget home, {required bool dark, double scale = 1}) =>
    RepaintBoundary(
      key: shotKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: c!,
        ),
        home: home,
      ),
    );

/// The seeded demo: its container, database and Survey map id.
typedef Seeded = ({ProviderContainer container, AppDatabase db, int mapId});

/// The demo's Survey map seeded (two Meshtastic drives), plus, with
/// [meshCore], a MeshCore drive recorded alongside the newest one by a
/// second node ([dense]: a busy MeshCore mesh, else a few repeaters).
Future<Seeded> seed(WidgetTester tester,
    {bool meshCore = false, bool dense = false}) async {
  final messenger = tester.binding.defaultBinaryMessenger;
  for (final c in _channels) {
    messenger.setMockMethodCallHandler(MethodChannel(c), (call) async {
      if (call.method.startsWith('get') && call.method.endsWith('Directory')) {
        return Directory.systemTemp.path;
      }
      return null;
    });
  }
  addTearDown(() {
    for (final c in _channels) {
      messenger.setMockMethodCallHandler(MethodChannel(c), null);
    }
  });
  PackageInfo.setMockInitialValues(
      appName: 'Meshurement',
      packageName: 'x',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '');
  SharedPreferences.setMockInitialValues(
      {AppConstants.prefMapTilesEnabled: false});
  final prefs = await SharedPreferences.getInstance();
  DemoMode.screen = 'network';
  DemoMode.site = 'cove';
  DemoMeshScreens.ids = null;
  addTearDown(() {
    DemoMode.screen = 'map';
    DemoMeshScreens.ids = null;
  });
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    sharedPreferencesProvider.overrideWithValue(prefs),
  ]);
  late int mapId;
  await tester.runAsync(() async {
    final radio = container.read(meshRadioProvider);
    await DemoSeeder.run(
      db: db,
      radio: radio,
      sessions: container.read(sessionManagerProvider),
      monitor: container.read(outOfRangeMonitorProvider),
      gps: container.read(gpsServiceProvider),
      airtime: container.read(airtimeMeterProvider),
      channelKey: await RadioProfileService(radio, prefs).obtainChannelKey(),
    );
    final maps = await db.select(db.coverageMaps).get();
    mapId = maps.firstWhere((m) => m.kind == MapKind.network).id;
    if (meshCore) await addMeshCoreDrive(db, mapId, dense: dense);
  });
  addTearDown(() async {
    container.dispose();
    await tester.runAsync(db.close);
  });
  return (container: container, db: db, mapId: mapId);
}

/// MeshCore repeaters and companions near the Cove drive (invented).
const meshCoreNodes = [
  (num: 0xD9A913AF, name: 'Cove Peak RPT', short: 'CPK', repeater: true),
  (num: 0x4C21E05B, name: 'Oasis Rooftop', short: 'OAS', repeater: true),
  (num: 0x8E7731C2, name: 'Avenue 52 RPT', short: 'A52', repeater: true),
  (num: 0x1F03A9D4, name: 'Desert Club', short: 'DCL', repeater: true),
  (num: 0x6B5590E7, name: 'Hiker Ann', short: 'ANN', repeater: false),
  (num: 0xA0C4D218, name: 'Ranch base', short: 'RNC', repeater: false),
  (num: 0x37E1B64A, name: 'Pilot Joe', short: 'JOE', repeater: false),
  (num: 0xC9F2087B, name: 'Mesa camper', short: 'MSA', repeater: false),
];

/// A MeshCore drive on [mapId] over the newest Meshtastic drive's track
/// and time (a second node rode along): repeaters heard directly where
/// close, the others through the nearest repeater.
Future<int> addMeshCoreDrive(AppDatabase db, int mapId,
    {bool dense = false}) async {
  final sessions = await db.sessionsOfMapOldestFirst(mapId);
  final main = sessions.last;
  final track = (await db.watchTrackPointsForMap(mapId).first)
      .where((p) => p.sessionId == main.id)
      .toList();
  final sid = await db.createSession(
    coverageMapId: mapId,
    name: 'MeshCore alongside',
    mode: SessionMode.network,
    protocol: 'meshcore',
    hwNodeModel: 'Heltec V3',
    loraPreset: 'MC_SF10_BW250_CR5',
    channelName: 'Public',
  );
  final start = main.startedAt.add(const Duration(seconds: 30));
  final rnd = math.Random(11);
  // Repeaters placed beside the route.
  final pos = <int, (double, double)>{};
  for (final (i, n) in meshCoreNodes.indexed) {
    final p = track[(track.length * (i + 0.5) / meshCoreNodes.length).floor()];
    final off = n.repeater ? 0.004 : 0.03;
    pos[n.num] = (
      p.lat + off * (i.isEven ? 1 : -1),
      p.lon + off * (i % 3 == 0 ? 1 : -0.6)
    );
    await db.upsertNode(
        nodeId: n.num, longName: n.name, shortName: n.short, hwModel: 'RAK');
    if (n.repeater) {
      await db.updateNodePosition(n.num, pos[n.num]!.$1, pos[n.num]!.$2);
    }
  }
  final rows = {
    for (final n in await db.select(db.nodes).get()) n.nodeId: n.id,
  };
  double km(double lat, double lon, (double, double) p) =>
      geoDistanceM(lat, lon, p.$1, p.$2) / 1000;
  final every = dense ? 2 : 5;
  var id = 0;
  await db.transaction(() async {
    for (final p in track) {
      await db.insertTrackPoint(
          sessionId: sid,
          at: p.timestamp,
          lat: p.lat,
          lon: p.lon,
          accuracyM: p.accuracyM);
    }
    for (var i = 0; i < track.length; i += every) {
      final p = track[i];
      if (p.timestamp.isBefore(start)) continue;
      // Direct: repeaters within reach.
      int? nearest;
      double? nearestSnr;
      for (final n in meshCoreNodes.where((n) => n.repeater)) {
        final d = km(p.lat, p.lon, pos[n.num]!);
        final snr = 9 - 7 * d + (rnd.nextDouble() - 0.5) * 6;
        if (snr < (dense ? -17 : -12) || rnd.nextDouble() > 0.6) continue;
        if (nearestSnr == null || snr > nearestSnr) {
          nearest = n.num;
          nearestSnr = snr;
        }
        await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: sid,
          timestamp: p.timestamp,
          direction: PacketDirection.rx,
          sourceNodeId: rows[n.num]!,
          packetType: PacketType.other,
          rxSnr: Value(snr),
          rxRssi: Value((-100 + snr * 1.5).round()),
          hopCount: const Value(0),
          relayNode: Value(n.num & 0xff),
          fromNodeNum: Value(n.num),
          meshPacketId: Value(++id),
          rxLat: Value(p.lat),
          rxLon: Value(p.lon),
          gpsAccuracy: const Value(4.5),
        ));
      }
      // Companions through the strongest repeater heard here.
      if (nearest != null && rnd.nextDouble() < (dense ? 0.7 : 0.35)) {
        final far =
            meshCoreNodes.where((n) => !n.repeater).elementAt(rnd.nextInt(4));
        await db.insertPacketEvent(PacketEventsCompanion.insert(
          sessionId: sid,
          timestamp: p.timestamp.add(const Duration(milliseconds: 300)),
          direction: PacketDirection.rx,
          sourceNodeId: rows[far.num]!,
          packetType: PacketType.other,
          rxSnr: Value(nearestSnr),
          rxRssi: Value((-100 + nearestSnr! * 1.5).round()),
          hopCount: const Value(1),
          relayNode: Value(nearest & 0xff),
          fromNodeNum: Value(far.num),
          meshPacketId: Value(++id),
          rxLat: Value(p.lat),
          rxLon: Value(p.lon),
          gpsAccuracy: const Value(4.5),
        ));
      }
    }
  });
  await (db.update(db.sessions)..where((s) => s.id.equals(sid))).write(
      SessionsCompanion(
          startedAt: Value(start),
          endedAt: Value(main.endedAt),
          isActive: const Value(false)));
  return sid;
}
