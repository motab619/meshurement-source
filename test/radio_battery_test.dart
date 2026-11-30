// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/data/radio/radio_types.dart';
import 'package:mesh_analyzer/proto/meshtastic/telemetry.pb.dart' as pb;

void main() {
  final at = DateTime(2026, 11, 16);

  test('Meshtastic: a reported level is shown as it is', () {
    final b = batteryFromDeviceMetrics(
        pb.DeviceMetrics(batteryLevel: 82, voltage: 3.98),
        now: at)!;
    expect(b.percent, 82);
    expect(b.externalPower, isFalse);
    expect(b.label, '82%');
  });

  test('Meshtastic: a level above 100 means plugged in', () {
    final b =
        batteryFromDeviceMetrics(pb.DeviceMetrics(batteryLevel: 101), now: at)!;
    expect(b.externalPower, isTrue);
    expect(b.label, 'Plugged in');
  });

  test('Meshtastic: no battery fields, no reading', () {
    expect(
        batteryFromDeviceMetrics(pb.DeviceMetrics(airUtilTx: 1.0)), isNull);
  });

  test('MeshCore: volts become an "about" percentage', () {
    expect(RadioBattery.fromCellVolts(4.25, at: at).percent, 100);
    expect(RadioBattery.fromCellVolts(3.0, at: at).percent, 0);
    final mid = RadioBattery.fromCellVolts(3.95, at: at);
    expect(mid.percent, inInclusiveRange(65, 80));
    expect(mid.label, 'about ${mid.percent}% (3.95 V)');
  });
}
