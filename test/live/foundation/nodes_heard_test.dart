// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/live/live_queries.dart';
import 'package:mesh_analyzer/services/live/nodes_heard.dart';
import 'package:mesh_analyzer/services/live/second_node_status.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_mesh_radio.dart';
import 'foundation_fixtures.dart';

void main() {
  group('NodesHeard label', () {
    test('plural, singular, none', () {
      expect(
          const NodesHeard(total: 17, direct: 5).label, '17 nodes (5 direct)');
      expect(const NodesHeard(total: 1, direct: 1).label, '1 node (1 direct)');
      expect(const NodesHeard(total: 3).label, '3 nodes (0 direct)');
      expect(NodesHeard.none.label, '0 nodes');
      expect(NodesHeard.none.isEmpty, isTrue);
      expect(const NodesHeard(total: 17, direct: 5).viaRelay, 12);
    });
  });

  group('NodesHeard rules', () {
    NetReception r(int from, {int hops = 0, int? relay}) => NetReception(
        time: DateTime(2026), fromNodeNum: from, hops: hops, relayNode: relay);

    test('every sender counts, direct in brackets', () {
      final n = NodesHeard.ofReceptions([
        r(0xa1),
        r(0xa1, hops: 1, relay: 0xb2),
        r(0xb2),
        r(0xc3, hops: 2, relay: 0xb2),
      ]);
      expect(n.total, 3);
      expect(n.direct, 2);
      expect(n.relayOnly, 0, reason: '0xb2 identified itself');
    });

    test('a relay known only by its byte goes in relayOnly', () {
      final n = NodesHeard.ofReceptions([
        r(0x1c3, hops: 1, relay: 0x77),
        r(0x2c4, hops: 1, relay: 0x77),
        r(0x3c5, hops: 2, relay: 0x88),
      ]);
      expect(n.total, 3);
      expect(n.direct, 0);
      expect(n.relayOnly, 2);
    });

    test('our own nodes never count, nor as a relay byte', () {
      final n = NodesHeard.ofReceptions([
        r(0x1001),
        r(0x2002, hops: 1, relay: 0x01),
      ], exclude: {
        0x1001
      });
      expect(n.total, 1);
      expect(n.direct, 0);
      expect(n.relayOnly, 0);
    });

    test('two meshes are counted apart and added up', () {
      final rows = <HeardRow>[
        (protocol: 'meshtastic', node: 5, direct: true, relayByte: null),
        (protocol: 'meshtastic', node: 6, direct: false, relayByte: null),
        // The same number on the other mesh is another node.
        (protocol: 'meshcore', node: 5, direct: false, relayByte: null),
        (protocol: 'meshcore', node: null, direct: false, relayByte: 0x99),
      ];
      final n = NodesHeard.fromRows(rows);
      expect(n.total, 3);
      expect(n.direct, 1);
      expect(n.relayOnly, 1);
      expect(n.byMesh['meshtastic']!.label, '2 nodes (1 direct)');
      expect(n.byMesh['meshcore']!.label, '1 node (0 direct)');
    });
  });

  group('database', () {
    late AppDatabase db;
    late Rows rows;
    late int mapId;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      rows = Rows(db);
      mapId = await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
    });
    tearDown(() => db.close());

    test('watchHeardRows: MQTT, misses and own rows are not counted', () async {
      final s = await db.createSession(
          coverageMapId: mapId, mode: SessionMode.network);
      await rows.rx(s, 0xa1);
      await rows.rx(s, 0xa1, hops: 1, relay: 0x55);
      await rows.rx(s, 0xb2, mqtt: true);
      await rows.rx(s, 0xc3, kind: SourceKind.logOnly);
      await rows.rx(s, 0xd4, hops: 2, relay: 0x66);
      final heard = NodesHeard.fromRows(
          await db.watchHeardRows(sessionIds: [s]).first,
          exclude: {0x01});
      expect(heard.total, 2);
      expect(heard.direct, 1);
      expect(heard.relayOnly, 2);
    });

    test('providers: recording pair, session and map', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final main = await db.createSession(
          coverageMapId: mapId, mode: SessionMode.network);
      final second = await db.createSession(
          coverageMapId: mapId,
          mode: SessionMode.network,
          protocol: RadioProtocol.meshcore.name);
      await rows.rx(main, 0xa1);
      await rows.rx(main, 0xb2, hops: 1, relay: 0xa1);
      await rows.rx(second, 0xa1, hops: 1, relay: 0x33);
      final mainSession = (await db.getSessionById(main))!;
      final secondSession = (await db.getSessionById(second))!;
      final c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 0x01)),
        activeSessionProvider.overrideWith((ref) => Stream.value(mainSession)),
        secondNodeStatusProvider.overrideWithValue(SecondNodeStatus(
            radio:
                FakeMeshRadio(myNodeId: 0x02, protocol: RadioProtocol.meshcore),
            state: RadioConnectionState.ready,
            session: secondSession)),
      ]);
      addTearDown(c.dispose);
      Future<T> first<T>(ProviderListenable<AsyncValue<T>> p) async {
        final sub = c.listen(p, (_, __) {});
        addTearDown(sub.close);
        for (var i = 0; i < 50; i++) {
          final v = c.read(p);
          if (v.hasValue) return v.value as T;
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        throw StateError('no value');
      }

      // Wait for the active session to arrive, then the count.
      await first(activeSessionProvider);
      final both = await first(nodesHeardProvider);
      expect(both!.label, '3 nodes (1 direct)');
      expect(both.relayOnly, 1);
      expect(both.byMesh.keys, containsAll(['meshtastic', 'meshcore']));
      expect((await first(sessionNodesHeardProvider(main))).label,
          '2 nodes (1 direct)');
      expect((await first(mapNodesHeardProvider(mapId))).label,
          '3 nodes (1 direct)');
    });
  });
}
