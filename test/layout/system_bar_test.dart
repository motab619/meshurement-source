// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/ui/panel_screens/settings/panel_rows.dart';

void main() {
  testWidgets('the last row scrolls clear of Android\'s navigation bar',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PanelPage(children: [
          for (var i = 0; i < 12; i++) SizedBox(height: 120, child: Text('$i')),
          const SizedBox(key: ValueKey('last'), height: 40),
        ]),
      ),
    ));
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();

    final last = tester.getRect(find.byKey(const ValueKey('last')));
    expect(last.bottom, lessThanOrEqualTo(800 - 48));
  });
}
