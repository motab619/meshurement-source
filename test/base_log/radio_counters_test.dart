// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The node's own counters for the base log: Meshtastic LocalStats and
// MeshCore GET_STATS as one neutral RadioCounters.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshcore/meshcore_frames.dart';
import 'package:mesh_analyzer/data/radio/meshcore/meshcore_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/portnums.pbenum.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/telemetry.pb.dart' as pb;

pb.MeshPacket telemetryPacket(int from, pb.Telemetry t) => pb.MeshPacket(
      from: from,
      decoded: pb.Data(
        portnum: pb.PortNum.TELEMETRY_APP,
        payload: t.writeToBuffer(),
      ),
    );

void main() {
  const me = 100;
  final at = DateTime.utc(2026, 11, 20);

  test('own LocalStats become counters; a noise floor of 0 is unknown', () {
    final c = countersFromTelemetry(
        telemetryPacket(
            me,
            pb.Telemetry(
                localStats: pb.LocalStats(
              uptimeSeconds: 3600,
              channelUtilization: 12.5,
              airUtilTx: 1.5,
              numPacketsTx: 40,
              numPacketsRx: 900,
              numPacketsRxBad: 120,
              numRxDupe: 300,
              numTxRelay: 5,
              numTxRelayCanceled: 2,
              numTxDropped: 0,
              numOnlineNodes: 9,
              numTotalNodes: 14,
              noiseFloor: 0,
            ))),
        myNodeNum: me,
        now: at)!;
    expect(c.measuredAt, at);
    expect(c.uptimeS, 3600);
    expect(c.channelUtilPct, 12.5);
    expect(c.packetsRx, 900);
    expect(c.packetsRxBad, 120);
    expect(c.rxDupe, 300);
    expect(c.txDropped, 0, reason: 'a real 0 stays 0');
    expect(c.onlineNodes, 9);
    expect(c.noiseFloorDbm, isNull);

    final n = countersFromTelemetry(
        telemetryPacket(
            me, pb.Telemetry(localStats: pb.LocalStats(noiseFloor: -112))),
        myNodeNum: me)!;
    expect(n.noiseFloorDbm, -112);
    expect(n.packetsRx, isNull, reason: 'missing = unknown');
  });

  test('DeviceMetrics and other nodes are not counters', () {
    expect(
        countersFromTelemetry(
            telemetryPacket(
                me,
                pb.Telemetry(
                    deviceMetrics: pb.DeviceMetrics(channelUtilization: 3))),
            myNodeNum: me),
        isNull);
    expect(
        countersFromTelemetry(
            telemetryPacket(
                7, pb.Telemetry(localStats: pb.LocalStats(numPacketsRx: 1))),
            myNodeNum: me),
        isNull);
  });

  test('MeshCore GET_STATS answers become counters', () {
    final c = MeshCoreRadio.countersFromStats(
      core: MeshCoreCoreStats(Uint8List(0),
          battMilliVolts: 4000, uptimeSecs: 77, errFlags: 0, txQueueLen: 0),
      radio: MeshCoreRadioStats(Uint8List(0),
          noiseFloor: -118,
          lastRssi: -90,
          lastSnr: 5,
          txAirSecs: 1,
          rxAirSecs: 2),
      packets: MeshCorePacketStats(Uint8List(0),
          recv: 500,
          sent: 20,
          sentFlood: 10,
          sentDirect: 10,
          recvFlood: 400,
          recvDirect: 100,
          recvErrors: 33),
      channel: RadioChannelStats(
          airUtilTxPercent: 0.5, channelUtilizationPercent: 4, measuredAt: at),
      at: at,
    )!;
    expect(c.uptimeS, 77);
    expect(c.noiseFloorDbm, -118);
    expect(c.packetsRx, 500);
    expect(c.packetsRxBad, 33);
    expect(c.packetsTx, 20);
    expect(c.channelUtilPct, 4);
    expect(c.rxDupe, isNull, reason: 'MeshCore has no duplicate counter');
    expect(MeshCoreRadio.countersFromStats(at: at), isNull);
  });
}
