// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Pumps the welcome flow (every page) and the Pro paywall (a gated feature,
// and Pro active) in the front-panel look: phone dark and light, a 320 px
// phone at text 1.3 and an iPad, failing on any exception or overflow.
// With PANEL_RENDER_DIR=<dir> it writes each case as a PNG:
//   PANEL_RENDER_DIR=/some/dir flutter test test/panel_screens/guided/onboarding_paywall_render_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/gps_service.dart';
import 'package:mesh_analyzer/services/pro_entitlement.dart';
import 'package:mesh_analyzer/ui/screens/onboarding/welcome_flow.dart';
import 'package:mesh_analyzer/ui/screens/pro_paywall_screen.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';

import '../../fakes/fake_location_backend.dart';
import '../../fakes/fake_mesh_radio.dart';
import '../../fakes/fake_radio_scanner.dart';
import '../../pro_entitlement_test.dart' show FakeStore;

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  final dir = Platform.environment['PANEL_RENDER_DIR'];

  setUpAll(() async {
    await _font('B612', [
      'B612-Regular.ttf',
      'B612-Italic.ttf',
      'B612-Bold.ttf',
      'B612-BoldItalic.ttf',
    ]);
    await _font('B612Mono', ['B612Mono-Regular.ttf', 'B612Mono-Bold.ttf']);
    // The welcome pages set prose in the platform face (Roboto in tests).
    await _font('Roboto', ['B612-Regular.ttf', 'B612-Bold.ttf']);
  });

  final variants = <(String, Size, bool, double)>[
    ('phone-dark', const Size(390, 844), true, 1.0),
    ('phone-light', const Size(390, 844), false, 1.0),
    ('narrow-dark-x1.3', const Size(320, 640), true, 1.3),
    ('ipad-light', const Size(1024, 1366), false, 1.0),
  ];

  Future<void> shot(WidgetTester tester, String name) async {
    if (dir == null) return;
    final boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(dir).createSync(recursive: true);
      File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  Widget app(SharedPreferences prefs, Widget home,
      {required bool dark, required double scale, ProEntitlement? pro}) {
    return RepaintBoundary(
      key: const ValueKey('shot'),
      child: ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          aiAnalysisAvailableProvider.overrideWithValue(true),
          gpsServiceProvider.overrideWithValue(GpsService(
              backend: FakeLocationBackend(
                  permission: LocationPermission.whileInUse))),
          radioScannerProvider.overrideWithValue(FakeRadioScanner(const [])),
          meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 1)),
          if (pro != null) proEntitlementProvider.overrideWithValue(pro),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
  }

  for (final (vName, size, dark, scale) in variants) {
    testWidgets('welcome-$vName', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = size * 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
          app(prefs, const WelcomeFlow(), dark: dark, scale: scale));
      await tester.pumpAndSettle();
      for (var page = 1; page <= 4; page++) {
        expect(tester.takeException(), isNull, reason: 'page $page threw');
        await shot(tester, 'welcome-$page-$vName');
        if (page < 4) {
          await tester.tap(find.byKey(const ValueKey('welcome-next')));
          await tester.pumpAndSettle();
        }
      }
      expect(find.text('04/04'), findsOneWidget);
    });

    for (final active in [false, true]) {
      final name = 'paywall-${active ? 'active' : 'gated'}-$vName';
      testWidgets(name, (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final pro = ProEntitlement(
            prefs: prefs,
            store: FakeStore(),
            clock: () => DateTime(2026, 11, 27),
            proOverride: active);
        tester.view.devicePixelRatio = 2;
        // Tall enough for the whole page in one picture.
        tester.view.physicalSize =
            Size(size.width, dir == null ? size.height : 2200) * 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(app(
            prefs,
            ProPaywallScreen(
                feature: active ? null : ProFeature.guidedTests),
            dark: dark,
            scale: scale,
            pro: pro));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$name threw');
        await shot(tester, name);
      });
    }
  }
}
