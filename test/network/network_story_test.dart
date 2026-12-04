// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The written summary's facts from drives (live view 1.1, package E):
// the one node count, groups, relays, distances, readings, silence,
// traces, link gaps, and a two-node Survey counted as one drive.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/services/live/nodes_heard.dart';
import 'package:mesh_analyzer/services/network/network_story.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';

import 'net_fixtures.dart';

const hill = 0x11110029, solar = 0x22220077, far = 0x33330055;
const mcRep = 0x44440011, own = 0x1234abcd;

void main() {
  // One Meshtastic drive east, 20 min at 15 m/s: nothing for the first
  // 6 minutes, then Hilltop directly, Solar through Hilltop, Far through
  // an unknown relay (byte 0x3f).
  final track = straightDrive(fromS: 0, toS: 1200, every: 5);
  final recs = [
    rx(400, hill, east: 400 * 15, snr: 8),
    rx(420, hill, east: 420 * 15, snr: 2),
    rx(500, solar, east: 500 * 15, hops: 1, relay: 0x29, snr: 1),
    rx(520, solar, east: 520 * 15, hops: 1, relay: 0x29, snr: 0),
    rx(600, far, east: 600 * 15, hops: 2, relay: 0x3f, snr: -3),
    rx(610, own, east: 610 * 15), // our own node: never counted
  ];
  final drive = NetworkDrive(
    sessionId: 1,
    start: sec(0),
    end: sec(1200),
    track: track,
    receptions: recs,
    linkDown: [TimeSpan(sec(900), sec(960))],
  );
  final hillAt = at(400 * 15, 3000); // reports a position 3 km north

  NetworkStoryFacts build({List<bool> traces = const []}) =>
      buildNetworkStoryFacts(
        sessions: const [StorySession(id: 1, presetId: 'LONG_FAST')],
        drives: [drive],
        nodes: {
          hill: StoryNodeInfo('Hilltop', lat: hillAt.lat, lon: hillAt.lon),
          solar: const StoryNodeInfo('Solar'),
        },
        telemetry: [
          StoryTelemetry(nodeNum: solar, time: sec(500), temperatureC: 30.0),
          StoryTelemetry(nodeNum: solar, time: sec(520), temperatureC: 31.5),
          StoryTelemetry(nodeNum: hill, time: sec(400), batteryPct: 9),
          StoryTelemetry(nodeNum: hill, time: sec(420), channelUtilPct: 40),
          StoryTelemetry(nodeNum: 0x999, time: sec(1), temperatureC: 50),
        ],
        traces: traces,
        own: {own},
        miles: true,
      );

  test('the one count, as NodesHeard counts the same receptions', () {
    final f = build();
    expect(f.heard, NodesHeard.ofReceptions(recs, exclude: {own}),
        reason: 'one definition');
    expect(f.heard.label, '3 nodes (1 direct)');
    expect(f.heard.relayOnly, 1);
    expect(f.relays.single.label, 'Relay …3f');
    expect(f.relays.single.brought, 1);
  });

  test('nodes: direct with band and distance, relayed with their relay', () {
    final f = build();
    final byName = {for (final n in f.nodes) n.name: n};
    expect(f.nodes.first.name, 'Hilltop', reason: 'direct first');
    final h = byName['Hilltop']!;
    expect(h.direct, isTrue);
    expect(h.packets, 2);
    expect(h.bestMarginDb,
        MarginScale.forPresetId('LONG_FAST').marginDb(snr: 8),
        reason: 'the best of its direct readings');
    expect(h.distanceM, closeTo(3000, 30));
    final s = byName['Solar']!;
    expect(s.direct, isFalse);
    expect(s.viaName, 'Hilltop');
    final unknown = f.nodes.firstWhere((n) => n.nodeNum == far);
    expect(unknown.name, '!0055', reason: 'short id without a name');
    expect(unknown.viaName, isNull);
    expect(unknown.minHops, 2);
    expect(unknown.distanceM, isNull);
  });

  test('route, time, silence, link gap, packets', () {
    final f = build();
    expect(f.drives, 1);
    expect(f.routeM, closeTo(1200 * 15, 50));
    expect(f.duration, const Duration(minutes: 20));
    expect(f.quietAtStart, const Duration(seconds: 400));
    expect(f.linkGaps, 1);
    expect(f.linkDown, const Duration(minutes: 1));
    expect(f.directPackets, 2);
    expect(f.relayedPackets, 3);
    expect(f.directCoveredPercent, isNotNull);
    expect(f.heardCoveredPercent!, greaterThan(f.directCoveredPercent!));
  });

  test('readings: newest per node, only nodes heard', () {
    final f = build();
    expect(f.temperatures.single.name, 'Solar');
    expect(f.temperatures.single.value, 31.5);
    expect(f.lowBatteries.single.name, 'Hilltop');
    expect(f.busyChannels.single.value, 40);
  });

  test('traces', () {
    final f = build(traces: [false, true, false]);
    expect(f.tracesSent, 3);
    expect(f.tracesAnswered, 1);
    expect(NetworkStory.of(f).paragraphText + NetworkStory.of(f).more.join(),
        contains('1 of 3 trace routes came back'));
  });

  test('a two-node Survey is one drive: route and time counted once', () {
    final mc = NetworkDrive(
      sessionId: 2,
      start: sec(5),
      end: sec(1200),
      track: [
        for (final f in track)
          fixAt(f.time.difference(t0).inSeconds,
              (f.time.difference(t0).inSeconds) * 15.0,
              session: 2)
      ],
      receptions: [
        rx(700, mcRep, east: 700 * 15, hops: 1, relay: 0x3f, session: 2),
      ],
    );
    final f = buildNetworkStoryFacts(
      sessions: const [
        StorySession(id: 1, presetId: 'LONG_FAST'),
        StorySession(id: 2, mesh: RadioProtocol.meshcore),
      ],
      drives: [drive, mc],
      own: {own},
      miles: false,
    );
    expect(f.drives, 1);
    expect(f.twoMeshes, isTrue);
    expect(f.routeM, closeTo(1200 * 15, 50));
    expect(f.duration, const Duration(minutes: 20));
    // Each mesh counted apart: the MeshCore relay byte 0x3f is not
    // matched against Meshtastic's nodes.
    expect(f.heardOn(RadioProtocol.meshtastic).label, '3 nodes (1 direct)');
    expect(f.heardOn(RadioProtocol.meshcore).label, '1 node (0 direct)');
    expect(f.heard.label, '4 nodes (1 direct)');
    expect(f.relays.length, 2);
    final story = NetworkStory.of(f);
    expect(story.headline, 'You heard 4 nodes in 18.0 km and 20 minutes.');
    expect(story.paragraphText,
        contains('The one MeshCore node came through another node'));
  });

  test('nothing heard: still a result', () {
    final f = buildNetworkStoryFacts(
      sessions: const [StorySession(id: 1)],
      drives: [
        NetworkDrive(sessionId: 1, start: sec(0), end: sec(1200), track: track),
      ],
      miles: true,
    );
    expect(f.heard.isEmpty, isTrue);
    final s = NetworkStory.of(f);
    expect(s.headline, 'Nothing was heard on this drive.');
    expect(
        s.paragraphText,
        startsWith('You covered 11.2 miles in 20 minutes and your node '
            'listened the whole time.'));
    expect(s.nextStep, isNotNull);
  });
}
