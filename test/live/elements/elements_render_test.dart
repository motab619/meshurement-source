// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Package C renders: the Link test meter, the Survey element and the
// logbook in every state, Night and Bright at 390 wide, one at 320 wide
// with text 1.3, one at iPad width. Fails on any exception or overflow
// and checks each element keeps one height per mode. LIVE_RENDER_DIR=<dir>
// writes PNGs.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/providers.dart' show useMilesProvider;
import 'package:mesh_analyzer/ui/live/elements/element_providers.dart';
import 'package:mesh_analyzer/ui/live/elements/meter_logic.dart';
import 'package:mesh_analyzer/ui/live/live.dart';
import 'package:mesh_analyzer/ui/panel/panel.dart';
import 'package:mesh_analyzer/ui/theme/app_theme.dart';

final _dir = Platform.environment['LIVE_RENDER_DIR'];

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var any = false;
  for (final p in paths) {
    final f = File(p);
    if (!f.existsSync()) continue;
    any = true;
    loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  if (any) await loader.load();
}

Future<void> _loadFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/develop/flutter';
  final material = '$flutterRoot/bin/cache/artifacts/material_fonts';
  await _font('B612', [
    'assets/fonts/B612-Regular.ttf',
    'assets/fonts/B612-Bold.ttf',
  ]);
  await _font('B612Mono', [
    'assets/fonts/B612Mono-Regular.ttf',
    'assets/fonts/B612Mono-Bold.ttf',
  ]);
  await _font(
      'Roboto', ['$material/Roboto-Regular.ttf', '$material/Roboto-Bold.ttf']);
  await _font('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
}

Future<void> _png(WidgetTester tester, GlobalKey key, String name) async {
  final dir = _dir;
  if (dir == null || dir.isEmpty) return;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

final _now = DateTime(2026, 11, 27, 15, 42, 30);

LiveReading _r({
  Duration age = const Duration(seconds: 8),
  String label = 'Cedar Roof Node',
  int num = 0xa385,
  double? margin = 14.2,
  double? up,
  int? hops = 0,
  String? relay,
  bool fromBase = false,
  LiveReadingKind kind = LiveReadingKind.packetHeard,
  bool? first,
  LiveTelemetry? telemetry,
  RadioProtocol protocol = RadioProtocol.meshtastic,
}) =>
    LiveReading(
      time: _now.subtract(age),
      protocol: protocol,
      nodeNum: num,
      nodeLabel: label,
      fromBase: fromBase,
      hops: hops,
      relayLabel: relay,
      marginDb: margin,
      uplinkMarginDb: up,
      kind: kind,
      firstThisSession: first,
      telemetry: telemetry,
      latitude: 33.680,
      longitude: -116.240,
      rowId: num * 1000 + age.inSeconds,
    );

LiveReading _reply(
        {Duration age = const Duration(seconds: 8),
        double? m = 14.2,
        double? up}) =>
    _r(
        age: age,
        label: 'MeshTest Base',
        num: 0x29,
        margin: m,
        up: up,
        fromBase: true,
        kind: LiveReadingKind.pingReply);

const _main = LiveNodeLine(
    slot: LiveNodeSlot.main,
    protocol: RadioProtocol.meshtastic,
    rangeSetting: 'Long Fast');
const _second = LiveNodeLine(
    slot: LiveNodeSlot.second,
    protocol: RadioProtocol.meshcore,
    rangeSetting: 'SoCal');

LiveModeLineData _line(StartMode mode,
        {bool recording = true, bool two = false}) =>
    LiveModeLineData(
      recording: recording,
      startedAt: recording ? _now.subtract(const Duration(minutes: 23)) : null,
      mode: mode,
      nodes: [_main, if (two) _second],
    );

List<PingMark> _marks(String pattern) => [
      for (var i = 0; i < pattern.length; i++)
        PingMark(
            sentAt: _now.subtract(Duration(minutes: pattern.length - i)),
            answered: pattern[i] == 'o'),
    ];

/// One state of a widget: what the providers say.
class _State {
  final String name;
  final List<LiveReading> readings;
  final LiveModeLineData line;
  final List<LiveAlert> alerts;
  final PingSchedule? schedule;
  final List<PingMark> marks;
  final QuietSpell? quiet;
  final NodesHeard? nodes;

  const _State(
    this.name, {
    this.readings = const [],
    required this.line,
    this.alerts = const [],
    this.schedule,
    this.marks = const [],
    this.quiet,
    this.nodes,
  });
}

class _Marks extends RecentPingMarks {
  _Marks(this.value);
  final List<PingMark> value;
  @override
  List<PingMark> build() => value;
}

class _Quiet extends QuietSpellNotifier {
  _Quiet(this.value);
  final QuietSpell? value;
  @override
  QuietSpell? build() => value;
}

Widget _host(_State s, Widget child,
        {required bool dark, double scale = 1, GlobalKey? key}) =>
    ProviderScope(
      overrides: [
        liveClockProvider.overrideWithValue(() => _now),
        recentReadingsProvider.overrideWithValue(s.readings),
        liveReadingProvider.overrideWithValue(s.readings.firstOrNull),
        liveModeLineProvider.overrideWithValue(s.line),
        liveAlertsProvider.overrideWithValue(s.alerts),
        liveAlertProvider.overrideWithValue(s.alerts.firstOrNull),
        linkPingScheduleProvider.overrideWithValue(s.schedule),
        recentPingMarksProvider.overrideWith(() => _Marks(s.marks)),
        quietSpellProvider.overrideWith(() => _Quiet(s.quiet)),
        nodesHeardProvider.overrideWith((ref) => Stream.value(s.nodes)),
        useMilesProvider.overrideWithValue(true),
        logbookNodePositionsProvider.overrideWithValue({
          0xa385: const LatLng(33.700, -116.200),
          0x51: const LatLng(33.690, -116.250),
        }),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: c!,
          ),
          home: Builder(builder: (context) {
            final pc = PanelColors.of(context);
            return Scaffold(
              backgroundColor: pc.face,
              body: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: child,
                ),
              ),
            );
          }),
        ),
      ),
    );

const _tele = LiveTelemetry(temperatureC: 35, humidityPct: 20, batteryPct: 80);
const _seventeen = NodesHeard(total: 17, direct: 5, relayOnly: 3);

final _linkStates = [
  _State('ready', line: _line(StartMode.linkTest, recording: false)),
  _State('idle-reading',
      line: _line(StartMode.linkTest, recording: false),
      readings: [_reply(age: const Duration(seconds: 40))]),
  _State('waiting',
      line: _line(StartMode.linkTest),
      schedule: const PingSchedule(intervalSec: 60)),
  _State('fresh',
      line: _line(StartMode.linkTest),
      readings: [_reply()],
      schedule: const PingSchedule(intervalSec: 60),
      marks: _marks('ooooxooooo')),
  _State('aging',
      line: _line(StartMode.linkTest),
      readings: [_reply(age: const Duration(seconds: 95), m: 6.4)],
      schedule: const PingSchedule(intervalSec: 60),
      marks: _marks('oooooooox')),
  _State('old',
      line: _line(StartMode.linkTest),
      readings: [_reply(age: const Duration(minutes: 4, seconds: 5), m: 22)],
      schedule: const PingSchedule(intervalSec: 60),
      marks: _marks('ooooooxx')),
  _State('missed',
      line: _line(StartMode.linkTest),
      readings: [_reply(age: const Duration(seconds: 68), m: -2.6)],
      schedule: const PingSchedule(intervalSec: 60),
      marks: _marks('ooxoooooox')),
  _State('base-not-heard',
      line: _line(StartMode.linkTest),
      readings: [_reply(age: const Duration(minutes: 2, seconds: 41))],
      alerts: [
        LiveAlert(
            level: LiveAlertLevel.amber,
            id: LiveAlertId.baseNotHeard,
            title: 'Base not heard',
            text: "Haven't heard the base node since 15:39.",
            since: _now.subtract(const Duration(minutes: 2, seconds: 10))),
      ],
      schedule: const PingSchedule(intervalSec: 60),
      marks: _marks('oooooooxxx')),
  _State('two-way',
      line: _line(StartMode.linkTest),
      readings: [_reply(up: 6.5)],
      schedule: const PingSchedule(intervalSec: 70),
      marks: _marks('oooooooooo')),
  _State('countdown',
      line: _line(StartMode.linkTest),
      readings: [_reply(age: const Duration(seconds: 47), m: 52)],
      schedule: PingSchedule(
          intervalSec: 60, nextAt: _now.add(const Duration(seconds: 13))),
      marks: _marks('ooo')),
];

final _surveyStates = [
  _State('ready', line: _line(StartMode.survey, recording: false)),
  _State('idle-reading',
      line: _line(StartMode.survey, recording: false),
      readings: [_r(age: const Duration(seconds: 25))]),
  _State('quiet-before-first',
      line: _line(StartMode.survey),
      quiet: QuietSpell(
          since: _now.subtract(const Duration(minutes: 10, seconds: 4)),
          distanceM: 3380)),
  _State('new-node',
      line: _line(StartMode.survey),
      readings: [
        _r(age: const Duration(seconds: 1), first: true, label: 'Solar Ridge')
      ],
      nodes: _seventeen),
  _State('repeat-node',
      line: _line(StartMode.survey),
      readings: [_r(age: const Duration(seconds: 1), first: false)],
      nodes: _seventeen),
  _State('via-relay',
      line: _line(StartMode.survey),
      readings: [
        _r(
            age: const Duration(seconds: 12),
            first: false,
            hops: 1,
            relay: 'Solar Ridge',
            label: 'KJ6 Roof',
            num: 0x51,
            margin: 3.1)
      ],
      nodes: _seventeen),
  _State('telemetry',
      line: _line(StartMode.survey),
      readings: [
        _r(age: const Duration(seconds: 20), first: false, telemetry: _tele)
      ],
      nodes: _seventeen),
  _State('quiet-spell',
      line: _line(StartMode.survey),
      readings: [_r(age: const Duration(minutes: 6, seconds: 12), hops: 2)],
      quiet: QuietSpell(
          since: _now.subtract(const Duration(minutes: 6, seconds: 12)),
          distanceM: 2900),
      nodes: _seventeen),
  _State('two-nodes',
      line: _line(StartMode.survey, two: true),
      readings: [
        _r(
            age: const Duration(seconds: 6),
            first: false,
            label: 'a3f2…',
            protocol: RadioProtocol.meshcore,
            margin: 24.5)
      ],
      nodes: const NodesHeard(total: 21, direct: 7)),
];

List<LiveReading> _logRows(int n) => [
      for (var i = 0; i < n; i++)
        switch (i % 4) {
          0 => _r(
              age: Duration(seconds: 2 + i * 37),
              first: i == 0,
              label: 'Solar Ridge',
              num: 0x51,
              margin: 12.4 - i * 0.2,
              telemetry: i == 0 ? _tele : null),
          1 => _r(
              age: Duration(seconds: 2 + i * 37),
              first: false,
              hops: 1,
              relay: 'Solar Ridge',
              label: 'Cedar Roof Node',
              margin: 4.0),
          2 => _r(
              age: Duration(seconds: 2 + i * 37),
              first: i == 2,
              hops: 2,
              label: '!b1c4',
              num: 0xb1c4 + i,
              margin: -3.0),
          _ => _r(
              age: Duration(seconds: 2 + i * 37),
              first: false,
              label: 'a3f2…',
              num: 0xa3f2,
              protocol: RadioProtocol.meshcore,
              margin: 26),
        },
    ];

void main() {
  setUpAll(_loadFonts);

  Future<double> pumpOne(WidgetTester tester, _State s, Widget w,
      {required bool dark,
      required Size size,
      double scale = 1,
      required String name}) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_host(s, w, dark: dark, scale: scale, key: key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: name);
    final h = tester.getSize(find.byWidget(w)).height;
    await _png(tester, key, name);
    await tester.pumpWidget(const SizedBox());
    return h;
  }

  for (final dark in [true, false]) {
    final theme = dark ? 'dark' : 'light';
    testWidgets('Link test meter, every state, $theme', (tester) async {
      final heights = <String, double>{};
      for (final s in _linkStates) {
        heights[s.name] = await pumpOne(tester, s, const LinkMeter(),
            dark: dark,
            size: const Size(390, 260),
            name: 'link-${s.name}-$theme');
      }
      // ignore: avoid_print
      print('LinkMeter heights ($theme, 390): $heights');
      final recording = {
        for (final e in heights.entries)
          if (!e.key.startsWith('ready') && !e.key.startsWith('idle'))
            e.key: e.value
      };
      expect(recording.values.toSet(), hasLength(1),
          reason: 'one height while recording: $recording');
    });

    testWidgets('Survey element, every state, $theme', (tester) async {
      final heights = <String, double>{};
      for (final s in _surveyStates) {
        heights[s.name] = await pumpOne(tester, s, const SurveyLastHeard(),
            dark: dark,
            size: const Size(390, 220),
            name: 'survey-${s.name}-$theme');
      }
      // ignore: avoid_print
      print('SurveyLastHeard heights ($theme, 390): $heights');
      expect(heights.values.toSet(), hasLength(1),
          reason: 'one height in every state: $heights');
    });

    testWidgets('logbook with 0, 3 and 40 rows, $theme', (tester) async {
      for (final n in [0, 3, 40]) {
        tester.view.devicePixelRatio = 2;
        tester.view.physicalSize = const Size(390, 844) * 2;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        final s = _State('log',
            line: _line(StartMode.survey),
            readings: _logRows(n),
            nodes: n == 0 ? null : _seventeen,
            quiet: n == 0
                ? QuietSpell(
                    since:
                        _now.subtract(const Duration(minutes: 10, seconds: 4)),
                    distanceM: 3380)
                : null);
        await tester.pumpWidget(_host(
            s,
            Builder(
                builder: (context) => TextButton(
                    onPressed: () => LiveLogbookSheet.show(context),
                    child: const Text('open'))),
            dark: dark,
            key: key));
        await tester.tap(find.text('open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('live-logbook')), findsOneWidget);
        if (n == 0) {
          expect(find.text('Nothing yet · listening 10:04 · 2.1 mi'),
              findsOneWidget);
        } else {
          expect(find.text('17 NODES (5 DIRECT)'), findsOneWidget);
          expect(find.text('SEEN ONLY AS A RELAY: 3'), findsOneWidget);
          expect(find.text('1ST'), findsWidgets);
        }
        await _png(tester, key, 'logbook-$n-$theme');
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('320 wide at text 1.3: no overflow', (tester) async {
    for (final s in [..._linkStates, ..._surveyStates]) {
      final link = _linkStates.contains(s);
      final h = await pumpOne(
          tester, s, link ? const LinkMeter() : const SurveyLastHeard(),
          dark: true,
          size: const Size(320, 300),
          scale: 1.3,
          name: '${link ? 'link' : 'survey'}-${s.name}-320x1.3');
      // ignore: avoid_print
      print('${link ? 'LinkMeter' : 'SurveyLastHeard'} ${s.name} 320x1.3: $h');
    }
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(320, 640) * 2;
    final key = GlobalKey();
    await tester.pumpWidget(_host(
        _State('log',
            line: _line(StartMode.survey),
            readings: _logRows(8),
            nodes: _seventeen),
        Builder(
            builder: (context) => TextButton(
                onPressed: () => LiveLogbookSheet.show(context),
                child: const Text('open'))),
        dark: false,
        scale: 1.3,
        key: key));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    await _png(tester, key, 'logbook-8-320x1.3');
    await tester.pumpWidget(const SizedBox());
    tester.view.reset();
  });

  testWidgets('iPad width, docked', (tester) async {
    final h1 = await pumpOne(tester, _linkStates[3], const LinkMeter(),
        dark: true, size: const Size(1024, 300), name: 'link-fresh-ipad');
    final h2 = await pumpOne(tester, _surveyStates[3], const SurveyLastHeard(),
        dark: false, size: const Size(1024, 300), name: 'survey-new-ipad');
    // ignore: avoid_print
    print('iPad heights: link $h1, survey $h2');
  });

  testWidgets('VoiceOver reads the meter as one sentence', (tester) async {
    final handle = tester.ensureSemantics();
    await tester
        .pumpWidget(_host(_linkStates[3], const LinkMeter(), dark: true));
    await tester.pump();
    expect(
        find.bySemanticsLabel(RegExp(
            r'^Link margin good, plus 14 decibels, heard 8 seconds ago')),
        findsOneWidget);
    await tester.pumpWidget(
        _host(_surveyStates[3], const SurveyLastHeard(), dark: true));
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp(r'^New node: Solar Ridge, direct')),
        findsOneWidget);
    expect(find.text('NEW'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    handle.dispose();
  });

  testWidgets('the LOG key and a swipe up open the logbook', (tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(390, 844) * 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        _host(_surveyStates[4], const SurveyLastHeard(), dark: true));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('survey-logbook-key')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('live-logbook')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
        _host(_surveyStates[4], const SurveyLastHeard(), dark: true));
    await tester.pump();
    await tester.fling(find.byKey(const ValueKey('survey-last-heard')),
        const Offset(0, -120), 800);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('live-logbook')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    // A slow drag up opens it too (Andy 2026-11-30).
    await tester.pumpWidget(
        _host(_surveyStates[4], const SurveyLastHeard(), dark: true));
    await tester.pump();
    final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('survey-last-heard'))));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, -6));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('live-logbook')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the highlight ends by itself; the ticker stops with it',
      (tester) async {
    var now = _now;
    final s = _surveyStates[3];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        liveClockProvider.overrideWithValue(() => now),
        recentReadingsProvider.overrideWithValue(s.readings),
        liveReadingProvider.overrideWithValue(s.readings.first),
        liveModeLineProvider.overrideWithValue(s.line),
        quietSpellProvider.overrideWith(() => _Quiet(null)),
        nodesHeardProvider.overrideWith((ref) => Stream.value(s.nodes)),
        useMilesProvider.overrideWithValue(true),
      ],
      child: const MaterialApp(home: Scaffold(body: SurveyLastHeard())),
    ));
    await tester.pump();
    expect(find.text('NEW'), findsOneWidget);
    now = _now.add(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('NEW'), findsNothing);
    expect(find.text('4 S AGO'), findsOneWidget, reason: 'the age ticks');
    await tester.pumpWidget(const SizedBox());
  });
}
