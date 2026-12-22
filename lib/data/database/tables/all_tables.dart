// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/drift.dart';

// ─── nodes ───────────────────────────────────────────────

class Nodes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get nodeId => integer().unique()();
  TextColumn get longName => text().withDefault(const Constant(''))();
  TextColumn get shortName => text().withDefault(const Constant(''))();
  TextColumn get userLabel => text().nullable()();
  TextColumn get hwModel => text().withDefault(const Constant(''))();
  DateTimeColumn get firstSeenAt => dateTime()();
  DateTimeColumn get lastHeardAt => dateTime()();
  RealColumn get lastLat => real().nullable()();
  RealColumn get lastLon => real().nullable()();
}

// ─── coverage_maps ───────────────────────────────────────

class CoverageMaps extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();

  /// Base radio of maps made before schema v8. A map is a place; the base
  /// radio belongs to each session (`Sessions.baseNodeId`), so new maps
  /// leave this null. Old sessions without their own base fall back to it.
  IntColumn get baseNodeId => integer().nullable().references(Nodes, #id)();

  /// Where the base stands for this map (schema v8). Null until known.
  RealColumn get baseLat => real().nullable()();
  RealColumn get baseLon => real().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get colorMetric =>
      text().withDefault(const Constant('snr'))(); // 'snr' or 'rssi'
  TextColumn get signalDirection =>
      text().withDefault(const Constant('rx'))(); // 'rx', 'tx', 'both'

  /// What the map is (schema v15): `base` (a place with a base node, the
  /// default) or `network` (Network Mode drives: no base; its sessions
  /// listen to the mesh the mobile is on). `MapKind`.
  TextColumn get kind => text().withDefault(const Constant('base'))();
}

// ─── rig_profiles ────────────────────────────────────────

/// Hardware setup (radio, antenna, cable) for a mobile or base node (v4).
class RigProfiles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get role =>
      text().withDefault(const Constant('either'))(); // mobile/base/either
  TextColumn get radioModel => text().withDefault(const Constant(''))();
  TextColumn get antennaName => text().withDefault(const Constant(''))();
  RealColumn get antennaGainDbi => real().withDefault(const Constant(0))();
  TextColumn get cableType => text().withDefault(const Constant('none'))();
  RealColumn get cableLengthM => real().withDefault(const Constant(0))();
  IntColumn get connectorCount => integer().withDefault(const Constant(0))();
  RealColumn get connectorLossDb =>
      real().withDefault(const Constant(0.1))(); // per connector
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
}

// ─── sessions ────────────────────────────────────────────

class Sessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get coverageMapId => integer().references(CoverageMaps, #id)();
  TextColumn get name => text().withDefault(const Constant(''))();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();
  IntColumn get remoteNodeId => integer().nullable().references(Nodes, #id)();

  /// The base radio this session pinged and listened for (schema v8).
  /// Null on sessions from before v8 whose map had no base; readers fall
  /// back to `CoverageMaps.baseNodeId`.
  IntColumn get baseNodeId => integer().nullable().references(Nodes, #id)();
  TextColumn get hwAntenna => text().withDefault(const Constant(''))();
  TextColumn get hwNodeModel => text().withDefault(const Constant(''))();
  TextColumn get hwNotes => text().withDefault(const Constant(''))();

  /// LoRa modem preset in use, e.g. "LONG_FAST" (schema v2).
  TextColumn get loraPreset => text().withDefault(const Constant(''))();

  /// Radio protocol the session was recorded with: "meshtastic" or
  /// "meshcore" (schema v5).
  TextColumn get protocol => text().withDefault(const Constant('meshtastic'))();
  IntColumn get pingIntervalSec => integer().withDefault(const Constant(0))();

  /// Estimated airtime of one ping in ms at session start (schema v3).
  RealColumn get packetAirtimeMs => real().withDefault(const Constant(0))();

  /// Rig used on the mobile / base radio (schema v4). Ids may dangle if a
  /// profile is ever removed; the JSON snapshots are the source of truth.
  IntColumn get mobileRigId => integer().nullable()();
  IntColumn get baseRigId => integer().nullable()();

  /// Rig as it was when the session started (`RigSpec.toJson`).
  TextColumn get mobileRigJson => text().nullable()();
  TextColumn get baseRigJson => text().nullable()();

  /// Highest air_util_tx (% of the last hour our radio transmitted) and
  /// channel utilization the radio reported during the session (schema v6).
  /// Null when it never reported.
  RealColumn get radioAirUtilTx => real().nullable()();
  RealColumn get radioChannelUtil => real().nullable()();

  /// Base beacon the session ran with: 'rangeTest', 'telemetry', 'trace'
  /// (MeshCore pulled beacon: the mobile's trace pings) or 'none' (schema
  /// v7). Empty on older sessions.
  TextColumn get beaconKind => text().withDefault(const Constant(''))();

  /// Beacon interval in seconds (schema v7); 0 when unknown or off.
  IntColumn get beaconIntervalSec => integer().withDefault(const Constant(0))();

  /// Radio settings beyond the preset at session start (schema v9), so a
  /// preset or antenna comparison isn't silently a frequency or power one.
  /// Null on older sessions and when the radio didn't say. Region code
  /// ("US"), effective 1-based frequency slot (null under a frequency
  /// override), transmit power, hop limit and centre frequency.
  TextColumn get region => text().nullable()();
  IntColumn get frequencySlot => integer().nullable()();

  /// The mobile's (the node the phone is connected to); 0 is the
  /// firmware's "maximum allowed", shown as "Max".
  IntColumn get txPowerDbm => integer().nullable()();
  IntColumn get hopLimit => integer().nullable()();
  RealColumn get frequencyMhz => real().nullable()();

  /// The base node's configured TX power at session start (schema v16),
  /// dBm, 0 = "maximum allowed" as for [txPowerDbm]. Known only when the
  /// app wrote or read it over a direct link (Node Setup, a remote base
  /// change), as remembered by `RadioRoles`; null = unknown.
  IntColumn get baseTxPowerDbm => integer().nullable()();

  /// The guided-test step (`test_steps.id`) that recorded this session
  /// (schema v11); null for ordinary sessions. No foreign key: the steps
  /// table points back at sessions.
  IntColumn get testStepId => integer().nullable()();

  /// Test mesh fields (schema v12, `docs/design/test-mesh/`): a random id
  /// shared with the base logger's records of the same run (null until the
  /// two-way probe fills it), the probe the session ran (`classic` = the
  /// want_ack ping, `hop` = the 0x13/0x14 hop probe; null when no probe ran
  /// or on older sessions) and the seconds after which an unanswered probe
  /// counts as lost.
  IntColumn get runId => integer().nullable()();
  TextColumn get probeKind => text().nullable()();
  IntColumn get lostWindowSec => integer().nullable()();
  BoolColumn get rangeTestActive =>
      boolean().withDefault(const Constant(false))();
  IntColumn get packetCount => integer().withDefault(const Constant(0))();

  // ── Network Mode (schema v15, `docs/design/network-mode.md`) ──

  /// How the session was recorded: `base` (our own base node on the private
  /// test channel) or `network` (listening to the mesh the mobile is on, no
  /// base). `SessionMode`.
  TextColumn get mode => text().withDefault(const Constant('base'))();

  /// Unused since 1.2.0, when every feature became free (it kept a drive's
  /// Pro views after Pro lapsed). Written true for an older app version
  /// reading this data.
  BoolColumn get recordedWithPro =>
      boolean().withDefault(const Constant(false))();

  /// A random UUID (v4) naming the session across devices and files
  /// (merges, exports). Back-filled for older rows.
  TextColumn get uuid => text().nullable()();

  /// The mobile's primary channel name at session start ("" = the
  /// firmware's default name, e.g. LongFast's). Null on older sessions.
  TextColumn get channelName => text().nullable()();
}

// ─── packet_events ───────────────────────────────────────

@DataClassName('PacketEvent')
class PacketEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(Sessions, #id)();
  DateTimeColumn get timestamp => dateTime()();
  TextColumn get direction => text()(); // 'rx', 'tx', 'ack'
  IntColumn get sourceNodeId => integer().references(Nodes, #id)();
  RealColumn get rxSnr => real().nullable()();
  IntColumn get rxRssi => integer().nullable()();
  IntColumn get hopCount => integer().withDefault(const Constant(0))();
  RealColumn get rxLat => real().nullable()();
  RealColumn get rxLon => real().nullable()();
  RealColumn get rxAlt => real().nullable()();
  RealColumn get gpsAccuracy => real().nullable()();
  TextColumn get packetType => text()();
  IntColumn get meshPacketId => integer().nullable()();
  IntColumn get channelIndex => integer().withDefault(const Constant(0))();
  BoolColumn get viaMqtt => boolean().withDefault(const Constant(false))();

  /// Beacon sequence number (Range Test `seq N`); null for anything else
  /// (schema v7).
  IntColumn get seq => integer().nullable()();

  /// What produced the row (schema v7): `range_test | telemetry | position |
  /// ack | traceroute | passive | telemetry_miss | log_only`. Rows from
  /// before v7 and ordinary non-beacon packets are `passive`; `log_only`
  /// rows (schema v10) are packets whose over-the-air origin is unknown,
  /// kept for the log but never a coverage sample (`SourceKind.notSamples`).
  TextColumn get sourceKind => text().withDefault(const Constant('passive'))();

  /// The sender's own channel utilisation (%) from a telemetry beacon:
  /// busy/noise context at the base end (schema v7).
  RealColumn get baseChannelUtil => real().nullable()();

  /// How well the base heard our ping (mobile → base, dB), on ping reply
  /// rows when the protocol reports it (MeshCore trace hop SNR). Null
  /// otherwise (schema v10).
  RealColumn get uplinkSnr => real().nullable()();

  // ── Test mesh (schema v12, `docs/design/test-mesh/requirements.md` §6) ──
  // Every packet heard during a session is stored, relayed ones included;
  // Base Mode reads keep received rows with `hop_count` 0 only
  // (`AppDatabase.directOnly`). Null on older rows and where the protocol
  // doesn't say.

  /// Mesh node numbers of the sender and the destination as the packet
  /// carried them (denormalised: exports and merges need no node join).
  IntColumn get fromNodeNum => integer().nullable()();
  IntColumn get toNodeNum => integer().nullable()();

  /// Raw hop fields of the received packet (`hop_count` is derived;
  /// `hop_start` 0 = hops unknown).
  IntColumn get hopStart => integer().nullable()();
  IntColumn get hopLimit => integer().nullable()();

  /// One-byte id of the node whose transmission we heard (Meshtastic
  /// `relay_node`, the last byte of its node number). On ping reply rows:
  /// the back leg's last relay.
  IntColumn get relayNode => integer().nullable()();

  /// Ping reply rows, the out leg (you → base) as the base logger reports
  /// it, and the base side: RSSI, hops and last relay byte of the probe as
  /// the base heard it, when the base received it, leg times and the
  /// base's processing time (ms), the base's TX power and device role.
  /// Filled by the two-way probe (T3).
  IntColumn get uplinkRssi => integer().nullable()();
  IntColumn get uplinkHopCount => integer().nullable()();
  IntColumn get uplinkRelay => integer().nullable()();
  DateTimeColumn get baseRxAt => dateTime().nullable()();
  IntColumn get outLegMs => integer().nullable()();
  IntColumn get backLegMs => integer().nullable()();
  IntColumn get baseProcessingMs => integer().nullable()();
  IntColumn get baseTxPowerDbm => integer().nullable()();
  TextColumn get baseDeviceRole => text().nullable()();

  // ── Relays and trace routes (schema v13, test mesh T2) ──

  /// A relayed or implicit ping reply's signal: how our radio heard the
  /// last link (relay → us), never the base's. `rx_snr` / `rx_rssi` stay
  /// null on such rows so nothing reads it as the base's signal.
  RealColumn get relayRxSnr => real().nullable()();
  IntColumn get relayRxRssi => integer().nullable()();

  /// A trace route row (`source_kind = 'traceroute'`, "Trace route now"):
  /// the paths as text in the shared spec's form ("You → Solar (6 dB) →
  /// Base (−2 dB)"), the SNR at each receiver on the way out / back
  /// (`;`-separated dB, `?` unknown; the last one is the target's / ours)
  /// and, when the trace failed, why (`TIMEOUT`, a routing error name…).
  /// Relays passed: `uplink_hop_count` (out) and `hop_count` (back).
  TextColumn get routeOut => text().nullable()();
  TextColumn get routeBack => text().nullable()();
  TextColumn get snrOutHops => text().nullable()();
  TextColumn get snrBackHops => text().nullable()();
  TextColumn get traceError => text().nullable()();

  /// When the radio says it received the packet (its own clock, Meshtastic
  /// `rx_time`; schema v15): for merging with another device's log. Null
  /// when the radio didn't say.
  DateTimeColumn get radioRxTime => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [];

  // Custom indexes are defined in the database class
}

// ─── session_relays ──────────────────────────────────────

/// The relay nodes of a test mesh as one session recorded them (schema
/// v13): written at session start from Node Setup's relay list
/// (`RadioRoles.relays`), then updated when a relay is heard (its own
/// packet, or a packet it relayed) and when its position changes. A relay
/// is under test, so Compare can show the same route with and without it,
/// or with it in two places.
@DataClassName('SessionRelay')
class SessionRelays extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(Sessions, #id)();

  /// Mesh node number of the relay.
  IntColumn get nodeNum => integer()();
  TextColumn get name => text().withDefault(const Constant(''))();

  /// Where the relay stood during the session, and where that came from:
  /// `node_gps` (its own position reports) or `pin` ("I'm at this relay",
  /// or moved on the map). Null when unknown.
  RealColumn get lat => real().nullable()();
  RealColumn get lon => real().nullable()();
  TextColumn get positionSource => text().nullable()();
  DateTimeColumn get positionAt => dateTime().nullable()();

  /// When the relay was first heard during the session; null = never.
  DateTimeColumn get firstHeardAt => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {sessionId, nodeNum},
      ];
}

// ─── track_points ────────────────────────────────────────

/// The phone's GPS track during a Network Mode session (schema v15),
/// thinned (a fix when it moved 10 m or 15 s passed since the last one
/// kept): a drive's positions otherwise exist only where something was
/// heard, so a silent stretch would read as a GPS hole. Base sessions
/// don't write it.
@DataClassName('TrackPoint')
class TrackPoints extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(Sessions, #id)();
  DateTimeColumn get timestamp => dateTime()();
  RealColumn get lat => real()();
  RealColumn get lon => real()();

  /// Horizontal accuracy (m) the phone reported; null when unknown.
  RealColumn get accuracyM => real().nullable()();
}

// ─── session_link_gaps ───────────────────────────────────

/// When the phone's Bluetooth link to its node was down during a Network
/// Mode session (schema v15; Base Mode has the out-of-range monitor's
/// `radioLost` instead). [end] is null while the gap is open.
@DataClassName('SessionLinkGap')
class SessionLinkGaps extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(Sessions, #id)();
  DateTimeColumn get start => dateTime()();
  DateTimeColumn get end => dateTime().nullable()();
}

// ─── node_readings ───────────────────────────────────────

/// What a heard node said about itself in a packet received during a
/// session (schema v17): device telemetry, a sensor's environment values,
/// altitude and satellites, its role. One row per packet that carried any
/// of it; every value column is nullable. [nodeNum] is the mesh node
/// number.
@DataClassName('NodeReadingRow')
class NodeReadings extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(Sessions, #id)();
  IntColumn get nodeNum => integer()();
  DateTimeColumn get timestamp => dateTime()();
  IntColumn get batteryPct => integer().nullable()();
  RealColumn get voltage => real().nullable()();
  RealColumn get channelUtilPct => real().nullable()();
  RealColumn get airUtilTxPct => real().nullable()();
  IntColumn get uptimeSec => integer().nullable()();
  RealColumn get temperatureC => real().nullable()();
  RealColumn get humidityPct => real().nullable()();
  RealColumn get pressureHpa => real().nullable()();
  IntColumn get altitudeM => integer().nullable()();
  IntColumn get satellites => integer().nullable()();
  TextColumn get role => text().nullable()();
}

// ─── neighbor_reports ────────────────────────────────────

/// One link a heard node reported in a Meshtastic Neighbor Info packet
/// during a Survey (schema v18): [reporterNum] says it hears [neighborNum]
/// at [snr] dB. Node numbers are mesh node numbers. Other nodes' own
/// measurements, never a sample at the phone's position: no map, count or
/// export reads them as a reception (the packet that carried the report is
/// an ordinary `packet_events` row).
@DataClassName('NeighborReportRow')
class NeighborReports extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(Sessions, #id)();
  DateTimeColumn get timestamp => dateTime()();
  IntColumn get reporterNum => integer()();
  IntColumn get neighborNum => integer()();
  RealColumn get snr => real().nullable()();
}

// ─── ping_correlations ───────────────────────────────────

class PingCorrelations extends Table {
  IntColumn get id => integer().autoIncrement()();
  @ReferenceName('pingCorrelationsTx')
  IntColumn get txEventId => integer().references(PacketEvents, #id)();
  @ReferenceName('pingCorrelationsAck')
  IntColumn get ackEventId =>
      integer().nullable().references(PacketEvents, #id)();
  IntColumn get roundTripMs => integer().nullable()();
  TextColumn get ackStatus => text().withDefault(const Constant('timeout'))();
}

// ─── test_plans ──────────────────────────────────────────

/// A guided test (schema v11, `docs/design/guided-test/`): what the person
/// wanted to find out, as a stored plan. A child of a coverage map.
class TestPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get coverageMapId => integer().references(CoverageMaps, #id)();
  TextColumn get title => text()();

  /// `PlanTemplate.name`.
  TextColumn get template => text()();

  /// `PlanIntent.toJson()`.
  TextColumn get intentJson => text()();

  /// `PlanStatus.name`: draft | running | paused | done | abandoned.
  TextColumn get status => text().withDefault(const Constant('draft'))();

  /// Ordinal of the current step while running or paused.
  IntColumn get currentStep => integer().withDefault(const Constant(0))();

  /// The base is changed from a distance (Meshtastic remote admin) rather
  /// than by walking to it.
  BoolColumn get remoteChanges =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();

  /// `PlanAnalysisResult.toJson()` once analysed.
  TextColumn get resultJson => text().nullable()();

  /// Unused since 1.2.0 (held the AI's reading of the result).
  TextColumn get aiResultJson => text().nullable()();
}

// ─── test_steps ──────────────────────────────────────────

/// One stop on a plan's track, plus what happened to it.
class TestSteps extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get planId => integer().references(TestPlans, #id)();
  IntColumn get ordinal => integer()();

  /// `StepKind.name`.
  TextColumn get kind => text()();

  /// Index into the intent's variants; null for preflight/goTo/analyze.
  IntColumn get variant => integer().nullable()();
  TextColumn get title => text()();
  TextColumn get instruction => text()();
  TextColumn get summary => text().withDefault(const Constant(''))();
  TextColumn get paramsJson => text().withDefault(const Constant('{}'))();

  /// `StepStatus.name`: todo | active | done | skipped.
  TextColumn get status => text().withDefault(const Constant('todo'))();

  /// The session a `walk` step recorded.
  IntColumn get sessionId => integer().nullable().references(Sessions, #id)();
  DateTimeColumn get startedAt => dateTime().nullable()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
}

// ─── base logs (schema v14) ──────────────────────────────

/// One base logger run (test mesh requirements §4, phase T4): from Start to
/// Stop on the device at the base, or a `.meshlog` imported on the walker
/// ([imported], keyed by [uuid]: importing the same log again replaces it).
/// Its own kind of record, not a session. Settings are as the base node
/// had them at start; every unknown is null, never 0.
@DataClassName('BaseLog')
class BaseLogs extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Random id of the run, the same on every device that holds it.
  TextColumn get uuid => text().unique()();
  DateTimeColumn get startedAt => dateTime()();

  /// Null while recording (an app restart resumes it).
  DateTimeColumn get endedAt => dateTime().nullable()();

  /// Why it stopped by itself (storage), else null.
  TextColumn get stopReason => text().nullable()();

  /// The base node.
  IntColumn get nodeNum => integer().nullable()();
  TextColumn get nodeName => text().nullable()();

  /// `meshtastic` | `meshcore`.
  TextColumn get protocol => text().nullable()();
  TextColumn get loraPreset => text().nullable()();
  TextColumn get region => text().nullable()();
  RealColumn get frequencyMhz => real().nullable()();
  IntColumn get txPowerDbm => integer().nullable()();

  /// `CLIENT`, `ROUTER`, … as the node said.
  TextColumn get deviceRole => text().nullable()();
  IntColumn get hopLimit => integer().nullable()();
  TextColumn get firmware => text().nullable()();
  TextColumn get hwModel => text().nullable()();

  /// Where the base stood, and where that came from (`device` / `node_gps`).
  RealColumn get baseLat => real().nullable()();
  RealColumn get baseLon => real().nullable()();
  TextColumn get basePosSource => text().nullable()();
  RealColumn get baseAccuracyM => real().nullable()();

  /// The install that recorded it (random, per install of the app).
  TextColumn get installId => text()();
  TextColumn get appVersion => text().nullable()();

  /// Brought in from a `.meshlog` file (not recorded here).
  BoolColumn get imported => boolean().withDefault(const Constant(false))();
  DateTimeColumn get importedAt => dateTime().nullable()();
}

/// Every packet the base node heard over the air during a [BaseLogs] run.
/// Column meanings as the shared field-data spec §2–§3.
@DataClassName('BaseLogPacket')
@TableIndex(
    name: 'idx_base_log_packets_log_time', columns: {#logId, #timestamp})
@TableIndex(
    name: 'idx_base_log_packets_from_id',
    columns: {#fromNodeNum, #meshPacketId})
class BaseLogPackets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get logId => integer().references(BaseLogs, #id)();
  DateTimeColumn get timestamp => dateTime()();
  IntColumn get fromNodeNum => integer()();
  IntColumn get toNodeNum => integer().nullable()();

  /// `PacketType` string, or `encrypted` when the node couldn't read it.
  TextColumn get packetType => text()();
  IntColumn get channelIndex => integer().nullable()();

  /// `hop_start − hop_limit`; null when unknown.
  IntColumn get hopCount => integer().nullable()();
  IntColumn get hopStart => integer().nullable()();
  IntColumn get hopLimit => integer().nullable()();

  /// Last relay's byte, only when relayed.
  IntColumn get relayNode => integer().nullable()();
  RealColumn get rxSnr => real().nullable()();
  IntColumn get rxRssi => integer().nullable()();
  IntColumn get payloadBytes => integer().nullable()();
  IntColumn get meshPacketId => integer().nullable()();
  BoolColumn get wantAck => boolean().nullable()();
  BoolColumn get viaMqtt => boolean().nullable()();

  /// The sender isn't one of the test mesh's nodes, as far as the logging
  /// device knew.
  BoolColumn get stranger => boolean().nullable()();
}

/// Every hop test ping (0x13) the base heard, answered or not.
@DataClassName('BaseLogProbe')
@TableIndex(name: 'idx_base_log_probes_run_seq', columns: {#runId, #seq})
class BaseLogProbes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get logId => integer().references(BaseLogs, #id)();
  DateTimeColumn get timestamp => dateTime()();
  IntColumn get runId => integer()();
  IntColumn get seq => integer()();

  /// The walker's node.
  IntColumn get fromNodeNum => integer()();

  /// How the base heard the ping (the out leg).
  IntColumn get hopCount => integer().nullable()();
  IntColumn get relayNode => integer().nullable()();
  RealColumn get rxSnr => real().nullable()();
  IntColumn get rxRssi => integer().nullable()();

  /// The walker's TX power and role code, as its ping said.
  IntColumn get fromTxPowerDbm => integer().nullable()();
  IntColumn get fromRole => integer().nullable()();

  /// Receive → pong handed to the radio.
  IntColumn get processingMs => integer().nullable()();
  BoolColumn get answered => boolean()();

  /// Why no pong went out, or the node refused it.
  TextColumn get error => text().nullable()();
  IntColumn get pongPacketId => integer().nullable()();
}

/// The base node's own counters (Meshtastic LocalStats, MeshCore GET_STATS).
@DataClassName('BaseLogCounter')
class BaseLogCounters extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get logId => integer().references(BaseLogs, #id)();
  DateTimeColumn get timestamp => dateTime()();
  IntColumn get uptimeS => integer().nullable()();
  RealColumn get channelUtilPct => real().nullable()();
  RealColumn get airUtilTxPct => real().nullable()();
  IntColumn get packetsTx => integer().nullable()();
  IntColumn get packetsRx => integer().nullable()();
  IntColumn get packetsRxBad => integer().nullable()();
  IntColumn get rxDupe => integer().nullable()();
  IntColumn get txRelay => integer().nullable()();
  IntColumn get txRelayCanceled => integer().nullable()();
  IntColumn get txDropped => integer().nullable()();
  IntColumn get onlineNodes => integer().nullable()();
  IntColumn get totalNodes => integer().nullable()();
  IntColumn get noiseFloorDbm => integer().nullable()();
}

/// One row per minute of a run (the base log's minute summary).
@DataClassName('BaseLogMinute')
class BaseLogMinutes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get logId => integer().references(BaseLogs, #id)();
  DateTimeColumn get minuteStart => dateTime()();
  IntColumn get packets => integer()();

  /// `{"position": 3, …}` by packet type.
  TextColumn get typesJson => text().withDefault(const Constant('{}'))();
  IntColumn get distinctSenders => integer()();
  IntColumn get strangers => integer()();
  IntColumn get hops0 => integer()();
  IntColumn get hops1 => integer()();
  IntColumn get hops2 => integer()();
  IntColumn get hops3 => integer()();
  IntColumn get hops4Plus => integer()();
  IntColumn get hopsUnknown => integer()();
  RealColumn get relayedPct => real().nullable()();
  RealColumn get rxSnrMedian => real().nullable()();
  RealColumn get rxSnrP10 => real().nullable()();
  RealColumn get channelUtilPct => real().nullable()();
  RealColumn get airUtilTxPct => real().nullable()();

  /// Counter changes since the previous sample (null: no new sample this
  /// minute, or the node restarted).
  IntColumn get countersSpanS => integer().nullable()();
  IntColumn get packetsRxDelta => integer().nullable()();
  IntColumn get packetsRxBadDelta => integer().nullable()();
  IntColumn get rxDupeDelta => integer().nullable()();
  IntColumn get txRelayDelta => integer().nullable()();
  IntColumn get txRelayCanceledDelta => integer().nullable()();
  IntColumn get packetsTxDelta => integer().nullable()();
  IntColumn get txDroppedDelta => integer().nullable()();
  IntColumn get onlineNodes => integer().nullable()();
  IntColumn get noiseFloorDbm => integer().nullable()();
}
