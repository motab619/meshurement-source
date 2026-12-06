// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database/app_database.dart';
import '../demo/demo_mesh_screens.dart';
import '../demo/demo_relay_story.dart';
import '../demo/demo_seeder.dart';
import '../providers.dart';
import '../services/base_logger_providers.dart';
import '../services/radio_roles.dart';
import '../services/ping_path.dart';
import '../utils/constants.dart';
import '../utils/link_margin.dart';
import 'screens/base_logger_screen.dart';
import 'screens/base_logs_screen.dart';
import 'screens/coverage_map_detail_screen.dart';
import 'screens/all_drives_screen.dart';
import 'screens/network_map_detail_screen.dart';
import 'screens/radio_setup_screen.dart';
import 'screens/rig_comparison_screen.dart';
import 'widgets/field_report/field_report_sheet.dart';
import 'widgets/network/network_providers.dart';
import 'widgets/ping_dots.dart';

/// Demo mode: the test mesh's roles (the demo's own preferences: demo mode
/// keeps them in memory for these screens, see `main.dart`) and the screen
/// [screen] names, after `DemoSeeder` seeded its data. Does nothing for a
/// screen that isn't one of [DemoMeshScreens.names].
Future<void> openDemoMeshScreen(
    BuildContext context, WidgetRef ref, String screen) async {
  final ids = DemoMeshScreens.ids;
  if (ids == null || !DemoMeshScreens.isMeshScreen(screen)) return;
  await setUpDemoRoles(ref.read(radioRolesProvider));
  if (!context.mounted) return;
  final db = ref.read(databaseProvider);
  final maps = await db.getAllCoverageMaps();
  CoverageMap mapOf(int id) => maps.firstWhere((m) => m.id == id);
  final relayMap = mapOf(ids.relayMapId);
  final netMap = mapOf(ids.networkMapId);
  if (!context.mounted) return;
  final nav = Navigator.of(context);
  void push(Widget w) =>
      unawaited(nav.push(MaterialPageRoute<void>(builder: (_) => w)));
  void tab(int i) => ref.read(mainTabProvider.notifier).state = i;

  switch (screen) {
    case 'relays':
      tab(1);
      push(CoverageMapDetailScreen(
        map: relayMap,
        showPings: true,
        showOnlySessions: {ids.relayRidge},
        initialColouring: PingColouring.path,
      ));
    case 'twoway':
      tab(1);
      push(CoverageMapDetailScreen(
        map: relayMap,
        showPings: true,
        showOnlySessions: {ids.relayMoved},
        showReadoutFor: await demoReadoutPing(db, ids.relayMoved),
      ));
    case 'relay-compare':
      tab(1);
      push(RigComparisonScreen(
        map: relayMap,
        sessionIdsA: [ids.noRelay],
        sessionIdsB: [ids.relayRidge],
        showRange: true,
      ));
    case 'logger':
      tab(2);
      final now = DateTime.now();
      final heard = DemoMeshScreens.loggerHeard(
          mobileNodeNum: DemoSeeder.mobileNodeNum, now: now);
      final packets = DemoMeshScreens.loggerPackets(
          now: now, heard: heard, baseNodeNum: DemoSeeder.baseNodeNum);
      await ref.read(baseLoggerProvider).startDemo(
            heard: heard,
            packets: packets,
            counters: DemoMeshScreens.loggerCounters(now, packets.length),
          );
      push(const BaseLoggerScreen());
    case 'base-report':
      tab(1);
      final session = await db.getSessionById(ids.noRelay);
      if (session == null || !context.mounted) return;
      push(CoverageMapDetailScreen(map: relayMap));
      push(BaseLogReportScreen(session: session));
    case 'relay-setup':
      tab(2);
      push(const RadioSetupScreen(showRelays: true));
    case 'network':
    case 'network-both':
    case 'network-density':
      tab(1);
      ref.read(networkDensityOnProvider.notifier).state =
          screen == 'network-density';
      push(NetworkMapDetailScreen(map: netMap));
    case 'network-all':
      tab(1);
      push(const AllDrivesScreen());
    case 'network-live':
      tab(0); // the Live map, recording the second drive
    case 'report-mesh':
      tab(1);
      push(CoverageMapDetailScreen(map: relayMap));
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (!context.mounted) return;
      unawaited(showSessionFieldReport(context, ids.relayRidge));
  }
}

/// The test mesh as Node Setup would have left it: the demo's mobile and
/// base set up on MeshTest (Medium Fast), and Solar as Relay 1 placed by
/// its own GPS on the ridge, changeable from the mobile.
Future<void> setUpDemoRoles(RadioRoles roles) async {
  await roles.assign(RadioRole.mobile, nodeNum: DemoSeeder.mobileNodeNum);
  await roles.assign(RadioRole.base, nodeNum: DemoSeeder.baseNodeNum);
  for (final role in [RadioRole.mobile, RadioRole.base]) {
    await roles.recordSetup(role,
        presetId: 'MEDIUM_FAST', region: 'US', txPowerDbm: 22);
  }
  await roles.putRelay(RelayNode(
    nodeNum: demoSolarNodeNum,
    name: 'Solar',
    index: 1,
    lat: demoSolarMoved.latitude,
    lon: demoSolarMoved.longitude,
    positionSource: RelayPositionSource.nodeGps,
    positionAt: DateTime.now().subtract(const Duration(minutes: 3)),
    remoteAdminNode: DemoSeeder.mobileNodeNum,
  ));
}

/// The ping of [sessionId] whose two direct legs differ the most (the
/// two-way readout's example), or null.
Future<int?> demoReadoutPing(AppDatabase db, int sessionId) async {
  final pings = await db.getPingsForSession(sessionId);
  final events = await db.getEventsForSession(sessionId,
      includeMisses: true, includeRelayed: true);
  final byId = {for (final e in events) e.id: e};
  final scale = MarginScale.forPresetId('MEDIUM_FAST');
  int? best;
  var bestDiff = -1.0;
  for (final c in pings.values) {
    if (c.ackStatus != AckStatus.received || c.ackEventId == null) continue;
    final ack = byId[c.ackEventId!];
    if (ack == null || !hasBothLegs(ack, scale)) continue;
    final d = (ack.uplinkSnr! - ack.rxSnr!).abs();
    if (d > bestDiff) {
      bestDiff = d;
      best = c.txEventId;
    }
  }
  return best;
}
