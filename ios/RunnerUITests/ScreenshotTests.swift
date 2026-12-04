// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import XCTest

/// App screenshots for fastlane snapshot (`cd ios && fastlane snapshot`).
///
/// Each screen is a fresh launch in demo mode (`-MeshDemo`): a pretend
/// connected radio and the demo site's sessions (La Quinta Cove by default,
/// readings modelled from real terrain; `-demoSite polo` for the old
/// Empire Polo walk).
/// `-demoScreen` opens the app straight to that screen, so no taps are
/// needed. Nothing touches Bluetooth or real data.
@MainActor
final class ScreenshotTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  private func capture(_ screen: String, as name: String, wait: UInt32 = 18) {
    let app = XCUIApplication()
    setupSnapshot(app)
    app.launchArguments += ["-MeshDemo", "-demoScreen", screen]
    app.launchEnvironment["MESH_DEMO"] = screen
    app.launch()
    // Flutter never reports "idle" to XCTest; give the demo data and map
    // tiles time to load instead.
    sleep(wait)
    snapshot(name, timeWaitingForIdle: 0)
    app.terminate()
  }

  /// The 1.1 store set: Survey first, then the Link test.
  func testScreenshots() {
    capture("network-live", as: "01-survey-live", wait: 45)
    capture("network", as: "02-survey-map", wait: 45)
    // The Link test's maps are on Terrain (the demo's saved map style).
    capture("map", as: "03-link-test-live")
    capture("coverage", as: "04-signal-map", wait: 45)
    capture("session", as: "05-session-details", wait: 12)
    capture("report-compare", as: "06-field-report", wait: 20)
  }

  /// The test mesh and Network Mode screens. Their launches keep the
  /// app's settings in memory, so they neither see nor leave the Terrain
  /// style above.
  func testTestMeshScreenshots() {
    capture("relays", as: "08-relay-paths", wait: 45)
    capture("twoway", as: "09-two-way-pings", wait: 45)
    capture("relay-compare", as: "10-relay-compare", wait: 25)
    capture("logger", as: "11-base-logger", wait: 12)
    capture("base-report", as: "12-base-report", wait: 15)
    capture("relay-setup", as: "13-relay-setup", wait: 12)
    capture("network", as: "14-network-map", wait: 45)
    capture("network-density", as: "15-network-density", wait: 45)
    capture("network-live", as: "16-network-live", wait: 45)
    capture("report-mesh", as: "17-field-report-mesh", wait: 20)
  }
}
