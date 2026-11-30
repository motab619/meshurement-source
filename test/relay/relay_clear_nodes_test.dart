// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// "Clear nodes list" keeps (favourites) the test mesh's relays, as it does
// the base.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/data/radio/meshtastic/meshtastic_radio.dart';
import 'package:mesh_analyzer/proto/meshtastic/mesh.pb.dart' as pb;
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_node.dart';
import 'package:mesh_analyzer/services/data_erase_service.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../meshtastic/fake_meshtastic_transport.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the base and every relay are kept as favourites', () async {
    SharedPreferences.setMockInitialValues({
      baseNodePrefKey: 0x20,
      RadioRoles.relaysKey:
          '[{"node":48,"name":"r1","index":1},{"node":49,"name":"r2","index":2}]',
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    final t = FakeMeshtasticTransport(myNodeNum: 0x10, nodes: [
      pb.NodeInfo(num: 0x10),
      pb.NodeInfo(num: 0x20),
      pb.NodeInfo(num: 48),
      pb.NodeInfo(num: 49),
      pb.NodeInfo(num: 0x99),
    ]);
    final radio = MeshtasticRadio(transport: t);
    await radio.connect(const RadioDescriptor(id: 'm', name: 'm'));
    addTearDown(() async {
      await radio.dispose();
      container.dispose();
      await db.close();
    });
    final service = DataEraseService(
      db: db,
      prefs: prefs,
      packets: container.read(packetProcessorProvider),
      history: container.read(signalHistoryProvider),
      sessions: container.read(sessionManagerProvider),
      radio: radio,
    );
    final r = await service.clearNodes();
    final favourites = {
      for (final m in t.localAdmin)
        if (m.hasSetFavoriteNode()) m.setFavoriteNode
    };
    expect(favourites, {0x20, 48, 49});
    expect(r.radioForgot, 1, reason: 'only the stranger');
    expect(r.baseKept, isTrue);
  });
}
