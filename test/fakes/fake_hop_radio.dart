// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:typed_data';

import 'package:mesh_analyzer/data/radio/hop_probe_radio.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/utils/constants.dart';

import 'fake_mesh_radio.dart';

/// One frame sent through [FakeHopRadio.sendHopFrame].
class SentHopFrame {
  final int packetId;
  final int to;
  final Uint8List frame;
  final int hopLimit;
  final int channel;

  SentHopFrame(this.packetId, this.to, this.frame, this.hopLimit, this.channel);
}

/// A [FakeMeshRadio] that also speaks the hop test frames.
class FakeHopRadio extends FakeMeshRadio implements HopProbeRadio {
  FakeHopRadio({super.myNodeId, super.currentPreset});

  /// Every frame sent, in order.
  final List<SentHopFrame> sentFrames = [];

  /// Called after a frame is "sent" (e.g. to push a pong back).
  void Function(SentHopFrame sent)? onHopFrame;

  /// Thrown by [sendHopFrame] when set.
  Object? sendError;

  final _failures = StreamController<HopSendFailure>.broadcast();
  int _nextHopId = 5000;

  @override
  Future<int> sendHopFrame(
    int to,
    List<int> frame, {
    required int hopLimit,
    int channel = 0,
    FutureOr<void> Function(int packetId)? beforeSend,
  }) async {
    final id = _nextHopId++;
    await beforeSend?.call(id);
    if (sendError case final e?) throw e;
    final sent =
        SentHopFrame(id, to, Uint8List.fromList(frame), hopLimit, channel);
    sentFrames.add(sent);
    onHopFrame?.call(sent);
    return id;
  }

  /// Our radio refusing frame [packetId].
  void refuse(int packetId, String reason) =>
      _failures.add(HopSendFailure(packetId, reason));

  @override
  Stream<HopSendFailure> get hopSendFailures => _failures.stream;

  @override
  int classicPingHopLimit = 1;

  @override
  int? configuredHopLimit = 3;

  @override
  int? deviceRole = 1; // CLIENT_MUTE

  @override
  String? deviceRoleName(int code) =>
      const ['CLIENT', 'CLIENT_MUTE', 'ROUTER'].elementAtOrNull(code);

  /// A hop frame [payload] from [from] to us, heard as described.
  ReceivedPacket hopPacket(
    List<int> payload, {
    required int from,
    required String type,
    int? to,
    double? snr = 4.5,
    int? rssi = -97,
    int hopStart = 1,
    int hopLimit = 1,
    int? relayNode,
    bool queued = false,
  }) =>
      ReceivedPacket(
        from: from,
        to: to ?? myNodeId,
        type: type,
        packetId: _nextHopId++,
        snr: snr,
        rssi: rssi,
        hops: hopStart > hopLimit ? hopStart - hopLimit : 0,
        hopStart: hopStart,
        hopLimit: hopLimit,
        relayNode: relayNode ?? (from & 0xFF),
        payload: Uint8List.fromList(payload),
        queued: queued,
      );

  /// Push a pong as [hopPacket] builds it.
  void pushPong(List<int> payload,
          {required int from,
          double? snr = 4.5,
          int? rssi = -97,
          int hopStart = 1,
          int hopLimit = 1,
          int? relayNode}) =>
      pushPacket(hopPacket(payload,
          from: from,
          type: PacketType.hopPong,
          snr: snr,
          rssi: rssi,
          hopStart: hopStart,
          hopLimit: hopLimit,
          relayNode: relayNode));

  @override
  Future<void> dispose() async {
    await _failures.close();
    await super.dispose();
  }
}
