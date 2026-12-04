// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import SwiftUI

#if os(iOS)
import ActivityKit
import WidgetKit
#endif

// The session's Live Activity (live view 1.1): the same living element as
// the Live screen, in the front panel's look (dark face, cyan LCD, orange
// accent), on the lock screen, in the Dynamic Island and, on iOS 18+, in
// the small family that the CarPlay Dashboard (iOS 26+) and the Apple
// Watch Smart Stack show.
//
// Link test: BASE HEARD / BASE LOST / LINK LOST / GPS…, the link margin as
// a meter with its band word ("GOOD +14"), "heard 8 sec ago", pings 9/10.
// Survey: REC / LISTENING / LINK LOST, the last node heard and how, its
// age, "17 nodes (5 direct)", the second node's mesh as a tag.
//
// Every timer is drawn by the system (`Text(timerInterval:)`,
// `Text(_:style: .relative)`), so the app only pushes on a change.
//
// The views take a `MeshGlance` (plain values), not ActivityKit types, so
// the part below `#endif` also builds on macOS for the snapshot harness.

#if os(iOS)
@main
struct MeshActivityBundle: WidgetBundle {
  var body: some Widget {
    MeshLiveActivity()
  }
}

struct MeshLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: MeshActivityAttributes.self) { context in
      ActivityFamilyView(glance: MeshGlance(context))
        .activityBackgroundTint(Panel.face)
        .activitySystemActionForegroundColor(Panel.display)
    } dynamicIsland: { context in
      let g = MeshGlance(context)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          IslandLeading(glance: g)
        }
        DynamicIslandExpandedRegion(.trailing) {
          IslandTrailing(glance: g)
        }
        DynamicIslandExpandedRegion(.bottom) {
          IslandBottom(glance: g)
        }
      } compactLeading: {
        PhaseIcon(glance: g)
      } compactTrailing: {
        CompactNumber(glance: g)
      } minimal: {
        MinimalView(glance: g)
      }
      .keylineTint(g.phaseColor)
    }
    .smallFamilyIfAvailable()
  }
}

extension WidgetConfiguration {
  /// The small family (CarPlay Dashboard, Apple Watch Smart Stack) exists
  /// from iOS 18; before that the configuration is unchanged.
  func smallFamilyIfAvailable() -> some WidgetConfiguration {
    if #available(iOS 18.0, *) {
      return self.supplementalActivityFamilies([.small])
    } else {
      return self
    }
  }
}

/// Lock screen / banner, or the small family where the system asks for it.
struct ActivityFamilyView: View {
  let glance: MeshGlance

  var body: some View {
    if #available(iOS 18.0, *) {
      FamilySwitch(glance: glance)
    } else {
      LockScreenView(glance: glance)
    }
  }
}

@available(iOS 18.0, *)
struct FamilySwitch: View {
  let glance: MeshGlance
  @Environment(\.activityFamily) private var family

  var body: some View {
    if family == .small {
      SmallView(glance: glance)
    } else {
      // The car still showed only "● REC" with the small family in place
      // (photo, drive of 2026-11-30): it looks like CarPlay drew the lock
      // screen layout into a strip and cut the rest off. When the lock
      // screen layout doesn't fit the height offered, fall back to the
      // one-line strip. Height only: the lock screen layout's relative
      // time ("heard 12 sec ago") has an unbounded ideal width, so a check
      // of both axes never accepted it and the lock screen itself showed
      // the one-line strip (device, 2026-12-03).
      ViewThatFits(in: .vertical) {
        LockScreenView(glance: glance)
        SmallOneLine(glance: glance)
      }
    }
  }
}

extension MeshGlance {
  init(_ context: ActivityViewContext<MeshActivityAttributes>) {
    let s = context.state
    let a = context.attributes
    self.init(
      survey: a.isNetwork,
      link: s.link,
      range: s.range,
      phaseName: s.phase,
      since: s.since,
      snr: s.snr,
      margin: s.margin,
      band: s.band,
      marginARGB: s.marginColor,
      lastHeard: s.lastHeard,
      pingsOk: s.pingsOk,
      pingsTotal: s.pingsTotal,
      probeLabel: a.probeLabel ?? "Pings",
      lastName: s.lastName,
      lastHow: s.lastHow,
      lastMesh: s.lastMesh,
      nodes: s.nodes,
      nodesLabel: s.nodesLabel,
      mainMesh: s.mainMesh,
      secondMesh: s.secondMesh,
      sessionName: a.sessionName,
      baseName: a.baseName,
      preset: a.preset,
      stale: context.isStale
    )
  }
}

// ─── Previews (Xcode canvas) ─────────────────────────────────────────

@available(iOS 17.0, *)
private extension MeshActivityAttributes {
  static let linkTest = MeshActivityAttributes(
    sessionName: "Cove drive", baseName: "Cove base", preset: "Medium Fast",
    probeLabel: "Pings", mode: "base")
  static let surveyDrive = MeshActivityAttributes(
    sessionName: "Dual first try", baseName: "", preset: "Long Fast",
    probeLabel: "Pings", mode: "network")
}

@available(iOS 17.0, *)
private extension MeshActivityAttributes.ContentState {
  static let heard = Self(
    link: "connected", range: "in", snr: 6.5, rssi: -92, margin: 14.2,
    lastHeard: Date().addingTimeInterval(-8), packets: 0, pingsOk: 9,
    pingsTotal: 10, phase: "heard", band: "Good")
  static let baseLost = Self(
    link: "connected", range: "out", snr: 6.5, rssi: -92, margin: 14.2,
    lastHeard: Date().addingTimeInterval(-130), packets: 0, pingsOk: 9,
    pingsTotal: 13, phase: "baseLost",
    since: Date().addingTimeInterval(-130), band: "Good")
  static let linkLost = Self(
    link: "reconnecting", range: "radioLost", lastHeard: nil, packets: 0,
    pingsOk: 9, pingsTotal: 10, phase: "linkLost",
    since: Date().addingTimeInterval(-20))
  /// As an app build before 1.1 encoded it: no phase, no band.
  static let legacy = Self(
    link: "connected", range: "in", snr: -4.0, rssi: -110, margin: nil,
    lastHeard: Date().addingTimeInterval(-30), packets: 41, pingsOk: 3,
    pingsTotal: 4)
  static let rec = Self(
    link: "connected", range: "unknown", snr: -3, rssi: -110, margin: 4.5,
    lastHeard: Date().addingTimeInterval(-40), packets: 0, pingsOk: 0,
    pingsTotal: 0, nodes: 17, phase: "rec", band: "Weak",
    lastName: "Cedar Roof Node", lastHow: "via relay",
    nodesLabel: "17 nodes (5 direct)", nodesDirect: 5)
  static let listening = Self(
    link: "connected", range: "unknown", lastHeard: nil, packets: 0,
    pingsOk: 0, pingsTotal: 0, nodes: 0, phase: "listening",
    since: Date().addingTimeInterval(-604), nodesLabel: "0 nodes",
    nodesDirect: 0)
  static let twoNodes = Self(
    link: "connected", range: "unknown", snr: 2, rssi: -101, margin: 11,
    lastHeard: Date().addingTimeInterval(-12), packets: 0, pingsOk: 0,
    pingsTotal: 0, nodes: 9, phase: "rec", band: "Good",
    lastName: "Repeater 7e78", lastHow: "direct", lastMesh: "MESHCORE",
    nodesLabel: "9 nodes (3 direct)", nodesDirect: 3,
    mainMesh: "MESHTASTIC", secondMesh: "MESHCORE")
}

@available(iOS 17.0, *)
#Preview("Link test", as: .content, using: MeshActivityAttributes.linkTest) {
  MeshLiveActivity()
} contentStates: {
  MeshActivityAttributes.ContentState.heard
  MeshActivityAttributes.ContentState.baseLost
  MeshActivityAttributes.ContentState.linkLost
  MeshActivityAttributes.ContentState.legacy
}

@available(iOS 17.0, *)
#Preview("Survey", as: .content, using: MeshActivityAttributes.surveyDrive) {
  MeshLiveActivity()
} contentStates: {
  MeshActivityAttributes.ContentState.rec
  MeshActivityAttributes.ContentState.listening
  MeshActivityAttributes.ContentState.twoNodes
}

@available(iOS 17.0, *)
#Preview("Island expanded", as: .dynamicIsland(.expanded),
         using: MeshActivityAttributes.linkTest) {
  MeshLiveActivity()
} contentStates: {
  MeshActivityAttributes.ContentState.heard
  MeshActivityAttributes.ContentState.baseLost
}

@available(iOS 17.0, *)
#Preview("Island compact", as: .dynamicIsland(.compact),
         using: MeshActivityAttributes.surveyDrive) {
  MeshLiveActivity()
} contentStates: {
  MeshActivityAttributes.ContentState.rec
  MeshActivityAttributes.ContentState.listening
}

@available(iOS 17.0, *)
#Preview("Island minimal", as: .dynamicIsland(.minimal),
         using: MeshActivityAttributes.linkTest) {
  MeshLiveActivity()
} contentStates: {
  MeshActivityAttributes.ContentState.heard
  MeshActivityAttributes.ContentState.linkLost
}

@available(iOS 18.0, *)
#Preview("Small (CarPlay, Watch)") {
  VStack(spacing: 12) {
    SmallView(glance: MeshGlance.sample(.heard))
    SmallView(glance: MeshGlance.sample(.baseLost))
    SmallView(glance: MeshGlance.sample(.rec))
    SmallView(glance: MeshGlance.sample(.listening))
  }
  .padding()
  .background(Color.black)
}
#endif

// ─── Model ───────────────────────────────────────────────────────────

/// What every layout shows, from one ContentState (new or old).
struct MeshGlance {
  enum Phase: String {
    case heard, waiting, baseLost, linkLost, gps, rec, listening, secondLost
  }

  var survey: Bool
  var phase: Phase
  /// Start of the phase's timer, when it has one.
  var since: Date?
  var reconnecting: Bool
  var snr: Double?
  var margin: Double?
  var band: String?
  var marginColor: Color
  var lastHeard: Date?
  var pingsOk: Int
  var pingsTotal: Int
  var probeLabel: String
  var lastName: String?
  var lastHow: String?
  var lastMesh: String?
  var nodes: Int
  var nodesLabel: String
  var mainMesh: String?
  var secondMesh: String?
  var sessionName: String
  var baseName: String
  var preset: String
  var stale: Bool

  init(
    survey: Bool, link: String, range: String, phaseName: String?,
    since: Date?, snr: Double?, margin: Double?, band: String?,
    marginARGB: Int?, lastHeard: Date?, pingsOk: Int, pingsTotal: Int,
    probeLabel: String, lastName: String?, lastHow: String?,
    lastMesh: String?, nodes: Int?, nodesLabel: String?, mainMesh: String?,
    secondMesh: String?, sessionName: String, baseName: String,
    preset: String, stale: Bool
  ) {
    self.survey = survey
    self.reconnecting = link == "reconnecting"
    self.snr = snr
    self.margin = margin
    self.lastHeard = lastHeard
    self.pingsOk = pingsOk
    self.pingsTotal = pingsTotal
    self.probeLabel = probeLabel
    self.lastName = lastName
    self.lastHow = lastHow
    self.lastMesh = lastMesh
    let count = nodes ?? 0
    self.nodes = count
    self.nodesLabel = nodesLabel ?? "\(count) \(count == 1 ? "node" : "nodes")"
    self.mainMesh = mainMesh
    self.secondMesh = secondMesh
    self.sessionName = sessionName
    self.baseName = baseName
    self.preset = preset
    self.stale = stale

    // States from app builds before 1.1 have no phase: derive it as the
    // old widget did.
    let linkDown = link != "connected" || range == "radioLost"
    if let p = phaseName.flatMap(Phase.init(rawValue:)) {
      self.phase = p
      self.since = since
    } else if linkDown {
      self.phase = .linkLost
      self.since = nil
    } else if survey {
      self.phase = lastHeard == nil ? .listening : .rec
      self.since = nil
    } else if range == "out" {
      self.phase = .baseLost
      self.since = lastHeard
    } else {
      self.phase = range == "in" || lastHeard != nil ? .heard : .waiting
      self.since = nil
    }

    self.band = band ?? margin.map(MeshGlance.bandName)
    if let argb = marginARGB {
      self.marginColor = Color(argb: argb)
    } else if let m = margin {
      self.marginColor = MeshGlance.rampColor(margin: m)
    } else if let snr {
      // The oldest builds: rough absolute SNR steps.
      self.marginColor = snr >= 5 ? .green : snr >= -5 ? .yellow
        : snr >= -12 ? .orange : .red
    } else {
      self.marginColor = Panel.segmentOff
    }
  }

  // ─── Words ─────────────────────────────────────────────

  var word: String {
    switch phase {
    case .heard: return "BASE HEARD"
    case .waiting: return "WAITING"
    case .baseLost: return "BASE LOST"
    case .linkLost: return "LINK LOST"
    case .gps: return "GPS…"
    case .rec: return "REC"
    case .listening: return "LISTENING"
    case .secondLost: return "2ND LOST"
    }
  }

  /// One line under the word when something is wrong.
  var trouble: String? {
    switch phase {
    case .linkLost:
      return reconnecting ? "Reconnecting over Bluetooth"
        : "Bluetooth link lost"
    case .gps: return "Waiting for GPS"
    case .baseLost: return "Base node not heard"
    case .secondLost: return "Second node's link lost"
    default: return nil
    }
  }

  var isTrouble: Bool {
    switch phase {
    case .linkLost, .gps, .baseLost, .secondLost: return true
    default: return false
    }
  }

  /// "GOOD +14" (band word in caps, margin rounded, sign always).
  var bandText: String? {
    guard let margin else { return nil }
    let b = (band ?? MeshGlance.bandName(margin)).uppercased()
    return "\(b) \(MeshGlance.signed(margin))"
  }

  var marginShort: String? { margin.map(MeshGlance.signed) }

  var pingsText: String { pingsTotal > 0 ? "\(pingsOk)/\(pingsTotal)" : "–" }

  /// "via relay" / "direct" (the name tail-truncates beside it).
  var howText: String? {
    guard let lastHow, !lastHow.isEmpty else { return nil }
    return lastHow
  }

  var meshTags: String? {
    guard let mainMesh, let secondMesh else { return nil }
    return "\(mainMesh) + \(secondMesh)"
  }

  var modeTag: String { survey ? "SURVEY" : "LINK TEST" }

  /// The meter's fill, 0…1: margin −10 dB … +40 dB.
  var meterFraction: Double {
    guard let margin else { return 0 }
    return min(max((margin + 10) / 50, 0), 1)
  }

  // ─── Colours ───────────────────────────────────────────

  /// Quiet when normal (the LCD's cyan), amber and red for trouble.
  var phaseColor: Color {
    switch phase {
    case .heard, .rec: return Panel.display
    case .waiting, .listening: return Panel.displayDim
    case .baseLost, .secondLost: return Panel.amber
    case .linkLost, .gps: return Panel.danger
    }
  }

  var phaseSymbol: String {
    switch phase {
    case .heard, .rec: return "circle.fill"
    case .waiting, .listening: return "circle.dotted"
    case .baseLost, .secondLost: return "exclamationmark.triangle.fill"
    case .linkLost: return "antenna.radiowaves.left.and.right.slash"
    case .gps: return "location.slash.fill"
    }
  }

  /// The base is lost: the meter keeps the last reading, dimmed.
  var meterDimmed: Bool { phase != .heard }

  static func bandName(_ m: Double) -> String {
    m >= 20 ? "Strong" : m >= 10 ? "Good" : m >= 0 ? "Weak" : "Below limit"
  }

  static func signed(_ m: Double) -> String {
    let r = Int(m.rounded())
    return r >= 0 ? "+\(r)" : "\(r)"
  }

  /// Dart `SignalColorMapper.fromMargin` (default palette): red at 0 dB,
  /// yellow at 10, green from 20.
  static func rampColor(margin: Double) -> Color {
    let t = min(max(margin / 20, 0), 1)
    let red = (0xC0, 0x39, 0x2B), yellow = (0xF1, 0xC4, 0x0F),
      green = (0x27, 0xAE, 0x60)
    func lerp(_ a: (Int, Int, Int), _ b: (Int, Int, Int), _ k: Double) -> Color {
      Color(
        red: (Double(a.0) + (Double(b.0) - Double(a.0)) * k) / 255,
        green: (Double(a.1) + (Double(b.1) - Double(a.1)) * k) / 255,
        blue: (Double(a.2) + (Double(b.2) - Double(a.2)) * k) / 255)
    }
    return t > 0.5 ? lerp(yellow, green, (t - 0.5) * 2) : lerp(red, yellow, t * 2)
  }
}

extension MeshGlance {
  /// Sample states for previews and the snapshot harness.
  static func sample(_ phase: Phase, two: Bool = false, now: Date = Date()) -> MeshGlance {
    let survey = [.rec, .listening, .secondLost].contains(phase)
      || (phase == .linkLost && two)
    let lost = phase == .baseLost
    return MeshGlance(
      survey: survey,
      link: phase == .linkLost ? "reconnecting" : "connected",
      range: lost ? "out" : survey ? "unknown" : "in",
      phaseName: phase.rawValue,
      since: phase == .baseLost ? now.addingTimeInterval(-130)
        : phase == .listening ? now.addingTimeInterval(-604)
        : phase == .linkLost ? now.addingTimeInterval(-20) : nil,
      snr: survey ? -3 : 6.5,
      margin: phase == .listening ? nil : survey ? (two ? 11 : 4.5) : 14.2,
      band: nil, marginARGB: nil,
      lastHeard: phase == .listening ? nil
        : now.addingTimeInterval(lost ? -130 : survey ? -40 : -8),
      pingsOk: 9, pingsTotal: lost ? 13 : 10, probeLabel: "Pings",
      lastName: survey && phase != .listening
        ? (two ? "Repeater 7e78" : "Cedar Roof Weather Station Node") : nil,
      lastHow: survey && phase != .listening ? (two ? "direct" : "via relay") : nil,
      lastMesh: two ? "MESHCORE" : nil,
      nodes: survey ? (phase == .listening ? 0 : 17) : nil,
      nodesLabel: survey ? (phase == .listening ? "0 nodes" : "17 nodes (5 direct)") : nil,
      mainMesh: two ? "MESHTASTIC" : nil, secondMesh: two ? "MESHCORE" : nil,
      sessionName: survey ? "Dual first try" : "Cove drive",
      baseName: survey ? "" : "Cove base",
      preset: survey ? "Long Fast" : "Medium Fast",
      stale: false)
  }
}

// ─── Palette (lib/ui/panel/panel_colors.dart, dark) ──────────────────

enum Panel {
  static let face = Color(argb: 0xFF16_171C)
  static let lcd = Color(argb: 0xFF06_221F)
  static let lcdEdge = Color(argb: 0xFF0E_3A35)
  static let display = Color(argb: 0xFF39_E6D2)
  static let displayDim = Color(argb: 0xFF23_B8A8)
  static let segmentOff = Color(argb: 0xFF0F_4A44)
  static let accent = Color(argb: 0xFFFF_7A1A)
  static let amber = Color(argb: 0xFFFF_8A33)
  static let danger = Color(argb: 0xFFE2_473E)
  static let legend = Color(argb: 0xFFE9_E4D4)
  static let silkscreen = Color(argb: 0xFF9A_9788)
  static let muted = Color(argb: 0xFF75_736A)
}

extension Color {
  init(argb: Int) {
    let v = UInt32(truncatingIfNeeded: argb)
    self.init(
      .sRGB,
      red: Double((v >> 16) & 0xFF) / 255,
      green: Double((v >> 8) & 0xFF) / 255,
      blue: Double(v & 0xFF) / 255,
      opacity: Double((v >> 24) & 0xFF) / 255)
  }
}

// ─── Parts ───────────────────────────────────────────────────────────

/// A count-up timer from [since] ("2:10"), drawn by the system.
struct UpTimer: View {
  let since: Date

  var body: some View {
    Text(timerInterval: since...Date.distantFuture, countsDown: false)
      .monospacedDigit()
  }
}

/// The state word with its symbol (shape as well as colour).
struct PhaseLabel: View {
  let glance: MeshGlance
  var size: CGFloat = 17

  var body: some View {
    HStack(spacing: 5) {
      Image(systemName: glance.phaseSymbol)
        .font(.system(size: size * 0.7, weight: .bold))
      Text(glance.word)
        .font(.system(size: size, weight: .heavy))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .foregroundStyle(glance.phaseColor)
    .accessibilityElement(children: .combine)
  }
}

struct PhaseIcon: View {
  let glance: MeshGlance

  var body: some View {
    Image(systemName: glance.phaseSymbol)
      .font(.system(size: 12, weight: .bold))
      .foregroundStyle(glance.phaseColor)
      .accessibilityLabel(glance.word)
  }
}

/// A segmented LCD meter: lit segments in the margin colour, unlit ones
/// in the LCD's off colour.
struct SegmentMeter: View {
  let glance: MeshGlance
  var segments = 16
  var height: CGFloat = 12

  var body: some View {
    let lit = Int((glance.meterFraction * Double(segments)).rounded())
    let colour = glance.meterDimmed ? glance.marginColor.opacity(0.35)
      : glance.marginColor
    // No notches under the segments: three 1 pt marks at the band edges
    // read as stray pixels (Andy, 2026-12-03).
    HStack(spacing: 2) {
      ForEach(0..<segments, id: \.self) { i in
        RoundedRectangle(cornerRadius: 1.5)
          .fill(i < lit ? colour : Panel.segmentOff)
      }
    }
    .frame(height: height)
    .accessibilityHidden(true)
  }
}

/// "GOOD +14" in the margin colour, "dB" small; the band word is always
/// there so colour is never the only cue.
struct BandReadout: View {
  let glance: MeshGlance
  var size: CGFloat = 17

  var body: some View {
    if let text = glance.bandText {
      HStack(alignment: .firstTextBaseline, spacing: 2) {
        Text(text)
          .font(.system(size: size, weight: .bold, design: .monospaced))
          .foregroundStyle(glance.meterDimmed
            ? Panel.displayDim : glance.marginColor)
        Text("dB")
          .font(.system(size: size * 0.6, weight: .semibold))
          .foregroundStyle(Panel.displayDim)
      }
      .lineLimit(1)
      .minimumScaleFactor(0.7)
    } else if let snr = glance.snr {
      // A state from an app build before link margins: its SNR.
      Text(String(format: "SNR %.1f", snr))
        .font(.system(size: size, weight: .bold, design: .monospaced))
        .foregroundStyle(glance.marginColor)
        .lineLimit(1)
    } else {
      Text("NO READING")
        .font(.system(size: size * 0.8, weight: .bold, design: .monospaced))
        .foregroundStyle(Panel.displayDim)
    }
  }
}

/// The LCD inset of the lock screen.
struct LcdInset<Content: View>: View {
  @ViewBuilder var content: Content

  var body: some View {
    content
      .padding(.horizontal, 10)
      .padding(.vertical, 8)
      .background(
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(Panel.lcd)
          .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
              .stroke(Panel.lcdEdge, lineWidth: 1)))
  }
}

/// A small silkscreen label ("PINGS", "SURVEY").
struct Silk: View {
  let text: String

  var body: some View {
    Text(text)
      .font(.system(size: 10, weight: .semibold))
      .kerning(0.8)
      .foregroundStyle(Panel.silkscreen)
      .lineLimit(1)
  }
}

/// "Cedar Roof · via relay": the name tail-truncates, "via relay" stays.
struct LastNodeLine: View {
  let glance: MeshGlance
  var size: CGFloat = 15

  var body: some View {
    HStack(spacing: 4) {
      if let mesh = glance.lastMesh {
        Text(mesh == "MESHCORE" ? "MC" : "MT")
          .font(.system(size: size * 0.6, weight: .bold))
          .padding(.horizontal, 3)
          .overlay(RoundedRectangle(cornerRadius: 3)
            .stroke(Panel.displayDim, lineWidth: 1))
          .foregroundStyle(Panel.displayDim)
          .accessibilityLabel(mesh)
      }
      Text(glance.lastName ?? "")
        .font(.system(size: size, weight: .bold))
        .foregroundStyle(glance.phase == .listening ? Panel.displayDim : Panel.display)
        .lineLimit(1)
        .truncationMode(.tail)
        .layoutPriority(1)
      if let how = glance.howText {
        Text("· \(how)")
          .font(.system(size: size * 0.85, weight: .medium))
          .foregroundStyle(Panel.displayDim)
          .lineLimit(1)
          .fixedSize()
      }
    }
  }
}

// ─── Lock screen / banner ────────────────────────────────────────────

struct LockScreenView: View {
  let glance: MeshGlance

  var body: some View {
    let g = glance
    VStack(alignment: .leading, spacing: 7) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        PhaseLabel(glance: g, size: 18)
        if let since = g.since {
          UpTimer(since: since)
            .font(.system(size: 18, weight: .bold, design: .monospaced))
            .foregroundStyle(g.phaseColor)
            .frame(maxWidth: 80, alignment: .leading)
        }
        Spacer(minLength: 4)
        VStack(alignment: .trailing, spacing: 0) {
          Silk(text: g.modeTag)
          if !g.preset.isEmpty {
            Text(g.preset).font(.system(size: 11)).foregroundStyle(Panel.muted)
              .lineLimit(1)
          }
        }
      }

      LcdInset {
        if g.survey { surveyLcd } else { linkLcd }
      }

      // A trouble line wins the footer whole; otherwise the session (and
      // the meshes, or the base).
      HStack(spacing: 6) {
        if g.stale {
          Text("Not updating").foregroundStyle(Panel.amber).fixedSize()
        } else if let trouble = g.trouble {
          Text(trouble).foregroundStyle(g.phaseColor).fixedSize()
        } else {
          Text(footer).lineLimit(1).truncationMode(.tail)
        }
        Spacer(minLength: 0)
      }
      .font(.system(size: 11))
      .foregroundStyle(Panel.muted)
    }
    .padding(14)
    .opacity(g.stale ? 0.6 : 1)
  }

  private var footer: String {
    let g = glance
    if g.survey {
      if let tags = g.meshTags { return "\(g.sessionName) · \(tags)" }
      return g.sessionName
    }
    return g.baseName.isEmpty ? g.sessionName : "\(g.sessionName) · \(g.baseName)"
  }

  @ViewBuilder private var linkLcd: some View {
    let g = glance
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .center, spacing: 10) {
        SegmentMeter(glance: g)
        BandReadout(glance: g, size: 18)
          .fixedSize()
      }
      HStack(alignment: .firstTextBaseline) {
        if let heard = g.lastHeard {
          // One Text: a relative time on its own takes all the width
          // offered, which pushed "ago" to the far side (device,
          // 2026-12-03).
          (Text(g.phase == .heard ? "heard " : "last heard ")
            + Text(heard, style: .relative)
            + Text(" ago"))
          .monospacedDigit()
          .font(.system(size: 13, weight: .medium))
          .foregroundStyle(Panel.displayDim)
          .lineLimit(1)
        } else {
          Text("base not heard yet")
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Panel.displayDim)
        }
        Spacer(minLength: 4)
        Silk(text: g.probeLabel.uppercased())
        Text(g.pingsText)
          .font(.system(size: 16, weight: .bold, design: .monospaced))
          .foregroundStyle(Panel.display)
      }
    }
  }

  @ViewBuilder private var surveyLcd: some View {
    let g = glance
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        if g.lastName != nil {
          LastNodeLine(glance: g, size: 16)
          Spacer(minLength: 4)
          if let heard = g.lastHeard, g.phase != .listening {
            UpTimer(since: heard)
              .font(.system(size: 16, weight: .bold, design: .monospaced))
              .foregroundStyle(Panel.display)
              .frame(maxWidth: 70, alignment: .trailing)
          }
        } else if let heard = g.lastHeard, g.phase != .listening {
          // A state from an app build before 1.1: no node name.
          Text("last packet")
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(Panel.display)
          Spacer(minLength: 4)
          UpTimer(since: heard)
            .font(.system(size: 16, weight: .bold, design: .monospaced))
            .foregroundStyle(Panel.display)
            .frame(maxWidth: 70, alignment: .trailing)
        } else {
          Text("nothing heard yet")
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(Panel.displayDim)
          Spacer(minLength: 4)
        }
      }
      HStack(alignment: .firstTextBaseline) {
        Text(g.nodesLabel)
          .font(.system(size: 14, weight: .bold, design: .monospaced))
          .foregroundStyle(g.nodes == 0 ? Panel.displayDim : Panel.display)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
        Spacer(minLength: 4)
        if let band = g.bandText, g.phase != .listening {
          Text(band)
            .font(.system(size: 12, weight: .bold, design: .monospaced))
            .foregroundStyle(g.marginColor)
        }
      }
    }
  }
}

// ─── Dynamic Island ──────────────────────────────────────────────────

struct IslandLeading: View {
  let glance: MeshGlance

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      PhaseLabel(glance: glance, size: 15)
      Silk(text: glance.modeTag)
    }
    .padding(.leading, 4)
  }
}

struct IslandTrailing: View {
  let glance: MeshGlance

  var body: some View {
    let g = glance
    VStack(alignment: .trailing, spacing: 2) {
      if let since = g.since {
        UpTimer(since: since)
          .font(.system(size: 17, weight: .bold, design: .monospaced))
          .foregroundStyle(g.phaseColor)
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 70, alignment: .trailing)
        Silk(text: g.phase == .listening ? "QUIET" : "SINCE")
      } else if g.survey {
        Text("\(g.nodes)")
          .font(.system(size: 17, weight: .bold, design: .monospaced))
          .foregroundStyle(Panel.display)
        Silk(text: g.nodes == 1 ? "NODE" : "NODES")
      } else {
        Text(g.pingsText)
          .font(.system(size: 17, weight: .bold, design: .monospaced))
          .foregroundStyle(Panel.display)
        Silk(text: g.probeLabel.uppercased())
      }
    }
    .padding(.trailing, 4)
  }
}

/// The expanded island's lower corners are round: its last line of text
/// sits this much further in, or the first and last letters are cut
/// (device, 2026-12-03: "heard" lost half its h).
let islandCornerInset: CGFloat = 12

struct IslandBottom: View {
  let glance: MeshGlance

  var body: some View {
    let g = glance
    if g.survey {
      VStack(alignment: .leading, spacing: 4) {
        HStack(alignment: .firstTextBaseline) {
          if g.lastName != nil {
            LastNodeLine(glance: g, size: 14)
            Spacer(minLength: 4)
            if let heard = g.lastHeard, g.phase != .listening {
              UpTimer(since: heard)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(Panel.display)
                .frame(maxWidth: 60, alignment: .trailing)
            }
          } else if let heard = g.lastHeard, g.phase != .listening {
            Text("last packet")
              .font(.system(size: 14, weight: .bold))
              .foregroundStyle(Panel.display)
            Spacer(minLength: 4)
            UpTimer(since: heard)
              .font(.system(size: 14, weight: .bold, design: .monospaced))
              .foregroundStyle(Panel.display)
              .frame(maxWidth: 60, alignment: .trailing)
          } else {
            Text("nothing heard yet")
              .font(.system(size: 14, weight: .medium))
              .foregroundStyle(Panel.displayDim)
            Spacer()
          }
        }
        HStack {
          Text(g.nodesLabel)
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundStyle(Panel.displayDim)
          Spacer()
          if let tags = g.meshTags { Silk(text: tags) }
        }
        .padding(.horizontal, islandCornerInset)
      }
      .padding(.horizontal, 4)
    } else {
      VStack(spacing: 4) {
        HStack(spacing: 10) {
          SegmentMeter(glance: g, segments: 14, height: 10)
          BandReadout(glance: g, size: 15).fixedSize()
        }
        HStack {
          if let heard = g.lastHeard {
            (Text(g.phase == .heard ? "heard " : "last heard ")
              + Text(heard, style: .relative)
              + Text(" ago"))
            .monospacedDigit()
            .lineLimit(1)
          } else {
            Text("base not heard yet")
          }
          Spacer()
          Text(g.baseName).lineLimit(1)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(Panel.displayDim)
        .padding(.horizontal, islandCornerInset)
      }
      .padding(.horizontal, 4)
    }
  }
}

/// Compact trailing: the one number (margin in a Link test, node count in
/// a Survey), or a word when there is trouble.
struct CompactNumber: View {
  let glance: MeshGlance

  var body: some View {
    let g = glance
    Group {
      switch g.phase {
      case .linkLost, .baseLost, .secondLost:
        Text("LOST").foregroundStyle(g.phaseColor)
      case .gps:
        Text("GPS").foregroundStyle(g.phaseColor)
      default:
        if g.survey {
          Text("\(g.nodes)").foregroundStyle(Panel.display)
        } else {
          Text(g.marginShort ?? "–").foregroundStyle(g.marginColor)
        }
      }
    }
    .font(.system(size: 14, weight: .bold, design: .monospaced))
    .lineLimit(1)
  }
}

struct MinimalView: View {
  let glance: MeshGlance

  var body: some View {
    let g = glance
    if g.isTrouble {
      PhaseIcon(glance: g)
    } else {
      Text(g.survey ? "\(g.nodes)" : (g.marginShort ?? "–"))
        .font(.system(size: 12, weight: .bold, design: .monospaced))
        .foregroundStyle(g.survey ? Panel.display : g.marginColor)
        .minimumScaleFactor(0.6)
        .lineLimit(1)
    }
  }
}

// ─── Small family: CarPlay Dashboard, Apple Watch Smart Stack ─────────
//
// About 240 × 78 pt in the car (170 × 78 and 240 × 100 too): three items,
// state word first and big, high contrast, nothing that needs a tap.

struct SmallView: View {
  let glance: MeshGlance

  var body: some View {
    GeometryReader { geo in
      // Under 230 pt (the 170 and 200 pt car tiles): line 1 is the state
      // word alone, line 2 the one most useful value.
      //
      // Under 60 pt high (field drive 2026-11-28: the car gave a strip one
      // line high, so line 2 was cut off and only "REC" showed): everything
      // on one line.
      //
      // Still only "● REC" in the car on 2026-11-30, in a tile with plenty
      // of room: the car seems to lay this out small and scale it up, so
      // the fixed-width values after the word were pushed past the edge
      // and cut. Whatever doesn't fit falls back to SmallOneLine, one Text
      // that shrinks to fit instead of being cut.
      if geo.size.height < 60 {
        ViewThatFits(in: .horizontal) {
          SmallStrip(glance: glance, wide: geo.size.width >= 230)
          SmallOneLine(glance: glance)
        }
      } else {
        ViewThatFits {
          SmallBody(glance: glance, narrow: geo.size.width < 230)
          SmallOneLine(glance: glance)
        }
      }
    }
    .background(Panel.face)
    .opacity(glance.stale ? 0.6 : 1)
  }
}

/// The state word never truncates: it has layout priority and its ideal
/// width; everything else gives way (names tail-truncate or go, timers
/// keep their width or go).
struct SmallBody: View {
  let glance: MeshGlance
  let narrow: Bool

  var body: some View {
    let g = glance
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        SmallWord(glance: g, size: narrow ? 18 : 20)
        if !narrow {
          Spacer(minLength: 4)
          // Item 2 (top right): the lost / listening timer, or the count.
          if let since = g.since {
            timer(since, size: 20, colour: g.phaseColor)
          } else if g.survey, let heard = g.lastHeard {
            // Time since the last node was heard, top right (Andy
            // 2026-11-30: what matters in the car).
            timer(heard, size: 20, colour: Panel.display)
          } else if g.survey {
            Text("\(g.nodes) \(g.nodes == 1 ? "node" : "nodes")")
              .font(.system(size: 17, weight: .bold, design: .monospaced))
              .foregroundStyle(Panel.display)
              .lineLimit(1)
              .fixedSize()
          }
        }
      }
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        if narrow { narrowValue } else { wideLine }
      }
      if !g.survey, !narrow || g.since == nil {
        SegmentMeter(glance: g, segments: narrow ? 14 : 20, height: 5)
      }
    }
    .padding(.horizontal, narrow ? 10 : 12)
    .padding(.vertical, 8)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  private func timer(_ since: Date, size: CGFloat, colour: Color) -> some View {
    UpTimer(since: since)
      .font(.system(size: size, weight: .bold, design: .monospaced))
      .foregroundStyle(colour)
      .lineLimit(1)
      .fixedSize()
  }

  /// Narrow line 2: one value. A timer of a lost / listening state, else
  /// the band (Link test) or the count (Survey).
  @ViewBuilder private var narrowValue: some View {
    let g = glance
    if let since = g.since {
      timer(since, size: 20, colour: g.phaseColor)
    } else if g.survey, let heard = g.lastHeard {
      timer(heard, size: 20, colour: Panel.display)
    } else if g.survey {
      Text("\(g.nodes) \(g.nodes == 1 ? "node" : "nodes")")
        .font(.system(size: 18, weight: .bold, design: .monospaced))
        .foregroundStyle(Panel.display)
        .lineLimit(1)
        .fixedSize()
    } else {
      BandReadout(glance: g, size: 18).fixedSize()
    }
    Spacer(minLength: 0)
  }

  /// Wide line 2: band and age (Link test), the last node and its age or
  /// the count (Survey).
  @ViewBuilder private var wideLine: some View {
    let g = glance
    if g.survey {
      if g.since != nil {
        Text(g.nodes == 0 ? "nothing heard yet" : g.nodesLabel)
          .font(.system(size: 15, weight: .semibold, design: .monospaced))
          .foregroundStyle(Panel.displayDim)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
      } else {
        // Before 1.1 the state had no node name: "last packet".
        Text(g.lastName ?? "last packet")
          .font(.system(size: 16, weight: .semibold))
          .foregroundStyle(Panel.legend)
          .lineLimit(1)
          .truncationMode(.tail)
        Spacer(minLength: 4)
        Text("\(g.nodes) \(g.nodes == 1 ? "node" : "nodes")")
          .font(.system(size: 15, weight: .bold, design: .monospaced))
          .foregroundStyle(Panel.displayDim)
          .lineLimit(1)
          .fixedSize()
      }
    } else {
      BandReadout(glance: g, size: 18).fixedSize()
      Spacer(minLength: 4)
      if g.since == nil, let heard = g.lastHeard {
        timer(heard, size: 16, colour: Panel.displayDim)
      }
    }
  }
}

/// One line for a strip too low for two: the state word, then the one
/// value that matters (a lost / listening timer, the node count or the
/// band), then, where there is room, the last node heard and its age.
struct SmallStrip: View {
  let glance: MeshGlance
  let wide: Bool

  var body: some View {
    let g = glance
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      SmallWord(glance: g, size: 17)
      if let since = g.since {
        UpTimer(since: since)
          .font(.system(size: 17, weight: .bold, design: .monospaced))
          .foregroundStyle(g.phaseColor)
          .lineLimit(1)
          .fixedSize()
      } else if g.survey, let heard = g.lastHeard {
        // Time since the last node was heard first (Andy 2026-11-30).
        UpTimer(since: heard)
          .font(.system(size: 17, weight: .bold, design: .monospaced))
          .foregroundStyle(Panel.display)
          .lineLimit(1)
          .fixedSize()
          .layoutPriority(1)
      } else if !g.survey {
        BandReadout(glance: g, size: 16).fixedSize().layoutPriority(1)
      }
      if wide, g.survey {
        Text("\(g.nodes) \(g.nodes == 1 ? "node" : "nodes")")
          .font(.system(size: 14, weight: .bold, design: .monospaced))
          .foregroundStyle(Panel.displayDim)
          .lineLimit(1)
          .fixedSize()
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, 10)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

/// The last resort: the state word and the one value that matters, as a
/// single Text that scales down to fit rather than losing anything.
struct SmallOneLine: View {
  let glance: MeshGlance

  var body: some View {
    let g = glance
    var line = Text(Image(systemName: g.phaseSymbol)).foregroundColor(g.phaseColor)
      + Text(" \(g.word)").fontWeight(.heavy).foregroundColor(g.phaseColor)
    if let since = g.since {
      line = line + Text("  ")
        + Text(timerInterval: since...Date.distantFuture, countsDown: false)
        .foregroundColor(g.phaseColor)
    } else if g.survey {
      // In the car the time since the last node was heard matters most
      // (Andy 2026-11-30), then the count.
      if let heard = g.lastHeard {
        line = line + Text("  ")
          + Text(timerInterval: heard...Date.distantFuture, countsDown: false)
          .foregroundColor(Panel.display)
          + Text(" ago").foregroundColor(Panel.displayDim)
      }
      line = line + Text(" · \(g.nodes) \(g.nodes == 1 ? "node" : "nodes")")
        .foregroundColor(Panel.displayDim)
    } else if let band = g.bandText {
      line = line + Text("  \(band)").foregroundColor(g.marginColor)
    }
    return line
      .font(.system(size: 18, weight: .bold, design: .monospaced))
      .lineLimit(1)
      .minimumScaleFactor(0.35)
      .padding(.horizontal, 10)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

/// The small family's state word: symbol + whole word, never truncated.
struct SmallWord: View {
  let glance: MeshGlance
  let size: CGFloat

  var body: some View {
    HStack(spacing: 5) {
      Image(systemName: glance.phaseSymbol)
        .font(.system(size: size * 0.7, weight: .bold))
      Text(glance.word)
        .font(.system(size: size, weight: .heavy))
        .lineLimit(1)
    }
    .foregroundStyle(glance.phaseColor)
    .fixedSize()
    .layoutPriority(2)
    .accessibilityElement(children: .combine)
  }
}
