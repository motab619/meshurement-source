// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/database/network_queries.dart';
import '../../data/radio/mesh_radio.dart';
import '../../models/processed_signal_event.dart';
import '../../providers.dart';
import '../../utils/constants.dart';
import '../../utils/link_margin.dart';
import '../active_probe_service.dart' show PingSample;
import '../network/network_paintable.dart';
import '../network/network_types.dart';
import '../radio_roles.dart';
import 'live_mode.dart';
import 'live_queries.dart';
import 'nodes_heard.dart';
import 'second_node_status.dart';

// The newest reading for every live readout (live view Step 0).
//
// SOURCES
// - While a session records: the database rows of the recording, both
//   sessions of a two-node Survey (main node and second node), read with
//   `LiveQueries.watchLiveReadingRows`. Everything the live view shows is
//   stored first, so this is one source for: packets heard by the main
//   node (what `liveSignalProvider` carries), ping and link-check replies
//   (what `pingSampleProvider` carries; the old Live LCD ignored them,
//   audit bug 3), relayed packets in a Survey (never on
//   `liveSignalProvider`), and the second node's packets (its processor is
//   private to `SecondNode`). It also seeds a resumed session.
// - While idle (no recording): `liveSignalProvider` (packets heard
//   directly by the main node) and `pingSampleProvider` replies. Nothing
//   is read from the second node while idle (it only records in a
//   Survey).
//
// "NEWEST" = the latest time the phone stored or received the reading
// (`packet_events.timestamp`, or the time the stream event arrived), ties
// broken by the higher row id; never the radio's own clock. The list is
// newest first.
//
// MARGIN: computed once here, with the recording session's preset
// (`MarginScale.forPresetId(session.loraPreset)`; each node's own session
// in a two-node Survey), falling back to the radio's current preset when
// there is no session or the session has no preset. Never recompute it in
// a widget.
//
// RELAYED PACKETS (Survey): the signal of a relayed packet is the last
// link's (relay → us), never the originator's. The reading names the
// originator ([LiveReading.nodeLabel]) and says it came via a relay
// ([LiveReading.viaRelay], [LiveReading.hops]); the relay is named
// ([LiveReading.relayLabel]) when its last byte matches exactly one node
// heard directly in that session (the paint rule D2,
// `NetworkPaintable.relayFor`), else only its byte is known
// ([LiveReading.relayByte]). A Link test reads direct rows only, as every
// Base Mode view does; a relayed ping reply keeps the relay's signal
// (`relay_rx_snr`) and is marked via relay too.
//
// NOT READINGS: implicit ping replies (a relay's receipt: the ping counts
// as lost), timeouts, NAKs, MQTT, transmissions, rows with neither SNR nor
// RSSI, and `SourceKind.notSamples` rows (misses, log-only, trace routes,
// late replies).

/// What a reading was.
enum LiveReadingKind {
  /// A packet a node sent on its own (beacon, telemetry, a stranger's).
  packetHeard,

  /// A reply to one of our Meshtastic pings (the base's ACK or pong).
  pingReply,

  /// A reply to one of our MeshCore link checks (a trace).
  linkCheckReply,
}

/// What a node said about itself in the packet ([LiveReading.telemetry]).
class LiveTelemetry {
  final double? temperatureC, humidityPct, pressureHpa, voltage;
  final int? batteryPct;

  const LiveTelemetry({
    this.temperatureC,
    this.humidityPct,
    this.pressureHpa,
    this.voltage,
    this.batteryPct,
  });

  bool get isEmpty =>
      temperatureC == null &&
      humidityPct == null &&
      pressureHpa == null &&
      voltage == null &&
      batteryPct == null;

  /// "35 °C · 20 % RH · 1013 hPa · battery 80 %" (only what is known).
  String get snippet => [
        if (temperatureC != null) '${temperatureC!.toStringAsFixed(0)} °C',
        if (humidityPct != null) '${humidityPct!.toStringAsFixed(0)} % RH',
        if (pressureHpa != null) '${pressureHpa!.toStringAsFixed(0)} hPa',
        if (batteryPct != null) 'battery $batteryPct %',
        if (batteryPct == null && voltage != null)
          '${voltage!.toStringAsFixed(2)} V',
      ].join(' · ');

  @override
  bool operator ==(Object other) =>
      other is LiveTelemetry &&
      other.temperatureC == temperatureC &&
      other.humidityPct == humidityPct &&
      other.pressureHpa == pressureHpa &&
      other.voltage == voltage &&
      other.batteryPct == batteryPct;

  @override
  int get hashCode =>
      Object.hash(temperatureC, humidityPct, pressureHpa, voltage, batteryPct);
}

/// One reading: a signal heard at the phone, with who it came from, how,
/// and its link margin (see the notes at the top of this file).
class LiveReading {
  /// When it was heard (stored); see "NEWEST" above.
  final DateTime time;

  /// The mesh it was heard on.
  final RadioProtocol protocol;

  /// Which of the phone's nodes heard it.
  final LiveNodeSlot heardBy;

  /// Mesh node number of the originator (the base for a ping reply).
  final int nodeNum;

  /// [nodeIdentityLabel] of the originator: name, else `!a385` / `a3f2…`.
  final String nodeLabel;

  /// From the recording's base node (a Link test); false in a Survey.
  final bool fromBase;

  /// Relays it passed: 0 = heard directly; null when unknown.
  final int? hops;

  /// Last byte of the relay we heard it from (relayed only, when known).
  final int? relayByte;

  /// The relay, when its byte matches exactly one node heard directly.
  final int? relayNodeNum;
  final String? relayLabel;

  /// The signal measured at the phone (the last link's for a relayed
  /// packet).
  final double? snr;
  final int? rssi;

  /// Link margin in dB ([linkMarginDb] on the session's preset), null when
  /// neither SNR nor RSSI was reported.
  final double? marginDb;

  final LiveReadingKind kind;

  /// The out leg (you → base) of a two-way reply (MeshCore trace, a base
  /// logger's pong), on the same scale; null otherwise.
  final double? uplinkSnr;
  final int? uplinkRssi;
  final double? uplinkMarginDb;

  /// Telemetry the same packet carried, when it did.
  final LiveTelemetry? telemetry;

  /// The phone's position when it was heard.
  final double? latitude, longitude;

  /// First packet from this node in this recording (the logbook's "1st" /
  /// "again"); null while idle or for a ping reply.
  final bool? firstThisSession;

  /// `packet_events.id` and session when read from the database; null for
  /// an idle stream reading.
  final int? rowId;
  final int? sessionId;

  /// Raw packet type ("telemetry", "position", "text"…), when known.
  final String? packetType;

  const LiveReading({
    required this.time,
    required this.protocol,
    this.heardBy = LiveNodeSlot.main,
    required this.nodeNum,
    required this.nodeLabel,
    this.fromBase = false,
    this.hops = 0,
    this.relayByte,
    this.relayNodeNum,
    this.relayLabel,
    this.snr,
    this.rssi,
    this.marginDb,
    this.kind = LiveReadingKind.packetHeard,
    this.uplinkSnr,
    this.uplinkRssi,
    this.uplinkMarginDb,
    this.telemetry,
    this.latitude,
    this.longitude,
    this.firstThisSession,
    this.rowId,
    this.sessionId,
    this.packetType,
  });

  /// [MarginBand] of [marginDb]; null without a margin.
  MarginBand? get band => marginDb == null ? null : MarginBand.of(marginDb!);

  /// Heard with 0 hops.
  bool get direct => hops == 0;

  /// Came through at least one relay.
  bool get viaRelay => (hops ?? 0) > 0;

  /// A reply to our own probe (ping or link check).
  bool get isReply => kind != LiveReadingKind.packetHeard;

  /// How old it is at [now] (never negative).
  Duration age(DateTime now) {
    final d = now.difference(time);
    return d.isNegative ? Duration.zero : d;
  }

  /// Identity of the reading across sources: the row, else time + node.
  String get key => rowId != null
      ? 'row:$rowId'
      : '${time.microsecondsSinceEpoch}:${protocol.name}:$nodeNum:${kind.name}';

  @override
  bool operator ==(Object other) =>
      other is LiveReading &&
      other.key == key &&
      other.telemetry == telemetry &&
      other.relayNodeNum == relayNodeNum &&
      other.marginDb == marginDb &&
      other.firstThisSession == firstThisSession &&
      other.nodeLabel == nodeLabel;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'LiveReading(${protocol.name} $nodeLabel '
      '${viaRelay ? 'via relay ' : ''}${marginDb?.toStringAsFixed(1)} dB '
      '${kind.name} @ $time)';

  // ─── Conversions ─────────────────────────────────────

  /// A packet heard directly by the main node while idle, or null when it
  /// isn't a reading (sent, MQTT, no signal).
  static LiveReading? fromSignal(
    ProcessedSignalEvent e, {
    required RadioProtocol protocol,
    required MarginScale scale,
    int? baseNodeNum,
  }) {
    if (e.direction != PacketDirection.rx || e.viaMqtt) return null;
    if (e.rxSnr == null && (e.rxRssi == null || e.rxRssi == 0)) return null;
    final name = e.sourceNodeName == 'Unknown' ? '' : e.sourceNodeName;
    return LiveReading(
      time: e.timestamp,
      protocol: protocol,
      nodeNum: e.sourceNodeId,
      nodeLabel: nodeIdentityLabel(
          name: name, nodeNum: e.sourceNodeId, protocol: protocol),
      fromBase: baseNodeNum != null && e.sourceNodeId == baseNodeNum,
      hops: e.hopCount,
      snr: e.rxSnr,
      rssi: e.rxRssi,
      marginDb: scale.marginDb(snr: e.rxSnr, rssi: e.rxRssi),
      packetType: e.packetType,
      latitude: e.latitude,
      longitude: e.longitude,
    );
  }

  /// A ping / link-check reply from the base (idle path), or null when it
  /// isn't one (lost, implicit, NAKed, no signal).
  static LiveReading? fromPing(
    PingSample s, {
    required RadioProtocol protocol,
    required MarginScale scale,
    required int baseNodeNum,
    String baseName = '',
  }) {
    if (s.status != AckStatus.received) return null;
    if (s.snr == null && (s.rssi == null || s.rssi == 0)) return null;
    return LiveReading(
      time: s.answeredAt,
      protocol: protocol,
      nodeNum: baseNodeNum,
      nodeLabel: nodeIdentityLabel(
          name: baseName, nodeNum: baseNodeNum, protocol: protocol),
      fromBase: true,
      hops: s.hops,
      relayByte: s.relayByte,
      snr: s.snr,
      rssi: s.rssi,
      marginDb: scale.marginDb(snr: s.snr, rssi: s.rssi),
      kind: protocol == RadioProtocol.meshcore
          ? LiveReadingKind.linkCheckReply
          : LiveReadingKind.pingReply,
      uplinkSnr: s.uplinkSnr,
      uplinkRssi: s.uplinkRssi,
      uplinkMarginDb: s.twoWay
          ? scale.marginDb(snr: s.uplinkSnr, rssi: s.uplinkRssi)
          : null,
      latitude: s.latitude,
      longitude: s.longitude,
    );
  }
}

/// What [LiveReadingLog] needs to know about one recording session.
class LiveSessionContext {
  final int sessionId;
  final RadioProtocol protocol;
  final LiveNodeSlot heardBy;
  final MarginScale scale;

  /// A Survey (relayed rows are readings).
  final bool survey;

  /// The Link test's base node number, when known.
  final int? baseNodeNum;

  const LiveSessionContext({
    required this.sessionId,
    required this.protocol,
    required this.heardBy,
    required this.scale,
    this.survey = false,
    this.baseNodeNum,
  });
}

String _rowName(String? userLabel, String longName, String shortName) {
  for (final n in [userLabel, longName, shortName]) {
    if (n != null && n.trim().isNotEmpty) return n.trim();
  }
  return '';
}

/// The last [capacity] readings, newest first, built from database rows
/// and stream events (pure Dart; the provider feeds it). Keeps per session
/// who was heard first and which nodes were heard directly, to mark "1st"
/// and name relays.
class LiveReadingLog {
  LiveReadingLog({this.capacity = 50, Set<int> own = const {}}) : _own = own;

  final int capacity;
  final Set<int> _own;
  final List<LiveReading> _items = [];
  final Map<int, LiveSessionContext> _sessions = {};
  final Map<int, Map<int, int>> _firstRow = {};
  final Map<int, LiveNetworkPaintable> _paint = {};
  final Map<int, String> _names = {};
  final Set<int> _seenRows = {};

  /// Newest first.
  List<LiveReading> get readings => List.unmodifiable(_items);

  /// Register a recording session, with what is already known of it:
  /// [senders] (from `LiveQueries.liveSenders`) and node [names].
  void addSession(LiveSessionContext ctx,
      {List<LiveSender> senders = const [],
      Map<int, String> names = const {}}) {
    _sessions[ctx.sessionId] = ctx;
    final first = _firstRow.putIfAbsent(ctx.sessionId, () => {});
    final direct = <int>[];
    for (final s in senders) {
      if (s.sessionId != ctx.sessionId) continue;
      first[s.nodeNum] = s.firstRowId;
      if (s.direct) direct.add(s.nodeNum);
    }
    _paint[ctx.sessionId] = LiveNetworkPaintable(
        seedDirect: direct, exclude: _own, mesh: ctx.protocol.name);
    _names.addAll(names);
  }

  /// Take the newest rows (any order); rows already taken are updated in
  /// place (an ACK's outcome or a telemetry reading can land after the
  /// row). Returns whether the list changed.
  bool addRows(Iterable<LiveReadingRow> rows) {
    final sorted = rows.toList()
      ..sort((a, b) {
        final t = a.timestamp.compareTo(b.timestamp);
        return t != 0 ? t : a.id.compareTo(b.id);
      });
    var changed = false;
    for (final r in sorted) {
      final reading = _fromRow(r);
      if (reading == null) continue;
      changed = _put(reading) || changed;
    }
    return changed;
  }

  /// Take one stream reading (idle). Returns whether the list changed.
  bool add(LiveReading r) => _put(r);

  bool _put(LiveReading r) {
    final i = _items.indexWhere((e) => e.key == r.key);
    if (i >= 0) {
      if (_items[i] == r) return false;
      _items[i] = r;
      return true;
    }
    // Newest first: time, then row id.
    var at = 0;
    while (at < _items.length && _newer(_items[at], r)) {
      at++;
    }
    if (at >= capacity) return false;
    _items.insert(at, r);
    if (_items.length > capacity) _items.removeLast();
    return true;
  }

  static bool _newer(LiveReading a, LiveReading b) {
    final t = a.time.compareTo(b.time);
    if (t != 0) return t > 0;
    return (a.rowId ?? 0) > (b.rowId ?? 0);
  }

  LiveReading? _fromRow(LiveReadingRow r) {
    final ctx = _sessions[r.sessionId];
    if (ctx == null) return null;
    final isAck = r.direction == PacketDirection.ack;
    if (isAck && r.ackStatus != AckStatus.received) return null;
    if (!isAck && _own.contains(r.nodeNum)) return null;
    if (!isAck && !ctx.survey && r.hopCount > 0) return null;
    _names[r.nodeNum] = _rowName(r.userLabel, r.longName, r.shortName);

    // Learn the session's direct set and first rows, oldest first, once.
    int? relayNum;
    bool? first;
    if (!isAck) {
      final paint = _paint[r.sessionId]!;
      final reception = NetReception(
          sessionId: r.sessionId,
          time: r.timestamp,
          fromNodeNum: r.nodeNum,
          hops: r.hopCount,
          relayNode: r.relayNode,
          mesh: ctx.protocol.name);
      if (_seenRows.add(r.id)) paint.add(reception);
      if (r.hopCount > 0 && r.relayNode != null) {
        relayNum = paint.relayFor(r.relayNode!,
            originNum: r.nodeNum, mesh: ctx.protocol.name);
      }
      final firsts = _firstRow[r.sessionId]!;
      final f = firsts.putIfAbsent(r.nodeNum, () => r.id);
      first = f == r.id;
    }

    final relayed = isAck ? (r.rxSnr == null && r.rxRssi == null) : false;
    final snr = relayed ? r.relayRxSnr : r.rxSnr;
    final rssi = relayed ? r.relayRxRssi : r.rxRssi;
    if (snr == null && (rssi == null || rssi == 0)) return null;
    final tel = LiveTelemetry(
      temperatureC: r.temperatureC,
      humidityPct: r.humidityPct,
      pressureHpa: r.pressureHpa,
      voltage: r.voltage,
      batteryPct: r.batteryPct,
    );
    final fromBase = isAck ||
        (!ctx.survey &&
            ctx.baseNodeNum != null &&
            r.nodeNum == ctx.baseNodeNum);
    final twoWay = r.uplinkSnr != null || r.uplinkRssi != null;
    final relayName = relayNum == null ? null : _names[relayNum];
    return LiveReading(
      time: r.timestamp,
      protocol: ctx.protocol,
      heardBy: ctx.heardBy,
      nodeNum: r.nodeNum,
      nodeLabel: nodeIdentityLabel(
          name: _names[r.nodeNum], nodeNum: r.nodeNum, protocol: ctx.protocol),
      fromBase: fromBase,
      hops: r.hopCount,
      relayByte: r.hopCount > 0 ? r.relayNode : null,
      relayNodeNum: relayNum,
      relayLabel: relayNum == null
          ? null
          : nodeIdentityLabel(
              name: relayName, nodeNum: relayNum, protocol: ctx.protocol),
      snr: snr,
      rssi: rssi,
      marginDb: ctx.scale.marginDb(snr: snr, rssi: rssi),
      kind: !isAck
          ? LiveReadingKind.packetHeard
          : ctx.protocol == RadioProtocol.meshcore
              ? LiveReadingKind.linkCheckReply
              : LiveReadingKind.pingReply,
      uplinkSnr: r.uplinkSnr,
      uplinkRssi: r.uplinkRssi,
      uplinkMarginDb: twoWay
          ? ctx.scale.marginDb(snr: r.uplinkSnr, rssi: r.uplinkRssi)
          : null,
      telemetry: tel.isEmpty ? null : tel,
      latitude: r.lat,
      longitude: r.lon,
      firstThisSession: first,
      rowId: r.id,
      sessionId: r.sessionId,
      packetType: r.packetType,
    );
  }
}

/// How many readings [recentReadingsProvider] keeps.
const liveReadingsKept = 50;

/// The margin scale of a session: its stored preset, else the radio's.
MarginScale liveMarginScale(Session? session, MeshRadio? radio) =>
    session != null && session.loraPreset.isNotEmpty
        ? MarginScale.forPresetId(session.loraPreset)
        : MarginScale.of(radio?.currentPreset);

/// Feeds [LiveReadingLog] (see the notes at the top of this file).
/// Rebuilt (and so emptied, then re-seeded from the database) when a
/// recording starts or ends or the second node's recording changes.
class LiveReadingsNotifier extends Notifier<List<LiveReading>> {
  @override
  List<LiveReading> build() {
    final mainId =
        ref.watch(activeSessionProvider.select((s) => s.valueOrNull?.id));
    // Only the second node's recording restarts the feed (a link change
    // of the second node must not empty the list).
    ref.watch(secondNodeStatusProvider.select((s) => s.session?.id));
    final second = ref.read(secondNodeStatusProvider);
    final secondSession = second.session;
    final radio = ref.watch(meshRadioProvider);
    final own = ref.read(liveOwnNodeNumsProvider);
    final log = LiveReadingLog(capacity: liveReadingsKept, own: own);
    final subs = <StreamSubscription<Object?>>[];
    var disposed = false;
    ref.onDispose(() {
      disposed = true;
      for (final s in subs) {
        s.cancel();
      }
    });

    void publish() {
      if (!disposed) state = log.readings;
    }

    if (mainId == null) {
      // Idle: the main node's direct packets and any ping reply.
      final roles = ref.read(radioRolesProvider);
      final base = roles.nodeOf(RadioRole.base);
      ref.listen<AsyncValue<ProcessedSignalEvent>>(liveSignalProvider,
          (_, next) {
        final e = next.valueOrNull;
        if (e == null) return;
        final r = LiveReading.fromSignal(e,
            protocol: radio.protocol,
            scale: MarginScale.of(radio.currentPreset),
            baseNodeNum: base);
        if (r != null && log.add(r)) publish();
      });
      ref.listen<AsyncValue<PingSample>>(pingSampleProvider, (_, next) {
        final s = next.valueOrNull;
        if (s == null || base == null) return;
        final r = LiveReading.fromPing(s,
            protocol: radio.protocol,
            scale: MarginScale.of(radio.currentPreset),
            baseNodeNum: base,
            baseName: radio.nodes[base]?.longName ?? '');
        if (r != null && log.add(r)) publish();
      });
      return const [];
    }

    final db = ref.read(databaseProvider);
    Future<void> start() async {
      final main = await db.getSessionById(mainId);
      if (main == null || disposed) return;
      final contexts = <LiveSessionContext>[
        LiveSessionContext(
          sessionId: main.id,
          protocol: protocolOfName(main.protocol),
          heardBy: LiveNodeSlot.main,
          scale: liveMarginScale(main, radio),
          survey: main.isNetwork,
          baseNodeNum: main.isNetwork || main.baseNodeId == null
              ? null
              : (await (db.select(db.nodes)
                        ..where((n) => n.id.equals(main.baseNodeId!)))
                      .getSingleOrNull())
                  ?.nodeId,
        ),
        if (secondSession != null && secondSession.id != main.id)
          LiveSessionContext(
            sessionId: secondSession.id,
            protocol: protocolOfName(secondSession.protocol),
            heardBy: LiveNodeSlot.second,
            scale: liveMarginScale(secondSession, second.radio),
            survey: true,
          ),
      ];
      final ids = [for (final c in contexts) c.sessionId];
      final senders = await db.liveSenders(ids);
      final names = await db.nodeNamesByNum({
        for (final s in senders)
          if (s.direct) s.nodeNum
      });
      if (disposed) return;
      for (final c in contexts) {
        log.addSession(c, senders: senders, names: {
          for (final e in names.entries)
            e.key:
                _rowName(e.value.userLabel, e.value.longName, e.value.shortName)
        });
      }
      subs.add(db
          .watchLiveReadingRows(ids,
              relayedIn: {
                for (final c in contexts)
                  if (c.survey) c.sessionId
              },
              limit: liveReadingsKept)
          .listen((rows) {
        if (log.addRows(rows)) publish();
      }));
    }

    unawaited(start().catchError((Object e) {
      print('LiveReadings: $e');
    }));
    return const [];
  }
}

/// Feeds [recentReadingsProvider]; read that (or [liveReadingProvider])
/// instead. Exposed so tests can replace the feed.
final liveReadingsNotifierProvider =
    NotifierProvider<LiveReadingsNotifier, List<LiveReading>>(
        LiveReadingsNotifier.new);

/// The last [liveReadingsKept] readings, newest first, from both nodes,
/// packets and ping replies alike (the logbook, the meter's sparkline).
/// Empty while nothing has been heard (idle: since the app started;
/// recording: in this recording). Tests: `overrideWithValue([...])`.
final recentReadingsProvider = Provider<List<LiveReading>>(
    (ref) => ref.watch(liveReadingsNotifierProvider));

/// The newest reading (see [recentReadingsProvider]), or null when nothing
/// has been heard yet. Every readout and the Live Activity read this.
/// Tests: `overrideWithValue(reading)`.
final liveReadingProvider = Provider<LiveReading?>(
    (ref) => ref.watch(recentReadingsProvider).firstOrNull);
