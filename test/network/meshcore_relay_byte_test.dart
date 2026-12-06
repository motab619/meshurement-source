// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_test/flutter_test.dart';

import 'package:mesh_analyzer/services/live/nodes_heard.dart';
import 'package:mesh_analyzer/services/network/network_meshes.dart';
import 'package:mesh_analyzer/services/network/network_paintable.dart';
import 'package:mesh_analyzer/services/network/network_types.dart';

// A relayed MeshCore packet names its last repeater by the first byte of
// the repeater's key, which is the top byte of its node number; Meshtastic
// uses the number's last byte.
void main() {
  final t = DateTime(2026, 12, 1, 12);
  const repeater = 0x6b112233; // key starts 6b
  const companion = 0x41aabbcc;

  NetReception rx(int from, {int hops = 0, int? relay, String mesh = ''}) =>
      NetReception(
          time: t, fromNodeNum: from, hops: hops, relayNode: relay, mesh: mesh);

  test('the relay byte of a node, per mesh', () {
    expect(relayByteOfNode(repeater, meshMeshCore), 0x6b);
    expect(relayByteOfNode(repeater, meshMeshtastic), 0x33);
    expect(relayByteOfNode(repeater, ''), 0x33);
  });

  test('a MeshCore relayed packet paints for the repeater heard directly', () {
    final recs = [
      rx(repeater, mesh: meshMeshCore),
      rx(companion, hops: 1, relay: 0x6b, mesh: meshMeshCore),
    ];
    final p = NetworkPaintable.fromReceptions(recs);
    expect(p.paintsFor(recs[1]), repeater);
    // The number's last byte is not a MeshCore relay id.
    expect(p.relayFor(0x33, mesh: meshMeshCore), isNull);
    // The originator's own first byte stays ambiguous.
    expect(
        p.relayFor(0x6b, originNum: 0x6b000001, mesh: meshMeshCore), isNull);
  });

  test('Meshtastic still matches the last byte', () {
    final recs = [
      rx(repeater, mesh: meshMeshtastic),
      rx(companion, hops: 1, relay: 0x33, mesh: meshMeshtastic),
    ];
    final p = NetworkPaintable.fromReceptions(recs);
    expect(p.paintsFor(recs[1]), repeater);
    expect(p.relayFor(0x6b, mesh: meshMeshtastic), isNull);
  });

  test('a repeater heard directly is not also "seen only as a relay"', () {
    final n = NodesHeard.ofReceptions([
      rx(repeater, mesh: meshMeshCore),
      rx(companion, hops: 1, relay: 0x6b, mesh: meshMeshCore),
    ]);
    expect(n.total, 2);
    expect(n.relayOnly, 0);
  });
}
