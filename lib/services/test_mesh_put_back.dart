// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'radio_backup_service.dart';
import 'radio_roles.dart';

/// What a node was in the test mesh.
enum TestMeshRole {
  mobile('Mobile node'),
  base('Base node'),
  relay('Relay node');

  final String label;
  const TestMeshRole(this.label);
}

/// One node on the "Put the test mesh back" checklist.
class PutBackEntry {
  final int nodeNum;
  final TestMeshRole role;

  /// "Relay 2 · MeshTest Relay 2", or the node's name.
  final String name;

  /// When its original settings were put back from this checklist.
  final DateTime? restoredAt;

  const PutBackEntry({
    required this.nodeNum,
    required this.role,
    required this.name,
    this.restoredAt,
  });

  bool get restored => restoredAt != null;

  PutBackEntry copyWith({String? name, TestMeshRole? role, DateTime? restoredAt}) =>
      PutBackEntry(
        nodeNum: nodeNum,
        role: role ?? this.role,
        name: name ?? this.name,
        restoredAt: restoredAt ?? this.restoredAt,
      );

  Map<String, dynamic> toJson() => {
        'node': nodeNum,
        'role': role.name,
        'name': name,
        if (restoredAt != null) 'restored': restoredAt!.millisecondsSinceEpoch,
      };

  static PutBackEntry? fromJson(Object? j) {
    if (j is! Map || j['node'] is! int) return null;
    final role = TestMeshRole.values
        .where((r) => r.name == j['role'])
        .firstOrNull;
    if (role == null) return null;
    final at = j['restored'];
    return PutBackEntry(
      nodeNum: j['node'] as int,
      role: role,
      name: j['name'] as String? ?? '',
      restoredAt: at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null,
    );
  }
}

/// The checklist behind "Put the test mesh back" (requirements §3): every
/// node that has held a role in the test mesh (mobile, base, relays), so
/// each can be connected in turn over Bluetooth and given its original
/// settings back. Restoring clears the node's role, so the checklist keeps
/// its own list (SharedPreferences): a restored or forgotten node stays on
/// it, ticked or not, until the user clears it.
class TestMeshPutBack {
  static const prefKey = 'test_mesh_put_back_v1';

  final SharedPreferences _prefs;
  TestMeshPutBack(this._prefs);

  List<PutBackEntry> get _saved {
    final raw = _prefs.getString(prefKey);
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [
        for (final j in list)
          if (PutBackEntry.fromJson(j) case final e?) e,
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save(List<PutBackEntry> list) => list.isEmpty
      ? _prefs.remove(prefKey)
      : _prefs.setString(
          prefKey, jsonEncode([for (final e in list) e.toJson()]));

  /// The nodes holding a role in [roles] now, in checklist order (mobile,
  /// base, relays). [nameOf] names a node from what the phone knows.
  static List<PutBackEntry> fromRoles(RadioRoles roles,
      {String Function(int nodeNum)? nameOf}) {
    String name(int n) => nameOf?.call(n) ?? '';
    return [
      if (roles.nodeOf(RadioRole.mobile) case final m?)
        PutBackEntry(nodeNum: m, role: TestMeshRole.mobile, name: name(m)),
      if (roles.nodeOf(RadioRole.base) case final b?)
        PutBackEntry(nodeNum: b, role: TestMeshRole.base, name: name(b)),
      for (final r in roles.relays)
        PutBackEntry(
            nodeNum: r.nodeNum,
            role: TestMeshRole.relay,
            name: r.name.isEmpty ? r.label : '${r.label} · ${r.name}'),
    ];
  }

  /// The checklist: the saved entries, updated with every node that holds
  /// a role now (a node set up again after a put-back is unticked), and
  /// saved. Call when the checklist opens, and before forgetting a relay.
  Future<List<PutBackEntry>> sync(RadioRoles roles,
      {String Function(int nodeNum)? nameOf}) async {
    final list = [..._saved];
    for (final now in fromRoles(roles, nameOf: nameOf)) {
      final at = list.indexWhere((e) => e.nodeNum == now.nodeNum);
      if (at < 0) {
        list.add(now);
      } else {
        // Still (or again) in the test mesh: not put back.
        list[at] = PutBackEntry(
            nodeNum: now.nodeNum,
            role: now.role,
            name: now.name.isEmpty ? list[at].name : now.name);
      }
    }
    list.sort((a, b) => a.role.index.compareTo(b.role.index));
    await _save(list);
    return list;
  }

  /// Tick [nodeNum] off: its original settings are back.
  Future<void> markRestored(int nodeNum, {DateTime? at}) async {
    await _save([
      for (final e in _saved)
        e.nodeNum == nodeNum ? e.copyWith(restoredAt: at ?? DateTime.now()) : e
    ]);
  }

  /// Start over (every node put back, or the list isn't wanted).
  Future<void> clear() => _prefs.remove(prefKey);

  /// The original backup of [nodeNum] among [backups], or null.
  static RadioBackup? originalFor(Iterable<RadioBackup> backups, int nodeNum) =>
      RadioBackup.originalOf(backups.where((b) => b.nodeNum == nodeNum));
}
