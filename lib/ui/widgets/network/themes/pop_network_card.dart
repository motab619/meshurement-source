// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../services/network/network_card.dart';
import '../../../../services/network/network_coverage.dart';
import '../../../../services/network/network_summary.dart';
import '../../../../services/units.dart';
import '../../../../utils/app_info.dart';
import '../../field_report/report_painters.dart' show RouteFrame, RouteView;
import '../../field_report/report_parts.dart' show reportHeading;
import '../../field_report/report_style.dart';
import '../../field_report/themes/pop_card.dart'
    show PopBackdropPainter, PopPalette, PopPanel, popDot;
import '../network_share_card.dart' show networkCardTitle;
import '../network_summary_card.dart' show routeLengthText;

/// The Pop style of the Network Mode drive card (the drive report,
/// `docs/design/network-mode.md` D6): the same content as
/// [NetworkShareCard]'s Night look (nodes per mile or km, the covered share
/// of the route, nodes heard, hop mix, time, hardware, range setting and
/// the coverage route) drawn like the Field Report's Pop theme: warm
/// cream, flat pastel bubbles and pills, ink rings, all Fredoka. Same
/// privacy: no node positions, no coordinates, no map tiles, no start or
/// end mark, a node's name only through the `...Line(showName:)` methods.
class PopNetworkCard extends StatelessWidget {
  const PopNetworkCard({
    super.key,
    required this.data,
    required this.title,
    required this.format,
    required this.route,
    this.showNodeNames = false,
  });

  final NetworkCardData data;
  final String title;
  final ReportFormat format;
  final NetworkCardRoute route;
  final bool showNodeNames;

  NetworkSummary get _s => data.summary;
  bool get _miles => _s.miles;

  String get _subtitle {
    final dated = networkCardTitle(data);
    return title.trim() == dated ? data.protocolLabel : dated;
  }

  String get _kicker =>
      data.drives > 1 ? 'MESH NETWORK DRIVES' : 'MESH NETWORK DRIVE';

  /// The big number and its caption: nodes per mile or km, or the node
  /// count when the route is too short for a rate.
  (String, String) get _rate {
    final r = _s.nodesPerUnit;
    if (r == null) {
      return (
        '${_s.uniqueNodes}',
        _s.uniqueNodes == 1 ? 'node heard' : 'nodes heard'
      );
    }
    return (
      r < 10 ? r.toStringAsFixed(1) : '${r.round()}',
      'nodes per ${_miles ? 'mile' : 'km'}'
    );
  }

  /// The covered share, its caption and the unknown share under it.
  (String, String, String?) get _covered {
    final c = _s.coverage;
    final pct = c.coveredPercent;
    if (pct == null) return ('-', 'no route recorded', null);
    final unknown = [
      if (c.radioOfflinePercent.round() >= 1)
        '${c.radioOfflinePercent.round()}% radio offline',
      if (c.noGpsPercent.round() >= 1) '${c.noGpsPercent.round()}% no GPS',
    ].join(' · ');
    return (
      '${pct.round()}%',
      'of the route covered',
      unknown.isEmpty ? null : unknown
    );
  }

  List<(String, String, Color)> get _stats {
    final counts = data.nodeCounts;
    return [
      (
        '${_s.uniqueNodes}',
        _s.uniqueNodes == 1 ? 'node heard' : 'nodes heard',
        PopPalette.sky
      ),
      if (counts != null)
        ('${counts.direct}', 'heard directly', PopPalette.pink),
      (routeLengthText(_s), 'route', PopPalette.lilac),
      (reportDuration(_s.duration), 'time', PopPalette.aqua),
      if (data.drives > 1) ('${data.drives}', 'drives', PopPalette.blush),
    ];
  }

  /// Facts as rows of pills: the two node lines side by side, then
  /// hardware and range setting.
  List<List<_Fact>> get _factRows {
    final strongest = data.strongestLine(showName: showNodeNames);
    final best = data.bestConnectedLine(showName: showNodeNames);
    final row1 = [
      if (strongest != null) _Fact('STRONGEST', strongest, PopPalette.sky),
      if (best != null) _Fact('BEST CONNECTED', best, PopPalette.pink),
    ];
    final hardware = data.hardware.join(', ');
    final range = data.presets.isEmpty
        ? null
        : _Fact('RANGE', data.presets.join(', '), PopPalette.aqua, flex: 2);
    // Long hardware lists (several rigs) get a row of their own and the
    // range setting moves up beside the node lines.
    if (hardware.length > 48) {
      return [
        if (row1.isNotEmpty || range != null)
          [...row1.map((f) => f.withFlex(3)), if (range != null) range],
        [_Fact('HARDWARE', hardware, PopPalette.lilac)],
      ];
    }
    final row2 = [
      if (hardware.isNotEmpty)
        _Fact('HARDWARE', hardware, PopPalette.lilac,
            flex: hardware.length > 36 ? 4 : 3),
      if (range != null) range,
    ];
    return [
      if (row1.isNotEmpty) row1,
      if (row2.isNotEmpty) row2,
    ];
  }

  String? get _routeNote {
    if (!route.endsHidden) return null;
    if (route.isEmpty) {
      return 'The route is too short to show with its start and end hidden.';
    }
    return 'The start and end of the route are not shown.';
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (format) {
      ReportFormat.feed => _feed(),
      ReportFormat.story => _story(),
      ReportFormat.wide => _wide(),
    };
    return MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.noScaling),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox.fromSize(
          size: format.size,
          child: ColoredBox(
            color: PopPalette.bg,
            child: Stack(
              children: [
                Positioned.fill(
                    child: CustomPaint(painter: PopBackdropPainter(format))),
                Positioned.fill(child: body),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _routeBlock({double s = 1}) => _PopRouteBlock(
        route: route,
        miles: _miles,
        note: _routeNote,
        scale: s,
      );

  Widget _rateBubble({required double size, bool wide = false, double s = 1}) =>
      _RateBubble(
        key: const ValueKey('network-card-rate'),
        value: _rate.$1,
        caption: _rate.$2,
        size: size,
        wide: wide,
        s: s,
      );

  Widget _coveredCard({double s = 1, bool wide = false}) => _CoveredCard(
        key: const ValueKey('network-card-covered'),
        value: _covered.$1,
        caption: _covered.$2,
        sub: _covered.$3,
        coverage: _s.coverage,
        wide: wide,
        s: s,
      );

  List<Widget> _facts(double s, {required double gap}) {
    final rows = _factRows;
    if (rows.isEmpty) return const [];
    return [
      SizedBox(height: gap),
      Column(
        key: const ValueKey('network-card-facts'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            _FactRow(facts: rows[i], scale: s),
          ],
        ],
      ),
    ];
  }

  Widget _feed() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 46, 56, 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PopNetworkHeader(
              title: title,
              subtitle: _subtitle,
              kicker: _kicker,
              stacked: title.length > 28),
          const SizedBox(height: 26),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _routeBlock()),
                const SizedBox(width: 26),
                SizedBox(
                  width: 384,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Flexible(child: _ScaleDown(child: _rateBubble(size: 96))),
                      const SizedBox(height: 20),
                      Expanded(
                          child: _ScaleDown(fill: true, child: _coveredCard())),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _StatBubbles(stats: _stats),
          const SizedBox(height: 22),
          SizedBox(height: 214, child: _HopCard(mix: _s.hopMix)),
          ..._facts(1, gap: 14),
          const SizedBox(height: 18),
          const _PopFooter(),
        ],
      ),
    );
  }

  Widget _story() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(64, 72, 64, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PopNetworkHeader(
              title: title,
              subtitle: _subtitle,
              kicker: _kicker,
              scale: 1.1,
              stacked: title.length > 28),
          const SizedBox(height: 30),
          _rateBubble(size: 110, wide: true),
          const SizedBox(height: 22),
          _coveredCard(wide: true),
          const SizedBox(height: 28),
          Expanded(child: _routeBlock(s: 1.05)),
          const SizedBox(height: 28),
          _StatBubbles(stats: _stats, scale: 1.05),
          const SizedBox(height: 26),
          SizedBox(height: 236, child: _HopCard(mix: _s.hopMix, scale: 1.05)),
          ..._facts(1.05, gap: 16),
          const SizedBox(height: 24),
          const _PopFooter(),
        ],
      ),
    );
  }

  Widget _wide() {
    const s = 0.74;
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 30, 40, 26),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 500, child: _routeBlock(s: 0.85)),
          const SizedBox(width: 30),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PopNetworkHeader(
                    title: title,
                    subtitle: _subtitle,
                    kicker: _kicker,
                    scale: s,
                    stacked: title.length > 28),
                const Spacer(),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _rateBubble(size: 62, s: 0.66)),
                      const SizedBox(width: 12),
                      Expanded(child: _coveredCard(s: 0.66)),
                    ],
                  ),
                ),
                const Spacer(),
                _StatBubbles(stats: _stats, scale: 0.74, compact: true),
                const SizedBox(height: 10),
                _HopStrip(mix: _s.hopMix, scale: 0.76),
                ..._facts(0.72, gap: 8),
                const Spacer(),
                const _PopFooter(scale: 0.85),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// [ScaleDownBox] for a block that should keep its natural height when it
/// fits and shrink (never overflow) when it doesn't.
/// With [fill], a block shorter than its room is stretched to fill it.
class _ScaleDown extends StatelessWidget {
  const _ScaleDown({required this.child, this.fill = false});
  final Widget child;
  final bool fill;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints.tightFor(width: box.maxWidth).copyWith(
                minHeight: fill && box.maxHeight.isFinite ? box.maxHeight : 0),
            child: child,
          ),
        ),
      );
}

/// Three dots and the heading with a pink kicker pill, then the title in
/// an ink pill and the subtitle beside it (Pop's header).
class _PopNetworkHeader extends StatelessWidget {
  const _PopNetworkHeader({
    required this.title,
    required this.subtitle,
    required this.kicker,
    this.scale = 1,
    this.stacked = false,
  });

  final String title, subtitle, kicker;
  final double scale;

  /// Subtitle on its own line, so a long title keeps its room.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              popDot(26 * s, PopPalette.violet),
              SizedBox(width: 6 * s),
              popDot(18 * s, PopPalette.hot),
              SizedBox(width: 6 * s),
              popDot(12 * s, PopPalette.ink),
              SizedBox(width: 18 * s),
              Text(reportHeading,
                  style: PopPalette.sans(60 * s, bold: true)
                      .copyWith(height: 1.0, letterSpacing: -1 * s)),
              SizedBox(width: 18 * s),
              Container(
                padding:
                    EdgeInsets.symmetric(horizontal: 14 * s, vertical: 7 * s),
                decoration: BoxDecoration(
                  color: PopPalette.hot,
                  borderRadius: BorderRadius.circular(24 * s),
                ),
                child: Text(kicker,
                    style: PopPalette.mono(17 * s,
                        color: PopPalette.white, bold: true, spacing: 1.5 * s)),
              ),
            ],
          ),
        ),
        SizedBox(height: 14 * s),
        Row(
          children: [
            Flexible(
              flex: 5,
              child: Container(
                padding:
                    EdgeInsets.symmetric(horizontal: 20 * s, vertical: 8 * s),
                decoration: BoxDecoration(
                  color: PopPalette.ink,
                  borderRadius: BorderRadius.circular(40 * s),
                ),
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PopPalette.sans(26 * s,
                        color: PopPalette.white, bold: true)),
              ),
            ),
            if (subtitle.isNotEmpty && !stacked) ...[
              SizedBox(width: 14 * s),
              Flexible(
                flex: 2,
                child: Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PopPalette.sans(24 * s, color: PopPalette.soft)),
              ),
            ],
          ],
        ),
        if (subtitle.isNotEmpty && stacked) ...[
          SizedBox(height: 8 * s),
          Padding(
            padding: EdgeInsets.only(left: 20 * s),
            child: Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PopPalette.sans(24 * s, color: PopPalette.soft)),
          ),
        ],
      ],
    );
  }
}

/// The big number in a violet bubble: nodes per mile or km (or nodes
/// heard). [wide]: value and caption side by side.
class _RateBubble extends StatelessWidget {
  const _RateBubble({
    super.key,
    required this.value,
    required this.caption,
    required this.size,
    this.wide = false,
    this.s = 1,
  });

  final String value, caption;
  final double size;
  final bool wide;
  final double s;

  @override
  Widget build(BuildContext context) {
    final valueText = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(value,
          maxLines: 1, style: PopPalette.number(size, color: PopPalette.white)),
    );
    final captionText = Text(caption,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: PopPalette.sans((wide ? 34 : 28) * s,
            color: PopPalette.white.withValues(alpha: 0.92), bold: true));
    return Container(
      padding: EdgeInsets.fromLTRB(34 * s, 26 * s, 30 * s, 26 * s),
      decoration: BoxDecoration(
        color: PopPalette.violet,
        borderRadius: BorderRadius.circular(56 * s),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -6 * s,
            top: -10 * s,
            child: Row(
              children: [
                _ring(22 * s),
                SizedBox(width: 8 * s),
                _ring(14 * s),
              ],
            ),
          ),
          wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(flex: 4, child: valueText),
                    SizedBox(width: 26 * s),
                    Expanded(flex: 5, child: captionText),
                    SizedBox(width: 30 * s),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(right: 40 * s),
                      child: valueText,
                    ),
                    SizedBox(height: 10 * s),
                    captionText,
                  ],
                ),
        ],
      ),
    );
  }

  static Widget _ring(double d) => Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: PopPalette.white.withValues(alpha: 0.25),
        ),
      );
}

/// The covered share on a white card, with a fat pill split into covered,
/// not covered and unknown stretches of the whole route.
class _CoveredCard extends StatelessWidget {
  const _CoveredCard({
    super.key,
    required this.value,
    required this.caption,
    required this.sub,
    required this.coverage,
    this.wide = false,
    this.s = 1,
  });

  final String value, caption;
  final String? sub;
  final RouteCoverage coverage;
  final bool wide;
  final double s;

  @override
  Widget build(BuildContext context) {
    final number = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(value,
          maxLines: 1,
          style: PopPalette.number((wide ? 84 : 76) * s,
              color: PopPalette.violet)),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PopPalette.sans((wide ? 30 : 26) * s, bold: true)),
        if (sub != null) ...[
          SizedBox(height: 4 * s),
          Text(sub!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PopPalette.sans(19 * s, color: PopPalette.soft)),
        ],
      ],
    );
    final pill = coverage.totalM > 0
        ? [
            SizedBox(height: 14 * s),
            _CoverPill(coverage: coverage, height: 30 * s),
          ]
        : const <Widget>[];
    return PopPanel(
      radius: 44 * s,
      rimWidth: 4 * math.min(1.0, s + 0.3),
      padding: EdgeInsets.fromLTRB(28 * s, 20 * s, 28 * s, 22 * s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: wide
            ? [
                Row(
                  children: [
                    Flexible(flex: 2, child: number),
                    SizedBox(width: 24 * s),
                    Expanded(flex: 5, child: words),
                  ],
                ),
                ...pill,
              ]
            : [
                number,
                SizedBox(height: 6 * s),
                words,
                ...pill,
              ],
      ),
    );
  }
}

Color _routeColor(RouteStepState state) => switch (state) {
      RouteStepState.covered => PopPalette.violet,
      RouteStepState.uncovered => PopPalette.track,
      RouteStepState.radioOffline ||
      RouteStepState.noGps =>
        const Color(0xFF9E94B8),
    };

class _CoverPill extends StatelessWidget {
  const _CoverPill({required this.coverage, required this.height});

  final RouteCoverage coverage;
  final double height;

  @override
  Widget build(BuildContext context) {
    final parts = [
      (RouteStepState.covered, coverage.coveredM),
      (RouteStepState.uncovered, coverage.uncoveredM),
      (RouteStepState.radioOffline, coverage.radioOfflineM),
      (RouteStepState.noGps, coverage.noGpsM),
    ].where((p) => p.$2 > 0).toList();
    final total = parts.fold<double>(0, (a, p) => a + p.$2);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: PopPalette.lilac,
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: PopPalette.ink, width: 3),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: total <= 0
            ? const SizedBox.expand()
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < parts.length; i++) ...[
                    if (i > 0) Container(width: 3, color: PopPalette.ink),
                    Expanded(
                      flex: math.max(1, (parts[i].$2 / total * 1000).round()),
                      child: ColoredBox(color: _routeColor(parts[i].$1)),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Pastel stat bubbles in one row, every value the same size and every
/// label on one line; [compact] (wide) is a shorter bubble.
class _StatBubbles extends StatelessWidget {
  const _StatBubbles({
    required this.stats,
    this.scale = 1,
    this.compact = false,
  });

  final List<(String, String, Color)> stats;
  final double scale;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final height = (compact ? 104 : 124) * s;
    Widget bubble((String, String, Color) st) => Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: 14 * s),
          decoration: BoxDecoration(
            color: st.$3,
            borderRadius: BorderRadius.circular(height / 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(st.$1.replaceAll(' ', ' '),
                    maxLines: 1, style: PopPalette.number(40 * s)),
              ),
              SizedBox(height: 8 * s),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(st.$2,
                    maxLines: 1,
                    style: PopPalette.sans(20 * s,
                            color: PopPalette.soft, bold: true)
                        .copyWith(height: 1.0)),
              ),
            ],
          ),
        );
    return Row(
      children: [
        for (var i = 0; i < stats.length; i++) ...[
          if (i > 0) SizedBox(width: (compact ? 10 : 14) * s),
          Expanded(child: bubble(stats[i])),
        ],
      ],
    );
  }
}

/// Hop counts: Pop's own pastel-and-ink colours, never a signal colour.
const _hopColors = [
  PopPalette.violet,
  PopPalette.hot,
  Color(0xFF8CC8FF),
  PopPalette.track,
];

String _hopLabel(int h) => switch (h) {
      0 => 'Direct',
      1 => '1 hop',
      3 => '3+ hops',
      _ => '$h hops',
    };

List<int> _hopsOf(HopMix mix) => [
      for (var h = 0; h <= 3; h++)
        if (mix.countFor(h) > 0) h
    ];

/// The hop mix as a fat pill split by share with ink seams.
class _HopPill extends StatelessWidget {
  const _HopPill({required this.mix, required this.height});

  final HopMix mix;
  final double height;

  @override
  Widget build(BuildContext context) {
    final hops = _hopsOf(mix);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: PopPalette.lilac,
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: PopPalette.ink, width: 3),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < hops.length; i++) ...[
              if (i > 0) Container(width: 3, color: PopPalette.ink),
              Expanded(
                flex: math.max(1, (mix.percentFor(hops[i]) * 10).round()),
                child: ColoredBox(color: _hopColors[hops[i]]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Widget _hopDot(int h, double d, double s) => Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _hopColors[h],
        border: Border.all(color: PopPalette.ink, width: 2 * s),
      ),
    );

/// Packets by hops: a white card with the split pill and a chip per hop.
class _HopCard extends StatelessWidget {
  const _HopCard({required this.mix, this.scale = 1});

  final HopMix mix;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final hops = _hopsOf(mix);
    return PopPanel(
      key: const ValueKey('network-card-hops'),
      padding: EdgeInsets.fromLTRB(28 * s, 20 * s, 28 * s, 20 * s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Packets by hops', style: PopPalette.sans(30 * s, bold: true)),
          SizedBox(height: 14 * s),
          if (hops.isEmpty)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Nothing heard on this drive.',
                    style: PopPalette.sans(24 * s, color: PopPalette.soft)),
              ),
            )
          else ...[
            _HopPill(mix: mix, height: 34 * s),
            const Spacer(),
            Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) SizedBox(width: 10 * s),
                  Expanded(
                    child: i < hops.length
                        ? _HopChip(hop: hops[i], mix: mix, scale: s)
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HopChip extends StatelessWidget {
  const _HopChip({required this.hop, required this.mix, this.scale = 1});

  final int hop;
  final HopMix mix;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Container(
      padding: EdgeInsets.fromLTRB(12 * s, 9 * s, 14 * s, 9 * s),
      decoration: BoxDecoration(
        color: PopPalette.bg,
        borderRadius: BorderRadius.circular(30 * s),
      ),
      child: Row(
        children: [
          _hopDot(hop, 22 * s, s),
          SizedBox(width: 10 * s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(_hopLabel(hop),
                      maxLines: 1,
                      style: PopPalette.sans(18 * s,
                          color: PopPalette.soft, bold: true)),
                ),
                SizedBox(height: 3 * s),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('${mix.percentFor(hop).round()}%',
                      maxLines: 1, style: PopPalette.number(30 * s)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Wide: the hop pill with its key on one line beside an ink HOPS tag.
class _HopStrip extends StatelessWidget {
  const _HopStrip({required this.mix, this.scale = 1});

  final HopMix mix;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final hops = _hopsOf(mix);
    return Container(
      key: const ValueKey('network-card-hops'),
      padding: EdgeInsets.fromLTRB(10 * s, 10 * s, 20 * s, 10 * s),
      decoration: BoxDecoration(
        color: PopPalette.white,
        borderRadius: BorderRadius.circular(40 * s),
        border: Border.all(color: PopPalette.lilac, width: 4 * s),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 7 * s),
            decoration: BoxDecoration(
              color: PopPalette.ink,
              borderRadius: BorderRadius.circular(22 * s),
            ),
            child: Text('HOPS',
                style: PopPalette.mono(17 * s,
                    color: PopPalette.white, bold: true, spacing: 1.5 * s)),
          ),
          SizedBox(width: 14 * s),
          if (hops.isEmpty)
            Expanded(
              child: Text('Nothing heard on this drive.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PopPalette.sans(22 * s, color: PopPalette.soft)),
            )
          else ...[
            Expanded(flex: 2, child: _HopPill(mix: mix, height: 28 * s)),
            SizedBox(width: 16 * s),
            Flexible(
              flex: 3,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < hops.length; i++) ...[
                      if (i > 0) SizedBox(width: 16 * s),
                      _hopDot(hops[i], 18 * s, s),
                      SizedBox(width: 6 * s),
                      Text(
                          '${_hopLabel(hops[i])} '
                          '${mix.percentFor(hops[i]).round()}%',
                          style: PopPalette.sans(22 * s, bold: true)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact {
  final String tag, value;
  final Color color;
  final int flex;
  const _Fact(this.tag, this.value, this.color, {this.flex = 1});

  _Fact withFlex(int f) => _Fact(tag, value, color, flex: f);
}

/// A row of pastel pills, an ink tag and a value in each; a long value
/// (four hardware names) wraps to a second line before it shrinks.
class _FactRow extends StatelessWidget {
  const _FactRow({required this.facts, required this.scale});

  final List<_Fact> facts;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    // Room for two lines when a value may wrap; one height per row.
    final height = (facts.any((f) => f.value.length > 30) ? 68 : 58) * s;
    Widget pill(_Fact f) => Container(
          padding: EdgeInsets.fromLTRB(8 * s, 8 * s, 20 * s, 8 * s),
          decoration: BoxDecoration(
            color: f.color,
            borderRadius: BorderRadius.circular(29 * s),
          ),
          child: Row(
            children: [
              Container(
                padding:
                    EdgeInsets.symmetric(horizontal: 12 * s, vertical: 7 * s),
                decoration: BoxDecoration(
                  color: PopPalette.ink,
                  borderRadius: BorderRadius.circular(22 * s),
                ),
                child: Text(f.tag,
                    maxLines: 1,
                    style: PopPalette.mono(15 * s,
                        color: PopPalette.white, bold: true, spacing: 1.5 * s)),
              ),
              SizedBox(width: 10 * s),
              Expanded(
                child: _TwoLineText(f.value,
                    maxHeight: height - 16 * s,
                    style: PopPalette.sans(21 * s, bold: true)
                        .copyWith(height: 1.1)),
              ),
            ],
          ),
        );
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < facts.length; i++) ...[
            if (i > 0) SizedBox(width: 12 * s),
            Expanded(flex: facts[i].flex, child: pill(facts[i])),
          ],
        ],
      ),
    );
  }
}

/// [text] in at most two lines, the type shrunk (to 60 %) until it fits
/// rather than cut off.
class _TwoLineText extends StatelessWidget {
  const _TwoLineText(this.text, {required this.style, this.maxHeight});
  final String text;
  final TextStyle style;
  final double? maxHeight;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size0 = style.fontSize ?? 21;
        var st = style;
        for (var f = 1.0; f >= 0.6; f -= 0.05) {
          st = style.copyWith(fontSize: size0 * f);
          final tp = TextPainter(
            text: TextSpan(text: text, style: st),
            textDirection: TextDirection.ltr,
            maxLines: 2,
          )..layout(maxWidth: box.maxWidth);
          if (!tp.didExceedMaxLines &&
              (maxHeight == null || tp.height <= maxHeight!)) {
            break;
          }
        }
        return Text(text,
            maxLines: 2, overflow: TextOverflow.ellipsis, style: st);
      });
}

class _PopFooter extends StatelessWidget {
  const _PopFooter({this.scale = 1});
  final double scale;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerRight,
        child: Text(AppInfo.website,
            style: PopPalette.sans(21 * scale,
                color: PopPalette.soft, bold: true)),
      );
}

/// The coverage route on a white polka-dot blob, its key under it and the
/// hidden-ends note after a pink "i" dot. An empty route says so inside
/// the blob.
class _PopRouteBlock extends StatelessWidget {
  const _PopRouteBlock({
    required this.route,
    required this.miles,
    required this.note,
    this.scale = 1,
  });

  final NetworkCardRoute route;
  final bool miles;
  final String? note;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final states = {for (final p in route.pieces) p.state};
    final unknown = states.any((st) => st.unknown);
    Widget key(RouteStepState state, String label) => Container(
          padding: EdgeInsets.fromLTRB(10 * s, 6 * s, 14 * s, 6 * s),
          decoration: BoxDecoration(
            color: PopPalette.white,
            borderRadius: BorderRadius.circular(20 * s),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 34 * s,
                height: 12 * s,
                child: CustomPaint(
                    painter: _KeyLine(_routeColor(state),
                        dashed: state.unknown,
                        cased: state == RouteStepState.covered)),
              ),
              SizedBox(width: 8 * s),
              Text(label,
                  style: PopPalette.sans(18 * s,
                      color: PopPalette.soft, bold: true)),
            ],
          ),
        );
    final inside = route.isEmpty ? (note ?? 'No route to show.') : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: PopPanel(
            key: const ValueKey('network-card-route'),
            radius: 52 * s,
            rimWidth: 4 * math.min(1.0, s + 0.2),
            child: CustomPaint(
              painter: _PopCoveragePainter(route: route, miles: miles, s: s),
              child: inside == null
                  ? const SizedBox.expand()
                  : Center(
                      child: Padding(
                        padding: EdgeInsets.all(36 * s),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                popDot(22 * s, PopPalette.violet),
                                SizedBox(width: 8 * s),
                                popDot(16 * s, PopPalette.hot),
                                SizedBox(width: 8 * s),
                                popDot(11 * s, PopPalette.ink),
                              ],
                            ),
                            SizedBox(height: 18 * s),
                            Text(inside,
                                textAlign: TextAlign.center,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: PopPalette.sans(24 * s,
                                        color: PopPalette.soft, bold: true)
                                    .copyWith(height: 1.25)),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
        if (!route.isEmpty) ...[
          SizedBox(height: 12 * s),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                key(RouteStepState.covered, 'Covered'),
                SizedBox(width: 10 * s),
                key(RouteStepState.uncovered, 'Not covered'),
                if (unknown) ...[
                  SizedBox(width: 10 * s),
                  key(RouteStepState.noGps, 'Unknown'),
                ],
              ],
            ),
          ),
          if (note != null) ...[
            SizedBox(height: 10 * s),
            _NoteLine(note: note!, scale: s),
          ],
        ],
      ],
    );
  }
}

/// The note after a pink "i" dot (Pop's note line).
class _NoteLine extends StatelessWidget {
  const _NoteLine({required this.note, this.scale = 1});

  final String note;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(top: 1 * s),
          width: 22 * s,
          height: 22 * s,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
              color: PopPalette.hot, shape: BoxShape.circle),
          child: Text('i',
              style:
                  PopPalette.sans(15 * s, color: PopPalette.white, bold: true)),
        ),
        SizedBox(width: 10 * s),
        Expanded(
          child: Text(note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PopPalette.sans(19 * s, color: PopPalette.soft)
                  .copyWith(height: 1.25)),
        ),
      ],
    );
  }
}

class _KeyLine extends CustomPainter {
  _KeyLine(this.color, {required this.dashed, required this.cased});
  final Color color;
  final bool dashed, cased;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final w = size.height * 0.6;
    if (cased) {
      canvas.drawLine(
          Offset(w / 2 + 1, y),
          Offset(size.width - w / 2 - 1, y),
          Paint()
            ..color = PopPalette.ink
            ..strokeWidth = w + 4
            ..strokeCap = StrokeCap.round);
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    if (!dashed) {
      canvas.drawLine(
          Offset(w / 2 + 1, y), Offset(size.width - w / 2 - 1, y), paint);
      return;
    }
    final step = size.width / 5;
    for (var i = 0; i < 5; i += 2) {
      canvas.drawLine(Offset(i * step + w / 2, y),
          Offset((i + 1) * step - w / 2 + 2, y), paint);
    }
  }

  @override
  bool shouldRepaint(_KeyLine old) =>
      old.color != color || old.dashed != dashed || old.cased != cased;
}

/// Faint polka dots, then the route: not-covered stretches as a soft
/// lilac track, unknown ones dashed grey, covered ones violet with an ink
/// casing on top. A pill scale bar in the emptiest corner. No start or
/// end mark, no node positions.
class _PopCoveragePainter extends CustomPainter {
  _PopCoveragePainter(
      {required this.route, required this.miles, required this.s});

  final NetworkCardRoute route;
  final bool miles;
  final double s;

  static RouteFrame _frame(NetworkCardRoute route) {
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final p in route.extent) {
      minX = math.min(minX, p.x);
      maxX = math.max(maxX, p.x);
      minY = math.min(minY, p.y);
      maxY = math.max(maxY, p.y);
    }
    if (!minX.isFinite) return const RouteFrame(-100, -100, 100, 100);
    final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
    final w = math.max(maxX - minX, 100.0), h = math.max(maxY - minY, 100.0);
    return RouteFrame(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(48 * s)));

    final polka = Paint()..color = PopPalette.bg;
    final step = 44.0 * s;
    var row = 0;
    for (var y = step / 2; y < size.height; y += step, row++) {
      for (var x = (row.isOdd ? step : step / 2); x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 3.5 * s, polka);
      }
    }
    if (route.isEmpty) {
      canvas.restore();
      return;
    }

    final view = RouteView(_frame(route), size);
    List<Offset> pts(CardRoutePiece p) =>
        [for (final q in p.points) view.at(q.x, q.y)];
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    Path path(List<Offset> o) {
      final p = Path()..moveTo(o.first.dx, o.first.dy);
      for (final q in o.skip(1)) {
        p.lineTo(q.dx, q.dy);
      }
      return p;
    }

    final track = 9.0 * s, hot = 10.0 * s;
    // Unknown, then not covered, then covered (cased) on top.
    for (final piece in route.pieces) {
      if (!piece.state.unknown) continue;
      _dashed(canvas, pts(piece),
          stroke(_routeColor(piece.state), track * 0.85), 16 * s, 13 * s);
    }
    for (final piece in route.pieces) {
      if (piece.state != RouteStepState.uncovered) continue;
      canvas.drawPath(
          path(pts(piece)), stroke(_routeColor(piece.state), track));
    }
    final covered = [
      for (final piece in route.pieces)
        if (piece.state == RouteStepState.covered) path(pts(piece)),
    ];
    for (final p in covered) {
      canvas.drawPath(p, stroke(PopPalette.ink, hot + 6 * s));
    }
    for (final p in covered) {
      canvas.drawPath(p, stroke(PopPalette.violet, hot));
    }

    _scaleBar(canvas, size, view);
    canvas.restore();
  }

  /// A fat ink pill, label above, in the corner the route leaves emptiest.
  void _scaleBar(Canvas canvas, Size size, RouteView view) {
    final (m, label) =
        niceScaleBar(size.width * 0.3 / view.scale, miles: miles);
    final w = m * view.scale;
    final drawn = [
      for (final p in route.extent) view.at(p.x, p.y),
    ];
    final inset = 34 * s;
    final corners = [
      for (final bottom in [true, false])
        for (final right in [true, false])
          (
            right ? size.width - inset - w : inset,
            bottom ? size.height - 30 * s : 58.0 * s,
          ),
    ];
    int crowd((double, double) c) {
      final box =
          Rect.fromLTRB(c.$1 - 14, c.$2 - 42 * s, c.$1 + w + 14, c.$2 + 16 * s);
      return drawn.where(box.contains).length;
    }

    var best = corners.first;
    for (final c in corners.skip(1)) {
      if (crowd(c) < crowd(best)) best = c;
    }
    final x0 = best.$1, y = best.$2, x1 = x0 + w;
    canvas.drawLine(
        Offset(x0, y),
        Offset(x1, y),
        Paint()
          ..color = PopPalette.ink
          ..strokeWidth = 8 * s
          ..strokeCap = StrokeCap.round);
    final tp = TextPainter(
      text: TextSpan(
          text: label.replaceAll(' ', ' '), style: PopPalette.number(20 * s)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas,
        Offset((x0 + x1) / 2 - tp.width / 2, y - 22 * s - tp.height / 2));
  }

  /// [pts] as dashes with gaps, carried across corners.
  static void _dashed(
      Canvas canvas, List<Offset> pts, Paint paint, double dash, double gap) {
    var phase = 0.0;
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final len = (b - a).distance;
      if (len <= 0) continue;
      final dir = (b - a) / len;
      var d = 0.0;
      while (d < len) {
        final inDash = phase < dash;
        final left = (inDash ? dash : dash + gap) - phase;
        final run = math.min(left, len - d);
        if (inDash) canvas.drawLine(a + dir * d, a + dir * (d + run), paint);
        d += run;
        phase = (phase + run) % (dash + gap);
      }
    }
  }

  @override
  bool shouldRepaint(_PopCoveragePainter old) =>
      old.route != route || old.miles != miles || old.s != s;
}
