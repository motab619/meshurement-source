// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

/// Verified access to the AI backend (tool/ai-analysis/README.md,
/// "Verified access").
///
/// An iOS build with a Pro purchase proves two things on every AI request:
/// that it is a genuine copy of the app (Apple App Attest: a Secure
/// Enclave key attested once, then an assertion per request) and that the
/// user holds Pro (the StoreKit 2 signed transaction, JWS). The request
/// body itself is unchanged; it travels as text inside a `kind: verified`
/// envelope, and the assertion signs the server's single-use challenge,
/// the JWS and that exact text.
///
/// Everything else (no purchase proof, Android, a phone that cannot
/// attest, Apple's attestation service down, a backend that predates
/// verified access) sends the plain request with the shared token only:
/// the backend's small "legacy" lane. Nothing here shows the user a raw
/// error; the only new message is [AiPurchaseUnverifiedException].
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_info.dart';
import 'ai_analysis.dart' show AiAnalysisException;

// ─── Native App Attest ──────────────────────────────────────────────────

/// A DCError from App Attest, by name: `featureUnsupported`, `invalidKey`,
/// `invalidInput`, `serverUnavailable`, `unknownSystemFailure`.
class AppAttestException implements Exception {
  final String code;
  const AppAttestException(this.code);

  /// Apple's attestation service could not be reached: try again later
  /// with the same key.
  bool get serverUnavailable => code == 'serverUnavailable';

  /// The key is gone (reinstall, restore to another phone) or unusable.
  bool get invalidKey => code == 'invalidKey' || code == 'invalidInput';

  @override
  String toString() => 'AppAttestException($code)';
}

/// Apple App Attest (`DCAppAttestService`), behind a seam for tests.
abstract class AppAttest {
  Future<bool> isSupported();

  /// A new key in the Secure Enclave; returns its id (base64).
  Future<String> generateKey();

  /// The attestation object (base64) for [keyId] over [clientDataHash].
  Future<String> attestKey(String keyId, Uint8List clientDataHash);

  /// An assertion (base64) by [keyId] over [clientDataHash].
  Future<String> generateAssertion(String keyId, Uint8List clientDataHash);
}

/// `mesh_analyzer/attest` (ios/Runner/AppAttestBridge.swift).
class MethodChannelAppAttest implements AppAttest {
  const MethodChannelAppAttest();

  static const _channel = MethodChannel('mesh_analyzer/attest');

  Future<T> _call<T>(String method, [Map<String, Object?>? args]) async {
    try {
      final v = await _channel.invokeMethod<T>(method, args);
      if (v == null) throw const AppAttestException('unknownSystemFailure');
      return v;
    } on PlatformException catch (e) {
      throw AppAttestException(e.code);
    } on MissingPluginException {
      throw const AppAttestException('featureUnsupported');
    }
  }

  @override
  Future<bool> isSupported() async {
    try {
      return await _call<bool>('isSupported');
    } on AppAttestException {
      return false;
    }
  }

  @override
  Future<String> generateKey() => _call<String>('generateKey');

  @override
  Future<String> attestKey(String keyId, Uint8List clientDataHash) =>
      _call<String>(
          'attestKey', {'keyId': keyId, 'clientDataHash': clientDataHash});

  @override
  Future<String> generateAssertion(String keyId, Uint8List clientDataHash) =>
      _call<String>('generateAssertion',
          {'keyId': keyId, 'clientDataHash': clientDataHash});
}

/// No App Attest (Android, demo, tests that don't care): always legacy.
class NoAppAttest implements AppAttest {
  const NoAppAttest();

  @override
  Future<bool> isSupported() async => false;

  @override
  Future<String> generateKey() =>
      Future.error(const AppAttestException('featureUnsupported'));

  @override
  Future<String> attestKey(String keyId, Uint8List clientDataHash) =>
      Future.error(const AppAttestException('featureUnsupported'));

  @override
  Future<String> generateAssertion(String keyId, Uint8List clientDataHash) =>
      Future.error(const AppAttestException('featureUnsupported'));
}

/// Scriptable App Attest for tests. Records what it was asked to sign.
class FakeAppAttest implements AppAttest {
  FakeAppAttest({this.supported = true});

  bool supported;
  int keysMade = 0;
  final attested = <String, Uint8List>{};
  final asserted = <(String, Uint8List)>[];

  /// Thrown by the next call of that kind, then cleared.
  AppAttestException? attestError, assertionError;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<String> generateKey() async => 'key-${++keysMade}';

  @override
  Future<String> attestKey(String keyId, Uint8List clientDataHash) async {
    final e = attestError;
    if (e != null) {
      attestError = null;
      throw e;
    }
    attested[keyId] = clientDataHash;
    return base64Encode(utf8.encode('attestation:$keyId'));
  }

  @override
  Future<String> generateAssertion(
      String keyId, Uint8List clientDataHash) async {
    final e = assertionError;
    if (e != null) {
      assertionError = null;
      throw e;
    }
    asserted.add((keyId, clientDataHash));
    return base64Encode(utf8.encode('assertion:$keyId:${asserted.length}'));
  }
}

// ─── Errors ─────────────────────────────────────────────────────────────

/// What the AI cards show when the backend could not verify the Pro
/// purchase the app sent (expired, refunded, or a stale transaction).
const aiPurchaseUnverifiedMessage = "Couldn't confirm your Pro purchase. "
    'Open ${AppInfo.proName} and tap Restore Purchases.';

class AiPurchaseUnverifiedException extends AiAnalysisException {
  const AiPurchaseUnverifiedException() : super(aiPurchaseUnverifiedMessage);
}

/// Internal: give up on the verified lane for this request.
class _Fallback implements Exception {
  final String why;
  const _Fallback(this.why);
}

// ─── Client ─────────────────────────────────────────────────────────────

/// The client data the backend expects (handler.py `request_client_data`
/// and `attest_client_data`); the app signs their SHA-256.
Uint8List requestClientData(
        String challenge, String purchase, String request) =>
    Uint8List.fromList(
        utf8.encode('meshurement-ai-v1\n$challenge\n$purchase\n$request'));

Uint8List attestClientData(String challenge) =>
    Uint8List.fromList(utf8.encode('meshurement-attest-v1\n$challenge'));

Uint8List _sha256(Uint8List data) =>
    Uint8List.fromList(sha256.convert(data).bytes);

/// Sends AI requests: verified when it can, legacy otherwise.
class AiAccess {
  AiAccess({
    required this.url,
    required this.prefs,
    http.Client? client,
    AppAttest? attest,
    String? Function()? purchaseProof,
    this.refreshPurchase,
    DateTime Function()? clock,
  })  : _client = client ?? http.Client(),
        attest = attest ?? const NoAppAttest(),
        purchaseProof = purchaseProof ?? _none,
        _now = clock ?? DateTime.now;

  static String? _none() => null;

  final Uri url;
  final SharedPreferences prefs;
  final http.Client _client;
  final AppAttest attest;

  /// The current Pro transaction JWS ([ProEntitlement.proofOfPurchase]),
  /// or null: then the request goes to the legacy lane.
  final String? Function() purchaseProof;

  /// Re-reads the store's entitlements once after the backend refused the
  /// purchase (a renewal the app hasn't seen yet).
  final Future<void> Function()? refreshPurchase;
  final DateTime Function() _now;

  /// The attested key id (not secret: useless without this phone's Secure
  /// Enclave). Gone after a reinstall; a restore to another phone carries
  /// it over, and the first assertion then fails and a new key is made.
  static const prefKeyId = 'ai_attest_key_v1';

  /// A key made but not yet attested (Apple's service was down): App
  /// Attest wants the same key retried rather than a new one.
  static const prefPendingKeyId = 'ai_attest_pending_key_v1';

  bool? _supported;
  DateTime? _skipVerifiedUntil;

  /// After the backend shows it has no verified lane (an older deploy)
  /// or Apple's service is down, plain requests for this long.
  static const backOff = Duration(hours: 1);

  /// POSTs [body] with [headers] (the usual `X-App-Token`, `X-Device-Id`,
  /// `X-App-Version`). Returns the backend's reply to the real request,
  /// whichever lane carried it. Throws [AiPurchaseUnverifiedException]
  /// when the backend refused the purchase twice.
  Future<http.Response> post(
      Map<String, dynamic> body, Map<String, String> headers) async {
    final request = jsonEncode(body);
    final proof = purchaseProof();
    if (proof == null || proof.isEmpty) return _legacy(request, headers);
    final skip = _skipVerifiedUntil;
    if (skip != null && _now().isBefore(skip)) {
      return _legacy(request, headers);
    }
    _supported ??= await attest.isSupported();
    if (!_supported!) return _legacy(request, headers);
    try {
      return await _verified(request, headers, proof);
    } on _Fallback catch (f) {
      print('AI access: plain request (${f.why})');
      return _legacy(request, headers);
    }
  }

  Future<http.Response> _legacy(String request, Map<String, String> headers) =>
      _client.post(url, headers: headers, body: request);

  Future<http.Response> _verified(
      String request, Map<String, String> headers, String firstProof) async {
    var proof = firstProof;
    var reattested = false;
    var refreshed = false;
    while (true) {
      final keyId = await _ensureKey(headers);
      final challenge = await _challenge(headers);
      final String assertion;
      try {
        assertion = await attest.generateAssertion(
            keyId, _sha256(requestClientData(challenge, proof, request)));
      } on AppAttestException catch (e) {
        if (e.invalidKey && !reattested) {
          await _forgetKey();
          reattested = true;
          continue;
        }
        if (e.serverUnavailable) _backOff();
        throw _Fallback('assertion ${e.code}');
      }
      final res = await _client.post(url,
          headers: headers,
          body: jsonEncode({
            'kind': 'verified',
            'keyId': keyId,
            'challenge': challenge,
            'assertion': assertion,
            'purchase': proof,
            'request': request,
          }));
      if (res.statusCode != 403) return res;
      final reason = _reason(res);
      if (reason == 'attest_unknown_key' && !reattested) {
        // Forgotten by the server (TTL) or a key from another install.
        await _forgetKey();
        reattested = true;
        continue;
      }
      if (reason == 'purchase') {
        if (!refreshed && refreshPurchase != null) {
          refreshed = true;
          await refreshPurchase!();
          final fresh = purchaseProof();
          if (fresh != null && fresh.isNotEmpty && fresh != proof) {
            proof = fresh;
            continue;
          }
        }
        throw const AiPurchaseUnverifiedException();
      }
      if (reason != null && reason.startsWith('attest')) {
        throw _Fallback(reason);
      }
      return res; // 403 for another reason: the gateway reads it.
    }
  }

  /// The attested key id, attesting a new key first when there is none.
  ///
  /// Concurrent requests (an analysis and a plan) share one attestation.
  Future<String> _ensureKey(Map<String, String> headers) {
    final stored = prefs.getString(prefKeyId);
    if (stored != null && stored.isNotEmpty) return Future.value(stored);
    return _attesting ??=
        _attestNewKey(headers).whenComplete(() => _attesting = null);
  }

  Future<String>? _attesting;

  Future<String> _attestNewKey(Map<String, String> headers) async {
    final stored = prefs.getString(prefKeyId);
    if (stored != null && stored.isNotEmpty) return stored;
    var keyId = prefs.getString(prefPendingKeyId);
    if (keyId == null || keyId.isEmpty) {
      try {
        keyId = await attest.generateKey();
      } on AppAttestException catch (e) {
        if (e.code == 'featureUnsupported') _supported = false;
        throw _Fallback('generateKey ${e.code}');
      }
      await prefs.setString(prefPendingKeyId, keyId);
    }
    final challenge = await _challenge(headers);
    final String attestation;
    try {
      attestation =
          await attest.attestKey(keyId, _sha256(attestClientData(challenge)));
    } on AppAttestException catch (e) {
      if (e.serverUnavailable) {
        _backOff(); // keep the pending key for the retry
      } else {
        await prefs.remove(prefPendingKeyId);
      }
      throw _Fallback('attestKey ${e.code}');
    }
    final res = await _client.post(url,
        headers: headers,
        body: jsonEncode({
          'kind': 'attest',
          'keyId': keyId,
          'challenge': challenge,
          'attestation': attestation,
        }));
    // A key can be attested only once, so whatever the answer the pending
    // key is used up; 409 means the server already has it.
    await prefs.remove(prefPendingKeyId);
    if (res.statusCode == 200 || res.statusCode == 409) {
      await prefs.setString(prefKeyId, keyId);
      return keyId;
    }
    throw _Fallback('attest HTTP ${res.statusCode} ${_reason(res) ?? ''}');
  }

  Future<String> _challenge(Map<String, String> headers) async {
    final res = await _client.post(url,
        headers: headers, body: jsonEncode({'kind': 'attest_challenge'}));
    final challenge = res.statusCode == 200 ? _json(res)['challenge'] : null;
    if (challenge is! String || challenge.isEmpty) {
      // An older backend answers 400 ("unexpected fields: kind") without
      // counting anything.
      _backOff();
      throw _Fallback('challenge HTTP ${res.statusCode}');
    }
    return challenge;
  }

  Future<void> _forgetKey() async {
    await prefs.remove(prefKeyId);
    await prefs.remove(prefPendingKeyId);
  }

  void _backOff() => _skipVerifiedUntil = _now().add(backOff);

  static String? _reason(http.Response res) {
    final r = _json(res)['reason'];
    return r is String && r.isNotEmpty ? r : null;
  }

  static Map<String, dynamic> _json(http.Response res) {
    try {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      return body is Map<String, dynamic> ? body : const {};
    } catch (_) {
      return const {};
    }
  }
}
