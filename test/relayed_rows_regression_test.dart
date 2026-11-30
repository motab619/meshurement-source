// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Base Mode must look exactly as before now that every packet is stored,
// relayed ones included (schema v12, test mesh T1): the direct-only filter
// moved from ingest into the reads. The same session recorded twice, once
// with extra relayed rows (strong signals far out, a relayed Range Test
// packet filling a sequence gap, a stranger two hops away), must give the
// same map, counts, stats, beacon figures, estimate, Field Report and
// exports; only the full CSV lists the relayed rows.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/services/estimate_samples.dart';
import 'package:mesh_analyzer/services/export/csv_v2.dart';
import 'package:mesh_analyzer/services/export/export_data.dart';
import 'package:mesh_analyzer/services/export/geojson.dart';
import 'package:mesh_analyzer/services/export/kml.dart';
import 'package:mesh_analyzer/services/export/meshtastic_csv.dart';
import 'package:mesh_analyzer/services/field_report/field_report_loader.dart';
import 'package:mesh_analyzer/services/range_stats.dart';
import 'package:mesh_analyzer/services/track_distance.dart';
import 'package:mesh_analyzer/utils/constants.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';

const baseLat = 33.68, baseLon = -116.24;

class Seeded {
  final AppDatabase db;
  final int mapId, sessionId, baseRow;
  final int relayedRows;
  Seeded(this.db, this.mapId, this.sessionId, this.baseRow, this.relayedRows);
}

/// One walk out from the base: Range Test beacons (seq 1..8, seq 5
/// missed), pings (received direct, received via a relay, implicit,
/// timeout), a telemetry miss. With [relayed], the extra rows a relay mesh
/// adds are inserted last (so every other row keeps its id).
Future<Seeded> seed({required bool relayed}) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final self = await db.upsertNode(nodeId: 1, longName: 'Mobile');
  final base = await db.upsertNode(nodeId: 2, longName: 'Base');
  final stranger = await db.upsertNode(nodeId: 5, longName: 'Stranger');
  final mapId = await db.createCoverageMap(
      name: 'Park', baseNodeId: base, baseLat: baseLat, baseLon: baseLon);
  final sid = await db.createSession(
      coverageMapId: mapId,
      baseNodeId: base,
      loraPreset: 'LONG_FAST',
      beaconKind: 'rangeTest',
      beaconIntervalSec: 30,
      pingIntervalSec: 30);
  final t0 = DateTime(2026, 11, 20, 9);
  DateTime at(int s) => t0.add(Duration(seconds: s));
  double lat(int step) => baseLat + step * 0.001;

  Future<int> ev(
    int s,
    String dir,
    int node,
    String type, {
    int step = 0,
    double? snr,
    int? rssi,
    int hops = 0,
    int? seq,
    String kind = SourceKind.passive,
    int? relay,
  }) =>
      db.insertPacketEvent(PacketEventsCompanion.insert(
        sessionId: sid,
        timestamp: at(s),
        direction: dir,
        sourceNodeId: node,
        packetType: type,
        rxSnr: Value(snr),
        rxRssi: Value(rssi),
        hopCount: Value(hops),
        rxLat: Value(lat(step)),
        rxLon: const Value(baseLon),
        seq: Value(seq),
        sourceKind: Value(kind),
        relayNode: Value(relay),
      ));

  // Beacons, direct (seq 5 never heard).
  for (var i = 1; i <= 8; i++) {
    if (i == 5) continue;
    await ev(i * 30, PacketDirection.rx, base, PacketType.rangeTest,
        step: i,
        snr: 8.0 - i * 2,
        rssi: -80 - i * 4,
        seq: i,
        kind: SourceKind.rangeTest);
  }
  await ev(250, PacketDirection.rx, base, PacketType.telemetry,
      step: 8, kind: SourceKind.telemetryMiss);

  Future<void> ping(int s, int step, String status,
      {double? snr, int? rssi, int hops = 0, int? relay}) async {
    final tx =
        await ev(s, PacketDirection.tx, self, PacketType.ping, step: step);
    int? ack;
    if (status != AckStatus.timeout) {
      ack = await ev(s + 2, PacketDirection.ack, base, PacketType.ack,
          step: step,
          snr: snr,
          rssi: rssi,
          hops: hops,
          kind: SourceKind.ack,
          relay: relay);
    }
    await db.insertPingCorrelation(PingCorrelationsCompanion.insert(
        txEventId: tx,
        ackEventId: Value(ack),
        roundTripMs: Value(ack == null ? null : 2000),
        ackStatus: Value(status)));
  }

  await ping(40, 1, AckStatus.received, snr: 6, rssi: -85);
  await ping(100, 3, AckStatus.received, hops: 1, relay: 0x30); // via relay
  await ping(160, 5, AckStatus.implicit, hops: 1, relay: 0x30);
  await ping(220, 7, AckStatus.timeout);

  var extra = 0;
  if (relayed) {
    // Strong copies far out, from the base and a stranger: the relay's
    // signal, which would push "farthest heard" and the margins out.
    for (final (s, step) in [(35, 12), (95, 14), (155, 16)]) {
      await ev(s, PacketDirection.rx, base, PacketType.position,
          step: step, snr: 9, rssi: -70, hops: 1, relay: 0x30);
      extra++;
    }
    // A relayed copy of the missing beacon: would close the seq gap.
    await ev(150, PacketDirection.rx, base, PacketType.rangeTest,
        step: 5,
        snr: 7,
        rssi: -75,
        hops: 1,
        seq: 5,
        kind: SourceKind.rangeTest,
        relay: 0x30);
    extra++;
    await ev(170, PacketDirection.rx, stranger, PacketType.nodeinfo,
        step: 6, snr: 3, rssi: -100, hops: 2, relay: 0x44);
    extra++;
  }
  await db.endSession(sid);
  return Seeded(db, mapId, sid, base, extra);
}

void main() {
  late Seeded plain, relayed;
  setUp(() async {
    plain = await seed(relayed: false);
    relayed = await seed(relayed: true);
  });
  tearDown(() async {
    await plain.db.close();
    await relayed.db.close();
  });

  /// Runs [f] on both and expects the same answer.
  Future<void> same<T>(String what, Future<T> Function(Seeded s) f) async {
    final a = await f(plain), b = await f(relayed);
    expect(b, a, reason: what);
  }

  test('the relayed rows are stored', () async {
    final all = await relayed.db
        .getEventsForSession(relayed.sessionId, includeRelayed: true);
    final base = await plain.db
        .getEventsForSession(plain.sessionId, includeRelayed: true);
    expect(relayed.relayedRows, 5);
    expect(all.length, base.length + relayed.relayedRows);
  });

  test('reads, counts and beacon figures are unchanged', () async {
    List<int> ids(List<PacketEvent> es) => [for (final e in es) e.id];
    await same('session events',
        (s) async => ids(await s.db.getEventsForSession(s.sessionId)));
    await same(
        'session events with misses',
        (s) async => ids(
            await s.db.getEventsForSession(s.sessionId, includeMisses: true)));
    await same('map events',
        (s) async => ids(await s.db.watchEventsForMap(s.mapId).first));
    await same(
        'map viewport',
        (s) async => ids(await s.db.getEventsInBounds(
            coverageMapId: s.mapId,
            southLat: 33,
            northLat: 34,
            westLon: -117,
            eastLon: -116)));
    await same('live packet count',
        (s) async => s.db.watchPacketCount(s.sessionId).first);
    await same('stored packet count',
        (s) async => (await s.db.getSessionById(s.sessionId))!.packetCount);
    await same('map counts',
        (s) async => (await s.db.coverageMapCounts(s.mapId)).packets);
    await same('beacon stats', (s) async {
      final b = await s.db.watchBeaconStats(s.sessionId).first;
      return (b.heard, b.missed);
    });
    await same(
        'pings',
        (s) async => [
              for (final p in await s.db.watchPingsForMap(s.mapId).first)
                (p.tx.id, p.correlation.ackStatus)
            ]);
  });

  test('range stats are unchanged', () async {
    await same('side stats', (s) async {
      final sessions = await s.db.getSessionsForMap(s.mapId);
      final events = await s.db.watchEventsForMap(s.mapId).first;
      final pings = await s.db.watchPingsForMap(s.mapId).first;
      final st = computeSideStats(
        name: 'A',
        sessions: sessions,
        events: events,
        correlations: [for (final p in pings) p.correlation],
        base: const LatLng(baseLat, baseLon),
        baseNodeDbId: s.baseRow,
      );
      return [
        st.pingsSent,
        st.pingsAcked,
        st.pingsImplicit,
        st.farthestAckM,
        st.firstMissM,
        st.farthestWalkedM,
        st.heardBaseOutToM,
        st.medianSnr,
        st.medianRssi,
        st.otherNodesHeard,
        st.acksFromOtherNodes,
        [for (final b in st.bands) (b.toString())],
      ];
    });
  });

  test('the estimated coverage samples are unchanged', () async {
    await same('estimate', (s) async {
      final events = await s.db.watchEventsForMap(s.mapId).first;
      final pings = await s.db.watchPingsForMap(s.mapId).first;
      final e = EstimateSamples.from(
        rx: [
          for (final x in events)
            if (x.direction != PacketDirection.tx) x
        ],
        pings: pings,
        rssi: false,
        scaleOf: (_) => MarginScale.fallback,
      );
      return [e.lats, e.lons, e.values, e.ids, e.silent];
    });
  });

  test('the Field Report is unchanged', () async {
    await same('field report', (s) async {
      final r = (await FieldReportLoader(s.db).session(s.sessionId))!;
      return [
        r.routeM,
        r.farthestM,
        r.medianMarginDb,
        r.samples.length,
        [for (final x in r.samples) x.toString()],
        [for (final b in r.buckets) b.toString()],
        r.marginOverTime,
        r.track.length,
      ];
    });
  });

  test('exports other than the full CSV are unchanged', () async {
    Future<SessionExport> load(Seeded s) async =>
        (await ExportLoader(s.db).session(s.sessionId))!;
    await same('heard events',
        (s) async => [for (final e in (await load(s)).heardEvents) e.event.id]);
    await same('track distance', (s) async => sessionDistanceM(await load(s)));
    await same(
        'Meshtastic CSV', (s) async => buildMeshtasticCsv([await load(s)]));
    // GeoJSON and KML carry every CSV column as properties; the rows they
    // list must be the same ones.
    await same(
        'GeoJSON features',
        (s) async => RegExp('"Feature"')
            .allMatches(buildGeoJson([await load(s)]))
            .length);
    await same(
        'KML placemarks',
        (s) async =>
            RegExp('<Placemark>').allMatches(buildKml([await load(s)])).length);

    // The full CSV lists them.
    final a = buildCsvV2([await load(plain)]).trim().split('\n').length;
    final b = buildCsvV2([await load(relayed)]).trim().split('\n').length;
    expect(b, a + relayed.relayedRows);
  });

  test('track distance ignores relayed rows even when they are loaded',
      () async {
    final all = await relayed.db
        .getEventsForSession(relayed.sessionId, includeRelayed: true);
    final direct = await plain.db.getEventsForSession(plain.sessionId);
    expect(trackDistanceM(all), trackDistanceM(direct));
  });

  test('trimming counts only direct received rows', () async {
    final from = DateTime(2026, 11, 20, 9, 2);
    final a = await plain.db.trimSessionAfter(plain.sessionId, from);
    final b = await relayed.db.trimSessionAfter(relayed.sessionId, from);
    expect(b.received, a.received);
  });
}
