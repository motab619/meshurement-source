// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Test mesh T2: a session records its relays, which were heard, and where
// each stood (own GPS, or "I'm at this relay").

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/second_node.dart';
import 'package:mesh_analyzer/services/session_relay_tracker.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_mesh_radio.dart';

const solar = 0xA1B2C329, roof = 0x0D0E0F44;

void main() {
  late AppDatabase db;
  late FakeMeshRadio radio;
  late RadioRoles roles;
  late SessionRelayTracker tracker;
  late int mapId;
  final now = DateTime(2026, 11, 20, 10);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    roles = RadioRoles(await SharedPreferences.getInstance());
    await roles.putRelay(const RelayNode(
        nodeNum: solar,
        name: 'Solar',
        index: 1,
        lat: 33.70,
        lon: -116.20,
        positionSource: RelayPositionSource.pin));
    await roles.putRelay(
        const RelayNode(nodeNum: roof, name: 'MeshTest Relay 2', index: 2));
    db = AppDatabase.forTesting(NativeDatabase.memory());
    radio = FakeMeshRadio();
    tracker = SessionRelayTracker(
        db: db, radio: radio, roles: roles, clock: () => now)
      ..start();
    mapId = await db.createCoverageMap(name: 'Park');
  });

  tearDown(() async {
    await tracker.stop();
    await radio.dispose();
    await db.close();
  });

  /// Lets the watch stream deliver and the queued writes finish.
  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tracker.idle;
    }
  }

  Future<int> startSession({String protocol = 'meshtastic'}) async {
    final id = await db.createSession(coverageMapId: mapId, protocol: protocol);
    await settle();
    return id;
  }

  test('a Meshtastic session starts with the relays and their positions',
      () async {
    final sid = await startSession();
    final relays = await db.getSessionRelays(sid);
    expect([for (final r in relays) r.name], ['Solar', 'MeshTest Relay 2']);
    expect((relays.first.lat, relays.first.lon), (33.70, -116.20));
    expect(relays.first.positionSource, 'pin');
    expect(relays.last.lat, isNull);
    expect(relays.every((r) => r.firstHeardAt == null), isTrue);
  });

  test('a MeshCore session records none', () async {
    final sid = await startSession(protocol: 'meshcore');
    expect(await db.getSessionRelays(sid), isEmpty);
  });

  test('heard: its own packet, or a packet it relayed (by its last byte)',
      () async {
    final sid = await startSession();
    radio.pushPacket(ReceivedPacket(from: 7, type: PacketType.telemetry,
        hops: 1, relayNode: 0x44));
    await settle();
    var relays = await db.getSessionRelays(sid);
    expect(relays.firstWhere((r) => r.nodeNum == roof).firstHeardAt, now);
    expect(relays.firstWhere((r) => r.nodeNum == solar).firstHeardAt, isNull);

    radio.pushPacket(ReceivedPacket(from: solar, type: PacketType.nodeinfo));
    await settle();
    relays = await db.getSessionRelays(sid);
    expect(relays.firstWhere((r) => r.nodeNum == solar).firstHeardAt, now);
  });

  test('a replayed packet does not count as heard', () async {
    final sid = await startSession();
    radio.pushPacket(
        ReceivedPacket(from: solar, type: PacketType.nodeinfo, queued: true));
    await settle();
    expect((await db.getSessionRelays(sid)).first.firstHeardAt, isNull);
  });

  test('a relay with GPS places itself from its position report', () async {
    final sid = await startSession();
    radio.nodes[roof] =
        const RadioNode(num: roof, latitude: 33.75, longitude: -116.25);
    radio.pushPacket(ReceivedPacket(from: roof, type: PacketType.position));
    await settle();
    final r = (await db.getSessionRelays(sid))
        .firstWhere((r) => r.nodeNum == roof);
    expect((r.lat, r.lon, r.positionSource), (33.75, -116.25, 'node_gps'));
    final remembered = roles.relayOfNode(roof)!;
    expect(remembered.positionSource, RelayPositionSource.nodeGps);
    expect(remembered.lat, 33.75);
  });

  test('"I\'m at this relay" drops a pin for the session and Node Setup',
      () async {
    final sid = await startSession();
    await tracker.pinHere(roof, 33.8, -116.3);
    final r = (await db.getSessionRelays(sid))
        .firstWhere((r) => r.nodeNum == roof);
    expect((r.lat, r.lon, r.positionSource), (33.8, -116.3, 'pin'));
    expect(roles.relayOfNode(roof)!.positionSource, RelayPositionSource.pin);
  });

  test('a resumed session keeps what it learned', () async {
    final sid = await startSession();
    await tracker.pinHere(roof, 33.8, -116.3);
    // App restarted: a new tracker sees the same active session.
    await tracker.stop();
    final again =
        SessionRelayTracker(db: db, radio: radio, roles: roles, clock: () => now)
          ..start();
    addTearDown(again.stop);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await again.idle;
    final r = (await db.getSessionRelays(sid))
        .firstWhere((r) => r.nodeNum == roof);
    expect(r.positionSource, 'pin');
    expect(again.relays, hasLength(2));
  });

  group('two active sessions (two-node Survey, field log 2026-11-27)', () {
    test('the tracker follows the main session, never the second node\'s',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await tracker.stop();
      final errors = <Object>[];
      final t = SessionRelayTracker(
          db: db, radio: radio, roles: roles, clock: () => now, prefs: prefs);
      addTearDown(t.stop);
      await runZonedGuarded(() async {
        t.start();
        final main = await db.createSession(coverageMapId: mapId);
        await prefs.setInt(AppConstants.prefActiveSessionId, main);
        final second = await db.createSession(coverageMapId: mapId);
        await prefs.setInt(SecondNode.sessionPrefKey, second);
        for (var i = 0; i < 5; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await t.idle;
        }
        expect(t.sessionId, main);
        expect(await db.getSessionRelays(second), isEmpty);

        // The main session ends first; the second node's follows a moment
        // later. It never becomes the tracked session.
        await db.endSession(main);
        for (var i = 0; i < 5; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await t.idle;
        }
        expect(t.sessionId, isNull);
        expect(await db.getSessionRelays(second), isEmpty);
      }, (e, _) => errors.add(e));
      expect(errors, isEmpty);
    });
  });
}
