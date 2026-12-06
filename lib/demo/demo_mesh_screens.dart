// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:typed_data';

import 'package:latlong2/latlong.dart';

import '../data/radio/radio_counters.dart';
import '../data/radio/radio_types.dart';
import '../services/base_logger.dart';
import '../utils/constants.dart';
import 'cove_data.dart';
import 'demo_mesh_seeder.dart';
import 'demo_network_drive.dart';
import 'demo_relay_story.dart';

/// The demo screens of the test mesh (relays, two-way pings, base logger,
/// base log) and Network Mode. Their data is seeded only when one of them
/// is asked for (`-demoScreen <name>`), so the other demo screens look as
/// they always did. Opened by `ui/demo_mesh_navigator.dart`.
class DemoMeshScreens {
  DemoMeshScreens._();

  /// `-demoScreen` values, in the order of the screenshot test.
  static const names = [
    'relays', // map detail, round trips by path, relay pins, summary
    'twoway', // the same map by margin (Weaker / Out / Back), a readout
    'relay-compare', // Compare: without vs with the relay
    'logger', // Be the base logger: on, with pings heard
    'base-report', // the merged base report of an imported base log
    'relay-setup', // Node Setup, the relay card filled in
    'network', // network map detail with the summary card
    'network-density', // the same with density on
    'network-live', // the Live map during a drive
    'network-all', // All drives: every Survey drive, the node list
    'network-both', // the network map with a second node's MeshCore drive
    'report-mesh', // Field Report with "Both directions" and "Path"
  ];

  static bool isMeshScreen(String screen) => names.contains(screen);

  /// The phone is connected to the base node (the logger device).
  static bool connectedToBase(String screen) => screen == 'logger';

  /// Network Mode: the node listens on the public Long Fast channel.
  static bool isNetwork(String screen) => screen.startsWith('network');

  /// What the seeder made, for the navigator.
  static DemoMeshIds? ids;

  /// Which session records while [screen] shows: the demo's usual Live
  /// session, none (the logger device records no session), or the second
  /// network drive.
  static DemoRecording recording(String screen) => switch (screen) {
        'logger' => DemoRecording.none,
        'network-live' => DemoRecording.networkDrive,
        _ => DemoRecording.coveDrive,
      };

  /// Nodes the pretend radio knows besides the mobile and the base:
  /// (node number, long name, short name).
  static List<(int, String, String)> extraNodes(String screen) => isNetwork(
          screen)
      ? [for (final n in demoMeshNodes) (n.num, n.longName, n.shortName)]
      : const [(demoSolarNodeNum, 'Solar', 'SOLR')];

  /// The logger's list: the last pings the base heard on the newest relay
  /// drive (session c), as if they had come in over the last few minutes,
  /// newest [now] − 8 s.
  static List<LoggedPing> loggerHeard(
      {required int mobileNodeNum, required DateTime now}) {
    final probes = buildRelayStory(
      rows: coveDriveStubby,
      base: const LatLng(coveBaseLat, coveBaseLon),
      relay: demoSolarMoved,
      seed: 303,
      fresh: true,
    );
    final heard = [
      for (final p in probes)
        if (p.seq != null && p.base != null) p,
    ];
    // A stretch out east, where some pings come through Solar.
    final lastRelayed = heard.lastIndexWhere((p) => p.base!.hops > 0);
    final end = (lastRelayed < 0 ? heard.length : lastRelayed + 3)
        .clamp(0, heard.length);
    final last = heard.sublist(end > 28 ? end - 28 : 0, end);
    final t0 = last.last.t;
    var pong = 0x31000000;
    return [
      for (final p in last)
        LoggedPing(
          at: now.subtract(Duration(seconds: 8 + t0 - p.t)),
          from: mobileNodeNum,
          runId: DemoMeshSeeder.runIds[2],
          seq: p.seq!,
          hops: p.base!.hops,
          snr: p.base!.snr,
          rssi: p.base!.rssi,
          relay: p.base!.hops > 0 ? demoSolarByte : null,
          fromTxPowerDbm: 22,
          fromRole: 1, // CLIENT_MUTE
          procMs: p.base!.procMs,
          pongPacketId: pong += 0x1357,
        ),
    ];
  }

  /// What the base node heard over the last quarter hour: the [heard]
  /// pings themselves, Solar, and two strangers on other meshes
  /// (encrypted to us), dated by when the node heard them so the logger's
  /// header figures (strangers, unreadable share) have a window to read.
  static List<(ReceivedPacket, bool)> loggerPackets(
      {required DateTime now,
      required List<LoggedPing> heard,
      required int baseNodeNum}) {
    DateTime ago(int s) => now.subtract(Duration(seconds: s));
    final out = <(ReceivedPacket, bool)>[
      for (final p in heard)
        if (now.difference(p.at) < const Duration(minutes: 13))
          (
            ReceivedPacket(
              from: p.from,
              to: baseNodeNum,
              type: PacketType.hopPing,
              packetId: 0x42000000 + p.seq,
              snr: p.snr,
              rssi: p.rssi,
              hops: p.hops ?? 0,
              hopStart: 1,
              hopLimit: 1 - (p.hops ?? 0),
              relayNode: p.relay,
              payload: Uint8List(12),
              queued: true,
              rxTime: p.at,
            ),
            false,
          ),
      for (var i = 0; i < 4; i++)
        (
          ReceivedPacket(
            from: demoSolarNodeNum,
            type: i.isEven ? PacketType.telemetry : PacketType.position,
            packetId: 0x41000000 + i,
            snr: 7.25,
            rssi: -102,
            hopStart: 3,
            hopLimit: 3,
            relayNode: demoSolarByte,
            payload: Uint8List(24),
            queued: true,
            rxTime: ago(700 - i * 170),
          ),
          false,
        ),
      for (final from in const [0x7e110001, 0x7e110102])
        for (var i = 0; i < 3; i++)
          (
            ReceivedPacket(
              from: from,
              type: PacketType.other,
              packetId: from ^ (i + 1),
              snr: -4.5,
              rssi: -111,
              hopStart: 3,
              hopLimit: 2,
              hops: 1,
              relayNode: 0x5d,
              queued: true,
              rxTime: ago(650 - i * 200 - (from & 0xff) * 3),
            ),
            true,
          ),
    ];
    // In the order the node heard them (the minute summaries need it).
    return out..sort((a, b) => a.$1.rxTime!.compareTo(b.$1.rxTime!));
  }

  /// The base node's own counters (LocalStats) at the start and end of
  /// that quarter hour: [packets] heard and readable, the rest of what it
  /// received unreadable (other meshes' encryption, collisions).
  static List<RadioCounters> loggerCounters(DateTime now, int packets) {
    const dupes = 4;
    final rx = ((packets + dupes) / 0.87).round();
    return [
      RadioCounters(
        measuredAt: now.subtract(const Duration(minutes: 13, seconds: 30)),
        uptimeS: 61200,
        channelUtilPct: 7.5,
        airUtilTxPct: 1.4,
        packetsTx: 820,
        packetsRx: 5310,
        packetsRxBad: 402,
        rxDupe: 188,
        txRelay: 64,
        onlineNodes: 7,
        totalNodes: 12,
        noiseFloorDbm: -109,
      ),
      RadioCounters(
        measuredAt: now.subtract(const Duration(seconds: 20)),
        uptimeS: 62010,
        channelUtilPct: 9.25,
        airUtilTxPct: 1.6,
        packetsTx: 820 + packets,
        packetsRx: 5310 + rx,
        packetsRxBad: 402 + (rx - packets - dupes),
        rxDupe: 188 + dupes,
        txRelay: 66,
        onlineNodes: 7,
        totalNodes: 12,
        noiseFloorDbm: -108,
      ),
    ];
  }
}

/// Which session records while a demo mesh screen shows.
enum DemoRecording { coveDrive, none, networkDrive }
