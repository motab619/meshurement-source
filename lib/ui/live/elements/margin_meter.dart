// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The meter core shared by the Live screen's Link test element
// (`LinkMeter`) and the guided walk's display (`WalkLcd`), so the two can
// never differ: a big link margin with its band word, a wide bar on the
// margin scale with a needle, and the band words under it. Pure: the
// caller passes the margin, how old it is and what to say.

import 'package:flutter/material.dart';

import '../../../utils/link_margin.dart';
import '../../../utils/signal_color_mapper.dart';
import '../../panel/panel.dart';
import 'live_words.dart';
import 'meter_logic.dart';

/// One leg of a two-way reading ("Out" you → base, "Back" base → you).
@immutable
class MeterLeg {
  const MeterLeg(this.label, this.marginDb);
  final String label;
  final double? marginDb;
}

/// The meter's scale: -10 to +30 dB, so each [MarginBand] is a quarter.
const meterMinDb = -10.0, meterMaxDb = 30.0;

/// Fraction of the bar for [db] (clamped; a +52 dB reading pins the right
/// end but its number still says +52).
double meterFraction(double db) =>
    ((db - meterMinDb) / (meterMaxDb - meterMinDb)).clamp(0.0, 1.0);

/// The margin colour for a lit segment or swatch, darkened on the pale
/// Bright LCD so the ramp's yellow stays visible (as [SMeter] does).
Color meterRampColour(BuildContext context, double db) {
  final ramp = SignalColorMapper.fromMargin(db);
  if (Theme.of(context).brightness == Brightness.dark) return ramp;
  return Color.lerp(ramp, PanelColors.of(context).lcdText, 0.35)!;
}

/// The meter core. Put it in an LCD ([LcdReadout.child] or
/// [LiveLcdWindow]).
///
/// Shows [marginDb] (or the two [legs]) as a big number with its band word
/// and a bar with a needle; [headline] (with an optional [headlineValue],
/// e.g. a running time) replaces the number line, and the bar then shows
/// [marginDb] as a ghost when given. [freshness] dims the value, the lit
/// segments and the needle; the needle never moves for it. [status] /
/// [statusRight] are one small line under the scale; [trailing] sits at
/// the right of the number line (lamps, the ping strip).
class MarginMeter extends StatelessWidget {
  const MarginMeter({
    super.key,
    this.marginDb,
    this.legs = const [],
    this.headline,
    this.headlineValue,
    this.unit = 'dB',
    this.freshness = MeterFreshness.fresh,
    this.trailing,
    this.status,
    this.statusRight,
    this.semanticLabel,
    this.numberSize = 38,
  });

  final double? marginDb;
  final List<MeterLeg> legs;
  final String? headline, headlineValue;
  final String unit;
  final MeterFreshness freshness;
  final Widget? trailing;
  final String? status, statusRight;

  /// What VoiceOver reads for the whole meter; null = the kit's default
  /// ("Link margin good, plus 14 decibels").
  final String? semanticLabel;
  final double numberSize;

  /// The leg the needle and the lit segments follow: the weaker one (the
  /// link is as good as its weaker direction), else [marginDb].
  double? get _barDb {
    final known = [
      for (final l in legs)
        if (l.marginDb != null) l.marginDb!
    ];
    if (known.isEmpty) return marginDb;
    return known.reduce((a, b) => a < b ? a : b);
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final opacity = meterOpacity(freshness);
    final barDb = _barDb;
    final ghost = headline != null;
    final otherLegs = [
      for (final l in legs)
        if (l.marginDb != null && l.marginDb != barDb) l.marginDb!
    ];
    final Widget top = headline != null
        ? _Headline(text: headline!, value: headlineValue)
        : legs.isNotEmpty
            ? _Legs(legs: legs, opacity: opacity, size: numberSize * 0.68)
            : _Value(
                db: marginDb, unit: unit, opacity: opacity, size: numberSize);
    final spoken = semanticLabel ??
        (barDb == null ? 'No reading' : 'Link margin ${spokenMargin(barDb)}');
    final statusStyle = PanelText.silkscreen(context, color: c.lcdText)
        .copyWith(fontSize: 12, letterSpacing: 0.8, height: 1.3);
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            // One height in every state, whatever the line says (the map
            // above must not jump when the base goes quiet).
            height: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.2)
                .scale(numberSize * 1.18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: top,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 10),
                  trailing!,
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 20,
            child: CustomPaint(
              key: const ValueKey('margin-meter-bar'),
              painter: _BarPainter(
                db: barDb,
                others: otherLegs,
                opacity: ghost ? meterOpacity(MeterFreshness.old) : opacity,
                ghost: ghost || freshness == MeterFreshness.old,
                lit: [
                  for (var i = 0; i < _segments; i++)
                    meterRampColour(
                        context,
                        meterMinDb +
                            (meterMaxDb - meterMinDb) * (i + 0.5) / _segments),
                ],
                off: c.lcdSegmentOff,
                needle: c.lcdText,
              ),
            ),
          ),
          const SizedBox(height: 3),
          _BandScale(current: barDb == null ? null : MarginBand.of(barDb)),
          if (status != null || statusRight != null) ...[
            const SizedBox(height: 6),
            // Two facts on one line: held to 1.15x so neither is cut at
            // large text on a narrow phone.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      (status == null || status!.isEmpty ? ' ' : status!)
                          .toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _timeFont(statusStyle, status ?? ''),
                    ),
                  ),
                  if (statusRight != null) ...[
                    const SizedBox(width: 8),
                    Text(statusRight!.toUpperCase(),
                        maxLines: 1,
                        style: _timeFont(
                            statusStyle.copyWith(color: c.lcdTextDim),
                            statusRight!)),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const _segments = 20;

/// B612 Mono gives a colon or a point a whole cell ("2: 10"); a text with
/// a time or a decimal uses the proportional B612 ([PanelText.forNumber]).
TextStyle _timeFont(TextStyle style, String text) =>
    text.contains(':') || text.contains('.')
        ? style.copyWith(fontFamily: PanelText.decimalFamily)
        : style;

/// "+14 dB ■ GOOD" (or "-- dB" without a reading).
class _Value extends StatelessWidget {
  const _Value(
      {required this.db,
      required this.unit,
      required this.opacity,
      required this.size});
  final double? db;
  final String unit;
  final double opacity, size;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final m = db;
    final number = m == null ? '--' : marginNumber(m);
    return Opacity(
      opacity: m == null ? 0.5 : opacity,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: number),
              TextSpan(
                text: ' $unit',
                style: PanelText.value(context,
                        size: size * 0.42, color: c.lcdText)
                    .copyWith(fontWeight: FontWeight.w400),
              ),
            ]),
            key: const ValueKey('margin-meter-value'),
            style: PanelText.value(context, size: size, color: c.lcdText),
            maxLines: 1,
          ),
          if (m != null) ...[
            SizedBox(width: size * 0.26),
            Text.rich(
              TextSpan(children: [
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: _Swatch(db: m, size: size * 0.32),
                ),
                TextSpan(text: ' ${bandWord(MarginBand.of(m))}'),
              ]),
              key: const ValueKey('margin-meter-band'),
              style: PanelText.legend(context,
                  size: size * 0.52, color: c.lcdText),
              maxLines: 1,
            ),
          ],
        ],
      ),
    );
  }
}

/// "OUT +9 dB ■ WEAK   BACK +14 dB ■ GOOD".
class _Legs extends StatelessWidget {
  const _Legs({required this.legs, required this.opacity, required this.size});
  final List<MeterLeg> legs;
  final double opacity, size;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final label = PanelText.silkscreen(context, color: c.lcdTextDim)
        .copyWith(fontSize: size * 0.45, letterSpacing: 1.5);
    return Opacity(
      opacity: opacity,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          for (var i = 0; i < legs.length; i++) ...[
            if (i > 0) SizedBox(width: size * 0.8),
            Text(legs[i].label.toUpperCase(), style: label),
            SizedBox(width: size * 0.25),
            Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: legs[i].marginDb == null
                        ? '--'
                        : marginNumber(legs[i].marginDb!)),
                TextSpan(
                    text: ' dB',
                    style: PanelText.value(context,
                            size: size * 0.5, color: c.lcdText)
                        .copyWith(fontWeight: FontWeight.w400)),
              ]),
              key: ValueKey('margin-meter-leg-${legs[i].label.toLowerCase()}'),
              style: PanelText.value(context, size: size, color: c.lcdText),
            ),
            if (legs[i].marginDb != null) ...[
              SizedBox(width: size * 0.25),
              Text.rich(
                TextSpan(children: [
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: _Swatch(db: legs[i].marginDb!, size: size * 0.4),
                  ),
                  TextSpan(
                      text: ' ${bandWord(MarginBand.of(legs[i].marginDb!))}'),
                ]),
                style: PanelText.legend(context,
                    size: size * 0.55, color: c.lcdText),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.text, this.value});
  final String text;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(text,
            key: const ValueKey('margin-meter-headline'),
            style: PanelText.legend(context, size: 20, color: c.lcdText),
            maxLines: 1),
        if (value != null) ...[
          const SizedBox(width: 12),
          Text(value!,
              key: const ValueKey('margin-meter-headline-value'),
              style: _timeFont(
                  PanelText.value(context, size: 26, color: c.lcdText), value!),
              maxLines: 1),
        ],
      ],
    );
  }
}

/// A small square in the margin colour: the colour is a second cue next to
/// the band word, never the only one.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.db, required this.size});
  final double db, size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: meterRampColour(context, db),
          border: Border.all(color: PanelColors.of(context).lcdText, width: 1),
        ),
      );
}

/// BELOW · WEAK · GOOD · STRONG, one per quarter of the bar, the current
/// band bright.
class _BandScale extends StatelessWidget {
  const _BandScale({required this.current});
  final MarginBand? current;

  static const _order = [
    (MarginBand.below, 'BELOW'),
    (MarginBand.weak, 'WEAK'),
    (MarginBand.good, 'GOOD'),
    (MarginBand.strong, 'STRONG'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final base = PanelText.silkscreen(context, color: c.lcdTextDim)
        .copyWith(fontSize: 9.5, letterSpacing: 1.0);
    return ExcludeSemantics(
      child: Row(
        children: [
          for (final (band, word) in _order)
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    word,
                    maxLines: 1,
                    style: band == current
                        ? base.copyWith(
                            color: c.lcdText, fontWeight: FontWeight.w700)
                        : base.copyWith(
                            color: c.lcdTextDim.withValues(alpha: 0.7)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.db,
    required this.others,
    required this.opacity,
    required this.ghost,
    required this.lit,
    required this.off,
    required this.needle,
  });

  final double? db;
  final List<double> others;
  final double opacity;
  final bool ghost;
  final List<Color> lit;
  final Color off, needle;

  @override
  void paint(Canvas canvas, Size size) {
    const n = _segments;
    const gap = 2.0;
    const bandGap = 4.0; // a wider gap at each band edge
    const inset = 4.0; // room for the needle's ends
    final top = inset, h = size.height - inset * 2;
    const totalGaps = gap * (n - 1) + (bandGap - gap) * 3;
    final w = (size.width - totalGaps) / n;
    final m = db;
    final litCount = m == null ? 0 : (meterFraction(m) * n).ceil();
    var x = 0.0;
    for (var i = 0; i < n; i++) {
      final on = i < litCount;
      canvas.drawRect(
        Rect.fromLTWH(x, top, w, h),
        Paint()..color = on ? lit[i].withValues(alpha: opacity) : off,
      );
      x += w + ((i + 1) % 5 == 0 ? bandGap : gap);
    }
    double xAt(double v) => meterFraction(v) * size.width;
    for (final o in others) {
      final nx = xAt(o).clamp(2.0, size.width - 2.0);
      canvas.drawRect(
        Rect.fromCenter(
            center: Offset(nx, size.height / 2), width: 4, height: h + 2),
        Paint()
          ..color = needle.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
    if (m == null) return;
    final nx = xAt(m).clamp(2.5, size.width - 2.5);
    final r = Rect.fromCenter(
        center: Offset(nx, size.height / 2), width: 5, height: size.height);
    if (ghost) {
      canvas.drawRect(
        r,
        Paint()
          ..color = needle.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    } else {
      canvas.drawRect(r, Paint()..color = needle.withValues(alpha: opacity));
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.db != db ||
      old.opacity != opacity ||
      old.ghost != ghost ||
      old.off != off ||
      old.needle != needle ||
      old.others.length != others.length ||
      old.lit.first != lit.first;
}

/// The last pings, oldest left, newest right: a filled block = answered,
/// a hollow one = no reply, a dot = not sent yet. Shape, not colour.
class PingStrip extends StatelessWidget {
  const PingStrip({super.key, required this.answered, this.noun = 'ping'});

  /// Oldest first; true = answered.
  final List<bool> answered;
  final String noun;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final n = answered.length;
    final ok = answered.where((a) => a).length;
    final label = n == 0
        ? 'No ${noun}s yet'
        : 'Last $n ${noun}s: $ok answered, ${n - ok} missed';
    final scaler = MediaQuery.textScalerOf(context);
    final h = scaler.scale(12).clamp(12.0, 16.0);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        key: const ValueKey('ping-strip'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < pingStripLength; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            _Pip(
              state: i < pingStripLength - n
                  ? null
                  : answered[i - (pingStripLength - n)],
              height: h,
              on: c.lcdText,
              off: c.lcdSegmentOff,
            ),
          ],
        ],
      ),
    );
  }
}

class _Pip extends StatelessWidget {
  const _Pip(
      {required this.state,
      required this.height,
      required this.on,
      required this.off});
  final bool? state;
  final double height;
  final Color on, off;

  @override
  Widget build(BuildContext context) {
    final s = state;
    if (s == null) {
      return SizedBox(
        width: 6,
        height: height,
        child: Center(child: Container(width: 3, height: 3, color: off)),
      );
    }
    return Container(
      width: 6,
      height: height,
      decoration: BoxDecoration(
        color: s ? on : null,
        border: Border.all(color: on, width: 1.2),
      ),
    );
  }
}

/// The living elements' display window: the kit's LCD look (frame, glass
/// shading, LCD colours for [Lamp]s inside) with tighter padding, and a
/// brief brighter background while [highlight] is on (stepped when Reduce
/// Motion is on).
class LiveLcdWindow extends StatelessWidget {
  const LiveLcdWindow({
    super.key,
    required this.child,
    this.highlight = false,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 9),
  });

  final Widget child;
  final bool highlight;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final bg = highlight
        ? Color.lerp(c.lcdBackground, c.lcdText, 0.16)!
        : c.lcdBackground;
    return LcdScope(
      child: Container(
        decoration: BoxDecoration(
          color: highlight ? c.lcdText : c.lcdEdge,
          borderRadius: BorderRadius.circular(5),
        ),
        padding: const EdgeInsets.all(2),
        child: AnimatedContainer(
          duration: still ? Duration.zero : const Duration(milliseconds: 350),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(bg, c.lcdEdge, 0.45)!, bg],
              stops: const [0, 0.18],
            ),
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}
