// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Network Mode's "Public default" (D5): LongFast, the region kept, the
// default public channel as the only channel, in one edit.

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/admin.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/channel.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/config.pb.dart' as pb;
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;

class _AdminCapture extends MeshtasticRadio {
  final sent = <pb.AdminMessage>[];

  @override
  Future<void> sendAdmin(
    pb.AdminMessage msg, {
    Duration timeout = const Duration(seconds: 10),
    int retries = 1,
  }) async =>
      sent.add(msg);
}

_AdminCapture _radio(pb.Config_LoRaConfig_RegionCode region) => _AdminCapture()
  ..enterDemo(
    name: 'Heltec V3',
    myNodeNum: 7,
    nodeInfos: [pb.NodeInfo(num: 7)],
    lora: pb.Config_LoRaConfig(
      usePreset: true,
      modemPreset: pb.Config_LoRaConfig_ModemPreset.SHORT_TURBO,
      region: region,
      txPower: 22,
      hopLimit: 3,
      channelNum: 5,
    ),
    channelTable: [
      pb.Channel(
          index: 0,
          role: pb.Channel_Role.PRIMARY,
          settings:
              pb.ChannelSettings(name: 'MeshTest', psk: List.filled(32, 7))),
    ],
  );

void main() {
  test('LongFast, region kept, default channel only, one edit', () async {
    final r = _radio(pb.Config_LoRaConfig_RegionCode.EU_868);
    final steps = <String>[];
    await r.applyPublicDefault(onStep: steps.add);
    final sent = r.sent;
    expect(sent.first.beginEditSettings, isTrue);
    expect(sent.last.commitEditSettings, isTrue);
    final channels = sent.where((m) => m.hasSetChannel()).toList();
    expect(channels, hasLength(8));
    final primary = channels.first.setChannel;
    expect(primary.index, 0);
    expect(primary.role, pb.Channel_Role.PRIMARY);
    expect(primary.settings.name, '');
    expect(primary.settings.psk, [1]);
    for (final c in channels.skip(1)) {
      expect(c.setChannel.role, pb.Channel_Role.DISABLED);
    }
    final lora = sent.singleWhere((m) => m.hasSetConfig()).setConfig.lora;
    expect(lora.modemPreset, pb.Config_LoRaConfig_ModemPreset.LONG_FAST);
    expect(lora.region, pb.Config_LoRaConfig_RegionCode.EU_868);
    expect(lora.channelNum, 0);
    expect(lora.txPower, 22, reason: 'other LoRa settings kept');
    expect(steps.last, 'Done');
  });

  test('refuses without a region', () async {
    final r = _radio(pb.Config_LoRaConfig_RegionCode.UNSET);
    await expectLater(r.applyPublicDefault(), throwsStateError);
    expect(r.sent, isEmpty);
  });
}
