// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import ActivityKit
import Foundation

/// Live Activity data for a recording session. Shared by the Runner app
/// (which starts/updates it) and the MeshActivity widget extension (which
/// draws it in the Dynamic Island and on the lock screen).
@available(iOS 16.1, *)
struct MeshActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    /// "connected" | "reconnecting" | "disconnected"
    var link: String
    /// "in" | "out" | "unknown" | "radioLost"
    var range: String
    var snr: Double?
    var rssi: Int?
    /// Link margin (dB above the preset's decode limit, RSSI-based when
    /// SNR has stopped rising; Dart `linkMarginDb`). Optional: states from
    /// older app builds have none and the widget falls back to SNR.
    var margin: Double? = nil
    /// When a packet from the base was last received.
    var lastHeard: Date?
    var packets: Int
    var pingsOk: Int
    var pingsTotal: Int
    /// Survey (Network Mode): nodes heard on this recording, the live
    /// view's one count (`NodesHeard.total`; app builds before 1.1 sent
    /// the direct count). Nil in a Link test.
    var nodes: Int? = nil

    // Since 1.1 (live view): every field below is optional, so a state
    // encoded by an older app build still decodes (synthesized Codable
    // uses decodeIfPresent for optionals) and the widget derives what is
    // missing from `link` / `range` / `lastHeard` as before.

    /// The state word: "heard" | "waiting" | "baseLost" | "linkLost" |
    /// "gps" | "rec" | "listening" | "secondLost" (Dart
    /// `LiveActivityPhase`).
    var phase: String? = nil
    /// Start of the phase's timer: base last heard (BASE LOST), link lost
    /// since (LINK LOST), listening since (LISTENING).
    var since: Date? = nil
    /// The margin's band word ("Strong", "Good", "Weak", "Below limit").
    var band: String? = nil
    /// The app's colour for the margin (ARGB), so the colour-blind safe
    /// palette in Settings carries over.
    var marginColor: Int? = nil
    /// Survey: the last node heard (name, else its short id) and how
    /// ("direct", "via relay"), its mesh tag when two meshes record.
    var lastName: String? = nil
    var lastHow: String? = nil
    var lastMesh: String? = nil
    /// Survey: "17 nodes (5 direct)" (`NodesHeard.label`) and the direct
    /// part on its own.
    var nodesLabel: String? = nil
    var nodesDirect: Int? = nil
    /// Survey with a second node: both meshes' tags ("MESHTASTIC",
    /// "MESHCORE"); nil with one node.
    var mainMesh: String? = nil
    var secondMesh: String? = nil
  }

  var sessionName: String
  var baseName: String
  /// The range setting's display name ("Medium Fast"), never a raw id.
  var preset: String
  /// "Pings" (Meshtastic) or "Link checks" (MeshCore); nil from older
  /// app builds.
  var probeLabel: String?
  /// "network" for a Network Mode drive (no base: nodes heard, last direct
  /// signal, packets); nil or "base" otherwise.
  var mode: String? = nil

  var isNetwork: Bool { mode == "network" }
}
