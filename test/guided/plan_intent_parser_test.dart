// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.


import 'package:flutter_test/flutter_test.dart';

import 'package:mesh_analyzer/services/guided/plan_intent_parser.dart';
import 'package:mesh_analyzer/services/guided/plan_models.dart';

const _ctx = ParserContext(
  rigNames: ['Stock whip', '5.8 dBi fiberglass', 'T1000-E', 'Heltec V3'],
  presetNames: {
    'LONG_FAST': 'Long Fast',
    'MEDIUM_FAST': 'Medium Fast',
    'SHORT_FAST': 'Short Fast',
  },
);

/// One row of the table test: what the sentence should yield.
class _Row {
  final String text;
  final PlanTemplate template;
  final List<String>? variants;
  final PlanSide side;
  final bool repeat;
  final int? minutes;
  final RouteKind kind;
  final double minConfidence, maxConfidence;
  final bool clarifies;

  const _Row(
    this.text,
    this.template, {
    this.variants,
    this.side = PlanSide.mobile,
    this.repeat = false,
    this.minutes,
    this.kind = RouteKind.walk,
    required this.minConfidence,
    double? maxConfidence,
    this.clarifies = false,
  }) : maxConfidence = maxConfidence ?? minConfidence;
}

const _rows = [
  _Row('I want to test multiple antennas', PlanTemplate.antennas,
      minConfidence: 0.6, clarifies: true),
  _Row('which range setting is best here', PlanTemplate.rangeSettings,
      minConfidence: 0.6, clarifies: true),
  _Row('compare my T1000-E with the Heltec', PlanTemplate.radios,
      variants: ['T1000-E', 'Heltec V3'], minConfidence: 0.9),
  _Row('does 20 dBm beat 10 dBm on the base', PlanTemplate.txPower,
      variants: ['20', '10'], side: PlanSide.base, minConfidence: 0.9),
  _Row('how far does it reach', PlanTemplate.reach,
      variants: ['Current setup'], minConfidence: 0.9),
  _Row('test the stock whip vs the 5.8 dBi fiberglass twice, 20 minute walks',
      PlanTemplate.antennas,
      variants: ['Stock whip', '5.8 dBi fiberglass'],
      repeat: true,
      minutes: 20,
      minConfidence: 0.9),
  _Row('long fast vs medium fast', PlanTemplate.rangeSettings,
      variants: ['LONG_FAST', 'MEDIUM_FAST'], minConfidence: 0.9),
  _Row('Is MEDIUM_FAST or SHORT_FAST better on a half an hour drive?',
      PlanTemplate.rangeSettings,
      variants: ['MEDIUM_FAST', 'SHORT_FAST'],
      minutes: 30,
      kind: RouteKind.drive,
      minConfidence: 0.9),
  _Row('compare "Big Yagi" and "Rubber duck" on the base antenna',
      PlanTemplate.antennas,
      variants: ['Big Yagi', 'Rubber duck'],
      side: PlanSide.base,
      minConfidence: 0.9),
  _Row('17 vs 27 dBm, both orders', PlanTemplate.txPower,
      variants: ['17', '27'], repeat: true, minConfidence: 0.9),
  _Row('how much power do I need', PlanTemplate.txPower,
      minConfidence: 0.6, clarifies: true),
  _Row('what is the range test distance from the car', PlanTemplate.reach,
      kind: RouteKind.drive, minConfidence: 0.9),
  // TestFlight 2026-11-10: "radio settings" is the range setting.
  _Row('compare two separate radio settings', PlanTemplate.rangeSettings,
      minConfidence: 0.6, clarifies: true),
  _Row('which LoRa settings reach further on my node',
      PlanTemplate.rangeSettings,
      minConfidence: 0.6, clarifies: true),
  _Row('test two nodes', PlanTemplate.radios,
      minConfidence: 0.6, clarifies: true),
  _Row('hello there', PlanTemplate.antennas,
      minConfidence: 0.3, clarifies: true),
  _Row('', PlanTemplate.antennas, minConfidence: 0.3, clarifies: true),
  _Row('whip, dipole, yagi, and a 2 hour walk', PlanTemplate.antennas,
      variants: ['whip', 'dipole', 'yagi'], minutes: 60, minConfidence: 0.9),
  _Row('SF7 against SF9 repeat', PlanTemplate.rangeSettings,
      repeat: true, minConfidence: 0.6, clarifies: true),
  _Row('compare the Heltec with the T1000-E on the base', PlanTemplate.radios,
      variants: ['Heltec V3', 'T1000-E'],
      side: PlanSide.mobile,
      minConfidence: 0.9),
];

void main() {
  test('questions about the mesh around are a Survey', () {
    for (final t in [
      'how many nodes are around me?',
      'Which nodes can I hear from here',
      'any repeaters near me',
      'who can I hear',
      'map the local mesh',
      'I want to go wardriving',
    ]) {
      expect(looksLikeSurvey(t), isTrue, reason: t);
    }
    for (final t in [
      'how far does it reach',
      'compare my two antennas',
      'which of my two nodes reaches further around the hill',
      'test my tx power',
      'I want to see how to eat pepperoni pizza.',
    ]) {
      expect(looksLikeSurvey(t), isFalse, reason: t);
    }
  });

  group('LocalPlanIntentParser', () {
    const parser = LocalPlanIntentParser();

    test('text about something else is not understood', () async {
      final g = await parser.parse('I want to see how to eat pepperoni pizza.',
          ctx: _ctx);
      expect(g.understood, isFalse);
      expect(g.clarification, LocalPlanIntentParser.notUnderstood);
    });

    for (final r in _rows) {
      test('"${r.text}"', () async {
        final g = await parser.parse(r.text, ctx: _ctx);
        final i = g.intent;
        expect(i.validate(), isNull, reason: 'always a valid intent');
        expect(i.template, r.template);
        expect(i.side, r.side);
        expect(i.repeat, r.repeat);
        expect(i.route.kind, r.kind);
        if (r.minutes != null) expect(i.route.minutes, r.minutes);
        if (r.variants != null) expect(i.variants, r.variants);
        expect(
            g.confidence, inInclusiveRange(r.minConfidence, r.maxConfidence));
        expect(g.clarification, r.clarifies ? isNotNull : isNull);
        if (r.text.isNotEmpty) expect(i.question, r.text);
      });
    }

    test('a lone short/medium/long is that family\'s Fast preset', () async {
      // Field test 2026-11-13: "compare medium and long presets" planned
      // the table's first two presets instead.
      for (final (text, want) in [
        ('compare medium and long presets', ['MEDIUM_FAST', 'LONG_FAST']),
        (
          'I want to compare range settings long and medium',
          ['LONG_FAST', 'MEDIUM_FAST']
        ),
        ('short vs long fast preset', ['SHORT_FAST', 'LONG_FAST']),
        ('medium fast and long, how long a walk', ['MEDIUM_FAST', 'LONG_FAST']),
      ]) {
        final g = await parser.parse(text, ctx: _ctx);
        expect(g.intent.template, PlanTemplate.rangeSettings, reason: text);
        expect(g.intent.variants, want, reason: text);
      }
    });

    test('placeholders ask for the names', () async {
      final g = await parser.parse('antennas', ctx: _ctx);
      expect(g.intent.variants, ['Antenna A', 'Antenna B']);
      expect(g.clarification, contains('Which two antennas'));
      final p = await parser.parse('tx power', ctx: const ParserContext());
      expect(p.intent.template, PlanTemplate.txPower);
      expect(p.intent.validate(), isNull);
      expect(p.clarification, contains('dBm'));
    });

    test('a single named variant gets a placeholder partner', () async {
      final g = await parser.parse('test the stock whip', ctx: _ctx);
      expect(g.intent.template, PlanTemplate.antennas);
      expect(g.intent.variants.first, 'Stock whip');
      expect(g.intent.variants.length, 2);
      expect(g.confidence, 0.6);
      expect(g.clarification, contains('Stock whip'));
    });

    test('truncates to the variant limit and keeps names unique', () async {
      final g = await parser.parse(
          'compare antennas "A", "B", "C", "D", "E", "b"',
          ctx: const ParserContext());
      expect(g.intent.variants, ['A', 'B', 'C', 'D']);
      expect(g.intent.validate(), isNull);
    });

    test('presets without a radio use the Meshtastic names', () async {
      final g = await parser.parse('Long Fast or Short Turbo?',
          ctx: const ParserContext());
      expect(g.intent.variants, ['LONG_FAST', 'SHORT_TURBO']);
    });

    test('route minutes are clamped to the limits', () async {
      final short = await parser.parse('how far, 2 minute walk', ctx: _ctx);
      expect(short.intent.route.minutes, PlanLimits.minRouteMinutes);
      final long = await parser.parse('how far, 3 hours', ctx: _ctx);
      expect(long.intent.route.minutes, PlanLimits.maxRouteMinutes);
    });

    test('a position in the text is not kept as the question', () async {
      final g =
          await parser.parse('antennas from 33.68007, -116.24006', ctx: _ctx);
      expect(g.intent.question, isNull);
      expect(g.intent.template, PlanTemplate.antennas);
    });
  });

}
