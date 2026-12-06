// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../utils/constants.dart';
import '../utils/link_margin.dart';
import 'demo_link_model.dart';
import 'demo_relay_story.dart' show demoPositionAt;
import 'demo_walk.dart';

// Network Mode demo data (demo mode only; NOT generated): two drives along
// the La Quinta Cove streets of the generated base-mode drives, listening
// to a made-up public mesh of 20 nodes on Long Fast. Names are invented
// and generic. Four routers sit high (ridge, water tank, rooftops) and are
// heard over most of the drive; sixteen clients sit in yards, houses and
// vehicles and are heard near them, a few only through a router (hop 1,
// the router's byte as relay, so the paint rule credits the router).
//
// Each node sends on its own period and phase (position, telemetry,
// nodeinfo in turn); a packet is heard directly when the link model
// (`demo_link_model.dart`, Long Fast decode limit) with the node's
// place-tied shadowing and per-packet fading closes, else through the
// router that hears the node best and that the car hears; two in five
// packets are lost to collisions on the busy channel. The drive's
// clock stops twice (a 4-minute and a 3½-minute stop), the phone's
// Bluetooth link to the node drops once for 3 minutes (nothing recorded,
// a link gap), and the GPS track is written like NetworkTrackRecorder (a
// fix every 10 m or 15 s). A handful of automatic trace routes to the
// strongest router recently heard. Deterministic.

/// One made-up node of the demo's public mesh.
class DemoMeshNode {
  final int num;
  final String longName;
  final String shortName;
  final String hw;
  final bool router;
  final LatLng at;
  final double heightM;
  final double txDbm;
  final double gainDbi;
  final double lossDb;

  /// Seconds between its packets, and its first one.
  final int periodSec;
  final int phaseSec;

  const DemoMeshNode(this.num, this.longName, this.shortName, this.hw,
      {required this.router,
      required this.at,
      required this.heightM,
      required this.txDbm,
      this.gainDbi = 2,
      this.lossDb = 0,
      required this.periodSec,
      required this.phaseSec});
}

/// The demo's public mesh. Last bytes all differ (the paint rule matches
/// relays by the last byte).
const demoMeshNodes = <DemoMeshNode>[
  // Routers.
  DemoMeshNode(0x3a71c201, 'Ridge Router', 'RDGE', 'RAK4631',
      router: true,
      at: LatLng(33.63800, -116.31900),
      heightM: 3,
      txDbm: 20,
      gainDbi: 3,
      lossDb: 1,
      periodSec: 170,
      phaseSec: 20),
  DemoMeshNode(0x3a71c202, 'Water Tank Router', 'TANK', 'STATION_G2',
      router: true,
      at: LatLng(33.64460, -116.30050),
      heightM: 8,
      txDbm: 20,
      gainDbi: 3,
      lossDb: 1.5,
      periodSec: 190,
      phaseSec: 75),
  DemoMeshNode(0x3a71c203, 'Rooftop Router', 'ROOF', 'HELTEC_V3',
      router: true,
      at: LatLng(33.67050, -116.30200),
      heightM: 9,
      txDbm: 20,
      gainDbi: 3,
      lossDb: 1,
      periodSec: 180,
      phaseSec: 110),
  DemoMeshNode(0x3a71c204, 'Mesa Repeater', 'MESA', 'RAK4631',
      router: true,
      at: LatLng(33.68400, -116.32000),
      heightM: 6,
      txDbm: 20,
      gainDbi: 3,
      lossDb: 1,
      periodSec: 210,
      phaseSec: 40),
  // Clients.
  DemoMeshNode(0x5c0de011, 'Casita', 'CSTA', 'HELTEC_V3',
      router: false,
      at: LatLng(33.65480, -116.30750),
      heightM: 2,
      txDbm: 20,
      periodSec: 470,
      phaseSec: 30),
  DemoMeshNode(0x5c0de012, 'Palm Patio', 'PALM', 'T_ECHO',
      router: false,
      at: LatLng(33.66050, -116.31250),
      heightM: 2,
      txDbm: 20,
      periodSec: 400,
      phaseSec: 200),
  DemoMeshNode(0x5c0de013, 'Garage Node', 'GRGE', 'HELTEC_V3',
      router: false,
      at: LatLng(33.66520, -116.30650),
      heightM: 1.5,
      txDbm: 20,
      lossDb: 4,
      periodSec: 540,
      phaseSec: 90),
  DemoMeshNode(0x5c0de014, 'Back Porch', 'PRCH', 'TBEAM',
      router: false,
      at: LatLng(33.67320, -116.31050),
      heightM: 2,
      txDbm: 22,
      periodSec: 450,
      phaseSec: 310),
  DemoMeshNode(0x5c0de015, 'Shed Solar', 'SHED', 'RAK4631',
      router: false,
      at: LatLng(33.67780, -116.30300),
      heightM: 3,
      txDbm: 22,
      gainDbi: 3,
      periodSec: 210,
      phaseSec: 150),
  DemoMeshNode(0x5c0de016, 'Desert Van', 'VAN', 'TRACKER_T1000_E',
      router: false,
      at: LatLng(33.67830, -116.29350),
      heightM: 1.5,
      txDbm: 21,
      lossDb: 8,
      periodSec: 670,
      phaseSec: 45),
  DemoMeshNode(0x5c0de017, 'Quail Tracker', 'QUAL', 'TRACKER_T1000_E',
      router: false,
      at: LatLng(33.67400, -116.28650),
      heightM: 1.2,
      txDbm: 21,
      lossDb: 6,
      periodSec: 600,
      phaseSec: 260),
  DemoMeshNode(0x5c0de018, 'Kitchen Window', 'KTCH', 'T_ECHO',
      router: false,
      at: LatLng(33.66900, -116.29400),
      heightM: 2,
      txDbm: 20,
      lossDb: 5,
      periodSec: 500,
      phaseSec: 370),
  DemoMeshNode(0x5c0de019, 'Golf Cart', 'CART', 'TBEAM',
      router: false,
      at: LatLng(33.68350, -116.31300),
      heightM: 1.3,
      txDbm: 22,
      lossDb: 4,
      periodSec: 560,
      phaseSec: 120),
  DemoMeshNode(0x5c0de01a, 'Canal Walker', 'CNAL', 'TRACKER_T1000_E',
      router: false,
      at: LatLng(33.63000, -116.29000),
      heightM: 1.2,
      txDbm: 21,
      lossDb: 8,
      periodSec: 740,
      phaseSec: 330),
  DemoMeshNode(0x5c0de01b, 'Orchard Gate', 'ORCH', 'RAK4631',
      router: false,
      at: LatLng(33.68450, -116.32500),
      heightM: 2,
      txDbm: 22,
      periodSec: 470,
      phaseSec: 60),
  DemoMeshNode(0x5c0de01c, 'Attic Node', 'ATTC', 'HELTEC_V3',
      router: false,
      at: LatLng(33.68300, -116.31600),
      heightM: 5,
      txDbm: 20,
      lossDb: 6,
      periodSec: 540,
      phaseSec: 240),
  DemoMeshNode(0x5c0de01d, 'Bike Tracker', 'BIKE', 'TRACKER_T1000_E',
      router: false,
      at: LatLng(33.65150, -116.30200),
      heightM: 1,
      txDbm: 21,
      lossDb: 8,
      periodSec: 670,
      phaseSec: 500),
  DemoMeshNode(0x5c0de01e, 'Cul-de-sac', 'CDS', 'T_ECHO',
      router: false,
      at: LatLng(33.66350, -116.30150),
      heightM: 2,
      txDbm: 20,
      lossDb: 3,
      periodSec: 440,
      phaseSec: 180),
  DemoMeshNode(0x5c0de01f, 'Mailbox', 'MAIL', 'RAK4631',
      router: false,
      at: LatLng(33.63000, -116.27200),
      heightM: 1.5,
      txDbm: 22,
      periodSec: 540,
      phaseSec: 20),
  DemoMeshNode(0x5c0de020, 'Trailer', 'TRLR', 'HELTEC_V3',
      router: false,
      at: LatLng(33.68450, -116.30800),
      heightM: 3,
      txDbm: 20,
      periodSec: 470,
      phaseSec: 280),
];

/// One packet our node heard on a drive.
class DemoNetRx {
  final int t; // seconds from the drive's start
  final DemoMeshNode from;
  final String type;
  final int hops;

  /// The relay byte (the last node that sent it: the sender itself when
  /// direct).
  final int relayByte;
  final double snr;
  final int rssi;
  final LatLng at;
  final int packetId;

  /// How the node heard us (a MeshCore repeater's discovery answer).
  final double? uplinkSnr;
  const DemoNetRx(this.t, this.from, this.type, this.hops, this.relayByte,
      this.snr, this.rssi, this.at, this.packetId,
      {this.uplinkSnr});
}

/// One automatic trace route of a drive.
class DemoNetTrace {
  final int t;
  final DemoMeshNode target;
  final LatLng at;
  final double? outSnr; // the target heard us
  final double? backSnr;
  const DemoNetTrace(this.t, this.target, this.at, this.outSnr, this.backSnr);
  bool get ok => outSnr != null;
}

/// A whole drive.
class DemoNetDrive {
  final int durationSec;
  final List<({int t, LatLng at, double accuracy})> track;
  final List<DemoNetRx> heard;
  final List<DemoNetTrace> traces;

  /// Bluetooth link down (seconds from the start), or null.
  final ({int from, int to})? linkGap;

  /// Where the car stood still (for tests).
  final List<({int from, int to})> stops;

  const DemoNetDrive(this.durationSec, this.track, this.heard, this.traces,
      this.linkGap, this.stops);
}

/// A drive along [rows] (one of the generated cove drives) with our node's
/// antenna [car] (gain, loss); [stops] = (route second, minutes) the car
/// stands still; [gap] = Bluetooth link down over these drive seconds.
DemoNetDrive buildNetworkDrive({
  required List<DemoRow> rows,
  required int seed,
  required double carGainDbi,
  required double carLossDb,
  List<({int atRouteSec, int sec})> stops = const [],
  ({int from, int to})? gap,
}) {
  const model = DemoLinkModel();
  final noise = model.noiseDbm;
  final floor = MarginScale.forPresetId('LONG_FAST').snrFloorDb;
  final rng = math.Random(seed);
  final ids = math.Random(seed * 17 + 3);
  final routeEnd = rows.last.t;
  final stopTotal = stops.fold<int>(0, (a, s) => a + s.sec);
  final duration = routeEnd + stopTotal;

  // Drive second → route second (the clock stands still while stopped).
  final stopSpans = <({int from, int to})>[];
  {
    var shift = 0;
    for (final s in stops) {
      stopSpans.add((from: s.atRouteSec + shift, to: s.atRouteSec + shift + s.sec));
      shift += s.sec;
    }
  }
  int routeSec(int t) {
    var r = t;
    for (final s in stopSpans) {
      if (t >= s.to) {
        r -= s.to - s.from;
      } else if (t > s.from) {
        r -= t - s.from;
      }
    }
    return r;
  }

  bool stopped(int t) => stopSpans.any((s) => t >= s.from && t < s.to);
  LatLng where(int t) {
    final p = demoPositionAt(rows, routeSec(t));
    if (!stopped(t)) return p;
    // Parked: a few metres of GPS wobble.
    final w = math.Random(t ~/ 15 + seed);
    return LatLng(p.latitude + (w.nextDouble() - 0.5) * 4e-5,
        p.longitude + (w.nextDouble() - 0.5) * 4e-5);
  }

  // GPS track: a fix every 10 m or 15 s.
  final track = <({int t, LatLng at, double accuracy})>[];
  LatLng? last;
  var lastT = -999;
  for (var t = 0; t <= duration; t++) {
    final p = where(t);
    if (last == null ||
        t - lastT >= 15 ||
        demoDistanceM(last, p) >= 10) {
      track.add((t: t, at: p, accuracy: 3.5 + rng.nextDouble() * 3));
      last = p;
      lastT = t;
    }
  }

  DemoEnd car(LatLng p) =>
      DemoEnd(p, 1.4, gainDbi: carGainDbi, lossDb: carLossDb, street: true);
  DemoEnd endOf(DemoMeshNode n) =>
      DemoEnd(n.at, n.heightM, gainDbi: n.gainDbi, lossDb: n.lossDb);
  final routers = [for (final n in demoMeshNodes) if (n.router) n];
  // Node → router links don't move: worked out once.
  final toRouter = <(int, int), double>{
    for (final n in demoMeshNodes)
      for (final r in routers)
        if (r != n)
          (n.num, r.num): model.rxDbm(endOf(n), endOf(r), n.txDbm) - noise,
  };
  const types = [PacketType.position, PacketType.telemetry, PacketType.nodeinfo];

  final heard = <DemoNetRx>[];
  for (final n in demoMeshNodes) {
    var k = 0;
    for (var te = n.phaseSec; te < duration; te += n.periodSec) {
      k++;
      if (gap != null && te >= gap.from && te < gap.to) continue;
      final p = where(te);
      final direct = model.rxDbm(endOf(n), car(p), n.txDbm) -
          noise +
          placeShadowDb(p, n.num & 0xffff, 5.0) +
          gauss(rng, 2.5);
      final type = types[k % types.length];
      final id = 0x20000000 + ids.nextInt(0x5fffffff);
      // A busy public channel: two in five packets collide with
      // someone else's and are lost wherever we are.
      if (rng.nextDouble() < 0.4) continue;
      if (direct >= floor) {
        heard.add(DemoNetRx(te, n, type, 0, n.num & 0xff,
            reportedSnr(direct + noise, noise), reportedRssi(direct + noise),
            p, id));
        continue;
      }
      // Through the router that hears the node best, if we hear it.
      DemoMeshNode? via;
      var viaSnr = -999.0;
      for (final r in routers) {
        if (r == n) continue;
        final up = toRouter[(n.num, r.num)]!;
        if (up < floor + 6) continue;
        final down = model.rxDbm(endOf(r), car(p), r.txDbm) -
            noise +
            placeShadowDb(p, r.num & 0xffff, 5.0) +
            gauss(rng, 2.5);
        if (down >= floor && down > viaSnr) {
          via = r;
          viaSnr = down;
        }
      }
      if (via != null) {
        heard.add(DemoNetRx(te, n, type, 1, via.num & 0xff,
            reportedSnr(viaSnr + noise, noise), reportedRssi(viaSnr + noise),
            p, id));
      }
    }
  }
  heard.sort((a, b) => a.t.compareTo(b.t));

  // Automatic trace routes: about every 8 minutes, to the strongest router
  // heard directly in the last 5 minutes.
  final traces = <DemoNetTrace>[];
  for (var t = 300; t < duration; t += 480) {
    if (gap != null && t >= gap.from && t < gap.to) continue;
    DemoNetRx? best;
    for (final h in heard) {
      if (h.t > t || h.t < t - 300 || h.hops != 0 || !h.from.router) continue;
      if (best == null || h.snr > best.snr) best = h;
    }
    if (best == null) continue;
    final p = where(t);
    final link = model.rxDbm(endOf(best.from), car(p), best.from.txDbm) -
        noise +
        placeShadowDb(p, best.from.num & 0xffff, 5.0);
    final back = link + gauss(rng, 2.5);
    // Our node transmits at 22 dBm into the router.
    final outLink = link - best.from.txDbm + 22 + gauss(rng, 2.5);
    // A trace route also needs its packets not to collide with the mesh's
    // other traffic: about one in five is lost that way.
    final ok = back >= floor && outLink >= floor && rng.nextDouble() > 0.2;
    traces.add(DemoNetTrace(
      t,
      best.from,
      p,
      ok ? reportedSnr(outLink + noise, noise) : null,
      ok ? reportedSnr(back + noise, noise) : null,
    ));
  }

  return DemoNetDrive(duration, track, heard, traces, gap, stopSpans);
}

// ── The same drive's second node: a MeshCore mesh ──
//
// `-demoScreen network-both` only. A second node in the car listens to a
// made-up MeshCore mesh on the second drive: three repeaters and three
// companions on the USA community setting (SF7, 62.5 kHz). What a real
// drive gives: repeaters' own zero-hop adverts, their answers to our
// discovery requests when it has gone quiet (direct, with how they heard
// us), and companions' flood adverts, direct near them and through a
// repeater elsewhere.

/// `sessions.lora_preset` of the demo's MeshCore session (the ladder id).
const demoMeshCorePresetId = 'MC_SF7_BW62.5_CR5';

/// The demo's MeshCore mesh. Node number = the first four key bytes, so a
/// relayed packet names its repeater by the number's first byte; they all
/// differ, first and last.
const demoMeshCoreNodes = <DemoMeshNode>[
  DemoMeshNode(0xa41c77e1, 'Hilltop Repeater', 'HILL', 'HELTEC_V3',
      router: true,
      at: LatLng(33.65000, -116.31250),
      heightM: 6,
      txDbm: 22,
      gainDbi: 3,
      lossDb: 1,
      periodSec: 260,
      phaseSec: 35),
  DemoMeshNode(0x6b90d2f2, 'Canal Repeater', 'CANL', 'RAK4631',
      router: true,
      at: LatLng(33.67600, -116.29600),
      heightM: 10,
      txDbm: 22,
      gainDbi: 3,
      lossDb: 1.5,
      periodSec: 300,
      phaseSec: 140),
  DemoMeshNode(0x1e53a8c3, 'Trailhead Repeater', 'TRLH', 'HELTEC_V3',
      router: true,
      at: LatLng(33.66200, -116.32100),
      heightM: 4,
      txDbm: 22,
      gainDbi: 3,
      lossDb: 1,
      periodSec: 280,
      phaseSec: 200),
  DemoMeshNode(0xd8024b14, 'Kitchen Deck', 'KTCH', 'T_DECK',
      router: false,
      at: LatLng(33.66900, -116.30800),
      heightM: 2,
      txDbm: 20,
      periodSec: 520,
      phaseSec: 90),
  DemoMeshNode(0x47f6e925, 'Truck Companion', 'TRCK', 'T1000_E',
      router: false,
      at: LatLng(33.65700, -116.30000),
      heightM: 1.5,
      txDbm: 20,
      lossDb: 2,
      periodSec: 610,
      phaseSec: 260),
  DemoMeshNode(0x935d1c36, 'Workshop Companion', 'WKSP', 'HELTEC_V3',
      router: false,
      at: LatLng(33.68000, -116.31200),
      heightM: 2,
      txDbm: 20,
      lossDb: 3,
      periodSec: 560,
      phaseSec: 400),
];

/// What the second node (MeshCore) heard on [main]: same clock, track,
/// stops and link gap; only [DemoNetDrive.heard] differs (no trace
/// routes). [carGainDbi] / [carLossDb]: the second node's own antenna.
DemoNetDrive buildMeshCoreDrive({
  required DemoNetDrive main,
  required int seed,
  required double carGainDbi,
  required double carLossDb,
}) {
  const model = DemoLinkModel(freqMHz: 910.525, bwKHz: 62.5);
  final noise = model.noiseDbm;
  final floor = MarginScale.forPresetId(demoMeshCorePresetId).snrFloorDb;
  final rng = math.Random(seed);
  final ids = math.Random(seed * 19 + 5);
  final gap = main.linkGap;
  bool inGap(int t) => gap != null && t >= gap.from && t < gap.to;

  // Where the car is at second t, from the drive's own track.
  final track = main.track;
  var cursor = 0;
  LatLng where(int t) {
    if (t < track[cursor].t) cursor = 0;
    while (cursor + 1 < track.length && track[cursor + 1].t <= t) {
      cursor++;
    }
    final a = track[cursor];
    if (cursor + 1 >= track.length) return a.at;
    final b = track[cursor + 1];
    final f = b.t == a.t ? 0.0 : (t - a.t) / (b.t - a.t);
    return LatLng(a.at.latitude + (b.at.latitude - a.at.latitude) * f,
        a.at.longitude + (b.at.longitude - a.at.longitude) * f);
  }

  DemoEnd car(LatLng p) =>
      DemoEnd(p, 1.4, gainDbi: carGainDbi, lossDb: carLossDb, street: true);
  DemoEnd endOf(DemoMeshNode n) =>
      DemoEnd(n.at, n.heightM, gainDbi: n.gainDbi, lossDb: n.lossDb);
  double link(DemoMeshNode n, LatLng p) =>
      model.rxDbm(endOf(n), car(p), n.txDbm) -
      noise +
      placeShadowDb(p, n.num & 0xffff, 5.0) +
      gauss(rng, 2.5);
  final repeaters = [for (final n in demoMeshCoreNodes) if (n.router) n];
  final toRepeater = <(int, int), double>{
    for (final n in demoMeshCoreNodes)
      for (final r in repeaters)
        if (r != n)
          (n.num, r.num): model.rxDbm(endOf(n), endOf(r), n.txDbm) - noise,
  };

  final heard = <DemoNetRx>[];
  // Adverts: a repeater's are zero-hop (heard directly or not at all); a
  // companion's flood, so a repeater may pass one on.
  for (final n in demoMeshCoreNodes) {
    for (var te = n.phaseSec; te < main.durationSec; te += n.periodSec) {
      if (inGap(te)) continue;
      final p = where(te);
      final direct = link(n, p);
      final id = 0x20000000 + ids.nextInt(0x5fffffff);
      if (rng.nextDouble() < 0.15) continue; // a collision
      if (direct >= floor) {
        heard.add(DemoNetRx(te, n, PacketType.advert, 0, n.num >> 24,
            reportedSnr(direct + noise, noise), reportedRssi(direct + noise),
            p, id));
        continue;
      }
      if (n.router) continue;
      DemoMeshNode? via;
      var viaSnr = -999.0;
      for (final r in repeaters) {
        if (toRepeater[(n.num, r.num)]! < floor + 6) continue;
        final down = link(r, p);
        if (down >= floor && down > viaSnr) {
          via = r;
          viaSnr = down;
        }
      }
      if (via != null) {
        heard.add(DemoNetRx(te, n, PacketType.advert, 1, via.num >> 24,
            reportedSnr(viaSnr + noise, noise), reportedRssi(viaSnr + noise),
            p, id));
      }
    }
  }
  heard.sort((a, b) => a.t.compareTo(b.t));

  // Discovery (RepeaterDiscoveryPlanner's limits): after 2 minutes with
  // nothing heard directly, not within 60 s or 250 m of the last ask. The
  // repeaters in range answer at once, each with how it heard us.
  final answers = <DemoNetRx>[];
  var lastAsk = -9999;
  LatLng? lastAskAt;
  var h = 0;
  var lastDirect = 0;
  for (var t = 30; t < main.durationSec; t += 5) {
    while (h < heard.length && heard[h].t <= t) {
      if (heard[h].hops == 0) lastDirect = heard[h].t;
      h++;
    }
    if (inGap(t) || t - lastDirect < 120 || t - lastAsk < 60) continue;
    final p = where(t);
    if (lastAskAt != null && demoDistanceM(lastAskAt, p) < 250) continue;
    lastAsk = t;
    lastAskAt = p;
    for (final r in repeaters) {
      final down = link(r, p);
      // We transmit at 22 dBm too; the car's antenna works both ways.
      final up = down - r.txDbm + 22 + gauss(rng, 2.5);
      if (down < floor || up < floor) continue;
      answers.add(DemoNetRx(t + 1, r, PacketType.discover, 0, r.num >> 24,
          reportedSnr(down + noise, noise), reportedRssi(down + noise), p,
          0x20000000 + ids.nextInt(0x5fffffff),
          uplinkSnr: reportedSnr(up + noise, noise)));
      lastDirect = t + 1;
    }
  }
  heard
    ..addAll(answers)
    ..sort((a, b) => a.t.compareTo(b.t));

  return DemoNetDrive(
      main.durationSec, main.track, heard, const [], gap, main.stops);
}
