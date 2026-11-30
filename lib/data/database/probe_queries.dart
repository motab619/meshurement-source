// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/drift.dart';

import '../../utils/constants.dart';
import 'app_database.dart';

/// The two-way probe's few writes and reads on the schema v12 columns
/// (`docs/design/test-mesh/requirements.md` §5–§6; ActiveProbeService is
/// the only caller). No schema of its own.
extension ProbeQueries on AppDatabase {
  /// The session's probe kind: `hop` once a base logger has answered,
  /// `classic` otherwise (`sessions.probe_kind`).
  Future<void> setSessionProbeKind(int sessionId, String kind) =>
      (update(sessions)..where((s) => s.id.equals(sessionId)))
          .write(SessionsCompanion(probeKind: Value(kind)));

  /// The session's run id (`sessions.run_id`), set when it had none.
  Future<void> setSessionRunId(int sessionId, int runId) =>
      (update(sessions)..where((s) => s.id.equals(sessionId)))
          .write(SessionsCompanion(runId: Value(runId)));

  /// The highest hop-probe sequence number the session has sent, or null
  /// (a resumed session carries on after it, so run id + seq stay unique).
  Future<int?> maxProbeSeq(int sessionId) async {
    final maxSeq = packetEvents.seq.max();
    final q = selectOnly(packetEvents)
      ..addColumns([maxSeq])
      ..where(packetEvents.sessionId.equals(sessionId) &
          packetEvents.direction.equals(PacketDirection.tx) &
          packetEvents.packetType.equals(PacketType.ping));
    return (await q.getSingleOrNull())?.read(maxSeq);
  }
}
