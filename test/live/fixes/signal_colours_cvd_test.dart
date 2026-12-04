// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Settings → Display → "Color-blind safe colors" (off by default): the
// default ramp never changes, the safe ramp is ordered and distinct, the
// pref and the switch drive SignalColorMapper for every caller.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/ping_path.dart';
import 'package:mesh_analyzer/services/range_stats.dart' show PingPoint;
import 'package:mesh_analyzer/services/signal_colours_setting.dart';
import 'package:mesh_analyzer/ui/screens/settings_screen.dart';
import 'package:mesh_analyzer/ui/widgets/ping_dots.dart';
import 'package:mesh_analyzer/ui/widgets/range_polar_plot.dart';
import 'package:mesh_analyzer/utils/link_margin.dart';
import 'package:mesh_analyzer/utils/signal_color_mapper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_mesh_radio.dart';

/// Relative luminance (WCAG), for the "ordered in lightness" checks.
double _lum(Color c) => c.computeLuminance();

void main() {
  tearDown(() => SignalColorMapper.colourBlindSafe = false);

  group('default ramp (option off) is unchanged', () {
    setUp(() => SignalColorMapper.colourBlindSafe = false);

    test('pinned colours', () {
      expect(SignalColorMapper.fromMargin(0), const Color(0xFFC0392B));
      expect(SignalColorMapper.fromMargin(-5), const Color(0xFFC0392B));
      expect(SignalColorMapper.fromMargin(10), const Color(0xFFF1C40F));
      expect(SignalColorMapper.fromMargin(20), const Color(0xFF27AE60));
      expect(SignalColorMapper.fromMargin(40), const Color(0xFF27AE60));
      expect(SignalColorMapper.fromMargin(5),
          Color.lerp(const Color(0xFFC0392B), const Color(0xFFF1C40F), 0.5));
      expect(SignalColorMapper.fromMargin(15),
          Color.lerp(const Color(0xFFF1C40F), const Color(0xFF27AE60), 0.5));
      expect(SignalColorMapper.fromRssi(-140), const Color(0xFFC0392B));
      expect(SignalColorMapper.fromRssi(-30), const Color(0xFF27AE60));
      expect(SignalColorMapper.fromRssi(-85), const Color(0xFFF1C40F));
      expect(SignalColorMapper.noData, const Color(0xFFBBBBBB));
    });
  });

  group('yes/no colours outside the ramp follow the option', () {
    test('off: exactly today\'s green, red and yellow everywhere', () {
      SignalColorMapper.colourBlindSafe = false;
      const green = Color(0xFF27AE60), red = Color(0xFFC0392B);
      const yellow = Color(0xFFF1C40F);
      expect(SignalColorMapper.good, green);
      expect(SignalColorMapper.bad, red);
      expect(SignalColorMapper.unknown, yellow);
      // Path colouring (ping_dots), the polar plot and its legend.
      expect(pathDirectColour, green);
      expect(pathLostColour, red);
      expect(pathUnknownRelayColour, yellow);
      expect(polarAckedColor, green);
      expect(polarMissedColor, red);
      expect(
          pingDotStyle(const PingPath(PingPathKind.direct),
              colouring: PingColouring.path),
          const PingDotStyle(green, PingShape.filled));
      expect(
          polarPingColor(
              const PingPoint(
                  distanceM: 100,
                  eastM: 0,
                  northM: 100,
                  acked: true,
                  implicit: false),
              PolarColorMode.result),
          green);
    });

    test('on: the safe ramp\'s blue, vermillion and yellow', () {
      SignalColorMapper.colourBlindSafe = true;
      expect(SignalColorMapper.good, const Color(0xFF0072B2));
      expect(SignalColorMapper.bad, const Color(0xFFD55E00));
      expect(SignalColorMapper.unknown, const Color(0xFFF0E442));
      expect(pathDirectColour, SignalColorMapper.good);
      expect(pathLostColour, SignalColorMapper.bad);
      expect(polarMissedColor, SignalColorMapper.bad);
      expect(
          pingDotStyle(const PingPath(PingPathKind.lost),
              colouring: PingColouring.path),
          const PingDotStyle(Color(0xFFD55E00), PingShape.hollow));
    });
  });

  group('colour-blind safe ramp (option on)', () {
    setUp(() => SignalColorMapper.colourBlindSafe = true);

    test('endpoints and middle are the Okabe–Ito stops', () {
      expect(SignalColorMapper.fromMargin(0), const Color(0xFFD55E00));
      expect(SignalColorMapper.fromMargin(-10), const Color(0xFFD55E00));
      expect(SignalColorMapper.fromMargin(10), const Color(0xFFF0E442));
      expect(SignalColorMapper.fromMargin(20), const Color(0xFF0072B2));
      expect(SignalColorMapper.fromMargin(60), const Color(0xFF0072B2));
      expect(SignalColorMapper.fromRssi(-140), const Color(0xFFD55E00));
      expect(SignalColorMapper.fromRssi(-30), const Color(0xFF0072B2));
    });

    test('no red-green: bad is orange, good is blue', () {
      final bad = SignalColorMapper.fromMargin(0);
      final good = SignalColorMapper.fromMargin(20);
      expect(bad.r, greaterThan(bad.b));
      expect(good.b, greaterThan(good.r));
      expect(good.b, greaterThan(good.g));
    });

    test('ordered: lighter towards the middle from both ends', () {
      double at(double m) => _lum(SignalColorMapper.fromMargin(m));
      for (var m = 0.0; m < 10; m += 0.5) {
        expect(at(m + 0.5), greaterThan(at(m)), reason: 'rising at $m dB');
      }
      for (var m = 10.0; m < 20; m += 0.5) {
        expect(at(m + 0.5), lessThan(at(m)), reason: 'falling at $m dB');
      }
    });

    test('the four band swatches are four different colours', () {
      final colours = {for (final b in MarginBand.values) b.colour};
      expect(colours, hasLength(4));
      expect(MarginBand.below.colour, const Color(0xFFD55E00));
      expect(MarginBand.weak.colour, const Color(0xFFE69F00));
      expect(MarginBand.good.colour, const Color(0xFF56B4E9));
      expect(MarginBand.strong.colour, const Color(0xFF0072B2));
    });
  });

  group('pref', () {
    test('off when unset, on when set', () async {
      SharedPreferences.setMockInitialValues({});
      SignalColorMapper.load(await SharedPreferences.getInstance());
      expect(SignalColorMapper.colourBlindSafe, isFalse);
      SharedPreferences.setMockInitialValues(
          {SignalColorMapper.prefColourBlindSafe: true});
      SignalColorMapper.load(await SharedPreferences.getInstance());
      expect(SignalColorMapper.colourBlindSafe, isTrue);
      expect(SignalColorMapper.fromMargin(0), const Color(0xFFD55E00));
    });

    test('the provider reads it and writes it, and sets the switch', () async {
      SharedPreferences.setMockInitialValues(
          {SignalColorMapper.prefColourBlindSafe: true});
      final prefs = await SharedPreferences.getInstance();
      SignalColorMapper.colourBlindSafe = false;
      final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(container.dispose);
      expect(container.read(signalColoursCvdProvider), isTrue);
      expect(SignalColorMapper.colourBlindSafe, isTrue);
      container.read(signalColoursCvdProvider.notifier).set(false);
      expect(container.read(signalColoursCvdProvider), isFalse);
      expect(SignalColorMapper.colourBlindSafe, isFalse);
      expect(prefs.getBool(SignalColorMapper.prefColourBlindSafe), isFalse);
    });
  });

  testWidgets('Settings → Display: the switch, off by default, turns it on',
      (tester) async {
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meshRadioProvider.overrideWithValue(FakeMeshRadio(myNodeId: 10)),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('settings-signal-colours-cvd'));
    expect(row, findsOneWidget);
    expect(find.text('Color-blind safe colors'), findsOneWidget);
    // Next to Units and Appearance, in Display.
    expect(tester.getTopLeft(row).dy,
        lessThan(tester.getTopLeft(find.text('Units')).dy));
    expect(tester.getTopLeft(find.text('DISPLAY')).dy,
        lessThan(tester.getTopLeft(row).dy));
    final toggle = find.descendant(of: row, matching: find.byType(Switch));
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(SignalColorMapper.colourBlindSafe, isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(SignalColorMapper.colourBlindSafe, isTrue);
    expect(prefs.getBool(SignalColorMapper.prefColourBlindSafe), isTrue);
  });
}
