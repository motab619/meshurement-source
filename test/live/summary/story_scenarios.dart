// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/services/network/network_story.dart';

// Written-summary scenarios (live view 1.1, package E), shared by the
// wording test and the card's render test. Facts built by hand: the
// builder has its own tests over drives.

const _mi = 1609.344;
const _mt = RadioProtocol.meshtastic, _mc = RadioProtocol.meshcore;

StoryNode _n(String name,
        {bool direct = true,
        double? margin,
        RadioProtocol mesh = _mt,
        String? via,
        double? distanceM,
        int packets = 1,
        int hops = 0,
        int num = 0}) =>
    StoryNode(
        nodeNum: num == 0 ? name.hashCode & 0x7fffffff : num,
        mesh: mesh,
        name: name,
        direct: direct,
        bestMarginDb: margin,
        minHops: direct ? 0 : (hops == 0 ? 1 : hops),
        viaName: via,
        distanceM: distanceM,
        packets: packets);

/// Andy's drive of 2026-11-27 (map 8 "dual first try",
/// docs/release/1.1-field-feedback.md): 17 nodes, 5 Meshtastic heard
/// directly, 4 Meshtastic only through a relay, 8 MeshCore all through
/// another repeater; 19.9 mi, 43 min; Cedar Roof Node 35.4 °C; nothing in
/// the first 10 minutes; 3 trace routes, none answered; 1 link gap.
final fieldDrive = NetworkStoryFacts(
  miles: true,
  routeM: 19.9 * _mi,
  duration: const Duration(minutes: 43),
  meshes: const [_mt, _mc],
  nodes: [
    _n('Meshtastic 7e78', margin: 9.5, packets: 4, distanceM: 3200),
    _n('Windmill Hill', margin: 7.1, packets: 2),
    _n('KJ6 Base', margin: 4.0, packets: 1),
    _n('!b21c', margin: 2.5, packets: 1),
    _n('Meridian Mobile', margin: 1.0, packets: 1),
    _n('Cedar Roof Node', direct: false, margin: 3.0, via: 'Windmill Hill'),
    _n('!0f3a', direct: false, margin: 1.5, via: 'Windmill Hill'),
    _n('Cotton Lake', direct: false, margin: 0.5),
    _n('!9d40', direct: false, margin: -1.0, hops: 2),
    for (final r in [
      'Bald Mtn Rptr',
      'Eastside RPT',
      'SoCal Hub',
      'Tamarack W',
      'a3f2…',
      'Madrone Rptr',
      'Rose Hill',
      '5c1d…',
    ])
      _n(r, direct: false, mesh: _mc, margin: 6.0, packets: 2),
  ],
  relays: const [StoryRelay(mesh: _mc, relayByte: 0x3f, brought: 5)],
  directCoveredPercent: 18,
  heardCoveredPercent: 34,
  quietAtStart: const Duration(minutes: 10),
  tracesSent: 3,
  tracesAnswered: 0,
  stops: const [Duration(minutes: 6), Duration(minutes: 3)],
  linkGaps: 1,
  linkDown: const Duration(seconds: 45),
  temperatures: const [StoryReading('Cedar Roof Node', 35.4)],
  directPackets: 9,
  relayedPackets: 21,
);

/// Andy's example: "You hear 100 nodes. 80 of them from far away, 12 as
/// relays without full identifiers, and 8 directly with full details."
/// Under the one count the 12 relays are not nodes heard: 88 nodes
/// (8 direct) and 12 more seen only as relays.
final ownerExample = NetworkStoryFacts(
  miles: true,
  routeM: 31 * _mi,
  duration: const Duration(hours: 1, minutes: 12),
  nodes: [
    _n('Ridge-Rptr', margin: 26, packets: 40, distanceM: 9.7 * _mi),
    _n('Clover Ridge', margin: 18, packets: 12),
    _n('Hilltop', margin: 15, packets: 9),
    _n('Solar 2', margin: 11, packets: 7),
    _n('Fire Stn 12', margin: 8, packets: 5),
    _n('Pine Cove', margin: 6, packets: 3),
    _n('!77aa', margin: 3, packets: 2),
    _n('Shed', margin: 1, packets: 1),
    for (var i = 0; i < 80; i++)
      _n('Node ${i + 1}',
          num: 0x1000 + i,
          direct: false,
          margin: 4,
          packets: 1 + i % 4,
          via: i % 3 == 0 ? 'Ridge-Rptr' : (i % 3 == 1 ? 'Hilltop' : null)),
  ],
  relays: [
    for (var i = 0; i < 12; i++)
      StoryRelay(relayByte: 0x40 + i, brought: 1 + i % 5),
  ],
  directCoveredPercent: 46,
  heardCoveredPercent: 88,
  tracesSent: 5,
  tracesAnswered: 3,
  stops: const [Duration(minutes: 4)],
  directPackets: 79,
  relayedPackets: 200,
);

/// Every scenario of the wording table, by name.
final storyScenarios = <String, NetworkStoryFacts>{
  'field drive': fieldDrive,
  'owner example (100 heard)': ownerExample,
  'one node, direct': NetworkStoryFacts(
    routeM: 2.4 * _mi,
    duration: const Duration(minutes: 9),
    nodes: [_n('Hilltop', margin: 14, packets: 3, distanceM: 1.8 * _mi)],
    directCoveredPercent: 41,
    heardCoveredPercent: 41,
    directPackets: 3,
  ),
  'nothing heard': const NetworkStoryFacts(
    routeM: 4.2 * _mi,
    duration: Duration(minutes: 12),
    directCoveredPercent: 0,
    heardCoveredPercent: 0,
  ),
  'nothing heard, link down, km': const NetworkStoryFacts(
    miles: false,
    routeM: 6800,
    duration: Duration(minutes: 15),
    linkGaps: 2,
    linkDown: Duration(minutes: 3),
  ),
  'MeshCore only, all through repeaters': NetworkStoryFacts(
    routeM: 19.9 * _mi,
    duration: const Duration(minutes: 43),
    meshes: const [_mc],
    nodes: [
      for (final r in ['Bald Mtn Rptr', 'Eastside RPT', 'SoCal Hub'])
        _n(r, direct: false, mesh: _mc, margin: 5, packets: 2),
    ],
    relays: const [StoryRelay(mesh: _mc, relayByte: 0x3f, brought: 3)],
    directCoveredPercent: 0,
    heardCoveredPercent: 12,
    relayedPackets: 6,
  ),
  'kilometres, several drives': NetworkStoryFacts(
    miles: false,
    drives: 3,
    routeM: 48200,
    duration: const Duration(hours: 2, minutes: 5),
    nodes: [
      _n('Berg', margin: 22, packets: 10, distanceM: 7400),
      _n('Dorf', margin: 12, packets: 4),
      _n('Turm', direct: false, margin: 2, via: 'Berg'),
      _n('Hof', direct: false, margin: 1, via: 'Berg'),
    ],
    directCoveredPercent: 52,
    heardCoveredPercent: 60,
    directPackets: 14,
    relayedPackets: 2,
  ),
  'one node, only through a relay': NetworkStoryFacts(
    routeM: 3.1 * _mi,
    duration: const Duration(minutes: 11),
    nodes: [_n('Far Peak', direct: false, margin: 2, hops: 2)],
    relays: const [StoryRelay(relayByte: 0x12)],
    directCoveredPercent: 0,
    heardCoveredPercent: 6,
    relayedPackets: 1,
  ),
  'all direct, weather and battery': NetworkStoryFacts(
    routeM: 5.5 * _mi,
    duration: const Duration(minutes: 22),
    nodes: [
      _n('Ridge', margin: 31, packets: 6, distanceM: 4.1 * _mi),
      _n('Valley', margin: 12, packets: 3, distanceM: 6.3 * _mi),
      _n('Barn', margin: 9, packets: 2),
    ],
    directCoveredPercent: 77,
    heardCoveredPercent: 77,
    temperatures: const [
      StoryReading('Barn', 4.5),
      StoryReading('Ridge', 11.0),
    ],
    lowBatteries: const [StoryReading('Valley', 12)],
    directPackets: 11,
  ),
  'busy channel, quiet middle, traces answered': NetworkStoryFacts(
    routeM: 12.0 * _mi,
    duration: const Duration(minutes: 50),
    nodes: [
      _n('Town Hall', margin: 19, packets: 20),
      _n('Water Tower', margin: 16, packets: 8),
      _n('Library', direct: false, margin: 5, via: 'Town Hall', packets: 3),
    ],
    directCoveredPercent: 64,
    heardCoveredPercent: 66,
    longestQuiet: const Duration(minutes: 14),
    longestQuietAfter: const Duration(minutes: 25),
    tracesSent: 2,
    tracesAnswered: 2,
    busyChannels: const [StoryReading('Town Hall', 31)],
    directPackets: 28,
    relayedPackets: 3,
  ),
  'two meshes, one silent': NetworkStoryFacts(
    routeM: 8.0 * _mi,
    duration: const Duration(minutes: 30),
    meshes: const [_mt, _mc],
    nodes: [
      _n('Hilltop', margin: 21, packets: 5),
      _n('Solar', margin: 8, packets: 2),
    ],
    directCoveredPercent: 35,
    heardCoveredPercent: 35,
    directPackets: 7,
  ),
  'standing still, one mesh': NetworkStoryFacts(
    routeM: 40,
    duration: const Duration(minutes: 20),
    nodes: [
      _n('Hilltop', margin: 21, packets: 9),
      _n('Solar', direct: false, margin: 3, via: 'Hilltop', packets: 2),
    ],
    relays: const [
      StoryRelay(relayByte: 0x21, brought: 1),
      StoryRelay(relayByte: 0x22, brought: 1),
    ],
    directPackets: 9,
    relayedPackets: 2,
  ),
  'two meshes, both direct, no route': NetworkStoryFacts(
    duration: const Duration(seconds: 40),
    meshes: const [_mt, _mc],
    nodes: [
      _n('Hilltop', margin: 21),
      _n('Repeater 1', mesh: _mc, margin: 12),
    ],
    directPackets: 2,
  ),
};
