// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The Live map's line when the base refuses the mobile's pings (an old
// key): it appears the moment the radio layer notes the NAK, and goes
// when a ping is answered.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/base_node.dart';
import 'package:mesh_analyzer/services/radio_roles.dart';
import 'package:mesh_analyzer/services/stale_node_key.dart';
import 'package:mesh_analyzer/ui/widgets/setup_mismatch_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('appears on a refused ping, goes on an answered one',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      baseNodePrefKey: 20,
      RadioRoles.mobileNodeKey: 10,
    });
    final prefs = await SharedPreferences.getInstance();
    var taps = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
          home: Scaffold(body: StaleKeyBanner(onFix: () => taps++))),
    ));
    expect(find.byKey(const ValueKey('stale-key-banner')), findsNothing);

    await tester.runAsync(
        () => StaleNodeKey.noteRefused(prefs, sender: 10, target: 20));
    await tester.pump();
    expect(
        find.text('The base node refuses this mobile node\'s pings: it has '
            'an old key for it. Connect to the base node and run Node Setup '
            'on it again.'),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('stale-key-banner')));
    expect(taps, 1);

    await tester.runAsync(() => StaleNodeKey.noteAnswered(prefs, a: 10, b: 20));
    await tester.pump();
    expect(find.byKey(const ValueKey('stale-key-banner')), findsNothing);
  });

  testWidgets('closed on the Live map: stays away until the problem changes',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      baseNodePrefKey: 20,
      RadioRoles.mobileNodeKey: 10,
      StaleNodeKey.prefKey: '10:20',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const MaterialApp(
          home: Scaffold(body: StaleKeyBanner(dismissible: true))),
    ));
    expect(find.byKey(const ValueKey('stale-key-banner')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('stale-key-close')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(find.byKey(const ValueKey('stale-key-banner')), findsNothing);

    // Pings are now refused on air: a different problem, shown again.
    await tester.runAsync(
        () => StaleNodeKey.noteRefused(prefs, sender: 10, target: 20));
    await tester.pump();
    expect(find.byKey(const ValueKey('stale-key-banner')), findsOneWidget);
  });

  testWidgets('Node Setup shows it without a close key', (tester) async {
    SharedPreferences.setMockInitialValues({
      baseNodePrefKey: 20,
      RadioRoles.mobileNodeKey: 10,
      StaleNodeKey.prefKey: '10:20',
      StaleKeyBanner.dismissedPrefKey: '10:20',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const MaterialApp(home: Scaffold(body: StaleKeyBanner())),
    ));
    expect(find.byKey(const ValueKey('stale-key-banner')), findsOneWidget);
    expect(find.byKey(const ValueKey('stale-key-close')), findsNothing);
  });

  testWidgets('a NAK between other nodes says nothing', (tester) async {
    SharedPreferences.setMockInitialValues({
      baseNodePrefKey: 20,
      RadioRoles.mobileNodeKey: 10,
    });
    final prefs = await SharedPreferences.getInstance();
    await StaleNodeKey.noteRefused(prefs, sender: 10, target: 99);
    expect(StaleNodeKey.read(prefs), isNull);
  });
}
