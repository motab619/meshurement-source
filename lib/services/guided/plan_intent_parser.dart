// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

/// Guided test: turning what the person typed into a [PlanIntent]
/// (design: `docs/design/guided-test/README.md` §2 and §8).
///
/// [LocalPlanIntentParser] implements the contract's [PlanIntentParser]
/// with keyword rules on the phone: no network, always an answer. (An AI
/// helper stood in front of it until 1.2.0.)
library;

import 'plan_models.dart';

// ─── Local keyword parser ──────────────────────────────────────────────

/// Keyword rules; no network. Never throws and always returns an intent
/// that passes [PlanIntent.validate].
class LocalPlanIntentParser implements PlanIntentParser {
  /// What the Ask screen says when the text matched no test.
  static const notUnderstood =
      "That doesn't sound like one of these tests. Pick one above, or say "
      'it another way, e.g. "compare my two antennas".';

  const LocalPlanIntentParser();

  /// What the person typed is kept as the intent's question, cut here.
  static const maxQuestionChars = 300;

  @override
  Future<PlanIntentGuess> parse(String text, {required ParserContext ctx}) =>
      Future.value(parseSync(text, ctx: ctx));

  /// Same as [parse], synchronously (tests and the AI fallback).
  PlanIntentGuess parseSync(String text, {required ParserContext ctx}) {
    final raw = text.trim();
    final lower = raw.toLowerCase();

    final template = _template(lower, ctx);
    final side = _side(lower, template);
    final repeat = _repeat(lower);
    final minutes = _minutes(lower);
    final kind = _routeKind(lower);
    final route = PlanRoute(kind: kind, minutes: minutes ?? 12);
    final question = _question(raw);

    if (template == null) {
      return PlanIntentGuess(
        intent: PlanIntent(
          template: PlanTemplate.antennas,
          side: side,
          variants: _placeholders(PlanTemplate.antennas, ctx),
          repeat: repeat,
          route: route,
          question: question,
        ),
        confidence: 0.3,
        clarification: notUnderstood,
        understood: false,
      );
    }

    if (template == PlanTemplate.reach) {
      return PlanIntentGuess(
        intent: PlanIntent(
          template: template,
          side: PlanSide.mobile,
          variants: const ['Current setup'],
          repeat: false,
          route: route,
          question: question,
        ),
        confidence: 0.9,
      );
    }

    var variants = _variants(raw, lower, template, ctx);
    var confidence = 0.9;
    String? clarification;
    if (variants.length < PlanLimits.minVariants) {
      confidence = 0.6;
      final defaults = _placeholders(template, ctx);
      if (variants.length == 1) {
        clarification = 'What is ${variants.first} compared with? '
            'Name it on the next screen.';
        variants = [
          variants.first,
          defaults.firstWhere(
              (d) => d.toLowerCase() != variants.first.toLowerCase(),
              orElse: () => defaults.last),
        ];
      } else {
        clarification = _askForVariants(template);
        variants = defaults;
      }
    }
    if (variants.length > PlanLimits.maxVariants) {
      variants = variants.sublist(0, PlanLimits.maxVariants);
    }

    final intent = PlanIntent(
      template: template,
      side: side,
      variants: variants,
      repeat: repeat,
      route: route,
      question: question,
    );
    // Belt and braces: a rule above may still have let something odd
    // through (two names that differ only in case, say). Then fall back to
    // the template's placeholders rather than hand out an invalid intent.
    if (intent.validate() != null) {
      return PlanIntentGuess(
        intent: intent.copyWith(variants: _placeholders(template, ctx)),
        confidence: 0.6,
        clarification: _askForVariants(template),
      );
    }
    return PlanIntentGuess(
        intent: intent, confidence: confidence, clarification: clarification);
  }

  // ─── Template ───

  static final _antennaWords = RegExp(
      r'\b(antennas?|whip|dipole|yagi|fibre?glass|fiberglass|rubber duck)\b');
  static final _rangeWords = RegExp(
      r'\b(presets?|range settings?|modulations?|spreading( factor)?|sf\s?\d+|'
      r'long[ _-]?fast|medium[ _-]?fast|short[ _-]?fast|long[ _-]?slow|'
      r'medium[ _-]?slow|short[ _-]?slow|short[ _-]?turbo|long[ _-]?turbo|'
      r'long[ _-]?moderate|link ?check|'
      '$_settingsPhrase)\\b');
  // "Radio settings" is the range setting, not a reason to compare nodes
  // (TestFlight 2026-11-10: "compare two separate radio settings" planned
  // a two-node test). Counted for range settings, removed before the
  // node words are counted.
  static const _settingsPhrase =
      r'(radio|lora|modem|rf|node|mesh) (settings?|configs?|configurations?)';
  static final _settingsPhraseRe = RegExp('\\b$_settingsPhrase\\b');
  static final _radioWords = RegExp(
      r'\b(radios?|nodes|devices?|t1000(-e)?|heltec|rak\w*|lilygo|t-?beam|t-?echo|'
      r'tracker|station|seeed|wio|xiao|nrf52\w*|esp32\w*)\b');
  static final _powerWords = RegExp(r'\b(power|dbm|watts?|tx|transmit)\b');
  static final _reachWords = RegExp(
      r'\b(how far|reach|range test|distance|how long|out of range|edge of)\b');

  PlanTemplate? _template(String lower, ParserContext ctx) {
    final scores = <PlanTemplate, int>{
      PlanTemplate.antennas: _antennaWords.allMatches(lower).length,
      PlanTemplate.rangeSettings:
          _rangeWords.allMatches(lower).length + _presets(lower, ctx).length,
      PlanTemplate.txPower: _powerWords.allMatches(lower).length,
      PlanTemplate.radios: _radioWords
          .allMatches(lower.replaceAll(_settingsPhraseRe, ' '))
          .length,
    };
    // Priority on ties: the specific words win over the generic "radio".
    const order = [
      PlanTemplate.antennas,
      PlanTemplate.txPower,
      PlanTemplate.rangeSettings,
      PlanTemplate.radios,
    ];
    PlanTemplate? best;
    var bestScore = 0;
    for (final t in order) {
      final s = scores[t]!;
      if (s > bestScore) {
        best = t;
        bestScore = s;
      }
    }
    if (best != null) return best;
    if (_reachWords.hasMatch(lower)) return PlanTemplate.reach;
    return null;
  }

  // ─── Side ───

  static final _baseWords = RegExp(
      r'\b(on|at|for|of)\s+(the\s+|my\s+)?base\b|\bbase (radio|node|side|antenna|station)\b');

  PlanSide _side(String lower, PlanTemplate? template) {
    if (template == PlanTemplate.radios) return PlanSide.mobile;
    if (_baseWords.hasMatch(lower)) return PlanSide.base;
    return PlanSide.mobile;
  }

  // ─── Repeat, route ───

  static final _repeatWords = RegExp(
      r'\b(twice|both orders|repeat(ed|s)?|two passes|a-?b-?b-?a|each way|'
      r'there and back|back to back|again in reverse)\b');

  bool _repeat(String lower) => _repeatWords.hasMatch(lower);

  static final _minutesNum =
      RegExp(r'\b(\d{1,3})\s*(-|to)?\s*(min|mins|minute|minutes)\b');
  static final _hoursNum =
      RegExp(r'\b(\d{1,2}|an?|one|two)\s*(hr|hrs|hour|hours)\b');
  static final _halfHour = RegExp(r'\bhalf\s+(an\s+)?hour\b|\b30\s*min');
  static final _quarterHour = RegExp(r'\bquarter\s+(of\s+)?(an\s+)?hour\b');

  int? _minutes(String lower) {
    int? m;
    if (_halfHour.hasMatch(lower)) {
      m = 30;
    } else if (_quarterHour.hasMatch(lower)) {
      m = 15;
    } else if (_minutesNum.firstMatch(lower) case final hit?) {
      m = int.tryParse(hit.group(1)!);
    } else if (_hoursNum.firstMatch(lower) case final hit?) {
      final n = hit.group(1)!;
      m = (n == 'a' || n == 'an' || n == 'one')
          ? 60
          : n == 'two'
              ? 120
              : (int.tryParse(n) ?? 1) * 60;
    }
    if (m == null) return null;
    return m.clamp(PlanLimits.minRouteMinutes, PlanLimits.maxRouteMinutes);
  }

  static final _driveWords =
      RegExp(r'\b(drive|drives|driving|drove|car|truck|van|road trip)\b');

  RouteKind _routeKind(String lower) =>
      _driveWords.hasMatch(lower) ? RouteKind.drive : RouteKind.walk;

  // ─── Variants ───

  static final _quoted = RegExp('["“”‘’\'](.{1,60}?)["“”‘’\']');

  List<String> _variants(
      String raw, String lower, PlanTemplate template, ParserContext ctx) {
    List<String> out;
    switch (template) {
      case PlanTemplate.txPower:
        out = _powerLevels(lower);
      case PlanTemplate.rangeSettings:
        out = _presets(lower, ctx, bareFamilies: true);
      case PlanTemplate.antennas:
      case PlanTemplate.radios:
        out = _quotedNames(raw);
        if (out.length < PlanLimits.minVariants) {
          final rigs = _rigs(lower, ctx);
          if (rigs.length >= PlanLimits.minVariants) {
            out = rigs;
          } else if (out.isEmpty) {
            out = _split(raw, lower);
            if (out.length < PlanLimits.minVariants && rigs.isNotEmpty) {
              out = rigs;
            }
          }
        }
      case PlanTemplate.reach:
        out = const ['Current setup'];
    }
    return _dedupe(out);
  }

  List<String> _quotedNames(String raw) => [
        for (final m in _quoted.allMatches(raw)) m.group(1)!.trim()
      ].where((s) => s.isNotEmpty).toList();

  static final _dbm = RegExp(r'(?<![\d.])(\d{1,2})\s*(dbm|db|watts?|w)?\b');

  /// Numbers 0–30 as dBm, with time phrases taken out first so "20 minute
  /// walks" does not become 20 dBm.
  List<String> _powerLevels(String lower) {
    var s = lower
        .replaceAll(_minutesNum, ' ')
        .replaceAll(_hoursNum, ' ')
        .replaceAll(RegExp(r'\bsf\s?\d+\b'), ' ');
    s = s.replaceAll(RegExp(r'\d+(\.\d+)?\s*dbi\b'), ' ');
    return [
      for (final m in _dbm.allMatches(s))
        if (int.tryParse(m.group(1)!) case final n? when n >= 0 && n <= 30)
          '$n',
    ];
  }

  /// Meshtastic names the parser knows without a connected radio.
  static const _builtInPresets = <String, String>{
    'SHORT_TURBO': 'Short Turbo',
    'SHORT_FAST': 'Short Fast',
    'SHORT_SLOW': 'Short Slow',
    'MEDIUM_FAST': 'Medium Fast',
    'MEDIUM_SLOW': 'Medium Slow',
    'LONG_TURBO': 'Long Turbo',
    'LONG_FAST': 'Long Fast',
    'LONG_MODERATE': 'Long Moderate',
    'LONG_SLOW': 'Long Slow',
  };

  Map<String, String> _presetTable(ParserContext ctx) =>
      ctx.presetNames.isNotEmpty
          ? ctx.presetNames
          : ctx.protocol == 'meshcore'
              ? const {}
              : _builtInPresets;

  /// Presets named in the text, in text order, as ids. Matches the display
  /// name ("Long Fast", also "longfast"/"long-fast") or the id.
  ///
  /// With [bareFamilies], a lone "short", "medium" or "long" (not followed
  /// by fast/slow/turbo/moderate) means that family's Fast preset when the
  /// table has it: "compare medium and long" is Medium Fast vs Long Fast
  /// (field test 2026-11-13 got the first two presets of the table).
  List<String> _presets(String lower, ParserContext ctx,
      {bool bareFamilies = false}) {
    final found = <(int, String)>[];
    final squashed = _squash(lower);
    if (bareFamilies) {
      final table = _presetTable(ctx);
      for (final m in _bareFamily.allMatches(lower)) {
        final id = '${m.group(1)!.toUpperCase()}_FAST';
        if (table.containsKey(id)) {
          found.add((_squash(lower.substring(0, m.start)).length, id));
        }
      }
    }
    for (final e in _presetTable(ctx).entries) {
      final names = {
        _squash(e.key),
        _squash(e.value.replaceAll(RegExp(r'\(.*?\)'), '')),
      }..removeWhere((n) => n.length < 3);
      int? at;
      for (final n in names) {
        final i = squashed.indexOf(n);
        if (i >= 0 && (at == null || i < at)) at = i;
      }
      if (at != null) found.add((at, e.key));
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    return _dedupe([for (final f in found) f.$2]);
  }

  static final _bareFamily =
      RegExp(r'(?<!\bhow )(?<!\bas )\b(short|medium|long)\b'
          r'(?![ _-]?(fast|slow|turbo|moderate|walks?|drives?|routes?|way|time|'
          r'range|distance)\b)');

  /// Rig names the text mentions, in text order. A rig matches when its
  /// squashed name is in the text, or when at least half of its tokens
  /// (3+ characters) appear as words.
  List<String> _rigs(String lower, ParserContext ctx) {
    final squashed = _squash(lower);
    final words = lower.split(RegExp(r'[^a-z0-9.]+')).toSet();
    final found = <(int, double, String)>[];
    for (final rig in ctx.rigNames) {
      final sq = _squash(rig);
      if (sq.length >= 3 && squashed.contains(sq)) {
        found.add((squashed.indexOf(sq), 1.0, rig));
        continue;
      }
      final tokens = rig
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9.]+'))
          .where((t) => t.length >= 3)
          .toList();
      if (tokens.isEmpty) continue;
      var hits = 0;
      int? at;
      for (final t in tokens) {
        if (words.contains(t)) {
          hits++;
          final i = lower.indexOf(t);
          if (at == null || i < at) at = i;
        }
      }
      final score = hits / tokens.length;
      if (score >= 0.5) found.add((at ?? 0, score, rig));
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final f in found) f.$3];
  }

  static final _leadIn = RegExp(
      r"^(i('d| would)? (want|like|need) to |let'?s |can (we|i) |please |"
      r'help me |i want |)(test|compare|try|check|measure|see|run|do)?\s*'
      r'(out|whether|if|how|which|what|the difference between|between)?\s*',
      caseSensitive: false);
  static final _separators = RegExp(
      r'\s+(vs\.?|versus|v\.|against|and|or|with|beats?|compared (to|with))'
      r'\s+|\s*,\s*(and\s+|or\s+)?|\s*/\s*|\s+&\s+');
  static final _articles =
      RegExp(r'^(the|my|a|an|our|this|that|these|those)\s+');
  static final _trailingNoise = RegExp(
      r'\s*(twice|both orders|repeat(ed)?|again|here|today|tomorrow|please|'
      r'up the hill|on the (mobile|base)|at the base|for me|,.*)$');

  /// "test the stock whip vs the 5.8 dBi fiberglass twice, 20 minute walks"
  /// → ["stock whip", "5.8 dBi fiberglass"].
  List<String> _split(String raw, String lower) {
    var s = raw.trim();
    // Drop what the time, repeat and route phrases cover.
    for (final re in [_minutesNum, _hoursNum, _halfHour, _quarterHour]) {
      s = _eraseCaseInsensitive(s, re);
    }
    s = _eraseCaseInsensitive(s, _repeatWords);
    s = _eraseCaseInsensitive(s, _baseWords);
    s = _eraseCaseInsensitive(
        s, RegExp(r'\b(walks?|drives?|passes|rounds?|loops?|laps?)\b'));
    s = s.replaceAll(RegExp(r'[?!.]+$'), '').trim();
    s = s.replaceFirst(_leadIn, '').trim();
    // Cut at a question clause ("..., which is better").
    s = s
        .split(RegExp(r'\s*[,;:]\s*(which|what|how|is|does|do|so|and see)\b',
            caseSensitive: false))
        .first;
    final parts = s.split(_separators);
    final out = <String>[];
    for (var p in parts) {
      p = p
          .trim()
          .replaceFirst(_articles, '')
          .replaceAll(_trailingNoise, '')
          .trim();
      p = p.replaceAll(RegExp(r'\s+'), ' ');
      // Template words and fillers on their own are not names ("two
      // antennas", "a").
      if (p.isEmpty || p.length > 40) continue;
      final tokens = p.toLowerCase().split(' ');
      if (tokens.every(_fillers.contains)) continue;
      out.add(p);
    }
    return out;
  }

  static const _fillers = {
    'antenna',
    'antennas',
    'radio',
    'radios',
    'node',
    'nodes',
    'preset',
    'presets',
    'setting',
    'settings',
    'device',
    'devices',
    'range',
    'power',
    'level',
    'levels',
    'tx',
    'them',
    'it',
    'both',
    'two',
    'three',
    'four',
    'multiple',
    'several',
    'different',
    'some',
    'my',
    'the',
    'a',
    'an',
    'our',
    'this',
    'that',
    'these',
    'those',
    'of',
    'on',
    'in',
    'at',
    'for',
    'is',
    'are',
    'be',
    'best',
    'better',
    'here',
    'there',
    'which',
    'what',
    'one',
    'other',
    'mobile',
    'base',
    'i',
    'we',
    'me',
    'need',
    'do',
    'does',
    'much',
    'many',
    'how',
    'far',
    'test',
    'tests',
    'compare',
    'comparison',
    'walk',
    'walks',
    'drive',
    'drives',
    'to',
    'and',
    'or',
    'vs',
    'with',
  };

  String _eraseCaseInsensitive(String s, RegExp re) {
    final ci = RegExp(re.pattern, caseSensitive: false);
    return s.replaceAll(ci, ' ').replaceAll(RegExp(r'\s{2,}'), ' ');
  }

  // ─── Defaults ───

  List<String> _placeholders(PlanTemplate t, ParserContext ctx) {
    switch (t) {
      case PlanTemplate.antennas:
        return const ['Antenna A', 'Antenna B'];
      case PlanTemplate.radios:
        return const ['Node A', 'Node B'];
      case PlanTemplate.txPower:
        return const ['20', '10'];
      case PlanTemplate.rangeSettings:
        final table = _presetTable(ctx);
        if (table.length >= 2) return table.keys.take(2).toList();
        return const ['Setting A', 'Setting B'];
      case PlanTemplate.reach:
        return const ['Current setup'];
    }
  }

  String _askForVariants(PlanTemplate t) => switch (t) {
        PlanTemplate.antennas =>
          'Which two antennas? Name them on the next screen.',
        PlanTemplate.radios => 'Which two nodes? Name them on the next screen.',
        PlanTemplate.txPower =>
          'Which two power levels (dBm)? Set them on the next screen.',
        PlanTemplate.rangeSettings =>
          'Which two range settings? Pick them on the next screen.',
        PlanTemplate.reach => 'Pick one of the tests above.',
      };

  /// The typed text, kept as the intent's question; never a position.
  String? _question(String raw) {
    if (raw.isEmpty || coordinateText.hasMatch(raw)) return null;
    return raw.length > maxQuestionChars
        ? raw.substring(0, maxQuestionChars)
        : raw;
  }

  static String _squash(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static List<String> _dedupe(List<String> xs) {
    final seen = <String>{};
    return [
      for (final x in xs)
        if (x.trim().isNotEmpty && seen.add(x.trim().toLowerCase())) x.trim(),
    ];
  }
}

/// A pair of decimal numbers with three or more decimals. Text matching it
/// is a position and never kept as the question.
final coordinateText =
    RegExp(r'-?\d{1,3}\.\d{3,}\s*[,;/ ]\s*-?\d{1,3}\.\d{3,}');

/// Whether [text] asks about the mesh around you (how many nodes, who can
/// be heard, mapping the mesh) rather than a test of your own setup: that
/// is a Survey, not a guided test (Andy 2026-11-30: "how many nodes are
/// around me?" was offered the Reach test).
bool looksLikeSurvey(String text) {
  final t = text.toLowerCase();
  // Comparing your own setups stays a guided test ("which of my two nodes
  // reaches further around the hill").
  if (RegExp(r'\b(compare|versus|vs|better|further|farther|two|both|antennas?)\b')
      .hasMatch(t)) {
    return false;
  }
  return RegExp(
    r"\b(how many|which|what|who|any)\b[^.?!]{0,30}\b(nodes?|repeaters?|people|meshtastic|meshcore)\b[^.?!]{0,30}\b(around|near|nearby|close|hear|heard|out there|in range|here|area)\b"
    r"|\b(nodes?|repeaters?) (around|near|nearby) me\b"
    r"|\bwho can i hear\b"
    r"|\bmap (the|my|our|a|this) (local )?mesh\b"
    r"|\bwar ?driv"
    r"|\bsurvey\b",
  ).hasMatch(t);
}
