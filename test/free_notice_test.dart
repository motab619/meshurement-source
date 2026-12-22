// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// After the update: what 1.0 to 1.1.1 stored for the AI and Pro is
// deleted, and someone whose yearly plan was still running sees one notice.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/retired_prefs.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';
import 'package:mesh_analyzer/ui/widgets/free_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 20);
  final until = DateTime(2026, 12, 31);

  Future<SharedPreferences> prefs(Map<String, Object> v) async {
    SharedPreferences.setMockInitialValues(v);
    return SharedPreferences.getInstance();
  }

  test('AI and Pro prefs are deleted, nothing else', () async {
    final p = await prefs({
      'ai_analysis_consent': true,
      'ai_analysis_abc123': '{}',
      'ai_device_id': 'x',
      'ai_attest_key_v1': 'k',
      'ai_attest_pending_key_v1': 'k',
      'plan_ai_consent_offered_v1': true,
      'pro_entitlement_v1': '{"plan":"lifetime"}',
      'pro_trial_v1': '{}',
      'base_node_num': 7,
    });
    await removeRetiredPrefs(p, now: now);
    expect(p.getKeys(), {'base_node_num'});
    expect(freeNoticeUntil(p), isNull);
  });

  test('a running yearly plan leaves one notice; expired or none: never',
      () async {
    var p = await prefs({
      'pro_entitlement_v1':
          '{"plan":"yearly","expiryMs":${until.millisecondsSinceEpoch}}'
    });
    await removeRetiredPrefs(p, now: now);
    expect(freeNoticeUntil(p), until);
    expect(p.containsKey('pro_entitlement_v1'), isFalse);
    await removeRetiredPrefs(p, now: now); // next launch: still due
    expect(freeNoticeUntil(p), until);

    p = await prefs({
      'pro_entitlement_v1': '{"plan":"yearly","expiryMs":'
          '${DateTime(2026, 12, 1).millisecondsSinceEpoch}}'
    });
    await removeRetiredPrefs(p, now: now);
    expect(freeNoticeUntil(p), isNull);

    p = await prefs({'pro_entitlement_v1': 'garbage'});
    await removeRetiredPrefs(p, now: now);
    expect(freeNoticeUntil(p), isNull);
  });

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 1.3),
  ]) {
    testWidgets('the notice at ${size.width} x$scale: shown once',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final p = await prefs({freeNoticePref: until.millisecondsSinceEpoch});
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () => maybeShowFreeNotice(context, p),
                child: const Text('go'))),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('Meshurement is free now'), findsOneWidget);
      expect(find.textContaining('Dec 31, 2026'), findsOneWidget);
      expect(find.byKey(const ValueKey('free-notice-manage')), findsOneWidget);
      expect(find.byKey(const ValueKey('free-notice-refund')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('free-notice-ok')));
      await tester.pumpAndSettle();
      expect(freeNoticeUntil(p), isNull);

      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('Meshurement is free now'), findsNothing);
    });
  }
}
