// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/network_queries.dart';
import 'package:mesh_analyzer/ui/widgets/network/network_providers.dart';

void main() {
  late AppDatabase db;
  late int mapId;

  Future<Session> add(String protocol) async {
    final id = await db.createSession(
        coverageMapId: mapId, mode: SessionMode.network, protocol: protocol);
    return (await db.getSessionById(id))!;
  }

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    mapId = await db.createCoverageMap(name: 'Drive', kind: MapKind.network);
  });
  tearDown(() => db.close());

  test('a one-mesh map filters nothing', () async {
    final sessions = [await add('meshtastic'), await add('meshtastic')];
    expect(networkProtocolsOf(sessions), ['meshtastic']);
    expect(networkShownProtocol(sessions, 'meshcore', 'meshcore'), isNull);
  });

  test('two meshes: the main node\'s first, the picked one when picked',
      () async {
    final tastic = await add('meshtastic');
    final core = await add('meshcore');
    final sessions = [tastic, core];
    expect(networkProtocolsOf(sessions), ['meshtastic', 'meshcore']);
    expect(networkShownProtocol(sessions, null, 'meshcore'), 'meshcore');
    expect(networkShownProtocol(sessions, null, 'meshtastic'), 'meshtastic');
    expect(networkShownProtocol(sessions, 'meshcore', 'meshtastic'),
        'meshcore');
  });
}
