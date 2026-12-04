// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;

import '../../../data/radio/radio_types.dart';
import '../../../providers.dart';
import '../../../services/guided/plan_builder.dart' show variantName;
import '../../../services/guided/plan_models.dart';
import '../../../services/radio_roles.dart' show RadioRole;
import '../../protocol_text.dart';
import '../../panel/panel.dart';
import '../../theme/app_theme.dart';
import '../../widgets/connection_banner.dart' show showConnectDialog;
import '../../widgets/guided/check_list.dart';
import '../../widgets/guided/go_to_compass.dart';
import '../../widgets/guided/guided_styles.dart';
import '../../widgets/guided/risk_sheet.dart';
import '../../widgets/guided/step_track.dart';
import '../../widgets/guided/walk_map.dart';
import '../coverage_map_detail_screen.dart';
import '../radio_setup_screen.dart';
import 'guided_test_flow.dart';
import '../../../utils/user_errors.dart';
import '../../layout/window_class.dart';

/// The map's base location, for the walk map's diamond.
final _mapBaseProvider =
    FutureProvider.family<LatLng?, int>((ref, mapId) async {
  final m = await ref.watch(databaseProvider).getCoverageMap(mapId);
  if (m == null || m.baseLat == null || m.baseLon == null) return null;
  return LatLng(m.baseLat!, m.baseLon!);
});

/// A plan's current step had the "thin walk" rescue attached by the runner.
bool isThinWalk(StepRecord r) =>
    r.step.kind == StepKind.walk &&
    r.status == StepStatus.active &&
    r.note.toLowerCase().contains('thin walk');

/// Screen 3: one step at a time. Mono "STEP n OF N", the progress strip,
/// the step's body, one big key, and Pause / I'm stuck underneath.
class RunScreen extends ConsumerStatefulWidget {
  const RunScreen({super.key, required this.planId});

  final int planId;

  @override
  ConsumerState<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends ConsumerState<RunScreen>
    with WidgetsBindingObserver {
  Timer? _clock;
  int? _lastOrdinal;
  bool _navigated = false;
  bool _working = false;
  PlanProgress? _latest;

  PlanRunnerApi get _runner => ref.read(guidedRunnerProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    super.dispose();
  }

  /// Back from the phone's Settings (location turned on?): check again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final p = _latest;
    if (p == null || p.current.step.kind != StepKind.preflight) return;
    unawaited(_do(() => _runner.recheck(widget.planId)));
  }

  String get _hhmm {
    final t = DateTime.now();
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }

  /// Run one runner call with the keys disabled meanwhile; errors as a
  /// snack bar.
  Future<void> _do(Future<void> Function() f) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await f();
    } on PlanError catch (e) {
      _say(e.message);
    } catch (e) {
      _say(userMessage(e));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _complete() => _do(() => _runner.completeStep(widget.planId));

  Future<void> _pause() async {
    final p = _latest;
    if (p != null &&
        p.current.step.kind == StepKind.walk &&
        p.walk?.sessionId != null &&
        !isThinWalk(p.current)) {
      // Pausing ends the recording; on Continue the walk starts over.
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pause this walk?'),
          content: const Text("Pausing ends this walk. When you continue, "
              "you'll walk it again from the start."),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Keep walking')),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Pause anyway')),
          ],
        ),
      );
      if (sure != true || !mounted) return;
    }
    await _do(() => _runner.pause(widget.planId));
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _stuck(PlanProgress p) async {
    GuidedHaptics.tap();
    final help = stuckHelp(p);
    final skip = skipText(p);
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(help,
                  key: const ValueKey('stuck-help'),
                  style: Theme.of(ctx).textTheme.bodyLarge),
            ),
            if (skip != null)
              ListTile(
                leading: const Icon(Icons.skip_next),
                title: const Text('Skip this step'),
                subtitle: Text(skip),
                onTap: () => Navigator.of(ctx).pop('skip'),
              ),
            if (p.current.step.kind == StepKind.walk)
              ListTile(
                leading: const Icon(Icons.replay),
                title: const Text('Walk this one again'),
                subtitle: const Text('Keeps what was recorded, starts over.'),
                onTap: () => Navigator.of(ctx).pop('redo'),
              ),
            ListTile(
              leading:
                  Icon(Icons.stop_circle_outlined, color: ctx.status.danger),
              title: const Text('Stop the test'),
              onTap: () => Navigator.of(ctx).pop('stop'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'skip':
        await _do(() => _runner.skipStep(widget.planId));
      case 'redo':
        await _do(() => _runner.redoStep(widget.planId));
      case 'stop':
        final sure = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Stop the test?'),
            content: const Text(
                'The walks recorded so far stay on the map as sessions. '
                'The plan is closed without a result.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Keep going')),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: ctx.status.danger,
                    foregroundColor: ctx.status.onDanger),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Stop'),
              ),
            ],
          ),
        );
        if (sure != true || !mounted) return;
        await _do(() => _runner.abandon(widget.planId));
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  Future<void> _fix(PlanProgress p, PreflightFix fix) async {
    switch (fix) {
      case PreflightFix.none:
        return;
      case PreflightFix.connectRadio:
        await showConnectDialog(context);
      case PreflightFix.openRadioSetup:
      case PreflightFix.enableRemoteAtBase:
        await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const RadioSetupScreen()));
      case PreflightFix.setBaseLocation:
        final map = await ref
            .read(databaseProvider)
            .getCoverageMap(p.plan.coverageMapId);
        if (map == null || !mounted) return;
        _say('Use the map menu (top right) → Set base location…');
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => CoverageMapDetailScreen(map: map)));
      case PreflightFix.walkToBaseInstead:
        await _do(() => _runner.useBluetoothPath(widget.planId));
        return;
      case PreflightFix.openAppSettings:
        // Checked again when the app comes back (didChangeAppLifecycleState).
        await openAppSettings();
        return;
      case PreflightFix.openLocationSettings:
        await Geolocator.openLocationSettings();
        return;
    }
    if (mounted) await _do(() => _runner.recheck(widget.planId));
  }

  /// A changeRadios key: the risk sheet first, once, for remote changes.
  Future<void> _changeRadios(ChangeState c) async {
    if (c.remote && !riskSheetSeen(ref)) {
      final choice = await showRiskSheet(context,
          targetName: c.targetName, baseDistanceM: c.baseDistanceM);
      if (!mounted) return;
      switch (choice) {
        case RiskChoice.changeHere:
          await _complete();
        case RiskChoice.walkInstead:
          await _do(() => _runner.useBluetoothPath(widget.planId));
        case null:
          return;
      }
      return;
    }
    await _complete();
  }

  void _onProgress(PlanProgress p) {
    _latest = p;
    final ordinal = p.current.step.ordinal;
    if (_lastOrdinal != null && ordinal > _lastOrdinal!) {
      GuidedHaptics.stepDone();
    }
    _lastOrdinal = ordinal;
    if (_navigated) return;
    if (p.plan.status == PlanStatus.done) {
      _navigated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) GuidedTestFlow.openResult(context, p.plan, replace: true);
      });
    } else if (p.plan.status == PlanStatus.abandoned) {
      _navigated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(planProgressProvider(widget.planId));
    final p = async.valueOrNull;
    if (p != null) _onProgress(p);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(p?.plan.title ?? 'Guided test'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(_hhmm,
                  key: const ValueKey('run-clock'), style: context.guidedFine),
            ),
          ),
        ],
      ),
      body: WideColumn(
        child: p == null
            ? Center(
                child: async.hasError
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                            userMessage(async.error!,
                                doing: 'reading the test'),
                            textAlign: TextAlign.center),
                      )
                    : const CircularProgressIndicator(),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        GuidedPanel(
                          headerLeft: 'Guided test',
                          headerRight: 'Step ${p.stepNumber} of ${p.stepCount}',
                          children: [
                            StepProgressStrip(
                                count: p.stepCount,
                                current: p.current.step.ordinal),
                            const SizedBox(height: 16),
                            ..._body(p, theme),
                          ],
                        ),
                      ],
                    ),
                  ),
                  GuidedFooter(children: [
                    ..._keys(p),
                    // Wraps on a narrow phone at large text.
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        GuidedTextLink('Pause',
                            onPressed: _working ? null : _pause),
                        if (p.current.step.kind == StepKind.walk &&
                            !isThinWalk(p.current) &&
                            p.walk?.startError == null &&
                            !(p.walk?.canFinish ?? false))
                          GuidedTextLink('Finish anyway',
                              onPressed: _working ? null : _complete),
                        GuidedTextLink("I'm stuck",
                            onPressed: _working ? null : () => _stuck(p)),
                      ],
                    ),
                  ]),
                ],
              ),
      ),
    );
  }

  // ─── Bodies ───────────────────────────────────────────

  /// The current setup's display name ("Long Fast", "20 dBm"), never the
  /// raw variant ("LONG_FAST").
  String _variantName(PlanProgress p) {
    final v = p.current.step.variant;
    return v == null ? '' : variantName(p.plan.intent, v);
  }

  /// [text] with [highlight] in orange and bold.
  Widget _rich(String text, String highlight, TextStyle style) {
    final c = PanelColors.of(context);
    final at = highlight.isEmpty ? -1 : text.indexOf(highlight);
    if (at < 0) return Text(text, style: style);
    return Text.rich(TextSpan(style: style, children: [
      TextSpan(text: text.substring(0, at)),
      TextSpan(
        text: highlight,
        style: TextStyle(color: c.accentInk, fontWeight: FontWeight.w700),
      ),
      TextSpan(text: text.substring(at + highlight.length)),
    ]));
  }

  List<Widget> _body(PlanProgress p, ThemeData theme) {
    final step = p.current.step;
    final fine = context.guidedFine;
    switch (step.kind) {
      case StepKind.preflight:
        final rows = p.preflight ?? const <CheckRow>[];
        final problem = rows.any((r) =>
            r.status == CheckStatus.fail || r.status == CheckStatus.busy);
        final advice = rows.any((r) => r.status == CheckStatus.warn);
        final remote =
            rows.any((r) => r.fix == PreflightFix.enableRemoteAtBase);
        return [
          Text('Checking your setup', style: context.guidedTitle),
          const SizedBox(height: 10),
          CheckList(rows: rows, onFix: (fix) => _fix(p, fix)),
          const SizedBox(height: 12),
          if (remote)
            const PanelNote(
              text: 'Remote changes need one Bluetooth connection to the '
                  "base: the app gives it your mobile node's key, then it "
                  'can be changed from a distance. Or let the plan walk you '
                  'to the base for each change.',
            )
          else
            Text(
              problem
                  ? 'Fix the rows marked Fix, then check again.'
                  : advice
                      ? 'The rows marked Check are worth a look, but you '
                          'can continue.'
                      : rows.isEmpty
                          ? 'Checking…'
                          : 'All good. Starting…',
              style: fine,
            ),
        ];

      case StepKind.swapHardware:
        final v = _variantName(p);
        final n = (step.variant ?? 0) + 1;
        final total = p.plan.intent.variants.length;
        final side = step.params['side'] == 'base' ? 'base' : 'mobile';
        return [
          _rich(step.title, v, context.guidedTitle),
          const SizedBox(height: 8),
          _rich(step.instruction, '$side node', context.guidedBig),
          const SizedBox(height: 14),
          GuidedCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('THIS WALK WILL BE SAVED AS',
                    style: context.guidedCaption),
                const SizedBox(height: 6),
                Text.rich(TextSpan(style: context.guidedSoft, children: [
                  TextSpan(text: '${p.plan.title} · $n of $total · '),
                  variantValueSpan(context, v,
                      onTap: step.variant == null
                          ? null
                          : () => _renameVariant(p, step.variant!)),
                ])),
                const SizedBox(height: 4),
                Text('Hardware profile "$v" · $side', style: fine),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
              'Tap the name to rename it or add the gain. The app fills in '
              'what it knows.',
              style: fine),
        ];

      case StepKind.switchRadio:
        return [
          _rich(step.title, _variantName(p), context.guidedTitle),
          const SizedBox(height: 8),
          Text(step.instruction, style: context.guidedBig),
          const SizedBox(height: 14),
          CheckList(rows: [_switchRow(p)], onFix: (fix) => _fix(p, fix)),
        ];

      case StepKind.goTo:
        final g = p.goTo ?? const GoToState();
        final toBase = step.params['target'] != 'start';
        return [
          Text(step.title, style: context.guidedTitle),
          const SizedBox(height: 8),
          Text(
            g.setsBaseLocation
                ? 'This map has no base location yet. Stand next to the base '
                    'and set it here; every walk is measured from it.'
                : step.instruction,
            style: context.guidedBig,
          ),
          const SizedBox(height: 14),
          if (g.setsBaseLocation)
            // Nothing to walk towards yet: the step is "stand next to the
            // base and tap", so show the GPS, not an empty compass.
            LcdReadout(
              key: const ValueKey('goto-gps'),
              lamps: [
                Lamp(
                    label: 'GPS',
                    on: !g.waitingForGps,
                    semanticValue: g.waitingForGps ? 'no fix' : 'fix'),
              ],
              child: Text(
                g.waitingForGps
                    ? 'Waiting for GPS…'
                    : g.accuracyM == null
                        ? 'GPS ready'
                        : 'GPS ±${g.accuracyM!.round()} m',
                style: PanelText.value(context,
                    size: 22, color: PanelColors.of(context).lcdText),
              ),
            )
          else
            GoToCompass(
                state: g, caption: toBase ? 'TO THE BASE' : 'TO THE START PIN'),
          const SizedBox(height: 12),
          Text(
            g.setsBaseLocation
                ? 'The spot is saved to the map when you tap the key.'
                : "The key lights up within 15 m. Tap it anyway if you know "
                    "you're there.",
            style: fine,
          ),
        ];

      case StepKind.walk:
        final w = p.walk ?? const WalkState(plannedSec: 0);
        final base =
            ref.watch(_mapBaseProvider(p.plan.coverageMapId)).valueOrNull;
        final second = w.ghostRoute.isNotEmpty;
        if (isThinWalk(p.current)) {
          return [
            Text('Keep it or walk this one again?', style: context.guidedTitle),
            const SizedBox(height: 8),
            Text(
              p.current.note,
              style: context.guidedBig,
            ),
            const SizedBox(height: 14),
            WalkHud(
                state: w,
                probeLabel: probeNoun(ref.read(meshRadioProvider).protocol,
                        plural: true)
                    .toUpperCase()),
          ];
        }
        final heading = [
          _rich(step.title, _variantName(p), context.guidedTitle),
          const SizedBox(height: 6),
          Text(step.instruction,
              key: const ValueKey('walk-instruction'),
              style: context.guidedSoft.copyWith(fontSize: 16)),
          const SizedBox(height: 12),
        ];
        if (w.startError != null) {
          return [
            ...heading,
            PanelNote(
              key: const ValueKey('walk-not-started'),
              kind: PanelNoteKind.warning,
              title: "The walk didn't start",
              text: w.startError!,
            ),
            const SizedBox(height: 8),
            Text('Fix that, then tap Try again.', style: fine),
          ];
        }
        final reach = p.plan.intent.template == PlanTemplate.reach;
        final mins = (w.plannedSec / 60).round();
        return [
          ...heading,
          WalkLcd(state: w),
          const SizedBox(height: 10),
          WalkHud(
              state: w,
              probeLabel:
                  probeNoun(ref.read(meshRadioProvider).protocol, plural: true)
                      .toUpperCase()),
          const SizedBox(height: 10),
          WalkMap(state: w, base: base),
          const SizedBox(height: 10),
          Text(
            reach
                ? w.canFinish
                    ? 'You can finish now: tap Done walking.'
                    : w.baseLost
                        ? 'Base lost. Head back: "Done walking" lights up '
                            'when you are back near the start or the base '
                            'answers again.'
                        : '"Done walking" lights up once the base has been '
                            'lost and you have come back.'
                : second
                    ? 'Follow the dashed line. "Done walking" lights at 80 % '
                        'route match.'
                    : '"Done walking" lights up after $mins min.',
            key: const ValueKey('walk-hint'),
            style: fine,
          ),
        ];

      case StepKind.changeRadios:
        final c = p.change ??
            ChangeState(
                phase: ChangePhase.ready,
                remote: false,
                targetName: _variantName(p));
        final name = c.targetName.isEmpty ? _variantName(p) : c.targetName;
        final seen = riskSheetSeen(ref);
        final who = changeWho(p);
        // The step's own words: a TX power test on the mobile changes his
        // node only, never "both nodes" (tester assessment B1).
        final sentence = switch (c.phase) {
          ChangePhase.ready => step.instruction.isNotEmpty
              ? step.instruction
              : 'Stay here until the base is heard again.',
          ChangePhase.done => c.alreadyOn
              ? switch (who) {
                  ChangeWho.both => 'Both nodes are already on $name. '
                      'Nothing to change.',
                  ChangeWho.mobile =>
                    'Your node is already on $name. Nothing to change.',
                  ChangeWho.base =>
                    'The base is already on $name. Nothing to change.',
                }
              : switch (who) {
                  ChangeWho.both =>
                    'Both nodes are on $name and the base answered.',
                  ChangeWho.mobile =>
                    'Your node is on $name and the base answered.',
                  ChangeWho.base => 'The base is on $name and answered.',
                },
          ChangePhase.failed => c.failure ?? 'The change did not take.',
          _ => 'Working. Stay here until the base is heard again.',
        };
        final title = step.title.isNotEmpty
            ? step.title
            : switch (who) {
                ChangeWho.both => 'Switch both nodes to $name',
                ChangeWho.mobile => 'Set your node to $name',
                ChangeWho.base => 'Set the base to $name',
              };
        return [
          _rich(title, name, context.guidedTitle),
          const SizedBox(height: 8),
          _rich(sentence, c.phase == ChangePhase.done ? name : '',
              context.guidedBig),
          const SizedBox(height: 14),
          if (c.rows.isNotEmpty) CheckList(rows: c.rows),
          const SizedBox(height: 12),
          if (c.phase == ChangePhase.done)
            const SizedBox.shrink()
          else if (c.phase == ChangePhase.failed)
            Text(
              c.baseChanged == true
                  ? 'The base is on the new setting but out of reach from '
                      'here. Walk to it and the app changes your node there.'
                  : who == ChangeWho.mobile
                      ? 'Try again, or move closer to the base first.'
                      : 'The base did not take the change; your node is back '
                          'on the old setting.',
              style: fine,
            )
          else if (c.phase == ChangePhase.ready && c.remote)
            seen
                ? RiskReminderLine(
                    onInfo: () => showRiskSheet(context,
                        targetName: name,
                        baseDistanceM: c.baseDistanceM,
                        reminder: true),
                  )
                : _CautionBox(
                    key: const ValueKey('risk-caution-line'),
                    child: Text.rich(
                        TextSpan(style: PanelText.body(context), children: [
                      const TextSpan(
                          text: 'Changing the base from here has a risk. '
                              'The app explains it before it starts. '),
                      TextSpan(
                        text: 'What can go wrong?',
                        style: TextStyle(
                            color: PanelColors.of(context).display,
                            decoration: TextDecoration.underline),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => _changeRadios(c),
                      ),
                    ])),
                  )
          else if (c.phase == ChangePhase.ready)
            who == ChangeWho.mobile
                ? const SizedBox.shrink()
                : Text(
                    'The app connects to the base over Bluetooth, changes it'
                    '${who == ChangeWho.both ? ', then changes your node' : ''}.',
                    style: fine,
                  )
          else
            Text(
              who == ChangeWho.mobile
                  ? 'If the base stays silent, your node goes back to its old '
                      'setting and the plan pauses.'
                  : 'If the base stays silent, your node goes back to its old '
                      'setting and the plan pauses with directions to the '
                      'base.',
              style: fine,
            ),
        ];

      case StepKind.settle:
        final s = p.settleRemainingSec ?? 0;
        return [
          Text('Letting the nodes settle', style: context.guidedTitle),
          const SizedBox(height: 8),
          Text(
              step.instruction.isEmpty
                  ? 'A short wait so both nodes are back on the air.'
                  : step.instruction,
              style: context.guidedBig),
          const SizedBox(height: 16),
          LcdReadout(
            semanticLabel: '$s seconds left',
            lines: const [LcdLine('Settle', 'nodes back on the air')],
            child: Text.rich(
              TextSpan(
                text: '$s',
                style: PanelText.value(context,
                    size: 56, color: PanelColors.of(context).lcdText),
                children: const [
                  TextSpan(text: ' s', style: TextStyle(fontSize: 20))
                ],
              ),
              key: const ValueKey('settle-countdown'),
            ),
          ),
        ];

      case StepKind.analyze:
        return [
          Text('Comparing', style: context.guidedTitle),
          const SizedBox(height: 8),
          Text(step.instruction, style: context.guidedBig),
          const SizedBox(height: 14),
          CheckList(rows: [
            for (final s in p.steps)
              if (s.step.kind == StepKind.walk && s.status == StepStatus.done)
                CheckRow(label: s.step.title, status: CheckStatus.ok),
            const CheckRow(
                label: 'Working out the result…', status: CheckStatus.busy),
          ]),
        ];
    }
  }

  /// The "Connect the node you named …" row, checked against the node's
  /// recorded role: a green row only for a mobile node (tester assessment
  /// A4: the base came up green and Continue then refused it).
  CheckRow _switchRow(PlanProgress p) {
    final link = ref.watch(meshLinkStateProvider).valueOrNull;
    final radio = ref.read(meshRadioProvider);
    final name = _variantName(p);
    if (link != RadioConnectionState.ready) {
      return CheckRow(
        label: 'No node connected',
        detail: name.isEmpty
            ? 'Tap Connect and pick the other node'
            : 'Tap Connect and pick the node you named "$name"',
        status: CheckStatus.warn,
        fix: PreflightFix.connectRadio,
      );
    }
    final role = ref.watch(radioRolesProvider).roleOf(radio);
    return switch (role) {
      RadioRole.mobile => CheckRow(
          label: 'Connected: ${radio.displayName}',
          detail: 'Set up as the mobile node',
          status: CheckStatus.ok),
      RadioRole.base => const CheckRow(
          label: 'This is your base node',
          detail: 'Connect a different node: the one you carry.',
          status: CheckStatus.fail,
          fix: PreflightFix.connectRadio),
      null => CheckRow(
          label: 'Connected: ${radio.displayName}',
          detail: 'Not set up yet. Set it up as the mobile in Node Setup.',
          status: CheckStatus.warn,
          fix: PreflightFix.openRadioSetup),
    };
  }

  Future<void> _renameVariant(PlanProgress p, int variant) async {
    final controller =
        TextEditingController(text: p.plan.intent.variants[variant]);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Name this setup'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controller.text),
              child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    await _do(() => _runner.renameVariant(widget.planId, variant, name.trim()));
  }

  // ─── Keys ─────────────────────────────────────────────

  List<Widget> _keys(PlanProgress p) {
    final step = p.current.step;
    final off = _working;
    switch (step.kind) {
      case StepKind.preflight:
        final rows = p.preflight ?? const <CheckRow>[];
        // Only a red or still-running row holds the plan back; a row
        // marked Check is advice (the engine lets it through too).
        final remoteFix =
            rows.any((r) => r.fix == PreflightFix.enableRemoteAtBase);
        final canGoOn = rows.isNotEmpty &&
            !remoteFix &&
            rows.every((r) =>
                r.status == CheckStatus.ok || r.status == CheckStatus.warn);
        if (canGoOn && rows.every((r) => r.status == CheckStatus.ok)) {
          // Every row green: the runner moves on by itself in a moment.
          return [const GuidedKey('Starting…', tall: true, onPressed: null)];
        }
        if (canGoOn) {
          return [
            GuidedKey('Continue', tall: true, onPressed: off ? null : _complete)
          ];
        }
        if (rows.any((r) => r.fix == PreflightFix.enableRemoteAtBase)) {
          return [
            GuidedKey('Walk to the base for changes instead',
                tall: true,
                onPressed: off
                    ? null
                    : () => _do(() => _runner.useBluetoothPath(widget.planId))),
          ];
        }
        return [
          GuidedKey('Check again',
              tall: true,
              onPressed:
                  off ? null : () => _do(() => _runner.recheck(widget.planId))),
        ];

      case StepKind.swapHardware:
        return [
          GuidedKey("Done, it's on",
              tall: true, onPressed: off ? null : _complete)
        ];

      case StepKind.switchRadio:
        final ready = _switchRow(p).status == CheckStatus.ok;
        return [
          ready
              ? GuidedKey('Continue',
                  tall: true, onPressed: off ? null : _complete)
              : GuidedKey('Connect the other node',
                  tall: true,
                  onPressed:
                      off ? null : () => _fix(p, PreflightFix.connectRadio)),
        ];

      case StepKind.goTo:
        final g = p.goTo ?? const GoToState();
        final label =
            g.setsBaseLocation ? 'Set base location here' : "I'm here";
        if (g.setsBaseLocation && g.waitingForGps) {
          return [
            const GuidedKey('Waiting for GPS…', tall: true, onPressed: null)
          ];
        }
        if (g.arrived) {
          return [
            GuidedKey(label, tall: true, onPressed: off ? null : _complete)
          ];
        }
        // Not there yet: unlit but always tappable.
        return [
          SizedBox(
            width: double.infinity,
            child: RecKey(
              key: const ValueKey('goto-unlit'),
              label: label,
              kind: RecKeyKind.neutral,
              onPressed: off
                  ? null
                  : () {
                      GuidedHaptics.tap();
                      _complete();
                    },
            ),
          ),
        ];

      case StepKind.walk:
        if (isThinWalk(p.current)) {
          return [
            GuidedKey('Keep it', tall: true, onPressed: off ? null : _complete),
            GuidedGhostKey('Walk this one again',
                onPressed: off
                    ? null
                    : () => _do(() => _runner.redoStep(widget.planId))),
          ];
        }
        if (p.walk?.startError != null) {
          return [
            GuidedKey('Try again',
                tall: true, onPressed: off ? null : _complete)
          ];
        }
        final can = p.walk?.canFinish ?? false;
        return [
          GuidedKey('Done walking',
              tall: true, onPressed: can && !off ? _complete : null)
        ];

      case StepKind.changeRadios:
        final c = p.change;
        switch (c?.phase ?? ChangePhase.ready) {
          case ChangePhase.ready:
            return [
              GuidedKey(
                  switch (changeWho(p)) {
                    ChangeWho.both => 'Change both nodes',
                    ChangeWho.mobile => 'Change my node',
                    ChangeWho.base => 'Change the base',
                  },
                  tall: true,
                  onPressed: off
                      ? null
                      : () => _changeRadios(c ??
                          ChangeState(
                              phase: ChangePhase.ready,
                              remote: false,
                              targetName: _variantName(p)))),
            ];
          case ChangePhase.done:
            return [
              GuidedKey('Continue',
                  tall: true, onPressed: off ? null : _complete)
            ];
          case ChangePhase.failed:
            // B3: this key pauses, so it says Pause. "Walk to it instead"
            // only when the base is changed (it switches the base path).
            final baseToo = changeWho(p) != ChangeWho.mobile;
            return [
              GuidedKey('Try again',
                  tall: true, onPressed: off ? null : _complete),
              Row(children: [
                if (baseToo) ...[
                  Expanded(
                    child: GuidedGhostKey('Walk to it instead',
                        onPressed: off
                            ? null
                            : () => _do(
                                () => _runner.useBluetoothPath(widget.planId))),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                    child: GuidedGhostKey('Pause',
                        onPressed: off ? null : _pause)),
              ]),
            ];
          default:
            return [const GuidedKey('Working…', tall: true, onPressed: null)];
        }

      case StepKind.settle:
        return [const GuidedKey('Waiting…', tall: true, onPressed: null)];

      case StepKind.analyze:
        return [const GuidedKey('Comparing…', tall: true, onPressed: null)];
    }
  }
}

/// Which nodes a `changeRadios` step changes.
enum ChangeWho { both, mobile, base }

ChangeWho changeWho(PlanProgress p) {
  if (p.plan.intent.template == PlanTemplate.rangeSettings) {
    return ChangeWho.both;
  }
  final side = p.current.step.params['side'] ?? p.plan.intent.side.name;
  return side == PlanSide.base.name ? ChangeWho.base : ChangeWho.mobile;
}

/// "I'm stuck": a sentence or two on what this step needs and the usual
/// cause, above the actions (tester assessment A3).
String stuckHelp(PlanProgress p) {
  final step = p.current.step;
  switch (step.kind) {
    case StepKind.preflight:
      final rows = p.preflight ?? const <CheckRow>[];
      if (rows.any((r) => r.status == CheckStatus.fail)) {
        return 'This step checks your nodes and GPS before the test. Each '
            'row marked Fix has a button that fixes it. Tap it, then Check '
            'again.';
      }
      return 'This step checks your nodes and GPS before the test. When '
          'every row is OK the test moves on.';
    case StepKind.swapHardware:
      return 'Put the named antenna on the node, then tap "Done, it\'s on". '
          "If you don't have it with you, skip this setup.";
    case StepKind.switchRadio:
      return 'This test needs three nodes: the base stays put and you carry '
          'two others in turn. With only two nodes, stop this test and '
          'compare antennas or check how far it reaches instead.';
    case StepKind.goTo:
      if (p.goTo?.setsBaseLocation ?? false) {
        return 'Stand next to the base and tap the key. It waits for GPS: '
            'step outside, away from buildings, and give it a minute.';
      }
      return 'Walk to the spot the arrow points to. The arrow needs GPS: '
          "step outside if it doesn't move. You can tap the key once "
          "you're there.";
    case StepKind.walk:
      final w = p.walk;
      if (w?.startError != null) {
        return "The walk didn't start: ${w!.startError} Fix that, then tap "
            'Try again.';
      }
      if (p.plan.intent.template == PlanTemplate.reach) {
        return 'Walk away from the base until it stops answering, then come '
            'back. "Done walking" lights up once you are back.';
      }
      return 'Walk your route; the app records on its own. "Done walking" '
          'lights up when the time is up or you have followed most of the '
          'first route.';
    case StepKind.changeRadios:
      return 'The app changes the setting and checks the base still '
          'answers. If it fails, stay near the base and tap Try again.';
    case StepKind.settle:
    case StepKind.analyze:
      return 'Nothing to do here. It moves on by itself in a moment.';
  }
}

/// What "Skip this step" means here, or null when it is not offered: never
/// past a setup check with a row marked Fix (tester assessment A3).
String? skipText(PlanProgress p) {
  final step = p.current.step;
  switch (step.kind) {
    case StepKind.preflight:
      final rows = p.preflight ?? const <CheckRow>[];
      if (rows.any((r) => r.status == CheckStatus.fail)) return null;
      return 'The result says it was skipped.';
    case StepKind.changeRadios:
      final nodes = changeWho(p) == ChangeWho.both
          ? 'Your nodes stay'
          : 'Your node stays';
      final what = changeWho(p) == ChangeWho.base ? 'The base stays' : nodes;
      if (step.params['restore'] == true) {
        final them = changeWho(p) == ChangeWho.both ? 'them' : 'it';
        return '$what on the test setting. Put $them back later in Node '
            'Setup.';
      }
      final v = step.variant;
      final name = v == null ? '' : variantName(p.plan.intent, v);
      return name.isEmpty
          ? '$what on the current setting.'
          : '$what on the current setting, but the next walk is still saved '
              'as $name.';
    case StepKind.analyze:
      return null;
    default:
      return 'The result says it was skipped.';
  }
}

/// The manual's boxed CAUTION around a sentence with a link in it (the
/// kit's [PanelNote] takes plain text only).
class _CautionBox extends StatelessWidget {
  const _CautionBox({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.accentInk.withValues(alpha: 0.07),
        border: Border(
          left: BorderSide(color: c.accentInk, width: 3),
          top: BorderSide(color: c.accentInk),
          right: BorderSide(color: c.accentInk),
          bottom: BorderSide(color: c.accentInk),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(11, 8, 10, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CAUTION',
              style: PanelText.silkscreen(context, color: c.accentInk).copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2)),
          const SizedBox(height: 3),
          child,
        ],
      ),
    );
  }
}
