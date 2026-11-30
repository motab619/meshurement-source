// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var appChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Without a delegate iOS drops local notifications while the app is in
    // the foreground; FlutterAppDelegate forwards willPresent to the
    // flutter_local_notifications plugin, which then shows the
    // out-of-range / radio-lost banner with sound while the app is open.
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LiveActivityBridge") {
      LiveActivityBridge.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AppAttestBridge") {
      AppAttestBridge.register(with: registrar)
    }
    // Launch arguments (e.g. -MeshDemo from the screenshot UI tests).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AppInfo") {
      let channel = FlutterMethodChannel(
        name: "mesh_analyzer/app", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        if call.method == "launchArguments" {
          result(ProcessInfo.processInfo.arguments)
        } else if call.method == "freeDiskBytes" {
          // The base log's storage guard (stops under 1 GB free).
          let url = URL(fileURLWithPath: NSHomeDirectory())
          let key = URLResourceKey.volumeAvailableCapacityForImportantUsageKey
          if let values = try? url.resourceValues(forKeys: [key]),
             let free = values.volumeAvailableCapacityForImportantUsage {
            result(NSNumber(value: free))
          } else {
            result(nil)
          }
        } else if call.method == "openedFile" {
          // A .meshlog / .mabackup the app was opened with (AirDrop, Files,
          // Mail), copied where Dart can read it; one per call, nil when
          // none is waiting (Dart asks until nil).
          result(OpenedFiles.shared.take())
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      appChannel = channel
      OpenedFiles.shared.channel = channel
      registrar.addSceneDelegate(OpenedFiles.shared)
    }
  }
}

/// Files the app is opened with. The app uses scenes, so iOS hands them to
/// the scene: `scene(_:willConnectTo:options:)` at a cold start (Flutter
/// replays it to scene delegates registered after the engine came up) and
/// `scene(_:openURLContexts:)` while running. Each file is copied into
/// tmp/opened/ (the original may be security-scoped or sit in
/// Documents/Inbox, which is then emptied), queued for the `openedFile`
/// call, and Dart is nudged with `fileOpened` in case it is already
/// listening. A cold start's nudge may come before Dart listens; Dart asks
/// `openedFile` once at start, so nothing is lost either way.
final class OpenedFiles: NSObject, FlutterSceneLifeCycleDelegate {
  static let shared = OpenedFiles()
  weak var channel: FlutterMethodChannel?
  private var pending: [String] = []

  func take() -> String? {
    pending.isEmpty ? nil : pending.removeFirst()
  }

  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    guard let contexts = connectionOptions?.urlContexts else { return false }
    return handle(contexts)
  }

  func scene(_ scene: UIScene, openURLContexts urlContexts: Set<UIOpenURLContext>)
    -> Bool
  {
    handle(urlContexts)
  }

  private func handle(_ contexts: Set<UIOpenURLContext>) -> Bool {
    var any = false
    for context in contexts where context.url.isFileURL {
      if let path = copyIn(context.url) {
        pending.append(path)
        any = true
      }
    }
    if any { channel?.invokeMethod("fileOpened", arguments: nil) }
    return any
  }

  private func copyIn(_ url: URL) -> String? {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    let fm = FileManager.default
    let dir = fm.temporaryDirectory
      .appendingPathComponent("opened", isDirectory: true)
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    let dest = dir.appendingPathComponent(url.lastPathComponent)
    do {
      try fm.createDirectory(at: dir, withIntermediateDirectories: true)
      try fm.copyItem(at: url, to: dest)
    } catch {
      NSLog("Opened file copy failed: \(error)")
      return nil
    }
    if url.path.contains("/Documents/Inbox/") {
      try? fm.removeItem(at: url)
    }
    return dest.path
  }
}
