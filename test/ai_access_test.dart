// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/demo/demo_mode.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/ai_access.dart';
import 'package:mesh_analyzer/services/ai_analysis.dart';
import 'package:mesh_analyzer/services/guided/plan_intent_parser.dart';

final _url = Uri.parse('https://example.test/');

Uint8List _hash(Uint8List data) =>
    Uint8List.fromList(sha256.convert(data).bytes);

/// Just enough of tool/ai-analysis/handler.py: challenges, attestation,
/// the verified envelope and the legacy lane. Records every body.
class FakeBackend {
  /// False: acts like the backend before verified access (400 on kinds).
  bool knowsAttest = true;
  final keys = <String>{};
  final bodies = <Map<String, dynamic>>[];
  final lanes = <String>[];
  int challenges = 0;

  /// Reasons to answer the next verified requests with (403), in order.
  final verifiedRefusals = <String>[];

  static final answer = jsonEncode(FakeAiAnalysisGateway.sample.toJson());

  late final client = MockClient((req) async {
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    bodies.add(body);
    expect(req.headers['X-App-Token'], 'tok');
    final kind = body['kind'];
    if (!knowsAttest &&
        (kind == 'attest_challenge' ||
            kind == 'attest' ||
            kind == 'verified')) {
      return http.Response('{"error": "unexpected fields: kind"}', 400);
    }
    switch (kind) {
      case 'attest_challenge':
        challenges++;
        return http.Response(jsonEncode({'challenge': 'ch$challenges'}), 200);
      case 'attest':
        if (keys.contains(body['keyId'])) {
          return http.Response('{"reason": "attest_exists"}', 409);
        }
        keys.add(body['keyId'] as String);
        return http.Response('{"ok": true}', 200);
      case 'verified':
        if (verifiedRefusals.isNotEmpty) {
          final reason = verifiedRefusals.removeAt(0);
          if (reason == 'attest_unknown_key') keys.clear();
          return http.Response(jsonEncode({'reason': reason}), 403);
        }
        if (!keys.contains(body['keyId'])) {
          return http.Response('{"reason": "attest_unknown_key"}', 403);
        }
        lanes.add('verified');
        return http.Response(answer, 200);
      default:
        lanes.add('legacy');
        return http.Response(answer, 200);
    }
  });
}

void main() {
  late SharedPreferences prefs;
  late FakeBackend backend;
  late FakeAppAttest attest;
  String? proof;
  var refreshes = 0;
  String? proofAfterRefresh;
  var now = DateTime(2026, 11, 20, 12);

  const digest = {
    'schema': 1,
    'comparison': {'cellsMatched': 3}
  };
  const headers = {
    'Content-Type': 'application/json',
    'X-App-Token': 'tok',
    'X-Device-Id': 'dev',
    'X-App-Version': '1+2',
  };

  AiAccess access() => AiAccess(
        url: _url,
        prefs: prefs,
        client: backend.client,
        attest: attest,
        purchaseProof: () => proof,
        refreshPurchase: () async {
          refreshes++;
          if (proofAfterRefresh != null) proof = proofAfterRefresh;
        },
        clock: () => now,
      );

  HttpAiAnalysisGateway gateway(AiAccess a) => HttpAiAnalysisGateway(_url,
      appToken: 'tok', client: backend.client, access: a);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    backend = FakeBackend();
    attest = FakeAppAttest();
    proof = 'h.p.s';
    refreshes = 0;
    proofAfterRefresh = null;
    now = DateTime(2026, 11, 20, 12);
  });

  test('verified: attests once, then one assertion per request', () async {
    final a = access();
    final r =
        await gateway(a).analyze(digest, deviceId: 'dev', appVersion: '1+2');
    expect(r.headline, FakeAiAnalysisGateway.sample.headline);
    expect(backend.bodies.map((b) => b['kind']).toList(),
        ['attest_challenge', 'attest', 'attest_challenge', 'verified']);
    expect(backend.lanes, ['verified']);

    // The attestation signs the first challenge.
    expect(attest.attested['key-1'], _hash(attestClientData('ch1')));
    // The envelope: the unchanged request as text, the proof, the key.
    final env = backend.bodies.last;
    expect(env['request'], jsonEncode(digest));
    expect(env['purchase'], 'h.p.s');
    expect(env['keyId'], 'key-1');
    expect(env['challenge'], 'ch2');
    expect(attest.asserted.single.$2,
        _hash(requestClientData('ch2', 'h.p.s', jsonEncode(digest))));
    expect(prefs.getString(AiAccess.prefKeyId), 'key-1');

    // Second request: no new key, one challenge, one envelope.
    backend.bodies.clear();
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: '1+2');
    expect(backend.bodies.map((b) => b['kind']).toList(),
        ['attest_challenge', 'verified']);
    expect(attest.keysMade, 1);
  });

  test('no purchase proof: the plain request, nothing else', () async {
    proof = null;
    await gateway(access()).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.bodies, [digest]);
    expect(backend.lanes, ['legacy']);
    expect(attest.keysMade, 0);
  });

  test('a phone without App Attest falls back to legacy', () async {
    attest.supported = false;
    await gateway(access()).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.bodies, [digest]);
  });

  test('a backend without verified access: legacy, and backs off', () async {
    backend.knowsAttest = false;
    final a = access();
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.bodies.map((b) => b['kind']), ['attest_challenge', null]);
    expect(backend.lanes, ['legacy']);
    backend.bodies.clear();
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.bodies, [digest]); // no challenge within the back-off
    now = now.add(AiAccess.backOff + const Duration(minutes: 1));
    backend.knowsAttest = true;
    backend.bodies.clear();
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.lanes.last, 'verified');
  });

  test('Apple service down while attesting: legacy, same key later', () async {
    attest.attestError = const AppAttestException('serverUnavailable');
    final a = access();
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.lanes, ['legacy']);
    expect(prefs.getString(AiAccess.prefPendingKeyId), 'key-1');
    expect(prefs.getString(AiAccess.prefKeyId), isNull);
    now = now.add(AiAccess.backOff + const Duration(minutes: 1));
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.lanes.last, 'verified');
    expect(attest.keysMade, 1); // the pending key was attested, not a new one
    expect(prefs.getString(AiAccess.prefPendingKeyId), isNull);
  });

  test('server forgot the key: re-attests once and succeeds', () async {
    final a = access();
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    backend.verifiedRefusals.add('attest_unknown_key');
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.lanes, ['verified', 'verified']);
    expect(attest.keysMade, 2);
    expect(prefs.getString(AiAccess.prefKeyId), 'key-2');
  });

  test('key lost on the phone (restore, reinstall): a new key', () async {
    final a = access();
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    attest.assertionError = const AppAttestException('invalidKey');
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.lanes, ['verified', 'verified']);
    expect(attest.keysMade, 2);
  });

  test('a rejected assertion falls back to legacy, never an error', () async {
    final a = access();
    await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    backend.verifiedRefusals.add('attest_invalid');
    final r =
        await gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(r.headline, isNotEmpty);
    expect(backend.lanes, ['verified', 'legacy']);
  });

  test('purchase refused: refreshes once, then the Restore message', () async {
    final a = access();
    backend.verifiedRefusals.addAll(['purchase', 'purchase']);
    await expectLater(
        gateway(a).analyze(digest, deviceId: 'dev', appVersion: 'v'),
        throwsA(isA<AiPurchaseUnverifiedException>().having(
            (e) => e.message,
            'message',
            "Couldn't confirm your Pro purchase. Open Meshurement Pro and "
                'tap Restore Purchases.')));
    expect(refreshes, 1);
    expect(backend.lanes, isEmpty); // nothing reached the model
  });

  test('purchase refused, refresh finds a renewal: retried with it', () async {
    proofAfterRefresh = 'h.renewed.s';
    backend.verifiedRefusals.add('purchase');
    await gateway(access()).analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(refreshes, 1);
    expect(backend.lanes, ['verified']);
    expect(backend.bodies.last['purchase'], 'h.renewed.s');
  });

  test('the plan parser goes through the same access', () async {
    final g = HttpPlanIntentGateway(_url,
        appToken: 'tok', client: backend.client, access: access());
    await g
        .plan({'kind': 'plan', 'text': 'x'}, deviceId: 'dev', appVersion: 'v');
    expect(backend.lanes, ['verified']);
    expect(jsonDecode(backend.bodies.last['request'] as String),
        {'kind': 'plan', 'text': 'x'});
  });

  test('without access the gateways send exactly what they did before',
      () async {
    await HttpAiAnalysisGateway(_url, appToken: 'tok', client: backend.client)
        .analyze(digest, deviceId: 'dev', appVersion: 'v');
    expect(backend.bodies, [digest]);
  });

  group('demo', () {
    test('demo mode: sample gateway, no plan backend (keywords only)', () {
      DemoMode.enabled = true;
      addTearDown(() => DemoMode.enabled = false);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(aiAnalysisGatewayProvider), isA<DemoAiAnalysisGateway>());
      expect(c.read(planIntentGatewayProvider), isNull);
    });


    test('the demo gateway answers a labelled sample without a network call',
        () async {
      const g = DemoAiAnalysisGateway();
      final r = await g.analyze(digest, deviceId: 'd', appVersion: 'v');
      expect(r.isSample, isTrue);
      expect(r.model, AiAnalysisResult.demoModel);
      expect(aiSampleLabel, 'Sample analysis (demo)');
      expect(FakeAiAnalysisGateway.sample.isSample, isFalse);
    });
  });

  test('headers are untouched on every lane', () async {
    var seen = 0;
    final c = MockClient((req) async {
      seen++;
      for (final e in headers.entries) {
        expect(req.headers[e.key], startsWith(e.value));
      }
      final kind = (jsonDecode(req.body) as Map)['kind'];
      if (kind == 'attest_challenge') {
        return http.Response('{"challenge": "c"}', 200);
      }
      return http.Response(FakeBackend.answer, 200);
    });
    await AiAccess(
        url: _url,
        prefs: prefs,
        client: c,
        attest: attest,
        purchaseProof: () => proof).post(digest, headers);
    expect(seen, greaterThanOrEqualTo(4));
  });
}
