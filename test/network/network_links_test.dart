// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/network/network_links.dart';
import 'package:mesh_analyzer/services/network/network_paintable.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_links_card.dart';

void main() {
  final t0 = DateTime(2026, 11, 25, 15, 30);
  // The drive of 2026-11-25: d520 (…20) relayed four nodes, 9ddc answered
  // a trace, d48a was heard once and never answered.
  const d520 = 0x5f8fd520, n9ddc = 0x310c9ddc, d48a = 0xb628d48a;
  NetReception rx(int from, {int hops = 0, int? relay, double? snr}) =>
      NetReception(
          time: t0, fromNodeNum: from, hops: hops, relayNode: relay, snr: snr);

  final drive = NetworkDrive(sessionId: 1, start: t0, receptions: [
    rx(d520, snr: -11.25),
    rx(d520, snr: -8.25),
    rx(n9ddc, snr: -9.75),
    rx(d48a, snr: -10.75),
    rx(0x27cb0bf4, hops: 2, relay: 0x20, snr: -10),
    rx(0x658ed221, hops: 3, relay: 0x20, snr: -7.5),
    rx(0x0a982fa8, hops: 4, relay: 0x20, snr: -4.5),
    rx(0x02ecff10, hops: 2, relay: 0x20, snr: -12.5),
    rx(0x27cb0bf4, hops: 3, relay: 0x13, snr: -12.25), // relay unknown
  ]);
  final paintable = NetworkPaintable.fromReceptions(drive.receptions);

  test('links: who brought what, who hears us', () {
    final links = meshLinks([drive], paintable,
        traces: [
          LinkTrace(node: n9ddc, time: t0, answered: true, outSnr: -8),
          LinkTrace(node: d520, time: t0, answered: false),
        ]);
    expect([for (final l in links) l.node], [d520, n9ddc, d48a]);
    final main = links.first;
    expect(main.brought, {0x27cb0bf4, 0x658ed221, 0x0a982fa8, 0x02ecff10});
    expect(main.relayedPackets, 4);
    expect(main.directPackets, 2);
    expect(main.bestSnr, -8.25);
    expect(main.twoWay, isFalse);
    expect(main.traces, 1);
    expect(links[1].twoWay, isTrue);
    expect(links[1].hearsUsSnr, -8);
    expect(links[2].traces, 0);
  });

  test('relays heard but never by name are links too', () {
    final d = NetworkDrive(sessionId: 2, start: t0, receptions: [
      ...drive.receptions,
      rx(0x658ed221, hops: 2, relay: 0x13, snr: -3),
      rx(0x0a982fa8, hops: 1, relay: 0, snr: 1),
    ]);
    final u = unnamedRelays([d], paintable);
    expect([for (final r in u) r.relayByte], [0x13, null]);
    expect(u.first.brought, {0x27cb0bf4, 0x658ed221});
    expect(u.first.packets, 2);
    expect(u.first.bestSnr, -3);
    expect(u.last.packets, 1);
  });

  test('an unnamed relay: where it was heard and where strongest', () {
    NetReception at(double lat, int rssi) => NetReception(
        time: t0,
        fromNodeNum: 0x27cb0bf4,
        hops: 2,
        relayNode: 0xca,
        snr: 4,
        rssi: rssi,
        lat: lat,
        lon: -117.1);
    final d = NetworkDrive(sessionId: 3, start: t0, receptions: [
      at(33.15, -99),
      at(33.00, -89),
      at(32.90, -88),
      at(32.84, -120),
    ]);
    final u = unnamedRelays([d], NetworkPaintable(const [])).single;
    expect(u.relayByte, 0xca);
    expect(u.strongest!.lat, 32.90);
    expect(u.spanM, closeTo(34470, 300));
    final area = u.likelyArea!;
    // Around the three strongest spots, not the weak far end.
    expect(area.lat, closeTo(33.017, 0.01));
    expect(area.radiusM, greaterThan(3000));
    expect(area.radiusM, lessThan(25000));
  });

  test('a node through several relays: its paths, and the best connected', () {
    const aybs = 0xfb805597, k6nl = 0xa2e19d24;
    final d = NetworkDrive(sessionId: 4, start: t0, receptions: [
      rx(aybs, hops: 1, relay: 0xca),
      rx(aybs, hops: 1, relay: 0xca),
      rx(aybs, hops: 2, relay: 0x4d),
      rx(aybs, hops: 3, relay: 0x72),
      rx(aybs, hops: 2, relay: 0),
      rx(k6nl, hops: 2, relay: 0xca),
      rx(k6nl, hops: 2, relay: 0x4d),
      rx(k6nl),
    ]);
    final paths = nodePaths([d], aybs);
    expect([for (final p in paths) p.relayByte], [0xca, 0x4d, 0x72, null]);
    expect(paths.first.packets, 2);
    expect(nodePaths([d], k6nl).first.direct, isTrue);
    expect(bestConnectedNode([d]), (node: aybs, relays: 3));
    expect(bestConnectedNode([d], exclude: {aybs}), (node: k6nl, relays: 2));
    // The first drive: one node came through …20 and …13.
    expect(bestConnectedNode([drive]), (node: 0x27cb0bf4, relays: 2));
    expect(bestConnectedNode([drive], exclude: {0x27cb0bf4}), isNull);
  });

  test('hops: how far a node was, and who sends with the maximum', () {
    const far = 0x433d1894, near = 0x0aa2ae47;
    NetReception h(int from, int hops, int? start) => NetReception(
        time: t0, fromNodeNum: from, hops: hops, hopStart: start, relayNode: 9);
    final d = NetworkDrive(sessionId: 5, start: t0, receptions: [
      h(far, 6, 7),
      h(far, 1, 7),
      h(near, 0, 3),
      h(0x99, 2, null),
    ]);
    expect(nodeHops([d], far), (minHops: 1, maxHops: 6, hopLimit: 7));
    expect(nodeHops([d], near), (minHops: 0, maxHops: 0, hopLimit: 3));
    expect(nodeHops([d], 0x99)!.hopLimit, isNull);
    expect(nodeHops([d], 0x1234), isNull);
    expect(hopLimitUse([d]), (atMax: 1, known: 2));
    expect(hopLimitUse([d], exclude: {far}), (atMax: 0, known: 1));
  });

  testWidgets('the card lists unnamed relays and says so', (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: NetworkLinksCard(
                    links: meshLinks([drive], paintable),
                    unnamed: unnamedRelays([drive], paintable),
                    nodes: const <int, Node>{})))));
    expect(find.textContaining('Everything else reached you'), findsNothing);
    expect(find.text('RELAY …13'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('network-unnamed-relay-19')), findsOneWidget);
  });

  testWidgets('the card says it in words', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final links = meshLinks([drive], paintable,
        traces: [
          LinkTrace(node: n9ddc, time: t0, answered: true, outSnr: -8),
          LinkTrace(node: d520, time: t0, answered: false),
        ]);
    int? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: NetworkLinksCard(
            links: links,
            nodes: {
              d520: Node(
                  id: 1,
                  nodeId: d520,
                  longName: 'Meshtastic d520',
                  shortName: 'd520',
                  hwModel: '',
                  lastLat: 33.58,
                  lastLon: -117.2,
                  firstSeenAt: t0,
                  lastHeardAt: t0),
            },
            onNode: (n) => tapped = n,
          ),
        ),
      ),
    ));
    expect(find.text('YOUR LINKS INTO THE MESH'), findsOneWidget);
    expect(find.textContaining('Brought 4 nodes'), findsOneWidget);
    expect(find.textContaining('Hears you at −8.0 dB SNR'), findsOneWidget);
    expect(find.textContaining('1 trace route got no answer'), findsOneWidget);
    // One lamp per link: two-way, no answer, heard only (not checked).
    expect(find.text('TWO-WAY'), findsOneWidget);
    expect(find.text('NO ANSWER'), findsOneWidget);
    expect(find.text('HEARD ONLY'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('network-link-$d520')));
    expect(tapped, d520);
  });
}
