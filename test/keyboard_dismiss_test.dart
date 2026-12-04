// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Leaving a screen with a focused text field hides the keyboard (Andy
// 2026-11-30: it stayed up over the Live map after the guided Ask).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/app.dart';

void main() {
  testWidgets('pop and push drop text focus', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: nav,
      navigatorObservers: [KeyboardDismissObserver()],
      home: const Scaffold(body: Text('home')),
    ));
    nav.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: TextField(key: ValueKey('f')))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('f')));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context?.widget,
        isNot(isA<EditableText>()));
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
