// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The logbook's rows in words (pure Dart).

import 'package:latlong2/latlong.dart';

import '../../../data/radio/mesh_radio.dart';
import '../../../services/live/live_reading.dart';
import '../../../services/units.dart';
import 'live_words.dart';

/// One logbook row: what the sheet prints and what VoiceOver reads.
class LogbookRow {
  final String time;
  final String label;

  /// "1st" / "again" (a packet in a recording), "reply" (to our probe),
  /// '' (idle).
  final String seen;
  final String mesh;
  final String path;
  final double? marginDb;

  /// "GOOD +14 dB", '' without a signal.
  final String margin;

  /// "3.1 mi" when the node's position is known, else ''.
  final String distance;
  final String telemetry;
  final String spoken;

  const LogbookRow({
    required this.time,
    required this.label,
    required this.seen,
    required this.mesh,
    required this.path,
    required this.marginDb,
    required this.margin,
    required this.distance,
    required this.telemetry,
    required this.spoken,
  });
}

const _distance = Distance();

/// Metres from where the phone heard [r] to [node] (the node's last known
/// position); null when either is unknown.
double? distanceToNode(LiveReading r, LatLng? node) {
  if (node == null || r.latitude == null || r.longitude == null) return null;
  return _distance.as(
      LengthUnit.Meter, LatLng(r.latitude!, r.longitude!), node);
}

LogbookRow logbookRowOf(LiveReading r, {double? distanceM, bool miles = true}) {
  final seen = r.isReply
      ? 'reply'
      : switch (r.firstThisSession) {
          true => '1st',
          false => 'again',
          null => '',
        };
  final margin = r.marginDb == null
      ? ''
      : '${bandWord(r.band!)} ${marginDbText(r.marginDb!)}';
  final distance =
      distanceM == null ? '' : formatDistance(distanceM, miles: miles);
  final tele =
      r.telemetry == null || r.telemetry!.isEmpty ? '' : r.telemetry!.snippet;
  final path = pathText(r);
  final spokenSeen = switch (seen) {
    '1st' => 'first time this recording',
    'again' => 'heard again',
    'reply' => r.kind == LiveReadingKind.linkCheckReply
        ? 'reply to a link check'
        : 'reply to a ping',
    _ => '',
  };
  final spoken = [
    hhmm(r.time),
    r.nodeLabel,
    if (spokenSeen.isNotEmpty) spokenSeen,
    if (path.isNotEmpty) path,
    r.protocol == RadioProtocol.meshcore ? 'MeshCore' : 'Meshtastic',
    if (r.marginDb != null) 'link margin ${spokenMargin(r.marginDb!)}',
    if (distance.isNotEmpty) '$distance away',
    if (tele.isNotEmpty) tele,
  ].join(', ');
  return LogbookRow(
    time: hhmm(r.time),
    label: r.nodeLabel,
    seen: seen,
    mesh: meshShortTag(r.protocol),
    path: path,
    marginDb: r.marginDb,
    margin: margin,
    distance: distance,
    telemetry: tele,
    spoken: '$spoken.',
  );
}

/// The header's plain sentence about relays seen only by their short id.
String relayOnlyExplainer(int n) => n == 1
    ? 'A relay passed packets on to you, but only the last part of its id '
        "came with them, so it isn't counted as a node."
    : 'These relays passed packets on to you, but only the last part of '
        "their id came with them, so they aren't counted as nodes.";
