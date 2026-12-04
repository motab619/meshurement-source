// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/radio/mesh_radio.dart';
import '../../../data/radio/meshcore/meshcore_presets.dart';
import '../../../data/radio/meshtastic/meshtastic_presets.dart';
import '../../../providers.dart';
import '../../../services/live/live_mode.dart' show chosenStartModeProvider;
import '../../panel_screens/start/start_kit.dart' show StartMode;
import '../../../services/guided/plan_intent_parser.dart'
    show AiPlanIntentParser, LocalPlanIntentParser, looksLikeSurvey;
import '../../../services/guided/plan_models.dart';
import '../../../services/privacy_settings.dart';
import '../../../services/pro_entitlement.dart';
import '../../panel/panel.dart';
import '../../widgets/ai_analysis_card.dart' show showAiConsentSheet;
import '../../widgets/guided/guided_styles.dart';
import '../pro_paywall_screen.dart';
import 'guided_test_flow.dart';
import '../../../utils/app_info.dart';
import '../../../utils/user_errors.dart';
import '../../layout/window_class.dart';

/// The sentence a chip puts in the field.
String chipSentence(PlanTemplate t) => switch (t) {
      PlanTemplate.antennas => 'I want to compare antennas',
      PlanTemplate.rangeSettings => 'I want to compare range settings',
      PlanTemplate.radios => 'I want to compare two nodes',
      PlanTemplate.txPower => 'I want to compare TX power',
      PlanTemplate.reach => 'How far does my setup reach?',
    };

/// The chip's small cyan glyph (from the mock).
String chipGlyph(PlanTemplate t) => switch (t) {
      PlanTemplate.antennas => '⟟',
      PlanTemplate.rangeSettings => '≋',
      PlanTemplate.radios => '▣',
      PlanTemplate.txPower => '▲',
      PlanTemplate.reach => '◎',
    };

/// The template whose chip sentence [text] is, if any (case and
/// punctuation insensitive).
PlanTemplate? templateForSentence(String text) {
  String norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), '').trim();
  final n = norm(text);
  for (final t in PlanTemplate.values) {
    if (norm(chipSentence(t)) == n || norm(t.chip) == n) return t;
  }
  return null;
}

/// Presets (or MeshCore ladder steps) the connected radio can use, in
/// ladder order, id → display name.
Map<String, String> presetLadder(MeshRadio radio) {
  if (radio.protocol == RadioProtocol.meshcore) {
    return {for (final m in MeshCoreModulations.all) m.id: m.name};
  }
  return {
    for (final p in MeshtasticPresets.presetsForRegion(radio.regionName,
        firmwareVersion: radio.capabilities.firmwareVersion))
      if (!p.deprecated) p.id: p.displayName,
  };
}

/// Default variants for a chip: antennas and radios get placeholder
/// names (renamed on the Plan screen); range settings the current preset
/// plus its neighbour on the ladder; TX power the current power and a
/// lower one; reach the one current setup.
List<String> defaultVariants(PlanTemplate t, ParserContext ctx,
    {String? currentPresetId, int? currentTxPower}) {
  switch (t) {
    case PlanTemplate.antennas:
      return const ['Antenna A', 'Antenna B'];
    case PlanTemplate.radios:
      return const ['Node A', 'Node B'];
    case PlanTemplate.reach:
      return const ['Current setup'];
    case PlanTemplate.txPower:
      final now = currentTxPower ?? 20;
      final other = now >= 10 ? now - 10 : now + 10;
      return ['$now', '$other'];
    case PlanTemplate.rangeSettings:
      final ids = ctx.presetNames.keys.toList();
      if (ids.isEmpty) return const ['LONG_FAST', 'MEDIUM_FAST'];
      final at = currentPresetId == null ? -1 : ids.indexOf(currentPresetId);
      if (at < 0) return ids.take(2).toList();
      final next = at + 1 < ids.length ? at + 1 : at - 1;
      if (next < 0) return [ids[at]];
      return [ids[at], ids[next]];
  }
}

/// Screen 1: "What do you want to find out?" A text field, five chips and
/// Next. A chip alone is the whole input for most people; typed text goes
/// to the parser (AI helper when allowed, local keywords otherwise).
class AskScreen extends ConsumerStatefulWidget {
  const AskScreen({super.key, this.mapId, this.prefill});

  /// The map the plan belongs to; picked (or created) when null.
  final int? mapId;

  /// A template and variants to start from (Compare → "Make this a guided
  /// test").
  final PlanIntent? prefill;

  @override
  ConsumerState<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends ConsumerState<AskScreen> {
  final _text = TextEditingController();
  PlanTemplate? _selected;
  String? _clarification;

  /// The text asked about the mesh around (a Survey): the note offers
  /// Start a Survey.
  bool _surveyHint = false;
  PlanIntentGuess? _guess;
  String? _guessedText;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final p = widget.prefill;
    if (p != null) {
      _selected = p.template;
      _text.text = chipSentence(p.template);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Leave the guided test for the Live tab's start form, on Survey.
  Future<void> _startSurvey() async {
    await ref.read(chosenStartModeProvider.notifier).choose(StartMode.survey);
    if (!mounted) return;
    ref.read(mainTabProvider.notifier).state = 0;
    ref.read(openStartFormProvider.notifier).state = true;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void _pick(PlanTemplate t) {
    GuidedHaptics.tap();
    setState(() {
      _selected = t;
      _text.text = chipSentence(t);
      _clarification = null;
      _guess = null;
    });
  }

  ParserContext _context(MeshRadio radio) {
    final rigs = ref.read(rigProfilesProvider).valueOrNull ?? const [];
    return ParserContext(
      rigNames: [for (final r in rigs) r.name],
      presetNames: presetLadder(radio),
      protocol: radio.protocol.name,
    );
  }

  PlanIntent _local(PlanTemplate t, ParserContext ctx, MeshRadio radio) {
    final p = widget.prefill;
    if (p != null && p.template == t) return p;
    return PlanIntent(
      template: t,
      variants: defaultVariants(t, ctx,
          currentPresetId: radio.currentPreset?.id,
          currentTxPower: radio.radioSettings?.txPowerDbm),
    );
  }

  Future<void> _next() async {
    final text = _text.text.trim();
    final radio = ref.read(meshRadioProvider);
    final ctx = _context(radio);
    PlanIntent? intent;

    if (text.isNotEmpty &&
        templateForSentence(text) == null &&
        looksLikeSurvey(text)) {
      setState(() {
        _surveyHint = true;
        _selected = null;
        _guess = null;
        _clarification = 'That is a Survey, not a guided test: drive or walk '
            'with your node and the app logs every node you hear, where, '
            'and how well.';
      });
      return;
    }
    final chip = text.isEmpty ? _selected : templateForSentence(text);
    if (chip != null) {
      intent = _local(chip, ctx, radio);
    } else if (text.isEmpty) {
      setState(() => _clarification =
          'Pick one of the tests above, or say what you want to find out.');
      return;
    } else if (_guess != null && _guessedText == text && _selected != null) {
      // Second Next after a clarification: the pre-selected (or changed)
      // chip decides.
      final g = _guess!;
      intent = g.intent.template == _selected && g.intent.validate() == null
          ? g.intent
          : _local(_selected!, ctx, radio);
    } else {
      final parser = ref.read(planIntentParserProvider);
      if (parser is AiPlanIntentParser && parser.shouldOfferConsent) {
        // Offered once; declined = the phone reads the text itself.
        await parser.markConsentOffered();
        if (!mounted) return;
        if (await showAiConsentSheet(context, confirmLabel: 'Allow')) {
          await ref.read(privacyProvider.notifier).setAiConsent(true);
        }
        if (!mounted) return;
      }
      setState(() {
        _busy = true;
        _clarification = null;
      });
      final guess = await parser.parse(text, ctx: ctx);
      if (!mounted) return;
      _guess = guess;
      _guessedText = text;
      if (!guess.understood || guess.confidence < 0.2) {
        // Nothing to go on (Andy 2026-11-30, "how to eat pepperoni pizza"):
        // no chip is picked for them, so a second Next can't start a test
        // they never asked for.
        setState(() {
          _busy = false;
          _selected = null;
          _guess = null;
          _clarification = guess.understood && guess.clarification != null
              ? guess.clarification
              : LocalPlanIntentParser.notUnderstood;
        });
        return;
      }
      if (guess.confidence < 0.5 || guess.intent.validate() != null) {
        setState(() {
          _busy = false;
          _selected = guess.intent.template;
          _clarification = guess.clarification ??
              'Is it "${guess.intent.template.chip}"? Tap Next to go on, '
                  'or pick another.';
        });
        return;
      }
      setState(() => _busy = false);
      intent = guess.intent;
    }

    intent = intent.copyWith(question: text.isEmpty ? null : text);
    final problem = intent.validate();
    if (problem != null) {
      setState(() => _clarification = problem);
      return;
    }
    // Every guided test is Pro; the question can be asked first.
    if (!ref.read(proEntitlementProvider).canCreate(ProFeature.guidedTests)) {
      final ok = await showProPaywall(context, feature: ProFeature.guidedTests);
      if (!ok || !mounted) return;
    }
    final mapId = await pickMapForPlan(context, ref, mapId: widget.mapId);
    if (mapId == null || !mounted) return;
    setState(() => _busy = true);
    try {
      // One draft per kind of test on a map: an earlier "Planned" one of
      // the same kind (backed out of before Start) is replaced.
      await ref
          .read(databaseProvider)
          .deleteDraftTestPlans(mapId, intent.template.name);
      final plan = await ref
          .read(guidedRunnerProvider)
          .createPlan(intent, coverageMapId: mapId);
      if (!mounted) return;
      await GuidedTestFlow.openPlan(context, plan, replace: true);
    } on PlanError catch (e) {
      if (mounted) setState(() => _clarification = e.message);
    } catch (e) {
      if (mounted) {
        setState(
            () => _clarification = userMessage(e, doing: 'making the plan'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final keys = [
      for (final (i, t) in PlanTemplate.values.indexed)
        _TestKey(
          template: t,
          legend: 'F${i + 1}',
          selected: _selected == t,
          onTap: () => _pick(t),
        ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Guided test')),
      body: WideColumn(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  GuidedPanel(
                    headerLeft: 'Guided test',
                    headerRight: 'Step 1 · ask',
                    children: [
                      const SizedBox(height: 6),
                      Text('WHAT DO YOU WANT TO FIND OUT?',
                          style: context.guidedCaption),
                      const SizedBox(height: 6),
                      Text('Pick one, or say it in your own words.',
                          style: context.guidedTitle.copyWith(fontSize: 19)),
                      // Keys first and no autofocus: the keyboard used to
                      // cover the fifth one ("How far does it reach?") on
                      // a phone (tester assessment C10).
                      const SizedBox(height: 14),
                      const Silkscreen('Test'),
                      const SizedBox(height: 10),
                      PanelKeyRow(keys: keys.sublist(0, 2)),
                      const SizedBox(height: 12),
                      PanelKeyRow(keys: keys.sublist(2, 4)),
                      const SizedBox(height: 12),
                      keys[4],
                      const SizedBox(height: 18),
                      const Silkscreen('Or in your words'),
                      const SizedBox(height: 10),
                      TextField(
                        key: const ValueKey('ask-field'),
                        controller: _text,
                        minLines: 2,
                        maxLines: 5,
                        textInputAction: TextInputAction.done,
                        style: PanelText.body(context, color: c.legend)
                            .copyWith(fontSize: 16),
                        onChanged: (_) {
                          if (_clarification != null || _surveyHint) {
                            setState(() {
                              _clarification = null;
                              _surveyHint = false;
                            });
                          }
                        },
                        onSubmitted: (_) => _next(),
                        decoration: InputDecoration(
                          hintText: 'e.g. which of my two antennas gets '
                              'further up the hill',
                          hintStyle: PanelText.body(context, color: c.muted),
                          filled: true,
                          fillColor: c.keyFace,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(5),
                            borderSide:
                                BorderSide(color: c.keyEdge, width: 1.5),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(5),
                            borderSide: BorderSide(color: c.accent, width: 2),
                          ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      if (_clarification != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: PanelNote(
                            key: const ValueKey('ask-clarification'),
                            kind: PanelNoteKind.caution,
                            title: 'Check',
                            text: _clarification!,
                          ),
                        ),
                      if (_surveyHint)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: PanelKeySecondary(
                            key: const ValueKey('ask-start-survey'),
                            title: 'Start a Survey',
                            onPressed: _startSurvey,
                          ),
                        ),
                      if (!(ref.watch(isProProvider).valueOrNull ??
                          ref.read(proEntitlementProvider).isPro)) ...[
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: PanelTag('Pro'),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                // The free trial is named only when StoreKit
                                // says this account can still have one.
                                (ref
                                                .watch(proStatusProvider)
                                                .valueOrNull
                                                ?.yearly
                                                ?.trialLabel ??
                                            ref
                                                .read(proEntitlementProvider)
                                                .status
                                                .yearly
                                                ?.trialLabel) !=
                                        null
                                    ? 'Guided tests come with ${AppInfo.proName}. '
                                        'Pick what to find out, then Next shows '
                                        'the price and the free trial.'
                                    : 'Guided tests come with ${AppInfo.proName}. '
                                        'Pick what to find out, then Next shows '
                                        'the price.',
                                key: const ValueKey('ask-pro-line'),
                                style: PanelText.body(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Text(
                        ref.watch(privacyProvider).aiConsent
                            ? 'The app builds the plan itself. When AI help is '
                                'on, what you type is sent to an AI helper to '
                                'work out which test you mean. No positions, '
                                'node ids or keys are ever sent.'
                            : 'The app builds the plan itself. AI help is off, '
                                'so what you type is read on this phone only. '
                                'You can turn AI help on in Settings → Privacy.',
                        style: context.guidedFine,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            GuidedFooter(children: [
              GuidedKey(
                _busy ? 'Working…' : 'Next',
                onPressed: _busy ? null : _next,
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// The short key title of a test ("ANTENNAS"); the key's sentence is the
/// template's chip text.
String testKeyTitle(PlanTemplate t) => switch (t) {
      PlanTemplate.antennas => 'Antennas',
      PlanTemplate.rangeSettings => 'Range',
      PlanTemplate.radios => 'Nodes',
      PlanTemplate.txPower => 'TX power',
      PlanTemplate.reach => 'Reach',
    };

/// One test as a hard key with an LED: legend F1…F5, a short title, and
/// the chip sentence ("Compare antennas") under it.
class _TestKey extends StatelessWidget {
  const _TestKey({
    required this.template,
    required this.legend,
    required this.selected,
    required this.onTap,
  });

  final PlanTemplate template;
  final String legend;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PanelKey(
      key: ValueKey('ask-key-${template.name}'),
      legend: legend,
      title: testKeyTitle(template),
      description: template.chip,
      selected: selected,
      onPressed: onTap,
    );
  }
}
