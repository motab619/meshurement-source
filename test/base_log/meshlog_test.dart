// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The .meshlog file: the logger's export, imported on the walker, comes
// back row for row; the same log imported twice replaces itself; a log
// recorded here is refused.

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/data/database/app_database.dart';
import 'package:mesh_analyzer/data/database/base_log_queries.dart';
import 'package:mesh_analyzer/services/base_log/meshlog_file.dart';

import 'log_seed.dart';

void main() {
  late AppDatabase logger;
  late AppDatabase walker;

  setUp(() {
    logger = AppDatabase.forTesting(NativeDatabase.memory());
    walker = AppDatabase.forTesting(NativeDatabase.memory());
  });
  tearDown(() async {
    await logger.close();
    await walker.close();
  });

  test('file name: node and UTC date, safe characters', () async {
    final id = await seedLog(logger);
    final log = (await logger.getBaseLog(id))!;
    expect(meshlogFileName(log), 'MeshTest-Base-2026-11-20.meshlog');
  });

  test('the zip holds the manifest and four CSVs with spec names', () async {
    final id = await seedLog(logger, packetIds: [77]);
    final bytes = encodeMeshlog(await logger.getBaseLogData(id),
        appVersion: '1.0.0+9', exportedAt: DateTime.utc(2026, 11, 20, 12));
    final zip = ZipDecoder().decodeBytes(bytes);
    expect([for (final f in zip.files) f.name]..sort(), [
      'counters.csv',
      'manifest.json',
      'minutes.csv',
      'packets.csv',
      'probes.csv',
    ]);
    final manifest = jsonDecode(
        utf8.decode(zip.findFile('manifest.json')!.content as List<int>));
    expect(manifest['format'], 'meshurement-base-log');
    expect(manifest['version'], 1);
    expect(manifest['app_version'], '1.0.0+9');
    expect(manifest['base_log']['uuid'], 'log-1');
    expect(manifest['base_log']['node_id'], '!00000020');
    expect(manifest['files']['probes.csv'], 3);

    String file(String n) => utf8.decode(zip.findFile(n)!.content as List<int>);
    final packets = const LineSplitter().convert(file('packets.csv'));
    expect(packets.first.split(',').take(12), [
      'timestamp_utc',
      'from_node_num',
      'from_id',
      'to_node_num',
      'packet_type',
      'channel_index',
      'hop_count',
      'hop_start',
      'hop_limit',
      'relay',
      'rx_snr',
      'rx_rssi',
    ]);
    // Unknowns are empty cells; settings on every row.
    final encrypted = packets.firstWhere((l) => l.contains('encrypted'));
    expect(encrypted, contains(',,'));
    expect(encrypted, isNot(contains('null')));
    expect(encrypted, contains('MEDIUM_FAST'));
    expect(encrypted, contains('2026-11-20T10:06:00.000Z'));
    final probes = const LineSplitter().convert(file('probes.csv'));
    expect(probes.first, startsWith('timestamp_utc,run_id,seq,'));
    expect(probes[1], contains(',3f,'), reason: 'relay as two hex digits');
    expect(const LineSplitter().convert(file('counters.csv')).first,
        contains('num_rx_dupe'));
    expect(const LineSplitter().convert(file('minutes.csv'))[1],
        contains('encrypted=1;position=2'));
  });

  test('export → import: the same rows on the walker', () async {
    final id = await seedLog(logger, packetIds: [77]);
    final original = await logger.getBaseLogData(id);
    final bytes = encodeMeshlog(original);
    final r = await importMeshlog(walker, bytes, installId: 'walker-phone');
    expect(r.replaced, isFalse);
    final back = await walker.getBaseLogData(r.logId);
    expect(back.log.imported, isTrue);
    expect(back.log.importedAt, isNotNull);
    expect(back.log.installId, 'logger-ipad');
    expect(back.log.uuid, 'log-1');
    expect(back.log.nodeName, 'MeshTest Base');
    expect(back.log.baseLat, 33.68);
    expect(back.log.endedAt, original.log.endedAt);
    expect(back.packets, hasLength(original.packets.length));
    expect(back.probes, hasLength(3));
    final p0 = back.probes.first, o0 = original.probes.first;
    expect((p0.runId, p0.seq, p0.rxSnr, p0.relayNode, p0.processingMs),
        (o0.runId, o0.seq, o0.rxSnr, o0.relayNode, o0.processingMs));
    expect(p0.timestamp, o0.timestamp);
    final enc = back.packets.firstWhere((p) => p.packetType == 'encrypted');
    expect(enc.rxSnr, isNull);
    expect(enc.hopCount, isNull);
    expect(enc.stranger, isTrue);
    final dm = back.packets.firstWhere((p) => p.meshPacketId == 77);
    expect((dm.wantAck, dm.viaMqtt, dm.rxSnr), (true, false, -7.5));
    expect(back.counters.map((c) => c.noiseFloorDbm), [-112, -108]);
    expect(jsonDecode(back.minutes.single.typesJson),
        {'encrypted': 1, 'position': 2});
    expect(back.minutes.single.relayedPct, 0.0);
    expect(back.minutes.single.rxSnrP10, isNull);
  });

  test('importing the same log twice replaces it', () async {
    final id = await seedLog(logger, seqs: [1]);
    await importMeshlog(walker, encodeMeshlog(await logger.getBaseLogData(id)),
        installId: 'walker-phone');
    // More was recorded; shared again.
    await logger.insertBaseLogRows(probes: [
      BaseLogProbesCompanion.insert(
          logId: id,
          timestamp: DateTime.utc(2026, 11, 20, 10, 9),
          runId: 0xbeef,
          seq: 9,
          fromNodeNum: 1,
          answered: true),
    ]);
    final r = await importMeshlog(
        walker, encodeMeshlog(await logger.getBaseLogData(id)),
        installId: 'walker-phone');
    expect(r.replaced, isTrue);
    final all = await walker.watchBaseLogs().first;
    expect(all, hasLength(1));
    expect(all.single.probes, 2);
  });

  test('refuses its own log, other files and newer versions', () async {
    final id = await seedLog(logger);
    final bytes = encodeMeshlog(await logger.getBaseLogData(id));
    await expectLater(importMeshlog(logger, bytes, installId: 'x'),
        throwsA(isA<FormatException>()),
        reason: 'recorded here: already here');
    await expectLater(importMeshlog(walker, bytes, installId: 'logger-ipad'),
        throwsA(isA<FormatException>()));
    await expectLater(
        importMeshlog(walker, utf8.encode('hello'), installId: 'w'),
        throwsA(isA<FormatException>()));
    final newer = Archive()
      ..addFile(ArchiveFile.bytes(
          'manifest.json',
          utf8.encode(jsonEncode({
            'format': 'meshurement-base-log',
            'version': 2,
            'base_log': {'uuid': 'u', 'install_id': 'i'}
          }))));
    await expectLater(
        importMeshlog(walker, ZipEncoder().encode(newer), installId: 'w'),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('newer version'))));
  });
}
