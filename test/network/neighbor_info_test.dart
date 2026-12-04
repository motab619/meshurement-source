// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Meshtastic Neighbor Info during a Survey (schema v18): the parser, what
// is stored and when, the pure NeighborLinks reading, the node card and
// links card lines and the written summary's facts.

import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_neighbor_info.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/portnums.pbenum.dart' as pb;
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/network/neighbor_links.dart';
import 'package:mesh_analyzer/services/network/network_links.dart';
import 'package:mesh_analyzer/services/network/network_story.dart';
import 'package:mesh_analyzer/services/out_of_range_monitor.dart';
import 'package:mesh_analyzer/services/packet_processor.dart';
import 'package:mesh_analyzer/services/range_test_detector.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_links_card.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import '../fakes/fake_mesh_radio.dart';

const _solar = 0x5f8fd52a, _ridge = 0x310c9ddc, _valley = 0xb628d48a;
const _port = 71;

List<int> _report(int nodeId, List<(int, double)> neighbors) => pb.NeighborInfo(
      nodeId: nodeId,
      nodeBroadcastIntervalSecs: 21600,
      neighbors: [
        for (final (n, snr) in neighbors) pb.Neighbor(nodeId: n, snr: snr)
      ],
    ).writeToBuffer();

final _t0 = DateTime(2026, 11, 29, 10);

NeighborReportRow _row(int reporter, int neighbor, double snr,
        {int minutes = 0}) =>
    NeighborReportRow(
        id: 0,
        sessionId: 1,
        timestamp: _t0.add(Duration(minutes: minutes)),
        reporterNum: reporter,
        neighborNum: neighbor,
        snr: snr);

Node _node(int num, String short) => Node(
    id: num & 0xff,
    nodeId: num,
    longName: '',
    shortName: short,
    hwModel: '',
    firstSeenAt: _t0,
    lastHeardAt: _t0);

void main() {
  group('parser', () {
    test('reads the reporter and its neighbours with their SNR', () {
      final r = neighborReportFrom(
          _solar, _port, _report(_solar, [(_ridge, 6.25), (_valley, -3)]))!;
      expect(r.reporter, _solar);
      expect([for (final n in r.neighbors) (n.nodeNum, n.snr)],
          [(_ridge, 6.25), (_valley, -3.0)]);
    });

    test('other ports, junk and empty reports give nothing', () {
      expect(neighborReportFrom(_solar, 3, _report(_solar, [(_ridge, 1)])),
          isNull);
      expect(
          neighborReportFrom(_solar, _port, const [0xff, 0xff, 0xff]), isNull);
      expect(neighborReportFrom(_solar, _port, const []), isNull);
      // The firmware's "dummy" report: one neighbour, node 0, SNR 0.
      expect(
          neighborReportFrom(_solar, _port, _report(_solar, [(0, 0)])), isNull);
    });

    test('a report claiming another reporter is not trusted', () {
      expect(neighborReportFrom(_solar, _port, _report(_ridge, [(_valley, 2)])),
          isNull);
      // node_id unset: the sender is the reporter.
      expect(
          neighborReportFrom(_solar, _port, _report(0, [(_valley, 2)]))!
              .reporter,
          _solar);
    });

    test('drops itself, node 0, broadcast and repeats', () {
      final r = neighborReportFrom(
          _solar,
          _port,
          _report(_solar, [
            (_solar, 9),
            (0, 3),
            (0xFFFFFFFF, 3),
            (_ridge, 4),
            (_ridge, 5),
          ]))!;
      expect([for (final n in r.neighbors) n.nodeNum], [_ridge]);
    });

    test('a NEIGHBORINFO_APP packet reaches the app with its report', () {
      expect(pb.PortNum.NEIGHBORINFO_APP.value, _port);
      final r = receivedPacketFrom(
          pb.MeshPacket(
            from: _solar,
            id: 7,
            hopStart: 3,
            hopLimit: 3,
            rxSnr: -4,
            rxRssi: -110,
            decoded: pb.Data(
                portnum: pb.PortNum.NEIGHBORINFO_APP,
                payload: _report(_solar, [(_ridge, 6)])),
          ),
          myNodeNum: 1)!;
      expect(r.type, PacketType.other);
      expect(r.snr, -4);
      expect(r.neighborReport!.neighbors.single.nodeNum, _ridge);
      // Any other port carries none.
      final pos = receivedPacketFrom(
          pb.MeshPacket(
              from: _solar, decoded: pb.Data(portnum: pb.PortNum.POSITION_APP)),
          myNodeNum: 1)!;
      expect(pos.neighborReport, isNull);
    });
  });

  group('storage', () {
    late AppDatabase db;
    late FakeMeshRadio radio;
    late OutOfRangeMonitor monitor;
    late PacketProcessor processor;
    late int sessionId;

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 50));

    ReceivedPacket packet(
            {bool viaMqtt = false, bool queued = false, int hops = 0}) =>
        ReceivedPacket(
          from: _solar,
          type: PacketType.other,
          snr: -4,
          rssi: -110,
          hops: hops,
          relayNode: hops > 0 ? 0x2a : null,
          viaMqtt: viaMqtt,
          queued: queued,
          payload: Uint8List.fromList(_report(_solar, [(_ridge, 6)])),
          neighborReport: neighborReportFrom(
              _solar, _port, _report(_solar, [(_ridge, 6), (_valley, -3)])),
        );

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      radio = FakeMeshRadio();
      monitor = OutOfRangeMonitor(
          notifications: FlutterLocalNotificationsPlugin(), radio: radio);
      processor = PacketProcessor(
        db: db,
        radio: radio,
        gps: GpsService(),
        rangeTestDetector: RangeTestDetector(),
        outOfRangeMonitor: monitor,
      )..start();
      final mapId =
          await db.createCoverageMap(name: 'survey', kind: MapKind.network);
      sessionId = await db.createSession(
          coverageMapId: mapId, mode: SessionMode.network);
      processor
        ..activeSessionId = sessionId
        ..networkSession = true;
    });

    tearDown(() async {
      processor.dispose();
      monitor.dispose();
      await radio.dispose();
      await db.close();
    });

    Future<List<NeighborReportRow>> rows() =>
        db.select(db.neighborReports).get();

    test('a Survey keeps each reported link; the packet stays one reception',
        () async {
      radio.pushPacket(packet());
      await settle();
      final r = await rows();
      expect([for (final x in r) (x.reporterNum, x.neighborNum, x.snr)],
          [(_solar, _ridge, 6.0), (_solar, _valley, -3.0)]);
      expect(r.first.sessionId, sessionId);
      // The packet that carried it is an ordinary row with its own signal.
      final events =
          await db.getEventsForSession(sessionId, includeRelayed: true);
      expect(events, hasLength(1));
      expect(events.single.rxSnr, -4);
    });

    test('a relayed or replayed report is kept too; MQTT is not', () async {
      radio.pushPacket(packet(hops: 2));
      radio.pushPacket(packet(queued: true));
      radio.pushPacket(packet(viaMqtt: true));
      await settle();
      expect(await rows(), hasLength(4));
    });

    test('Base Mode keeps none', () async {
      processor.networkSession = false;
      radio.pushPacket(packet());
      await settle();
      expect(await rows(), isEmpty);
    });

    test('deleting the session deletes its reports', () async {
      radio.pushPacket(packet());
      await settle();
      await db.deleteSessions([sessionId]);
      expect(await rows(), isEmpty);
    });

    test('the map reads them back', () async {
      radio.pushPacket(packet());
      await settle();
      final session = (await db.getSessionById(sessionId))!;
      final links = NeighborLinks.fromRows(
          await db.watchNeighborReportsForMap(session.coverageMapId).first);
      expect(
          [for (final l in links.hears(_solar)) l.neighbor], [_ridge, _valley]);
    });
  });

  group('NeighborLinks', () {
    final links = NeighborLinks.fromRows([
      _row(_solar, _valley, -3),
      _row(_solar, _ridge, 2),
      _row(_solar, _ridge, 6, minutes: 30), // newer: wins
      _row(_ridge, _solar, 4),
      _row(_valley, _solar, -1),
    ]);

    test('who a node hears and who hears it, strongest first', () {
      expect([for (final l in links.hears(_solar)) (l.neighbor, l.snr)],
          [(_ridge, 6.0), (_valley, -3.0)]);
      expect([for (final l in links.heardBy(_solar)) l.reporter],
          [_ridge, _valley]);
      expect(links.hears(_valley).single.neighbor, _solar);
      expect(NeighborLinks.empty.isEmpty, isTrue);
    });

    test('names a relay byte only when one node matches', () {
      expect(links.nodeForRelayByte(0x2a), _solar);
      expect(links.nodeForRelayByte(0x2a, exclude: {_solar}), isNull);
      expect(links.nodeForRelayByte(0x11), isNull);
      final twin = NeighborLinks.fromRows(
          [_row(_ridge, _solar, 1), _row(_ridge, 0x1234562a, 1)]);
      expect(twin.nodeForRelayByte(0x2a), isNull);
    });

    test('SNR in whole dB', () {
      expect(neighborSnrLabel(6.25), '+6 dB');
      expect(neighborSnrLabel(-3), '−3 dB');
      expect(neighborSnrLabel(0.25), '0 dB');
    });
  });

  group('screens', () {
    final links = NeighborLinks.fromRows([
      _row(_solar, _ridge, 6),
      _row(_solar, _valley, -3),
      _row(_ridge, _solar, 4),
    ]);
    final nodes = {
      _solar: _node(_solar, 'Solar'),
      _ridge: _node(_ridge, 'Ridge'),
      _valley: _node(_valley, 'Valley'),
    };

    Future<void> pump(WidgetTester tester, Widget child) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: child))));
    }

    testWidgets('the node card says who it hears and who hears it',
        (tester) async {
      await pump(
          tester,
          NetworkNodeCard(
              node: nodes[_solar]!,
              direct: true,
              neighbors: links,
              nodes: nodes));
      expect(find.text('Solar hears: Ridge (+6 dB), Valley (−3 dB)'),
          findsOneWidget);
      expect(find.text('Heard by: Ridge (+4 dB)'), findsOneWidget);
    });

    testWidgets('nothing about it without reports', (tester) async {
      await pump(tester,
          NetworkNodeCard(node: nodes[_solar]!, direct: true, nodes: nodes));
      expect(find.byKey(const ValueKey('network-node-hears')), findsNothing);
      expect(find.byKey(const ValueKey('network-node-heard-by')), findsNothing);
      expect(find.textContaining('NEIGHBOR INFO'), findsNothing);
    });

    testWidgets('a path through a relay byte gets the name', (tester) async {
      await pump(
          tester,
          NetworkNodeCard(
              node: nodes[_valley]!,
              direct: false,
              paths: const [
                NodePath(direct: false, relayByte: 0x2a, packets: 2)
              ],
              neighbors: links,
              nodes: nodes));
      expect(find.text('RELAY …2a · probably Solar'), findsOneWidget);
    });

    testWidgets('a relay known by its last byte gets a name', (tester) async {
      const relay = UnnamedRelay(
          relayByte: 0x2a, packets: 3, brought: {_valley}, bestSnr: -7);
      await pump(
          tester,
          NetworkLinksCard(
              links: const [],
              unnamed: const [relay],
              nodes: nodes,
              neighbors: links));
      expect(find.text('Probably Solar: named in a Neighbor Info report'),
          findsOneWidget);
      // Our own node is never the answer.
      await pump(
          tester,
          NetworkLinksCard(
              links: const [],
              unnamed: const [relay],
              nodes: nodes,
              neighbors: links,
              ownNodes: const {_solar}));
      expect(find.byKey(const ValueKey('network-unnamed-relay-name-42')),
          findsNothing);
    });
  });

  test('the written summary counts reporters and the nodes they named', () {
    NetworkStoryFacts facts(List<({int reporter, int neighbor})> l,
            {Set<int> own = const {}}) =>
        buildNetworkStoryFacts(
            sessions: const [],
            drives: const [],
            nodes: const {_solar: StoryNodeInfo('Solar')},
            neighborLinks: l,
            own: own,
            miles: true);
    final one = facts([
      (reporter: _solar, neighbor: _ridge),
      (reporter: _solar, neighbor: _valley),
    ]);
    expect(one.neighborReporters, ['Solar']);
    expect(one.neighborsNamed, 2);
    expect(facts(const []).neighborReporters, isEmpty);
    expect(
        facts(const [(reporter: _solar, neighbor: _ridge)], own: {_solar})
            .neighborReporters,
        isEmpty);
  });
}
