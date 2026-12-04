// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// MeshCore repeater discovery in a Survey (docs/design/meshcore.md §11):
// the request's bytes, a repeater's answer read as a direct packet from
// it (both directions), the planner's limits and the runner sending on a
// MeshCore drive only while the setting is on.

import 'dart:async';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshcore/meshcore_frames.dart';
import 'package:mesh_analyzer/data/radio/meshcore/meshcore_packets.dart';
import 'package:mesh_analyzer/data/radio/repeater_discovery.dart';
import 'package:mesh_analyzer/services/network/network_trace_runner.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/services/network/repeater_discovery_planner.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_mesh_radio.dart';

class _DiscoveringRadio extends FakeMeshRadio implements RepeaterDiscovery {
  _DiscoveringRadio() : super(myNodeId: 7, protocol: RadioProtocol.meshcore);
  int asked = 0;

  @override
  Future<bool> discoverRepeaters() async {
    asked++;
    return true;
  }
}

/// A logged frame: `[0x88][snr×4][rssi][raw…]`.
MeshCoreRxLog _log(List<int> raw, {double snr = 3.5, int rssi = -97}) {
  final bytes =
      Uint8List.fromList([0x88, (snr * 4).round() & 0xFF, rssi & 0xFF, ...raw]);
  return MeshCoreRxLog(bytes, snr, rssi, Uint8List.fromList(raw));
}

/// A zero-hop CONTROL answer from key a1 b2 c3 d4 …, heard at -2 dB.
List<int> _answer({int route = 0x02, int pathLen = 0, int first = 0x92}) => [
      (0x0B << 2) | route,
      pathLen,
      ...List.filled(pathLen, 0x11),
      first, 0xF8, // heard us at -8/4 = -2 dB
      1, 2, 3, 4, // tag
      0xA1, 0xB2, 0xC3, 0xD4, 5, 6, 7, 8, // 8-byte key prefix
    ];

NetReception _rx(int from, DateTime at, {int hops = 0}) =>
    NetReception(sessionId: 1, time: at, fromNodeNum: from, hops: hops);

void main() {
  test(
      'the request: CMD_SEND_CONTROL_DATA, prefix-only, repeaters, '
      'since 0', () {
    expect(MeshCoreCommands.discoverRepeaters(tag: 0x04030201),
        [55, 0x81, 0x04, 1, 2, 3, 4, 0, 0, 0, 0]);
    expect(
        MeshCoreCommands.discoverRepeaters(tag: 1, prefixOnly: false)[1], 0x80);
  });

  group('an answer', () {
    final now = DateTime(2026, 11, 29, 10);
    int? none(List<int> _) => null;

    test('is a direct packet from the repeater with both directions', () {
      final p = packetFromRxLog(_log(_answer()), nodeByPrefix: none, now: now)!;
      expect(p.from, 0xA1B2C3D4);
      expect(p.type, PacketType.discover);
      expect(p.hops, 0);
      expect(p.hopsKnown, isTrue);
      expect(p.snr, 3.5); // repeater → us
      expect(p.rssi, -97);
      expect(p.uplinkSnr, -2.0); // us → repeater
    });

    test('a request, a flood or a forwarded copy is not one', () {
      // Someone else's request: no sender in it.
      expect(
          packetFromRxLog(_log(_answer(first: 0x81)),
                  nodeByPrefix: none, now: now)!
              .type,
          isNot(PacketType.discover));
      expect(
          discoverAnswerFrom(MeshCoreRawPacket.tryParse(
              Uint8List.fromList(_answer(route: 1)))!),
          isNull);
      expect(
          discoverAnswerFrom(MeshCoreRawPacket.tryParse(
              Uint8List.fromList(_answer(pathLen: 1)))!),
          isNull);
    });
  });

  group('planner', () {
    final t0 = DateTime(2026, 11, 29, 10);
    const lat = 33.70, lon = -116.20;
    // ~111 m per 0.001° of latitude.
    const north300m = lat + 0.0027;

    test('listens first, then asks once the mesh has been quiet', () {
      final p = RepeaterDiscoveryPlanner(startedAt: t0);
      expect(
          p.decide(
              now: t0.add(const Duration(seconds: 90)), lat: lat, lon: lon),
          isA<DiscoveryWait>());
      expect(
          p.decide(now: t0.add(const Duration(minutes: 2)), lat: lat, lon: lon),
          isA<DiscoverNow>());
    });

    test(
        'a node heard directly means no need to ask; relayed or our own '
        'packets don\'t count', () {
      final p = RepeaterDiscoveryPlanner(startedAt: t0, own: {7});
      final at = t0.add(const Duration(minutes: 3));
      p.onReception(_rx(5, at.subtract(const Duration(seconds: 30))));
      final d = p.decide(now: at, lat: lat, lon: lon);
      expect((d as DiscoveryWait).text, contains('Heard a node directly'));

      final q = RepeaterDiscoveryPlanner(startedAt: t0, own: {7});
      q.onReception(_rx(5, at, hops: 2));
      q.onReception(_rx(7, at));
      expect(q.decide(now: at, lat: lat, lon: lon), isA<DiscoverNow>());
    });

    test('waits 60 s and 250 m between requests', () {
      final p = RepeaterDiscoveryPlanner(startedAt: t0);
      final at = t0.add(const Duration(minutes: 3));
      p.onSent(at, lat, lon);
      expect(
          p.decide(
              now: at.add(const Duration(seconds: 30)),
              lat: north300m,
              lon: lon),
          isA<DiscoveryWait>());
      // Parked: never again here.
      expect(
          p.decide(
              now: at.add(const Duration(minutes: 10)), lat: lat, lon: lon),
          isA<DiscoveryWait>());
      expect(
          p.decide(
              now: at.add(const Duration(seconds: 61)),
              lat: north300m,
              lon: lon),
          isA<DiscoverNow>());
    });

    test('at most 30 an hour; none on a busy channel or without a fix', () {
      final p = RepeaterDiscoveryPlanner(startedAt: t0);
      var at = t0.add(const Duration(minutes: 3));
      var la = lat;
      for (var i = 0; i < RepeaterDiscoveryPlanner.maxPerHour; i++) {
        p.onSent(at, la, lon);
        at = at.add(const Duration(seconds: 61));
        la += 0.003;
      }
      final capped = p.decide(now: at, lat: la, lon: lon);
      expect((capped as DiscoveryWait).text, contains('this hour'));

      final q = RepeaterDiscoveryPlanner(startedAt: t0);
      final later = t0.add(const Duration(minutes: 3));
      expect(q.decide(now: later, lat: lat, lon: lon, channelUtilPercent: 31),
          isA<DiscoveryWait>());
      expect(q.decide(now: later), isA<DiscoveryWait>());
    });
  });

  group('runner on a MeshCore drive', () {
    late AppDatabase db;
    late SharedPreferences prefs;
    late _DiscoveringRadio radio;
    late StreamController<NetReception> receptions;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      radio = _DiscoveringRadio();
      receptions = StreamController<NetReception>.broadcast();
    });
    tearDown(() async {
      await receptions.close();
      await db.close();
    });

    Future<Session> drive() async {
      final mapId =
          await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
      final id = await db.createSession(
          coverageMapId: mapId,
          mode: SessionMode.network,
          protocol: 'meshcore');
      return (await db.getSessionById(id))!;
    }

    test('on by default: asks once the mesh is quiet, moving', () async {
      final session = await drive();
      fakeAsync((async) {
        final start = DateTime(2026, 11, 29, 10);
        var lat = 33.70;
        final runner = NetworkTraceRunner(
          radio: radio,
          prefs: prefs,
          receptions: receptions.stream,
          clock: () => start.add(async.elapsed),
          position: () => (lat: lat, lon: -116.2, alt: null, accuracy: 5.0),
        );
        expect(runner.asksRepeaters, isTrue);
        expect(runner.enabled, isTrue);
        runner.start(session);
        async.flushMicrotasks();
        expect(runner.blocked, isNull);
        async.elapse(const Duration(seconds: 100));
        expect(radio.asked, 0);
        expect(runner.decisionText, contains('Listening first'));
        async.elapse(const Duration(seconds: 30));
        expect(radio.asked, 1);
        // Standing still: no second request.
        async.elapse(const Duration(minutes: 5));
        expect(radio.asked, 1);
        lat += 0.003;
        async.elapse(const Duration(seconds: 10));
        expect(radio.asked, 2);
        expect(runner.hourCountText, '2 of 30 this hour');
        runner.stop();
        async.flushMicrotasks();
        lat += 0.003;
        async.elapse(const Duration(minutes: 5));
        expect(radio.asked, 2);
        runner.dispose();
      });
    });

    test('off: nothing is sent and it says so', () async {
      await prefs.setBool(NetworkTraceRunner.prefDiscovery, false);
      final session = await drive();
      fakeAsync((async) {
        final runner = NetworkTraceRunner(
          radio: radio,
          prefs: prefs,
          receptions: receptions.stream,
          position: () => (lat: 33.7, lon: -116.2, alt: null, accuracy: 5.0),
        );
        runner.start(session);
        async.flushMicrotasks();
        expect(runner.blocked, NetworkTraceBlock.off);
        expect(runner.decisionText, 'Asking nearby repeaters is off.');
        async.elapse(const Duration(minutes: 10));
        expect(radio.asked, 0);
        // The Meshtastic setting is a different one.
        expect(NetworkTraceRunner.enabledFor(prefs, RadioProtocol.meshtastic),
            isTrue);
        runner.dispose();
      });
    });
  });
}
