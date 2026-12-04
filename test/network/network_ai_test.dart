// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/ai_analysis.dart';
import 'package:mesh_analyzer/services/network/network_ai_digest.dart';
import 'package:mesh_analyzer/services/network/network_story.dart';
import 'package:mesh_analyzer/services/pro_entitlement.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_ai_card.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_summary_card.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import '../pro_entitlement_test.dart' show FakeStore;

/// Andy's drive of 2026-11-27, roughly: two meshes, names that say where
/// nodes are.
const _facts = NetworkStoryFacts(
  miles: true,
  routeM: 32030,
  duration: Duration(minutes: 43),
  meshes: [RadioProtocol.meshcore, RadioProtocol.meshtastic],
  nodes: [
    StoryNode(
        nodeNum: 0x7e78,
        name: 'Cedar Roof Node',
        direct: true,
        bestMarginDb: 24.46,
        distanceM: 4267,
        packets: 3),
    StoryNode(
        nodeNum: 0x1111, name: 'Hilltop', direct: true, bestMarginDb: 6.2),
    StoryNode(
        nodeNum: 0x2222,
        name: 'Valley 12',
        direct: false,
        bestMarginDb: -1.5,
        minHops: 2,
        viaName: 'Cedar Roof Node'),
    StoryNode(
        nodeNum: 0x3333,
        mesh: RadioProtocol.meshcore,
        name: 'Cove Repeater',
        direct: false,
        minHops: 1,
        viaName: 'Somebody Unheard'),
  ],
  relays: [StoryRelay(mesh: RadioProtocol.meshcore, relayByte: 0x3f)],
  directCoveredPercent: 12.4,
  heardCoveredPercent: 31,
  quietAtStart: Duration(minutes: 10),
  tracesSent: 3,
  temperatures: [StoryReading('Cedar Roof Node', 35.44)],
  directPackets: 6,
  relayedPackets: 24,
);

void main() {
  group('digest', () {
    final d = buildNetworkAiDigest(_facts, rangeSettings: {
      RadioProtocol.meshtastic: ['LONG_FAST'],
    });
    final text = jsonEncode(d.json);

    test('carries the numbers', () {
      expect(d.json['kind'], 'networkSurvey');
      expect(d.json['routeM'], 32030);
      expect(d.json['durationMin'], 43);
      expect(d.json['units'], 'miles');
      expect(d.json['traceRoutesSent'], 3);
      expect(d.json['traceRoutesAnswered'], 0);
      expect(d.json['quietAtStartMin'], 10);
      final meshes = d.json['meshes'] as List;
      expect(meshes.map((m) => m['mesh']), ['meshcore', 'meshtastic']);
      expect(meshes[1]['nodes'], 3);
      expect(meshes[1]['direct'], 2);
      expect(meshes[1]['rangeSettings'], ['LONG_FAST']);
      expect(meshes[0]['seenOnlyAsRelay'], 1);
      final nodes = d.json['nodes'] as List;
      expect(nodes, hasLength(4));
      expect(nodes.first, containsPair('label', 'N1'));
      expect(nodes.first, containsPair('bestMarginDb', 24.5));
      expect(nodes.first, containsPair('band', 'strong'));
      // 4267 m to the nearest 100 m.
      expect(nodes.first, containsPair('farthestHeardM', 4300));
      expect(d.json['temperatures'], [
        {'label': 'N1', 'celsius': 35.4}
      ]);
    });

    test('names go, positions and node numbers stay on the phone', () {
      final nodes = d.json['nodes'] as List;
      expect(nodes.first, containsPair('name', 'Cedar Roof Node'));
      expect(text, isNot(contains('32376')), reason: 'node number 0x7e78');
      assertNoLocationData(d.json);
      // A relay that isn't a listed node is not named.
      final cove = nodes.firstWhere((n) => n['mesh'] == 'meshcore') as Map;
      expect(cove.containsKey('via'), isFalse);
      final valley = nodes.firstWhere((n) => n['via'] != null) as Map;
      expect(valley['via'], 'N1');
    });

    test('the app\'s own summary goes as written, names in it', () {
      final reading = d.json['appReading'] as Map;
      final story = NetworkStory.of(_facts);
      expect(reading['headline'], story.headline);
      expect(reading['findings'], story.findings);
    });

    test('a name with coordinates in it is held back: label only', () {
      const place = 'Roof 33.81210,-116.30125';
      final facts = NetworkStoryFacts(
        miles: _facts.miles,
        drives: _facts.drives,
        routeM: _facts.routeM,
        duration: _facts.duration,
        meshes: _facts.meshes,
        nodes: [
          for (final n in _facts.nodes)
            StoryNode(
              nodeNum: n.nodeNum,
              mesh: n.mesh,
              name: n.name == 'Cedar Roof Node' ? place : n.name,
              direct: n.direct,
              bestMarginDb: n.bestMarginDb,
              minHops: n.minHops,
              viaName: n.viaName == 'Cedar Roof Node' ? place : n.viaName,
              distanceM: n.distanceM,
              packets: n.packets,
            ),
        ],
        relays: _facts.relays,
        directCoveredPercent: _facts.directCoveredPercent,
        heardCoveredPercent: _facts.heardCoveredPercent,
        quietAtStart: _facts.quietAtStart,
        longestQuiet: _facts.longestQuiet,
        longestQuietAfter: _facts.longestQuietAfter,
        tracesSent: _facts.tracesSent,
        tracesAnswered: _facts.tracesAnswered,
        stops: _facts.stops,
        linkGaps: _facts.linkGaps,
        linkDown: _facts.linkDown,
        temperatures: const [StoryReading(place, 35.44)],
        lowBatteries: _facts.lowBatteries,
        busyChannels: _facts.busyChannels,
        directPackets: _facts.directPackets,
        relayedPackets: _facts.relayedPackets,
      );
      final held = buildNetworkAiDigest(facts);
      final out = jsonEncode(held.json);
      expect(out, isNot(contains('33.81210')));
      expect(out, isNot(contains('Roof 33')));
      final first = (held.json['nodes'] as List).first as Map;
      expect(first['label'], 'N1');
      expect(first.containsKey('name'), isFalse);
      // The other names still go, and the answer's label gets the name back.
      expect(out, contains('Valley 12'));
      expect(held.named('N1 was strongest.'), '$place was strongest.');
      assertNoLocationData(held.json);
    });

    test('labels in the answer become names again', () {
      expect(d.names['N1'], 'Cedar Roof Node');
      expect(
          d.named('N1 was strongest (24.5 dB); N3 came through N1. '
              'N99 and SNR stay.'),
          'Cedar Roof Node was strongest (24.5 dB); Valley 12 came through '
          'Cedar Roof Node. N99 and SNR stay.');
      final r = d.namedResult(const AiAnalysisResult(
          headline: 'N2 is at the edge.',
          bullets: ['N1 carries N3.'],
          caveats: ['Only N1 sent weather.'],
          nextStep: 'Stop near N2.',
          model: 'm'));
      expect(r.headline, 'Hilltop is at the edge.');
      expect(r.bullets, ['Cedar Roof Node carries Valley 12.']);
      expect(r.caveats, ['Only Cedar Roof Node sent weather.']);
      expect(r.nextStep, 'Stop near Hilltop.');
    });

    test('a long node list is cut and counted', () {
      final many = NetworkStoryFacts(nodes: [
        for (var i = 0; i < 55; i++)
          StoryNode(nodeNum: i + 1, name: 'Node $i', direct: i.isEven),
      ]);
      final j = buildNetworkAiDigest(many).json;
      expect(j['nodes'], hasLength(networkAiMaxNodes));
      expect(j['nodesOmitted'], 15);
    });

    test('the question is trimmed and capped', () {
      expect(d.withQuestion('  ').containsKey('question'), isFalse);
      expect(d.withQuestion(' why so quiet? ')['question'], 'why so quiet?');
      expect((d.withQuestion('x' * 500)['question'] as String).length, 300);
    });

    test('nothing heard still makes a digest', () {
      final j = buildNetworkAiDigest(const NetworkStoryFacts(
              routeM: 900, duration: Duration(minutes: 4)))
          .json;
      expect(j['nodes'], isEmpty);
      expect((j['appReading'] as Map)['headline'], isNotEmpty);
      assertNoLocationData(j);
    });
  });

  group('card', () {
    Future<(AppDatabase, List<Session>, SharedPreferences)> env(
        WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(
          {AppConstants.prefAiConsent: true});
      final r = await tester.runAsync(() async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final node = await db.upsertNode(nodeId: 1, longName: 'Base');
        final mapId = await db.createCoverageMap(name: 'Map', baseNodeId: node);
        final s = (await db.getSessionById(await db.createSession(
            coverageMapId: mapId, loraPreset: 'LONG_FAST')))!;
        return (db, [s], await SharedPreferences.getInstance());
      });
      addTearDown(() => tester.runAsync(r!.$1.close));
      return r!;
    }

    Widget app((AppDatabase, List<Session>, SharedPreferences) e,
        FakeAiAnalysisGateway gateway,
        {bool available = true}) {
      final (db, sessions, prefs) = e;
      return ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          proEntitlementProvider.overrideWithValue(ProEntitlement(
              prefs: prefs,
              store: FakeStore(),
              clock: () => DateTime(2026, 11, 27),
              proOverride: true)),
          aiAnalysisAvailableProvider.overrideWithValue(available),
          aiAnalysisGatewayProvider.overrideWithValue(gateway),
          networkStoryFactsProvider
              .overrideWith((ref, scope) => Stream.value(_facts)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NetworkAiCard(
                  mapId: sessions.first.coverageMapId, sessions: sessions),
            ),
          ),
        ),
      );
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets('hidden when the backend is not configured', (tester) async {
      final e = await env(tester);
      await tester
          .pumpWidget(app(e, FakeAiAnalysisGateway(), available: false));
      expect(find.byKey(const ValueKey('network-ai-card')), findsNothing);
    });

    testWidgets('sends names, shows names, saves the answer', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final e = await env(tester);
      final gateway = FakeAiAnalysisGateway(
          result: const AiAnalysisResult(
              headline: 'N1 carries this route.',
              bullets: ['N3 only reached you through N1.'],
              caveats: [],
              nextStep: 'Stop where N2 was weak.',
              model: 'claude-haiku-5-5'));
      await tester.pumpWidget(app(e, gateway));
      await tester.tap(find.byKey(const ValueKey('network-ai-run')));
      await settle(tester);
      expect(tester.takeException(), isNull);

      final sent = gateway.received.single;
      expect(sent['kind'], 'networkSurvey');
      expect(jsonEncode(sent), contains('Cedar Roof Node'));
      assertNoLocationData(sent);
      expect((sent['meshes'] as List).last['rangeSettings'], ['LONG_FAST']);

      expect(find.text('Cedar Roof Node carries this route.'), findsOneWidget);
      expect(find.text('Valley 12 only reached you through Cedar Roof Node.'),
          findsOneWidget);
      expect(
          find.textContaining('Stop where Hilltop was weak.'), findsOneWidget);

      // Saved with names, under the prefix Settings → Privacy deletes.
      final key = networkAiCacheKey(e.$2.first.coverageMapId);
      expect(key, startsWith(AppConstants.prefAiAnalysisPrefix));
      expect(e.$3.getString(key), contains('Cedar Roof Node carries'));

      // Reopening shows it without another request.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(e, gateway));
      await tester.pump();
      expect(find.text('Cedar Roof Node carries this route.'), findsOneWidget);
      expect(gateway.received, hasLength(1));
    });

    testWidgets('a failure is said in words', (tester) async {
      final e = await env(tester);
      final gateway = FakeAiAnalysisGateway(
          error: const AiAnalysisException('No internet connection.'));
      await tester.pumpWidget(app(e, gateway));
      await tester.tap(find.byKey(const ValueKey('network-ai-run')));
      await settle(tester);
      expect(find.text('No internet connection.'), findsOneWidget);
      expect(find.byKey(const ValueKey('network-ai-run')), findsOneWidget);
    });
  });
}
