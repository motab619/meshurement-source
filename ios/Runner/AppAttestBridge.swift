// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import DeviceCheck
import Flutter
import Foundation

/// Method channel `mesh_analyzer/attest`: Apple App Attest for the AI
/// backend's verified lane (lib/services/ai_access.dart,
/// tool/ai-analysis/README.md "Verified access").
///
/// * `isSupported` → Bool (false on the simulator and old hardware)
/// * `generateKey` → key id (String)
/// * `attestKey` {keyId, clientDataHash: bytes} → attestation, base64
/// * `generateAssertion` {keyId, clientDataHash: bytes} → assertion, base64
///
/// Errors carry the DCError as the code: `featureUnsupported`,
/// `invalidKey`, `invalidInput`, `serverUnavailable` (retry later, keep the
/// key) or `unknownSystemFailure`. The environment (production) comes from
/// the `com.apple.developer.devicecheck.appattest-environment` entitlement.
final class AppAttestBridge: NSObject {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "mesh_analyzer/attest",
      binaryMessenger: registrar.messenger()
    )
    let instance = AppAttestBridge()
    channel.setMethodCallHandler(instance.handle)
    _retained.append(channel)
  }

  private static var _retained: [FlutterMethodChannel] = []

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let service = DCAppAttestService.shared
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "isSupported":
      result(service.isSupported)
    case "generateKey":
      guard service.isSupported else {
        return result(Self.unsupported())
      }
      service.generateKey { keyId, error in
        Self.reply(result, keyId, error)
      }
    case "attestKey":
      guard let keyId = args["keyId"] as? String,
        let hash = args["clientDataHash"] as? FlutterStandardTypedData
      else {
        return result(FlutterError(code: "invalidInput", message: "keyId and clientDataHash", details: nil))
      }
      service.attestKey(keyId, clientDataHash: hash.data) { attestation, error in
        Self.reply(result, attestation?.base64EncodedString(), error)
      }
    case "generateAssertion":
      guard let keyId = args["keyId"] as? String,
        let hash = args["clientDataHash"] as? FlutterStandardTypedData
      else {
        return result(FlutterError(code: "invalidInput", message: "keyId and clientDataHash", details: nil))
      }
      service.generateAssertion(keyId, clientDataHash: hash.data) { assertion, error in
        Self.reply(result, assertion?.base64EncodedString(), error)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func reply(_ result: @escaping FlutterResult, _ value: String?, _ error: Error?) {
    DispatchQueue.main.async {
      if let error = error {
        result(flutterError(error))
      } else if let value = value {
        result(value)
      } else {
        result(FlutterError(code: "unknownSystemFailure", message: "no value", details: nil))
      }
    }
  }

  private static func unsupported() -> FlutterError {
    FlutterError(code: "featureUnsupported", message: "App Attest is not supported", details: nil)
  }

  private static func flutterError(_ error: Error) -> FlutterError {
    let code: String
    if let dc = error as? DCError {
      switch dc.code {
      case .featureUnsupported: code = "featureUnsupported"
      case .invalidKey: code = "invalidKey"
      case .invalidInput: code = "invalidInput"
      case .serverUnavailable: code = "serverUnavailable"
      default: code = "unknownSystemFailure"
      }
    } else {
      code = "unknownSystemFailure"
    }
    // The domain/code only: never key ids or data.
    let ns = error as NSError
    return FlutterError(code: code, message: "\(ns.domain) \(ns.code)", details: nil)
  }
}
