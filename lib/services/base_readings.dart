// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import '../data/database/app_database.dart';

/// Which received rows are readings of the session's base (RF review
/// 2026-11-19 #1): `PacketProcessor` stores every direct (0-hop) packet a
/// session hears, from any node, and on MeshCore every RF-log advert too.
/// Only the base's own packets are "base → you" coverage; a neighbour heard
/// next to the phone is not the base's reach.
///
/// Each session's own base (`Session.baseNodeId`, schema v8) decides, the
/// map's pre-v8 base ([mapBaseNodeId]) is the fallback, and a session with
/// neither keeps every row (the old behaviour). The same rule as
/// `computeSideStats`. Display and analysis only: the stored rows are kept.
class BaseReadings {
  final Map<int, int?> _baseOf;
  final int? _fallback;

  BaseReadings(Iterable<Session> sessions, {int? mapBaseNodeId})
      : _baseOf = {for (final s in sessions) s.id: s.baseNodeId},
        _fallback = mapBaseNodeId;

  /// From a session id → base node (DB id) map already resolved.
  BaseReadings.of(Map<int, int?> baseOf)
      : _baseOf = baseOf,
        _fallback = null;

  /// Keeps everything (no session's base known).
  const BaseReadings.all()
      : _baseOf = const {},
        _fallback = null;

  /// The base node (DB id) of [sessionId], or null when unknown.
  int? baseOf(int sessionId) => _baseOf[sessionId] ?? _fallback;

  /// True unless [e] is known to come from a node other than its session's
  /// base.
  bool isBase(PacketEvent e) {
    final b = baseOf(e.sessionId);
    return b == null || e.sourceNodeId == b;
  }

  /// [events] without the rows heard from other nodes.
  List<PacketEvent> only(Iterable<PacketEvent> events) =>
      [for (final e in events) if (isBase(e)) e];
}
