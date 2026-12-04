// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/radio/radio_types.dart' show RadioProtocol;
import '../../../providers.dart';
import '../../../services/ai_analysis.dart';
import '../../../services/live/live_mode.dart' show protocolOfName;
import '../../../services/network/network_ai_digest.dart';
import '../../../services/privacy_settings.dart';
import '../../../services/pro_entitlement.dart';
import '../../panel/panel.dart';
import '../../screens/pro_paywall_screen.dart';
import '../ai_analysis_card.dart' show showAiConsentSheet;
import 'network_summary_card.dart' show networkStoryFactsProvider;

/// "Reading it": the AI's plain-English read of a Survey map (Andy,
/// 2026-11-27), written from the numbers-only digest of the same facts
/// the written summary uses ([buildNetworkAiDigest]): no positions; node
/// names are sent (Andy, 2026-11-28), except one with coordinates in it. Same consent sheet, Pro gate, limits and backend as
/// [AiAnalysisCard]; the answer is saved per map and number of drives.
/// Hidden when the backend is not configured or the map has no drive.
class NetworkAiCard extends ConsumerStatefulWidget {
  const NetworkAiCard({
    super.key,
    required this.mapId,
    required this.sessions,
    this.sessionId,
  });

  final int mapId;

  /// The map's drives (their meshes and range settings).
  final List<Session> sessions;

  /// One drive only; null = the whole map.
  final int? sessionId;

  @override
  ConsumerState<NetworkAiCard> createState() => _NetworkAiCardState();
}

class _NetworkAiCardState extends ConsumerState<NetworkAiCard> {
  AiAnalysisResult? _result;
  String? _error;
  String? _limit;
  bool _busy = false;
  bool _slow = false;
  Timer? _slowTimer;
  final _question = TextEditingController();
  final _messageKey = GlobalKey();

  List<Session> get _scope => [
        for (final s in widget.sessions)
          if (widget.sessionId == null || s.id == widget.sessionId) s
      ];

  String get _cacheKey => networkAiCacheKey(widget.mapId,
      sessionId: widget.sessionId, drives: _scope.length);

  @override
  void initState() {
    super.initState();
    if (ref.read(aiAnalysisAvailableProvider)) {
      _result = ref.read(aiAnalysisClientProvider).cached(_cacheKey);
    }
  }

  @override
  void didUpdateWidget(NetworkAiCard old) {
    super.didUpdateWidget(old);
    // A new drive on the map: the saved answer is about fewer drives.
    if (old.sessions.length != widget.sessions.length ||
        old.mapId != widget.mapId ||
        old.sessionId != widget.sessionId) {
      _result = ref.read(aiAnalysisClientProvider).cached(_cacheKey);
    }
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _question.dispose();
    super.dispose();
  }

  Map<RadioProtocol, List<String>> get _rangeSettings {
    final out = <RadioProtocol, List<String>>{};
    for (final s in _scope) {
      final preset = s.loraPreset;
      if (preset.isEmpty) continue;
      final list = out.putIfAbsent(protocolOfName(s.protocol), () => []);
      if (!list.contains(preset)) list.add(preset);
    }
    return out;
  }

  void _showMessage() {
    if (_error == null && _limit == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _messageKey.currentContext;
      if (!mounted || c == null || !c.mounted) return;
      Scrollable.ensureVisible(c,
          alignment: 0.9, duration: const Duration(milliseconds: 250));
    });
  }

  /// Brings the top of a new answer into view: the card grows by many
  /// lines when it arrives.
  void _showAnswer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(context,
          alignment: 0, duration: const Duration(milliseconds: 250));
    });
  }

  Future<void> _run({bool refresh = false}) async {
    final client = ref.read(aiAnalysisClientProvider);
    if (!client.hasConsent) {
      final ok = await showAiConsentSheet(context);
      if (!ok || !mounted) return;
      await ref.read(privacyProvider.notifier).setAiConsent(true);
    }
    setState(() {
      _busy = true;
      _slow = false;
      _error = null;
      _limit = null;
    });
    _slowTimer?.cancel();
    _slowTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && _busy) setState(() => _slow = true);
    });
    try {
      final facts = await ref.read(networkStoryFactsProvider(
          (mapId: widget.mapId, sessionId: widget.sessionId)).future);
      final digest = buildNetworkAiDigest(facts, rangeSettings: _rangeSettings);
      final asked = _question.text.trim().isNotEmpty;
      final r = await client.analyzeJson(
        digest.withQuestion(_question.text),
        cacheKey: _cacheKey,
        // A question the user just typed deserves a fresh answer.
        refresh: refresh || asked,
        rewrite: digest.namedResult,
        refusedMessage: 'The analysis service can\'t read a Survey yet. '
            'Try again later.',
      );
      if (mounted) {
        setState(() => _result = r);
        _showAnswer();
      }
    } on AiAnalysisLimitException catch (e) {
      if (mounted) setState(() => _limit = e.message);
    } on AiAnalysisException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Try again.');
    } finally {
      _slowTimer?.cancel();
      if (mounted) {
        setState(() => _busy = false);
        _showMessage();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(aiAnalysisAvailableProvider) || _scope.isEmpty) {
      return const SizedBox.shrink();
    }
    final c = PanelColors.of(context);
    final body = PanelText.body(context);
    final small =
        PanelText.body(context, color: c.muted).copyWith(fontSize: 12);
    final r = _result;
    return PanelSurface(
      key: const ValueKey('network-ai-card'),
      headerLeft: 'Reading it',
      headerRight: 'AI',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(panelGutter, 12, panelGutter, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (r == null) ...[
              Text(
                'A plain-English read of this Survey: what the mesh looked '
                'like from your route, what the numbers suggest and what to '
                'try next. Written from the counts, signal levels and '
                'node names above; no positions are sent.',
                style: body,
              ),
              const SizedBox(height: 10),
              _questionField(),
              const SizedBox(height: 12),
              // The card keeps its height while it reads: the busy line
              // takes the key's place, so nothing under it jumps.
              if (_busy)
                _busyLine(c, body)
              else
                _key('Analyze with AI', _run, primary: true),
            ] else ...[
              if (r.isSample)
                Text(aiSampleLabel,
                    key: const ValueKey('ai-sample-label'),
                    style: PanelText.legend(context,
                        size: 12.5, color: c.display)),
              Text(r.headline,
                  key: const ValueKey('network-ai-headline'),
                  style: PanelText.legend(context, size: 15)),
              const SizedBox(height: 6),
              for (final b in r.bullets)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('•  ', style: body),
                      Expanded(child: Text(b, style: body)),
                    ],
                  ),
                ),
              if (r.caveats.isNotEmpty) ...[
                const SizedBox(height: 10),
                PanelNote(
                  kind: PanelNoteKind.caution,
                  title: 'Caveats',
                  text: r.caveats.join('\n'),
                ),
              ],
              if (r.nextStep.isNotEmpty) ...[
                const SizedBox(height: 10),
                PanelNote(title: 'Next step', text: r.nextStep),
              ],
              const SizedBox(height: 8),
              Text(
                r.isSample
                    ? aiSampleFootnote
                    : 'Written by Claude Haiku from the numbers above; it '
                        'can be wrong.',
                style: small,
              ),
              const SizedBox(height: 10),
              _questionField(),
              const SizedBox(height: 4),
              // The old answer stays up while a new one is read.
              if (_busy)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: _busyLine(c, body),
                )
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: _key('Analyze again', () => _run(refresh: true)),
                ),
            ],
            if (_limit != null) ...[
              const SizedBox(height: 8),
              KeyedSubtree(
                  key: _error == null ? _messageKey : null,
                  child: PanelNote(
                      title: 'Analysis limit reached', text: _limit!)),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!,
                  key: _messageKey,
                  style: PanelText.body(context, color: c.danger)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _busyLine(PanelColors c, TextStyle body) => ConstrainedBox(
        // As tall as the key it replaces.
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: c.display)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _slow
                  ? 'Still reading… the first read in a while wakes '
                      'the analysis service, which can take up to '
                      '30 seconds.'
                  : 'Reading the numbers… (the first read in a while '
                      'can take up to 30 seconds)',
              key: const ValueKey('network-ai-busy'),
              style: body,
            ),
          ),
        ]),
      );

  Widget _questionField() => TextField(
        key: const ValueKey('network-ai-question'),
        controller: _question,
        maxLength: networkAiMaxQuestion,
        maxLines: 2,
        minLines: 1,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          isDense: true,
          counterText: '',
          border: OutlineInputBorder(),
          labelText: 'Your question (optional)',
          hintText: 'e.g. Could I rely on this mesh along this route?',
        ),
      );

  Widget _key(String label, VoidCallback run, {bool primary = false}) =>
      ProGate(
        feature: ProFeature.aiAnalysis,
        onUnlocked: run,
        builder: (context, unlocked, activate) => primary
            ? RecKey(
                key: const ValueKey('network-ai-run'),
                label: label,
                kind: RecKeyKind.neutral,
                onPressed: activate,
              )
            : PanelButton(label: label, onPressed: activate),
      );
}
