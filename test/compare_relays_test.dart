// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Test mesh T2 in Compare: answered of the pings on air, the share only
// through a relay, each leg's median margin, out vs back for any protocol,
// and a note when the sides had different relays.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/link_asymmetry.dart';
import 'package:mesh_analyzer/services/range_stats.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';

const _base = LatLng(33.68, -116.24);
final _t0 = DateTime(2026, 11, 20, 12);
var _id = 1;

LatLng _east(double m) => LatLng(_base.latitude,
    _base.longitude + m / (111320 * math.cos(33.68 * math.pi / 180)));

PacketEvent _event(int session, String dir,
        {double? snr,
        double? up,
        int hops = 0,
        int? relay,
        int? upHops,
        double m = 400}) =>
    PacketEvent(
      id: _id++,
      sessionId: session,
      timestamp: _t0.add(Duration(seconds: _id)),
      direction: dir,
      sourceNodeId: 1,
      rxSnr: snr,
      uplinkSnr: up,
      uplinkHopCount: upHops,
      hopCount: hops,
      relayNode: relay,
      rxLat: _east(m).latitude,
      rxLon: _east(m).longitude,
      packetType: dir == PacketDirection.ack ? PacketType.ack : PacketType.ping,
      channelIndex: 0,
      viaMqtt: false,
      sourceKind: dir == PacketDirection.ack ? SourceKind.ack : 'passive',
    );

Session _session(int id) => Session(
      mode: 'base',
      recordedWithPro: false,
      id: id,
      coverageMapId: 1,
      name: '',
      startedAt: _t0,
      isActive: false,
      baseNodeId: 1,
      hwAntenna: '',
      hwNodeModel: '',
      hwNotes: '',
      loraPreset: 'LONG_FAST',
      protocol: 'meshtastic',
      pingIntervalSec: 30,
      packetAirtimeMs: 0,
      rangeTestActive: false,
      packetCount: 0,
      beaconKind: '',
      beaconIntervalSec: 0,
    );

/// One ping of [session]: its tx row, its reply (null = none) and status.
void _ping(List<PacketEvent> events, List<PingCorrelation> corrs, int session,
    String status,
    {PacketEvent Function()? reply}) {
  final tx = _event(session, PacketDirection.tx);
  final ack = reply?.call();
  events.add(tx);
  if (ack != null) events.add(ack);
  corrs.add(PingCorrelation(
      id: corrs.length + 1,
      txEventId: tx.id,
      ackEventId: ack?.id,
      roundTripMs: 2000,
      ackStatus: status));
}

void main() {
  const solar =
      SessionRelay(id: 1, sessionId: 1, nodeNum: 0xA1B2C329, name: 'Solar');
  final scale = MarginScale.forPresetId('LONG_FAST');

  ({List<PacketEvent> events, List<PingCorrelation> corrs}) walkWithRelay() {
    final events = <PacketEvent>[];
    final corrs = <PingCorrelation>[];
    // Session 1 (with Solar): 2 direct, 1 through Solar, 1 lost, 1 NAK.
    for (final snr in [-2.0, 4.0]) {
      _ping(events, corrs, 1, AckStatus.received,
          reply: () => _event(1, PacketDirection.ack, snr: snr));
    }
    _ping(events, corrs, 1, AckStatus.received,
        reply: () => _event(1, PacketDirection.ack, hops: 1, relay: 0x29));
    _ping(events, corrs, 1, AckStatus.timeout);
    _ping(events, corrs, 1, AckStatus.errorWithReason('NO_CHANNEL'));
    // Session 2 (no relay): 1 direct, 1 lost.
    _ping(events, corrs, 2, AckStatus.received,
        reply: () => _event(2, PacketDirection.ack, snr: 0));
    _ping(events, corrs, 2, AckStatus.timeout);
    return (events: events, corrs: corrs);
  }

  test('answered, through a relay, back-leg margin', () {
    final w = walkWithRelay();
    final s = computeSideStats(
      name: 'With Solar',
      sessions: [_session(1)],
      events: w.events,
      correlations: w.corrs,
      base: _base,
      baseNodeDbId: 1,
      sessionRelays: const [solar],
    );
    expect(s.pingsOnAir, 4, reason: 'the NAK never went on air');
    expect(s.pingsAnswered, 3);
    expect(s.pingsViaRelay, 1);
    expect(s.answeredRate, 0.75);
    expect(s.viaRelayRate, 0.25);
    expect(s.medianBackMarginDb, scale.marginDb(snr: 1),
        reason: 'median of the two direct replies; the relayed one has none');
    expect(s.medianOutMarginDb, isNull, reason: 'no out leg measured');
    expect(s.relays, {0xA1B2C329: 'Solar'});
    expect(s.pings.where((p) => p.viaRelay), hasLength(1));
  });

  test('a note when the two sides had different relays', () {
    final w = walkWithRelay();
    final c = compareRange(
      sessionsA: [_session(1)],
      sessionsB: [_session(2)],
      events: w.events,
      correlations: w.corrs,
      nameA: 'With Solar',
      nameB: 'Without',
      userBase: _base,
      baseNodeDbId: 1,
      sessionRelays: const [solar],
    )!;
    expect(
        c.dataNotes,
        contains('The two sides had different relays (With Solar: Solar; '
            "Without: no relay). A relay can carry pings the base doesn't "
            'hear directly, so part of the difference is the relays.'));
    expect(c.b.relays, isEmpty);
    expect(c.b.pingsViaRelay, 0);
  });

  test('the same relays: no note', () {
    final w = walkWithRelay();
    const solar2 =
        SessionRelay(id: 2, sessionId: 2, nodeNum: 0xA1B2C329, name: 'Solar');
    final c = compareRange(
      sessionsA: [_session(1)],
      sessionsB: [_session(2)],
      events: w.events,
      correlations: w.corrs,
      nameA: 'A',
      nameB: 'B',
      userBase: _base,
      baseNodeDbId: 1,
      sessionRelays: const [solar, solar2],
    )!;
    expect(c.dataNotes.where((n) => n.contains('different relays')), isEmpty);
  });

  group('out vs back is protocol-neutral', () {
    test('a Meshtastic session with out-leg readings (base logger)', () {
      final events = <PacketEvent>[];
      final corrs = <PingCorrelation>[];
      for (var i = 0; i < 5; i++) {
        _ping(events, corrs, 1, AckStatus.received,
            reply: () =>
                _event(1, PacketDirection.ack, snr: -1, up: -6, upHops: 0));
      }
      final s = computeSideStats(
        name: 'X',
        sessions: [_session(1)],
        events: events,
        correlations: corrs,
        base: _base,
        baseNodeDbId: 1,
      );
      expect(s.linkAsymmetry!.medianDeltaDb, -5);
      expect(linkAsymmetryFromEvents(events)!.count, 5);
      expect(s.medianOutMarginDb, scale.marginDb(snr: -6));
      expect(s.medianBackMarginDb, scale.marginDb(snr: -1));
    });

    test('a leg through a relay is left out', () {
      final events = <PacketEvent>[];
      final corrs = <PingCorrelation>[];
      for (var i = 0; i < 5; i++) {
        _ping(events, corrs, 1, AckStatus.received,
            reply: () =>
                _event(1, PacketDirection.ack, snr: -1, up: 8, upHops: 1));
      }
      final s = computeSideStats(
        name: 'X',
        sessions: [_session(1)],
        events: events,
        correlations: corrs,
        base: _base,
        baseNodeDbId: 1,
      );
      expect(s.linkAsymmetry, isNull);
      expect(linkAsymmetryFromEvents(events), isNull);
      expect(s.medianOutMarginDb, isNull);
      expect(s.pingsViaRelay, 5);
    });
  });

  test('a note when the same relay stood in a different place', () {
    final w = walkWithRelay();
    List<String> notes(LatLng? a, LatLng? b) => compareRange(
          sessionsA: [_session(1)],
          sessionsB: [_session(2)],
          events: w.events,
          correlations: w.corrs,
          nameA: 'Roof',
          nameB: 'Fence',
          userBase: _base,
          baseNodeDbId: 1,
          sessionRelays: [
            SessionRelay(
                id: 1,
                sessionId: 1,
                nodeNum: 0xA1B2C329,
                name: 'Solar',
                lat: a?.latitude,
                lon: a?.longitude),
            SessionRelay(
                id: 2,
                sessionId: 2,
                nodeNum: 0xA1B2C329,
                name: 'Solar',
                lat: b?.latitude,
                lon: b?.longitude),
          ],
        )!
            .dataNotes;
    expect(
        notes(_east(100), _east(400)),
        contains('Solar stood in a different place on each side, so part of '
            'the difference is where the relay was.'));
    // GPS scatter is not a move, and an unplaced relay says nothing.
    expect(notes(_east(100), _east(120)).where((n) => n.contains('stood')),
        isEmpty);
    expect(notes(_east(100), null).where((n) => n.contains('stood')), isEmpty);
  });
}
