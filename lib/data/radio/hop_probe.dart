// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The hop-test probe (test mesh, phase T2): a 0x13 HOP_PING the walker
// sends and the 0x14 HOP_PONG an app at the base answers with, both
// PRIVATE_APP (port 256) payloads, with test vectors in
// test/hop_probe_test.dart. Pure Dart: no protobuf, no Flutter.
//
//   byte 0      version 1 in the high nibble, type in the low: 0x13 / 0x14
//   bytes 1..2  run id, u16 big-endian (random per walk)
//   bytes 3..4  seq, u16 big-endian
//   ping:  5 tx power int8 dBm (-128 unknown, 0 = the radio's default),
//          6 device role (0xFF unknown)                          = 7 bytes
//   pong:  5 hops the base saw (0xFF unknown), 6 SNR int8 dB×4 (-128
//          unknown), 7 RSSI int8 dBm (0 unknown), 8 relay's last byte
//          (0 none), 9 base tx power, 10 base role, 11..14 base receive
//          time ms since UTC midnight u32 (0xFFFFFFFF unknown), 15..16
//          base processing ms u16 (0xFFFF unknown, saturates 0xFFFE),
//          17..20 / 21..24 base lat / lon int32 1e-7° (0x7FFFFFFF
//          unknown), 25 position source (1 device GPS, 2 radio GPS, 0
//          unknown), 26 accuracy m (0xFF unknown, saturates 254) = 27 bytes
//
// Old frames (5-byte ping, 9-byte pong) decode with the newer fields null;
// bytes after the known ones are ignored, so the frames can grow.

import 'dart:typed_data';

/// Format version in byte 0's high nibble (shared with the plan frames).
const int hopFrameVersion = 1;
const int hopPingType = 3;
const int hopPongType = 4;

/// First byte of a HOP_PING / HOP_PONG.
const int hopPingByte = (hopFrameVersion << 4) | hopPingType; // 0x13
const int hopPongByte = (hopFrameVersion << 4) | hopPongType; // 0x14

/// Shortest (pre 2026-11-18) and current frame sizes.
const int hopPingMinBytes = 5;
const int hopPongMinBytes = 9;
const int hopPingBytes = 7;
const int hopPongBytes = 27;

const int msPerDay = 86400000;

const int _hopsUnknown = 0xFF;
const int _int8Unknown = -128;
const int _roleUnknown = 0xFF;
const int _u32Unknown = 0xFFFFFFFF;
const int _u16Unknown = 0xFFFF;
const int _degUnknown = 0x7FFFFFFF;
const int _accUnknown = 0xFF;

/// Where the base's position came from (pong byte 25).
enum HopPositionSource {
  /// The base device's own location service (the phone or tablet).
  device(1),

  /// The base radio's GPS.
  radio(2);

  const HopPositionSource(this.code);
  final int code;

  static HopPositionSource? fromCode(int code) => switch (code) {
        1 => device,
        2 => radio,
        _ => null,
      };
}

/// JavaScript's Math.round (halves go up), so both apps encode the same
/// byte for the same value.
int _jsRound(num x) => (x + 0.5).floor();

int _clamp(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

bool _known(num? n) => n != null && n.isFinite;

int _toInt8(int b) => b > 127 ? b - 256 : b;

int _u16(int n, String what) {
  if (n < 0 || n > 0xFFFF) {
    throw ArgumentError.value(n, what, 'does not fit in 16 bits');
  }
  return n;
}

int _txByte(int? dbm) =>
    (_known(dbm) ? _clamp(dbm!, -127, 127) : _int8Unknown) & 0xFF;

int _roleByte(int? role) =>
    _known(role) && role! >= 0 && role < _roleUnknown ? role : _roleUnknown;

Uint8List _header(int first, int runId, int seq, int length) {
  final b = Uint8List(length);
  final r = _u16(runId, 'runId');
  final s = _u16(seq, 'seq');
  b[0] = first;
  b[1] = r >> 8;
  b[2] = r & 0xFF;
  b[3] = s >> 8;
  b[4] = s & 0xFF;
  return b;
}

/// The walker's probe. Null fields are unknown.
class HopPing {
  final int runId;
  final int seq;

  /// The walker radio's configured TX power in dBm. 0 means "the radio's
  /// default" (usually its maximum), never zero dBm.
  final int? txPowerDbm;

  /// The walker radio's device role (Meshtastic Config.DeviceConfig.Role).
  final int? role;

  const HopPing({
    required this.runId,
    required this.seq,
    this.txPowerDbm,
    this.role,
  });

  /// The 7-byte frame. Throws [ArgumentError] when [runId] or [seq] don't
  /// fit in 16 bits.
  Uint8List encode() {
    final b = _header(hopPingByte, runId, seq, hopPingBytes);
    b[5] = _txByte(txPowerDbm);
    b[6] = _roleByte(role);
    return b;
  }

  /// The ping in [bytes], or null when it isn't a HOP_PING (another frame,
  /// Meshurement's ASCII `ping`, or too short). Never throws.
  static HopPing? decode(List<int> bytes) {
    if (bytes.length < hopPingMinBytes || bytes[0] != hopPingByte) {
      return null;
    }
    final runId = (bytes[1] << 8) | bytes[2];
    final seq = (bytes[3] << 8) | bytes[4];
    if (bytes.length < hopPingBytes) return HopPing(runId: runId, seq: seq);
    final tx = _toInt8(bytes[5]);
    return HopPing(
      runId: runId,
      seq: seq,
      txPowerDbm: tx == _int8Unknown ? null : tx,
      role: bytes[6] == _roleUnknown ? null : bytes[6],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HopPing &&
      other.runId == runId &&
      other.seq == seq &&
      other.txPowerDbm == txPowerDbm &&
      other.role == role;

  @override
  int get hashCode => Object.hash(runId, seq, txPowerDbm, role);

  @override
  String toString() => 'HopPing(run ${runId.toRadixString(16)}, #$seq, '
      'tx $txPowerDbm, role $role)';
}

/// The base's answer: how its radio heard one ping (the out leg), plus the
/// base's own settings, clock and position. Null fields are unknown.
class HopPong {
  final int runId;
  final int seq;

  /// Hops the ping took to the base (0 = heard directly).
  final int? hops;

  /// SNR of the ping at the base, dB in quarter-dB steps.
  final double? snrDb;

  /// RSSI of the ping at the base, dBm.
  final int? rssiDbm;

  /// Last byte of the node that relayed the ping to the base.
  final int? relayByte;
  final int? baseTxPowerDbm;
  final int? baseRole;

  /// When the base's app received the ping, ms since UTC midnight
  /// (0 .. 86 399 999), on the base's clock. See [hopTimeFromMsOfUtcDay].
  final int? baseRxMsOfDay;

  /// Base app time from receiving the ping to handing over the pong, ms.
  final int? baseProcMs;
  final double? baseLat;
  final double? baseLon;
  final HopPositionSource? baseSource;

  /// Horizontal accuracy of the base position, metres.
  final int? baseAccuracyM;

  const HopPong({
    required this.runId,
    required this.seq,
    this.hops,
    this.snrDb,
    this.rssiDbm,
    this.relayByte,
    this.baseTxPowerDbm,
    this.baseRole,
    this.baseRxMsOfDay,
    this.baseProcMs,
    this.baseLat,
    this.baseLon,
    this.baseSource,
    this.baseAccuracyM,
  });

  /// The 27-byte frame. Out-of-range values are clamped or written as
  /// unknown; a position is both coordinates or neither.
  /// Throws [ArgumentError] when [runId] or [seq] don't fit in 16 bits.
  Uint8List encode() {
    final b = _header(hopPongByte, runId, seq, hopPongBytes);
    b[5] = _known(hops) ? _clamp(hops!, 0, 254) : _hopsUnknown;
    b[6] =
        (_known(snrDb) ? _clamp(_jsRound(snrDb! * 4), -127, 127) : -128) & 0xFF;
    if (_known(rssiDbm)) {
      final r = _clamp(rssiDbm!, -128, 127);
      b[7] = (r == 0 ? -1 : r) & 0xFF; // 0 means unknown
    }
    b[8] = (relayByte ?? 0) & 0xFF;
    b[9] = _txByte(baseTxPowerDbm);
    b[10] = _roleByte(baseRole);
    final v = ByteData.sublistView(b);
    final rx = baseRxMsOfDay;
    v.setUint32(11, rx != null && rx >= 0 && rx < msPerDay ? rx : _u32Unknown);
    v.setUint16(
        15, _known(baseProcMs) ? _clamp(baseProcMs!, 0, 0xFFFE) : _u16Unknown);
    final lat = _degInt(baseLat, 90);
    final lon = _degInt(baseLon, 180);
    final both = lat != _degUnknown && lon != _degUnknown;
    v.setInt32(17, both ? lat : _degUnknown);
    v.setInt32(21, both ? lon : _degUnknown);
    b[25] = both && baseSource != null ? baseSource!.code : 0;
    b[26] = both && _known(baseAccuracyM)
        ? _clamp(baseAccuracyM!, 0, _accUnknown - 1)
        : _accUnknown;
    return b;
  }

  static int _degInt(double? deg, double max) =>
      _known(deg) && deg!.abs() <= max ? _jsRound(deg * 1e7) : _degUnknown;

  /// The pong in [bytes], or null when it isn't a HOP_PONG (another frame,
  /// or shorter than the 9-byte original). Never throws.
  static HopPong? decode(List<int> bytes) {
    if (bytes.length < hopPongMinBytes || bytes[0] != hopPongByte) {
      return null;
    }
    final runId = (bytes[1] << 8) | bytes[2];
    final seq = (bytes[3] << 8) | bytes[4];
    final snr = _toInt8(bytes[6]);
    final rssi = _toInt8(bytes[7]);
    final hops = bytes[5] == _hopsUnknown ? null : bytes[5];
    final snrDb = snr == _int8Unknown ? null : snr / 4;
    final rssiDbm = rssi == 0 ? null : rssi;
    final relay = bytes[8] == 0 ? null : bytes[8];
    if (bytes.length < hopPongBytes) {
      return HopPong(
        runId: runId,
        seq: seq,
        hops: hops,
        snrDb: snrDb,
        rssiDbm: rssiDbm,
        relayByte: relay,
      );
    }
    final v = ByteData.sublistView(
        bytes is Uint8List ? bytes : Uint8List.fromList(bytes));
    final tx = _toInt8(bytes[9]);
    final rx = v.getUint32(11);
    final proc = v.getUint16(15);
    final lat = v.getInt32(17);
    final lon = v.getInt32(21);
    final hasPos = lat != _degUnknown &&
        lon != _degUnknown &&
        lat.abs() <= 900000000 &&
        lon.abs() <= 1800000000;
    return HopPong(
      runId: runId,
      seq: seq,
      hops: hops,
      snrDb: snrDb,
      rssiDbm: rssiDbm,
      relayByte: relay,
      baseTxPowerDbm: tx == _int8Unknown ? null : tx,
      baseRole: bytes[10] == _roleUnknown ? null : bytes[10],
      baseRxMsOfDay: rx < msPerDay ? rx : null,
      baseProcMs: proc == _u16Unknown ? null : proc,
      baseLat: hasPos ? lat / 1e7 : null,
      baseLon: hasPos ? lon / 1e7 : null,
      baseSource: hasPos ? HopPositionSource.fromCode(bytes[25]) : null,
      baseAccuracyM: hasPos && bytes[26] != _accUnknown ? bytes[26] : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HopPong &&
      other.runId == runId &&
      other.seq == seq &&
      other.hops == hops &&
      other.snrDb == snrDb &&
      other.rssiDbm == rssiDbm &&
      other.relayByte == relayByte &&
      other.baseTxPowerDbm == baseTxPowerDbm &&
      other.baseRole == baseRole &&
      other.baseRxMsOfDay == baseRxMsOfDay &&
      other.baseProcMs == baseProcMs &&
      other.baseLat == baseLat &&
      other.baseLon == baseLon &&
      other.baseSource == baseSource &&
      other.baseAccuracyM == baseAccuracyM;

  @override
  int get hashCode => Object.hash(
      runId,
      seq,
      hops,
      snrDb,
      rssiDbm,
      relayByte,
      baseTxPowerDbm,
      baseRole,
      baseRxMsOfDay,
      baseProcMs,
      baseLat,
      baseLon,
      baseSource,
      baseAccuracyM);

  @override
  String toString() => 'HopPong(run ${runId.toRadixString(16)}, #$seq, '
      'hops $hops, snr $snrDb, rssi $rssiDbm, relay $relayByte, '
      'baseTx $baseTxPowerDbm, baseRole $baseRole, rx $baseRxMsOfDay, '
      'proc $baseProcMs, pos $baseLat,$baseLon $baseSource ±$baseAccuracyM)';
}

/// A HOP_PING or HOP_PONG in [bytes], or null for anything else.
Object? decodeHopFrame(List<int> bytes) =>
    HopPing.decode(bytes) ?? HopPong.decode(bytes);

/// Milliseconds since UTC midnight of [t].
int msOfUtcDay(DateTime t) {
  final ms = t.millisecondsSinceEpoch;
  return ((ms % msPerDay) + msPerDay) % msPerDay;
}

/// The full UTC time of [msOfDay] (a pong's base receive time) on the day
/// that puts it nearest [near] (the walker's send time), so a ping sent
/// just before UTC midnight and heard just after lands on the right day.
DateTime hopTimeFromMsOfUtcDay(int msOfDay, DateTime near) {
  final n = near.millisecondsSinceEpoch;
  var t = n - msOfUtcDay(near) + msOfDay;
  if (t - n > msPerDay ~/ 2) {
    t -= msPerDay;
  } else if (n - t > msPerDay ~/ 2) {
    t += msPerDay;
  }
  return DateTime.fromMillisecondsSinceEpoch(t, isUtc: true);
}

// ─── Detection: logger present or bare base ─────────────────────────────

/// Which probe to send next.
enum ProbeKind {
  /// A 0x13 HOP_PING: no receipt, answered by a base logger's pong.
  hop,

  /// Meshurement's ASCII `ping` with want_ack: the firmware's receipt.
  classic,
}

/// What [ProbeModeDetector] believes is at the base.
enum ProbeMode {
  /// The session's first HOP_PING is out; nothing known yet.
  detecting,

  /// A base logger answers pongs.
  hop,

  /// A bare base: classic pings, with a HOP_PING every few minutes in case
  /// a logger was started late.
  classic,
}

/// A mode change [ProbeModeDetector] reports.
enum ProbeModeChange {
  /// A pong arrived: logger mode from now on.
  enteredHop,

  /// The session's first HOP_PING went unanswered: classic mode.
  enteredClassic,

  /// In logger mode, after [ProbeModeDetector.lossesBeforeCheck] lost pings
  /// a classic ping got its receipt: the base radio hears us but the logger
  /// doesn't answer, so it stopped. Fall back to classic (and say so).
  loggerStopped,
}

/// Decides between the two probes (requirements §5 "Detection"). No I/O and
/// no timers: the caller asks [nextProbe], sends it, calls [sent], and
/// reports the outcome with [hopResult] or [classicResult].
///
/// - A session opens with one HOP_PING; a pong inside the window means
///   logger mode, none means classic.
/// - Classic mode sends one HOP_PING every [hopRetryInterval] (a logger
///   started late); a pong to it switches to logger mode.
/// - Logger mode, after [lossesBeforeCheck] lost pings in a row, sends one
///   classic ping: a receipt (and still no pong) means the logger stopped,
///   back to classic. No receipt either means the base is out of reach,
///   not that the logger stopped: stay in logger mode and count again.
class ProbeModeDetector {
  ProbeModeDetector({
    this.hopRetryInterval = const Duration(minutes: 5),
    this.lossesBeforeCheck = 3,
  });

  final Duration hopRetryInterval;
  final int lossesBeforeCheck;

  ProbeMode _mode = ProbeMode.detecting;
  ProbeMode get mode => _mode;

  DateTime? _lastHopSentAt;
  int _hopLossesInRow = 0;

  /// Lost pongs in a row in logger mode.
  int get hopLossesInRow => _hopLossesInRow;

  /// The probe to send at [now].
  ProbeKind nextProbe(DateTime now) {
    switch (_mode) {
      case ProbeMode.detecting:
        return ProbeKind.hop;
      case ProbeMode.hop:
        return _hopLossesInRow >= lossesBeforeCheck
            ? ProbeKind.classic
            : ProbeKind.hop;
      case ProbeMode.classic:
        final last = _lastHopSentAt;
        return last == null || now.difference(last) >= hopRetryInterval
            ? ProbeKind.hop
            : ProbeKind.classic;
    }
  }

  /// A probe of [kind] went out at [at].
  void sent(ProbeKind kind, DateTime at) {
    if (kind == ProbeKind.hop) _lastHopSentAt = at;
  }

  /// A HOP_PING's outcome: [answered] = its pong arrived inside the window
  /// (a late pong still counts as lost).
  ProbeModeChange? hopResult({required bool answered}) {
    switch (_mode) {
      case ProbeMode.detecting:
        _hopLossesInRow = 0;
        if (answered) {
          _mode = ProbeMode.hop;
          return ProbeModeChange.enteredHop;
        }
        _mode = ProbeMode.classic;
        return ProbeModeChange.enteredClassic;
      case ProbeMode.hop:
        _hopLossesInRow = answered ? 0 : _hopLossesInRow + 1;
        return null;
      case ProbeMode.classic:
        if (!answered) return null;
        _mode = ProbeMode.hop;
        _hopLossesInRow = 0;
        return ProbeModeChange.enteredHop;
    }
  }

  /// A classic ping's outcome: [receipt] = the base's own receipt arrived.
  /// In logger mode this is the check after the lost pongs.
  ProbeModeChange? classicResult({required bool receipt}) {
    if (_mode != ProbeMode.hop || _hopLossesInRow < lossesBeforeCheck) {
      return null;
    }
    _hopLossesInRow = 0;
    if (!receipt) return null;
    _mode = ProbeMode.classic;
    return ProbeModeChange.loggerStopped;
  }
}
