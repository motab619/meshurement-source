// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Live Activity's ContentState per mode and state, its update rate,
// and that it shows the live view's own node count (package G).

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/live/live_alert.dart';
import 'package:mesh_analyzer/services/live/live_reading.dart';
import 'package:mesh_analyzer/services/live/nodes_heard.dart';
import 'package:mesh_analyzer/services/live_activity_service.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_location_backend.dart';
import '../../fakes/fake_mesh_radio.dart';

final _t0 = DateTime(2026, 11, 27, 10);

LiveReading _base({DateTime? at, double margin = 14.2}) => LiveReading(
      time: at ?? _t0,
      protocol: RadioProtocol.meshtastic,
      nodeNum: 2,
      nodeLabel: 'Cove base',
      fromBase: true,
      snr: 6.5,
      rssi: -92,
      marginDb: margin,
      kind: LiveReadingKind.pingReply,
    );

LiveReading _node(String name,
        {DateTime? at,
        int hops = 0,
        RadioProtocol mesh = RadioProtocol.meshtastic}) =>
    LiveReading(
      time: at ?? _t0,
      protocol: mesh,
      nodeNum: name.hashCode & 0xffffffff,
      nodeLabel: name,
      hops: hops,
      snr: -3,
      rssi: -110,
      marginDb: 4.5,
    );

Map<String, Object?> _link({
  RadioConnectionState link = RadioConnectionState.ready,
  RangeState range = RangeState.inRange,
  LiveActivityFeed feed = LiveActivityFeed.empty,
  DateTime? lastHeardBase,
  DateTime? now,
  DateTime? linkLostSince,
}) =>
    LiveActivityService.encodeState(LiveActivityInputs(
      survey: false,
      link: link,
      range: range,
      lastHeardBase: lastHeardBase,
      pingsOk: 9,
      pingsTotal: 10,
      feed: feed,
      now: now ?? _t0.add(const Duration(seconds: 8)),
      linkLostSince: linkLostSince,
      startedAt: _t0.subtract(const Duration(minutes: 20)),
    ));

Map<String, Object?> _survey({
  RadioConnectionState link = RadioConnectionState.ready,
  LiveActivityFeed feed = LiveActivityFeed.empty,
  DateTime? now,
  RadioProtocol main = RadioProtocol.meshtastic,
}) =>
    LiveActivityService.encodeState(LiveActivityInputs(
      survey: true,
      link: link,
      range: RangeState.unknown,
      feed: feed,
      now: now ?? _t0.add(const Duration(seconds: 40)),
      startedAt: _t0.subtract(const Duration(minutes: 3)),
      mainMesh: main,
    ));

void main() {
  group('Link test payload', () {
    test('base heard: margin, band, colour, answered, heard time', () {
      final s = _link(
          feed: LiveActivityFeed(readings: [
        _node('Stranger', at: _t0.add(const Duration(seconds: 5))),
        _base(),
      ]));
      expect(s['phase'], 'heard');
      // The base's reading, not the stranger's newer packet.
      expect(s['margin'], 14.2);
      expect(s['band'], 'Good');
      expect(s['marginColor'], isA<int>());
      expect(s['snr'], 6.5);
      expect(s['pingsOk'], 9);
      expect(s['pingsTotal'], 10);
      expect(s['lastHeardMs'], _t0.millisecondsSinceEpoch);
      expect(s['sinceMs'], isNull);
      // Every key the previous extension decodes is still there.
      for (final k in [
        'link',
        'range',
        'snr',
        'rssi',
        'margin',
        'lastHeardMs',
        'pingsOk',
        'pingsTotal'
      ]) {
        expect(s.containsKey(k), isTrue, reason: k);
      }
      expect(s['link'], 'connected');
      expect(s['range'], 'in');
    });

    test('the monitor hearing the base later than the reading wins', () {
      final later = _t0.add(const Duration(seconds: 4));
      final s = _link(
          feed: LiveActivityFeed(readings: [_base()]), lastHeardBase: later);
      expect(s['lastHeardMs'], later.millisecondsSinceEpoch);
    });

    test('nothing heard yet is waiting, with no margin', () {
      final s = _link(range: RangeState.unknown);
      expect(s['phase'], 'waiting');
      expect(s['margin'], isNull);
      expect(s['band'], isNull);
      expect(s['marginColor'], isNull);
    });

    test('base lost: the timer runs from when it was last heard', () {
      final s = _link(
        range: RangeState.outOfRange,
        feed: LiveActivityFeed(readings: [_base()]),
        now: _t0.add(const Duration(minutes: 2, seconds: 10)),
      );
      expect(s['phase'], 'baseLost');
      expect(s['range'], 'out');
      expect(s['sinceMs'], _t0.millisecondsSinceEpoch);
      // The last margin stays, for the dimmed meter.
      expect(s['margin'], 14.2);
    });

    test('Bluetooth link lost beats base lost and GPS', () {
      final lost = _t0.add(const Duration(seconds: 3));
      for (final (link, range) in [
        (RadioConnectionState.disconnected, RangeState.outOfRange),
        (RadioConnectionState.ready, RangeState.radioLost),
      ]) {
        final s = _link(
          link: link,
          range: range,
          feed: const LiveActivityFeed(gpsLost: true),
          linkLostSince: lost,
        );
        expect(s['phase'], 'linkLost');
        expect(s['sinceMs'], lost.millisecondsSinceEpoch);
      }
    });

    test('GPS lost beats base lost', () {
      final s = _link(
          range: RangeState.outOfRange,
          feed: const LiveActivityFeed(gpsLost: true));
      expect(s['phase'], 'gps');
    });
  });

  group('Survey payload', () {
    test('before the first packet: listening since the start', () {
      final s = _survey(feed: const LiveActivityFeed(nodes: NodesHeard.none));
      expect(s['phase'], 'listening');
      expect(s['sinceMs'],
          _t0.subtract(const Duration(minutes: 3)).millisecondsSinceEpoch);
      expect(s['lastName'], isNull);
      expect(s['nodesLabel'], '0 nodes');
      expect(s['nodes'], 0);
      expect(s['range'], 'unknown');
      expect(s['secondMesh'], isNull);
    });

    test('a node heard: REC, its name, how, and the one count', () {
      const nodes = NodesHeard(total: 17, direct: 5);
      final s = _survey(
          feed: LiveActivityFeed(
        readings: [_node('Cedar Roof', hops: 2)],
        nodes: nodes,
        quiet: QuietSpell(since: _t0),
      ));
      expect(s['phase'], 'rec');
      expect(s['lastName'], 'Cedar Roof');
      expect(s['lastHow'], 'via relay');
      expect(s['lastHeardMs'], _t0.millisecondsSinceEpoch);
      expect(s['nodesLabel'], nodes.label);
      expect(s['nodesLabel'], '17 nodes (5 direct)');
      expect(s['nodes'], 17);
      expect(s['nodesDirect'], 5);
      expect(s['band'], 'Weak');
      expect(s['sinceMs'], isNull);
      expect(s['lastMesh'], isNull); // one mesh: no tag
    });

    test('a direct node says direct', () {
      final s = _survey(feed: LiveActivityFeed(readings: [_node('Hilltop')]));
      expect(s['lastHow'], 'direct');
    });

    test('a quiet spell is listening, timed from the spell', () {
      final since = _t0;
      final s = _survey(
        now: _t0.add(const Duration(minutes: 10, seconds: 4)),
        feed: LiveActivityFeed(
          readings: [_node('Cedar Roof', at: since)],
          quiet: QuietSpell(since: since, distanceM: 3400),
          nodes: const NodesHeard(total: 3, direct: 1),
        ),
      );
      expect(s['phase'], 'listening');
      expect(s['sinceMs'], since.millisecondsSinceEpoch);
      // The last node is still named under the listening line.
      expect(s['lastName'], 'Cedar Roof');
    });

    test('a second node: both meshes tagged, its link loss a state', () {
      final feed = LiveActivityFeed(
        readings: [_node('Repeater 7', mesh: RadioProtocol.meshcore)],
        secondMesh: RadioProtocol.meshcore,
        nodes: const NodesHeard(total: 4, direct: 2),
      );
      final s = _survey(feed: feed);
      expect(s['phase'], 'rec');
      expect(s['mainMesh'], 'MESHTASTIC');
      expect(s['secondMesh'], 'MESHCORE');
      expect(s['lastMesh'], 'MESHCORE');

      final lost = _survey(
          feed: LiveActivityFeed(
        readings: feed.readings,
        secondMesh: RadioProtocol.meshcore,
        secondLinkLost: true,
      ));
      expect(lost['phase'], 'secondLost');
    });

    test('main link lost beats the second node', () {
      final s = _survey(
          link: RadioConnectionState.reconnecting,
          feed: const LiveActivityFeed(
              secondLinkLost: true, secondMesh: RadioProtocol.meshcore));
      expect(s['phase'], 'linkLost');
      expect(s['link'], 'reconnecting');
    });
  });

  group('update rate', () {
    final a = _survey(
        feed: LiveActivityFeed(
            readings: [_node('A')],
            nodes: const NodesHeard(total: 1, direct: 1)));
    final b = _survey(
        feed: LiveActivityFeed(
            readings: [_node('B')],
            nodes: const NodesHeard(total: 2, direct: 2)));
    final lost = _survey(link: RadioConnectionState.disconnected);

    test('the first state always goes', () {
      expect(LiveActivityService.shouldSend(a, null, null, _t0), isTrue);
    });

    test('a new reading waits out the gap; a state change does not', () {
      final at = _t0;
      expect(
          LiveActivityService.shouldSend(
              b, a, at, at.add(const Duration(seconds: 3))),
          isFalse);
      expect(
          LiveActivityService.shouldSend(
              b, a, at, at.add(LiveActivityService.minUpdateGap)),
          isTrue);
      expect(
          LiveActivityService.shouldSend(
              lost, a, at, at.add(const Duration(seconds: 1))),
          isTrue);
    });

    test('an unchanged state is only re-sent to keep it fresh', () {
      final at = _t0;
      expect(
          LiveActivityService.shouldSend(
              a, Map.of(a), at, at.add(const Duration(minutes: 4))),
          isFalse);
      expect(
          LiveActivityService.shouldSend(
              a, Map.of(a), at, at.add(LiveActivityService.keepAlive)),
          isTrue);
    });
  });

  group('service', () {
    late AppDatabase db;
    late FakeMeshRadio radio;
    late ProviderContainer container;
    var now = _t0;

    setUp(() async {
      LiveActivityService.deviceSupported = true;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      radio = FakeMeshRadio();
      container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(radio),
        gpsServiceProvider
            .overrideWithValue(GpsService(backend: FakeLocationBackend())),
        nodesHeardProvider.overrideWith(
            (ref) => Stream.value(const NodesHeard(total: 17, direct: 5))),
        recentReadingsProvider
            .overrideWithValue([_node('Cedar Roof', hops: 1)]),
      ]);
      addTearDown(() async {
        LiveActivityService.deviceSupported = false;
        await container.read(sessionManagerProvider).endSession();
        container.dispose();
        await radio.dispose();
        await db.close();
      });
    });

    test('a Survey shows the live view\'s node count and last node', () async {
      final service = container.read(liveActivityServiceProvider)
        ..allowed = () => true;
      final starts = <Map<Object?, Object?>>[];
      service.invoke = (method, [args]) async {
        if (method == 'start') starts.add(args! as Map<Object?, Object?>);
        return 'ok';
      };
      // Let the node count's stream deliver before the start.
      container.read(nodesHeardProvider);
      await pumpEventQueue();
      service.start();
      await container.read(sessionManagerProvider).startNetworkSession();
      await pumpEventQueue();
      expect(starts, hasLength(1));
      final s = starts.single;
      expect(s['mode'], 'network');
      expect(s['nodesLabel'], const NodesHeard(total: 17, direct: 5).label);
      expect(s['nodes'], 17);
      expect(s['lastName'], 'Cedar Roof');
      expect(s['lastHow'], 'via relay');
      await service.dispose();
    });

    test('feed changes are held to the gap, a lost link goes at once',
        () async {
      final service = LiveActivityService(
        db: db,
        radio: radio,
        sessions: container.read(sessionManagerProvider),
        probe: container.read(activeProbeServiceProvider),
        monitor: container.read(outOfRangeMonitorProvider),
        clock: () => now,
      );
      final updates = <Map<Object?, Object?>>[];
      service.invoke = (method, [args]) async {
        if (method == 'update') updates.add(args! as Map<Object?, Object?>);
        return 'ok';
      };
      now = _t0;
      service.start();
      await container.read(sessionManagerProvider).startNetworkSession();
      await pumpEventQueue();

      now = _t0.add(const Duration(seconds: 2));
      service.feed(LiveActivityFeed(
          readings: [_node('A', at: now)],
          nodes: const NodesHeard(total: 1, direct: 1)));
      await pumpEventQueue();
      // listening → rec is a state change: at once.
      expect(updates, hasLength(1));
      expect(updates.last['phase'], 'rec');

      now = _t0.add(const Duration(seconds: 5));
      service.feed(LiveActivityFeed(
          readings: [_node('B', at: now)],
          nodes: const NodesHeard(total: 2, direct: 2)));
      await pumpEventQueue();
      expect(updates, hasLength(1)); // held

      now = _t0.add(const Duration(seconds: 13));
      service.feed(LiveActivityFeed(
          readings: [_node('B', at: _t0.add(const Duration(seconds: 5)))],
          nodes: const NodesHeard(total: 2, direct: 2)));
      await pumpEventQueue();
      expect(updates, hasLength(2));
      expect(updates.last['nodesLabel'], '2 nodes (2 direct)');

      now = _t0.add(const Duration(seconds: 14));
      await radio.disconnect();
      await pumpEventQueue();
      expect(updates.last['phase'], 'linkLost');
      await service.dispose();
    });
  });
}
