// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import ActivityKit
import SwiftUI
import WidgetKit

@main
struct MeshActivityBundle: WidgetBundle {
  var body: some Widget {
    MeshLiveActivity()
  }
}

struct MeshLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: MeshActivityAttributes.self) { context in
      LockScreenView(context: context)
        .activityBackgroundTint(Color.black.opacity(0.75))
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      let s = context.state
      let net = context.attributes.isNetwork
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          VStack(alignment: .leading, spacing: 2) {
            Text(net ? "Last SNR" : "SNR").font(.caption2).foregroundStyle(.secondary)
            Text(snrText(s.snr)).font(.title3.monospacedDigit().bold())
              .foregroundStyle(signalColor(s))
            if let rssi = s.rssi {
              Text("\(rssi) dBm").font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            }
          }
        }
        DynamicIslandExpandedRegion(.trailing) {
          VStack(alignment: .trailing, spacing: 2) {
            Text(net ? "Nodes" : (context.attributes.probeLabel ?? "Pings"))
              .font(.caption2).foregroundStyle(.secondary)
            Text(net
              ? "\(s.nodes ?? 0)"
              : (s.pingsTotal > 0 ? "\(s.pingsOk)/\(s.pingsTotal)" : "–"))
              .font(.title3.monospacedDigit().bold())
            Text("\(s.packets) pkts").font(.caption2.monospacedDigit())
              .foregroundStyle(.secondary)
          }
        }
        DynamicIslandExpandedRegion(.center) {
          HStack(spacing: 6) {
            Image(systemName: net ? driveIcon(s) : rangeIcon(s))
            Text(net ? driveText(s) : rangeText(s)).lineLimit(1)
          }
          .font(.subheadline.bold())
          .foregroundStyle(net ? driveColor(s) : rangeColor(s))
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack {
            Text(net ? context.attributes.sessionName : context.attributes.baseName)
              .lineLimit(1)
            Spacer()
            LastHeardText(date: s.lastHeard, network: net)
          }
          .font(.caption)
          .foregroundStyle(.secondary)
        }
      } compactLeading: {
        Image(systemName: net ? driveIcon(s) : rangeIcon(s))
          .foregroundStyle(net ? driveColor(s) : rangeColor(s))
      } compactTrailing: {
        if net {
          Text("\(s.nodes ?? 0)").monospacedDigit()
        } else {
          Text(snrText(s.snr)).monospacedDigit().foregroundStyle(signalColor(s))
        }
      } minimal: {
        Image(systemName: net ? driveIcon(s) : rangeIcon(s))
          .foregroundStyle(net ? driveColor(s) : rangeColor(s))
      }
    }
  }
}

struct LockScreenView: View {
  let context: ActivityViewContext<MeshActivityAttributes>

  var body: some View {
    let s = context.state
    let net = context.attributes.isNetwork
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Image(systemName: net ? driveIcon(s) : rangeIcon(s))
        Text(net ? driveText(s) : rangeText(s)).bold()
        Spacer()
        Text(context.attributes.preset).font(.caption).foregroundStyle(.secondary)
      }
      .foregroundStyle(net ? driveColor(s) : rangeColor(s))

      HStack(alignment: .firstTextBaseline) {
        if net {
          VStack(alignment: .leading) {
            Text("Nodes heard").font(.caption2).foregroundStyle(.secondary)
            Text("\(s.nodes ?? 0)").font(.title2.monospacedDigit().bold())
          }
          Spacer()
        }
        VStack(alignment: .leading) {
          Text(net ? "Last SNR" : "SNR").font(.caption2).foregroundStyle(.secondary)
          Text(snrText(s.snr)).font(.title2.monospacedDigit().bold())
            .foregroundStyle(signalColor(s))
        }
        Spacer()
        if !net {
          VStack(alignment: .leading) {
            Text("RSSI").font(.caption2).foregroundStyle(.secondary)
            Text(s.rssi.map { "\($0)" } ?? "–").font(.title2.monospacedDigit())
          }
          Spacer()
        }
        VStack(alignment: .leading) {
          Text(net ? "Packets" : (context.attributes.probeLabel ?? "Pings"))
            .font(.caption2).foregroundStyle(.secondary)
          Text(net
            ? "\(s.packets)"
            : (s.pingsTotal > 0 ? "\(s.pingsOk)/\(s.pingsTotal)" : "–"))
            .font(.title2.monospacedDigit())
        }
      }
      .foregroundStyle(.white)

      HStack {
        Text(net
          ? context.attributes.sessionName
          : "\(context.attributes.sessionName) · \(context.attributes.baseName)")
          .lineLimit(1)
        Spacer()
        LastHeardText(date: s.lastHeard, network: net)
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    }
    .padding()
  }
}

/// "heard 2 min ago", updated by the system without app updates.
struct LastHeardText: View {
  let date: Date?
  var network = false

  var body: some View {
    if let date {
      HStack(spacing: 3) {
        Text("heard")
        Text(date, style: .relative)
        Text("ago")
      }
      .monospacedDigit()
    } else {
      Text(network ? "nothing heard yet" : "base not heard yet")
    }
  }
}

private func snrText(_ snr: Double?) -> String {
  guard let snr else { return "–" }
  return String(format: "%.1f", snr)
}

/// Colour by the app's link-margin bands (Dart `MarginBand`: Strong 20+,
/// Good 10 to 20, Weak 0 to 10, Below limit under 0). States from app
/// builds without `margin` fall back to rough absolute SNR steps.
private func signalColor(_ s: MeshActivityAttributes.ContentState) -> Color {
  if let m = s.margin {
    if m >= 20 { return .green }
    if m >= 10 { return .yellow }
    if m >= 0 { return .orange }
    return .red
  }
  guard let snr = s.snr else { return .gray }
  if snr >= 5 { return .green }
  if snr >= -5 { return .yellow }
  if snr >= -12 { return .orange }
  return .red
}

/// Network Mode (a drive): there is no base, only the link to our node.
private func driveText(_ s: MeshActivityAttributes.ContentState) -> String {
  if s.link == "reconnecting" { return "Reconnecting to node" }
  if s.link != "connected" { return "Bluetooth link lost" }
  return "Recording drive"
}

private func driveIcon(_ s: MeshActivityAttributes.ContentState) -> String {
  s.link == "connected"
    ? "antenna.radiowaves.left.and.right"
    : "antenna.radiowaves.left.and.right.slash"
}

private func driveColor(_ s: MeshActivityAttributes.ContentState) -> Color {
  s.link == "connected" ? .green : .orange
}

private func rangeText(_ s: MeshActivityAttributes.ContentState) -> String {
  if s.link == "reconnecting" { return "Reconnecting to node" }
  if s.link != "connected" { return "Bluetooth link lost" }
  switch s.range {
  case "in": return "Base in range"
  case "out": return "Base out of range"
  case "radioLost": return "Bluetooth link lost"
  default: return "Waiting for base"
  }
}

private func rangeIcon(_ s: MeshActivityAttributes.ContentState) -> String {
  if s.link != "connected" || s.range == "radioLost" {
    return "antenna.radiowaves.left.and.right.slash"
  }
  return s.range == "out"
    ? "antenna.radiowaves.left.and.right.slash"
    : "antenna.radiowaves.left.and.right"
}

private func rangeColor(_ s: MeshActivityAttributes.ContentState) -> Color {
  if s.link != "connected" || s.range == "radioLost" { return .orange }
  switch s.range {
  case "in": return .green
  case "out": return .red
  default: return .gray
  }
}
