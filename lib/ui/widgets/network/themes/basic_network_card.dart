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
import '../../field_report/report_link_text.dart' show FitLine;
import '../../field_report/report_painters.dart' show RouteFrame, RouteView;
import '../../field_report/report_parts.dart' show ScaleDownBox;
import '../../field_report/report_style.dart';
import '../../field_report/themes/basic_card.dart'
    show BasicStyle, BasicFooter, BasicStat;
import '../network_share_card.dart' show networkCardTitle;
import '../network_summary_card.dart' show routeLengthText;

/// The drive report of a Network Mode drive (or of a network map's drives)
/// in the Field Report's Basic look: light paper, dark ink, one big number
/// (nodes per mile or km), the covered share beside it, the coverage route
/// drawn small and plain, a few stats, the hop mix as one bar and the facts
/// as quiet lines. Same content and privacy rules as [NetworkShareCard]:
/// no node positions, no coordinates, no map tiles, no start or end mark,
/// node names only through the two `...Line(showName:)` methods.
class BasicNetworkCard extends StatelessWidget {
  const BasicNetworkCard({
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

  String get _kicker =>
      data.drives > 1 ? 'MESH NETWORK DRIVES' : 'MESH NETWORK DRIVE';

  String get _subtitle {
    final dated = networkCardTitle(data);
    return title.trim() == dated ? data.protocolLabel : dated;
  }

  /// The big number and its caption: nodes per mile or km, or the node
  /// count when the route is too short for a rate.
  (String, String) get _rate {
    final r = _s.nodesPerUnit;
    if (r == null) {
      return (
        '${_s.uniqueNodes}',
        _s.uniqueNodes == 1 ? 'Node heard' : 'Nodes heard'
      );
    }
    return (
      r < 10 ? r.toStringAsFixed(1) : '${r.round()}',
      'Nodes per ${_miles ? 'mile' : 'km'}'
    );
  }

  /// The covered share, its caption and the unknown share under it.
  (String, String, String?) get _covered {
    final c = _s.coverage;
    final pct = c.coveredPercent;
    if (pct == null) return ('-', 'No route recorded', null);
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

  List<(String, String)> get _stats {
    final counts = data.nodeCounts;
    return [
      ('${_s.uniqueNodes}', _s.uniqueNodes == 1 ? 'Node heard' : 'Nodes heard'),
      if (counts != null) ('${counts.direct}', 'Heard directly'),
      (routeLengthText(_s), 'Route'),
      (reportDuration(_s.duration), 'Time'),
      if (data.drives > 1) ('${data.drives}', 'Drives'),
    ];
  }

  List<(String, String)> get _facts => [
        if (data.strongestLine(showName: showNodeNames) case final line?)
          ('Strongest', line),
        if (data.bestConnectedLine(showName: showNodeNames) case final line?)
          ('Best connected', line),
        if (data.hardware.isNotEmpty) ('Hardware', data.hardware.join(', ')),
        if (data.presets.isNotEmpty) ('Range', data.presets.join(', ')),
      ];

  /// The hidden-ends note under a drawn route (an empty one says it in
  /// the box instead).
  String? get _routeNote => route.endsHidden && !route.isEmpty
      ? 'The start and end of the route are not shown.'
      : null;

  @override
  Widget build(BuildContext context) => MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.noScaling),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox.fromSize(
            size: format.size,
            child: ColoredBox(
              color: BasicStyle.paper,
              child: switch (format) {
                ReportFormat.feed => _feed(),
                ReportFormat.story => _story(),
                ReportFormat.wide => _wide(),
              },
            ),
          ),
        ),
      );

  Widget _header(double s, {int titleLines = 2}) => _BasicNetworkHeader(
      kicker: _kicker,
      title: title,
      subtitle: _subtitle,
      scale: s,
      titleLines: titleLines);

  Widget _headline(double size, double s) => _Headline(
        key: const ValueKey('network-card-rate'),
        rate: _rate,
        covered: _covered,
        size: size,
        scale: s,
      );

  Widget _routeBlock(double s) =>
      _RouteBlock(route: route, miles: _miles, note: _routeNote, scale: s);

  /// Taller than wide: the story puts the stats beside it, not under it.
  bool get _tallRoute {
    if (route.isEmpty) return false;
    final f = _BasicCoverageRoutePainter._frame(route);
    return f.height > f.width * 1.1;
  }

  Widget _feed() => Padding(
        padding: const EdgeInsets.fromLTRB(84, 72, 84, 52),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(1),
            const SizedBox(height: 36),
            _headline(128, 1),
            const SizedBox(height: 32),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 11, child: _routeBlock(1)),
                  const SizedBox(width: 48),
                  Expanded(
                      flex: 7,
                      child: _StatList(
                          stats: _stats,
                          scale: _stats.length > 4 ? 0.78 : 0.9)),
                ],
              ),
            ),
            const SizedBox(height: 32),
            _HopSplit(mix: _s.hopMix, scale: 1),
            ..._factLines(_facts, 1, top: 26),
            const SizedBox(height: 30),
            const BasicFooter(scale: 1),
          ],
        ),
      );

  Widget _story() => Padding(
        padding: const EdgeInsets.fromLTRB(84, 120, 84, 84),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(1.1),
            const SizedBox(height: 64),
            _headline(176, 1.1),
            const SizedBox(height: 48),
            // A tall route gets the stats beside it so it can use the
            // height; a wide one spans the card over a grid.
            if (_tallRoute)
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: _routeBlock(1.1)),
                    const SizedBox(width: 48),
                    Expanded(
                        flex: 2,
                        child: _StatList(
                            stats: _stats,
                            scale: _stats.length > 4 ? 0.95 : 1.05)),
                  ],
                ),
              )
            else ...[
              Expanded(child: _routeBlock(1.1)),
              const SizedBox(height: 44),
              _StatGrid(
                  stats: _stats,
                  scale: 1.1,
                  columns: _stats.length > 4 ? 3 : 2),
            ],
            const SizedBox(height: 52),
            _HopSplit(mix: _s.hopMix, scale: 1.1),
            ..._factLines(_facts, 1.1, top: 34),
            const SizedBox(height: 56),
            const BasicFooter(scale: 1.1),
          ],
        ),
      );

  Widget _wide() {
    final stats = _stats;
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 44, 64, 36),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 440, child: _routeBlock(0.8)),
          const SizedBox(width: 52),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(0.72, titleLines: 1),
                const Spacer(),
                _headline(92, 0.72),
                const Spacer(),
                _StatGrid(stats: stats, scale: 0.66, columns: stats.length),
                const SizedBox(height: 24),
                _HopSplit(mix: _s.hopMix, scale: 0.72),
                ..._factLines(_facts, 0.72,
                    top: 16, labelWidth: 260, maxLines: 2),
                const Spacer(),
                const BasicFooter(scale: 0.72),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Label and value lines (strongest, best connected, hardware, range
/// setting): label in the tracked caps, value in ink, as the Field
/// Report's Basic link lines.
List<Widget> _factLines(List<(String, String)> rows, double s,
    {required double top, double labelWidth = 230, int maxLines = 3}) {
  if (rows.isEmpty) return const [];
  return [
    SizedBox(height: top * s),
    Column(
      key: const ValueKey('network-card-facts'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) SizedBox(height: 10 * s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              SizedBox(
                width: labelWidth * s,
                child: Text(rows[i].$1.toUpperCase(),
                    maxLines: 1, style: BasicStyle.label(17 * s)),
              ),
              // Long values (several hardware names) wrap to a second
              // line rather than shrink to nothing.
              Expanded(
                  child: Text(rows[i].$2,
                      maxLines: maxLines,
                      overflow: TextOverflow.ellipsis,
                      style: BasicStyle.sans(23 * s, bold: true))),
            ],
          ),
        ],
      ],
    ),
  ];
}

/// Kicker, bold title and a soft subtitle (BasicHeader with the network
/// kicker in place of the Field Report heading).
class _BasicNetworkHeader extends StatelessWidget {
  const _BasicNetworkHeader({
    required this.kicker,
    required this.title,
    required this.subtitle,
    required this.scale,
    this.titleLines = 2,
  });

  final String kicker, title, subtitle;
  final double scale;
  final int titleLines;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(kicker, maxLines: 1, style: BasicStyle.label(20 * s)),
        SizedBox(height: 18 * s),
        Text(title,
            maxLines: titleLines,
            overflow: TextOverflow.ellipsis,
            style: BasicStyle.sans(50 * s, bold: true, spacing: -0.5)),
        if (subtitle.isNotEmpty) ...[
          SizedBox(height: 8 * s),
          Text(subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BasicStyle.sans(28 * s, color: BasicStyle.soft)),
        ],
      ],
    );
  }
}

/// A big bold figure in a box of fixed height, scaled down to fit; a
/// trailing "%" is drawn smaller. B612 (never mono: B612Mono spaces the
/// decimal point wide).
class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.size});

  final String value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pct = value.endsWith('%');
    final number = pct ? value.substring(0, value.length - 1) : value;
    return SizedBox(
      height: size,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: Text.rich(
          TextSpan(children: [
            TextSpan(
                text: number,
                style: BasicStyle.sans(size, bold: true, spacing: -size * 0.03)
                    .copyWith(height: 1.0)),
            if (pct)
              TextSpan(
                  text: '%',
                  style: BasicStyle.sans(size * 0.5, bold: true)
                      .copyWith(height: 1.0)),
          ]),
          maxLines: 1,
        ),
      ),
    );
  }
}

/// The big number (nodes per mile or km) with its ruled caption, and the
/// covered share of the route beside it, smaller, with the unknown share
/// under it.
class _Headline extends StatelessWidget {
  const _Headline({
    super.key,
    required this.rate,
    required this.covered,
    required this.size,
    this.scale = 1,
  });

  final (String, String) rate;
  final (String, String, String?) covered;
  final double size;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final small = size * 0.56;
    Widget caption(String text, {bool rule = false}) => Row(
          children: [
            if (rule) ...[
              Container(width: 36 * s, height: 4, color: BasicStyle.ink),
              SizedBox(width: 16 * s),
            ],
            Expanded(child: FitLine(text, style: BasicStyle.sans(30 * s))),
          ],
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          flex: 11,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _Figure(value: rate.$1, size: size),
              SizedBox(height: 14 * s),
              caption(rate.$2, rule: true),
            ],
          ),
        ),
        SizedBox(width: 40 * s),
        Expanded(
          flex: 8,
          child: Container(
            key: const ValueKey('network-card-covered'),
            padding: EdgeInsets.only(left: 28 * s),
            decoration: const BoxDecoration(
              border:
                  Border(left: BorderSide(color: BasicStyle.rule, width: 1.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _Figure(value: covered.$1, size: small),
                SizedBox(height: 14 * s),
                caption(covered.$2),
                if (covered.$3 != null) ...[
                  SizedBox(height: 4 * s),
                  Text(covered.$3!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BasicStyle.sans(21 * s, color: BasicStyle.soft)),
                ] else
                  // Keeps both captions on one line when there is no
                  // unknown share.
                  SizedBox(height: 4 * s + 21 * s * 1.2),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The stats stacked with hairlines between (feed, beside the route).
class _StatList extends StatelessWidget {
  const _StatList({required this.stats, required this.scale});

  final List<(String, String)> stats;
  final double scale;

  @override
  Widget build(BuildContext context) => Column(
        key: const ValueKey('network-card-stats'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0) Container(height: 1.5, color: BasicStyle.rule),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ScaleDownBox(
                  alignment: Alignment.centerLeft,
                  child: BasicStat(
                      value: stats[i].$1, label: stats[i].$2, scale: scale),
                ),
              ),
            ),
          ],
        ],
      );
}

/// The stats in a grid under a hairline per row.
class _StatGrid extends StatelessWidget {
  const _StatGrid(
      {required this.stats, required this.scale, required this.columns});

  final List<(String, String)> stats;
  final double scale;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final rows = <List<(String, String)>>[
      for (var i = 0; i < stats.length; i += columns)
        stats.sublist(i, math.min(i + columns, stats.length)),
    ];
    return Column(
      key: const ValueKey('network-card-stats'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          Container(height: 1.5, color: BasicStyle.rule),
          SizedBox(height: 22 * scale),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) SizedBox(width: 36 * scale),
                Expanded(
                  child: c < rows[r].length
                      ? BasicStat(
                          value: rows[r][c].$1,
                          label: rows[r][c].$2,
                          scale: scale)
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
          SizedBox(height: (r == rows.length - 1 ? 0 : 26) * scale),
        ],
      ],
    );
  }
}

/// Ink to light grey: direct darkest, 3+ hops lightest. Prints in grey.
const _hopColors = [
  BasicStyle.ink,
  Color(0xFF5B6068),
  Color(0xFF9A9EA6),
  Color(0xFFC9CBCF),
];

String _hopLabel(int h) => switch (h) {
      0 => 'Direct',
      1 => '1 hop',
      3 => '3+ hops',
      _ => '$h hops',
    };

/// Packets by hop count: one stacked bar and its key (the Basic Field
/// Report's margin split).
class _HopSplit extends StatelessWidget {
  const _HopSplit({required this.mix, required this.scale});

  final HopMix mix;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final hops = [
      for (var h = 0; h <= 3; h++)
        if (mix.countFor(h) > 0) h
    ];
    return Column(
      key: const ValueKey('network-card-hops'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('PACKETS BY HOPS', style: BasicStyle.label(17 * s)),
            SizedBox(width: 18 * s),
            Expanded(
              child: Text(
                  hops.isEmpty
                      ? 'nothing heard on this drive'
                      : 'how far each packet came',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BasicStyle.sans(19 * s, color: BasicStyle.faint)),
            ),
          ],
        ),
        SizedBox(height: 14 * s),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 22 * s,
            child: hops.isEmpty
                ? const ColoredBox(color: BasicStyle.rule)
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < hops.length; i++) ...[
                        if (i > 0) SizedBox(width: 3 * s),
                        Expanded(
                          flex: math.max(
                              1, (mix.percentFor(hops[i]) * 10).round()),
                          child: ColoredBox(color: _hopColors[hops[i]]),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        if (hops.isNotEmpty) ...[
          SizedBox(height: 14 * s),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < hops.length; i++) ...[
                  if (i > 0) SizedBox(width: 30 * s),
                  Container(
                    width: 14 * s,
                    height: 14 * s,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _hopColors[hops[i]],
                      border: Border.all(color: BasicStyle.faint, width: 1),
                    ),
                  ),
                  SizedBox(width: 9 * s),
                  Text(_hopLabel(hops[i]),
                      style: BasicStyle.sans(21 * s, color: BasicStyle.soft)),
                  SizedBox(width: 8 * s),
                  Text('${mix.percentFor(hops[i]).round()}%',
                      style: BasicStyle.sans(21 * s, bold: true)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Covered stretches in the app's strong-signal green, the rest as the
/// Basic grey track, unknown ones dashed in a faint grey.
Color _routeColor(RouteStepState state) => switch (state) {
      RouteStepState.covered => BasicStyle.signal(30),
      RouteStepState.uncovered => BasicStyle.track,
      RouteStepState.radioOffline || RouteStepState.noGps => BasicStyle.faint,
    };

/// The route drawing with its key and the hidden-ends note under it.
class _RouteBlock extends StatelessWidget {
  const _RouteBlock({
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
    final unknown = route.pieces.any((p) => p.state.unknown);
    Widget key(Color color, String label, {bool dashed = false}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 34 * s,
              height: 8 * s,
              child: CustomPaint(painter: _KeyLine(color, dashed: dashed)),
            ),
            SizedBox(width: 10 * s),
            Text(label, style: BasicStyle.sans(19 * s, color: BasicStyle.soft)),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CustomPaint(
            key: const ValueKey('network-card-route'),
            size: Size.infinite,
            painter: _BasicCoverageRoutePainter(
                route: route, miles: miles, textScale: s),
          ),
        ),
        if (!route.isEmpty) ...[
          SizedBox(height: 18 * s),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                key(_routeColor(RouteStepState.covered), 'Covered'),
                SizedBox(width: 26 * s),
                key(_routeColor(RouteStepState.uncovered), 'Not covered'),
                if (unknown) ...[
                  SizedBox(width: 26 * s),
                  key(_routeColor(RouteStepState.noGps), 'Unknown',
                      dashed: true),
                ],
              ],
            ),
          ),
        ],
        if (note != null) ...[
          SizedBox(height: 8 * s),
          Text(note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: BasicStyle.sans(19 * s, color: BasicStyle.faint)),
        ],
      ],
    );
  }
}

class _KeyLine extends CustomPainter {
  _KeyLine(this.color, {required this.dashed});
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height * 0.6
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(2, y), Offset(size.width - 2, y), paint);
      return;
    }
    final step = size.width / 5;
    for (var i = 0; i < 5; i += 2) {
      canvas.drawLine(
          Offset(i * step + 2, y), Offset((i + 1) * step - 2, y), paint);
    }
  }

  @override
  bool shouldRepaint(_KeyLine old) =>
      old.color != color || old.dashed != dashed;
}

/// The coverage route on paper: no grid, no frame, no start or end mark,
/// no node positions; covered stretches drawn over the rest, unknown ones
/// dashed, and the Basic scale bar (a hairline with end ticks) under it.
class _BasicCoverageRoutePainter extends CustomPainter {
  _BasicCoverageRoutePainter(
      {required this.route, required this.miles, this.textScale = 1});

  final NetworkCardRoute route;
  final bool miles;
  final double textScale;

  /// Height of the strip under the route kept for the scale bar.
  static const _scaleStrip = 36.0;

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
    final t = textScale;
    if (route.isEmpty) {
      final text = route.endsHidden
          ? 'The route is too short to show with its start and end hidden.'
          : 'No route recorded';
      final tp = TextPainter(
        text: TextSpan(
            text: text, style: BasicStyle.sans(22 * t, color: BasicStyle.soft)),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: 3,
        ellipsis: '…',
      )..layout(maxWidth: math.max(1.0, size.width * 0.7));
      // A quiet zone-coloured box, so the empty space reads as meant.
      final h =
          math.min(size.height, math.max(tp.height + 80, size.height * 0.6));
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: size.center(Offset.zero),
                  width: size.width,
                  height: h),
              const Radius.circular(12)),
          Paint()..color = BasicStyle.zone);
      tp.paint(canvas,
          Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2));
      return;
    }

    final box = Size(size.width, math.max(1.0, size.height - _scaleStrip));
    final view = RouteView(_frame(route), box);
    // Heard stretches last, so they sit on top where drives overlap.
    const order = [
      RouteStepState.noGps,
      RouteStepState.radioOffline,
      RouteStepState.uncovered,
      RouteStepState.covered,
    ];
    for (final state in order) {
      final paint = Paint()
        ..color = _routeColor(state)
        ..strokeWidth = state == RouteStepState.covered ? 7 : 4
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      for (final piece in route.pieces) {
        if (piece.state != state || piece.points.length < 2) continue;
        final pts = [for (final p in piece.points) view.at(p.x, p.y)];
        if (state.unknown) {
          _dashed(canvas, pts, paint);
        } else {
          final path = Path()..moveTo(pts.first.dx, pts.first.dy);
          for (final q in pts.skip(1)) {
            path.lineTo(q.dx, q.dy);
          }
          canvas.drawPath(path, paint);
        }
      }
    }

    // Scale bar, bottom left: a hairline with end ticks.
    final (m, label) =
        niceScaleBar((size.width * 0.3) / view.scale, miles: miles);
    final w = m * view.scale;
    final y = size.height - 6;
    final x0 = math.min(RouteView.pad / 2, size.width * 0.06);
    final x1 = x0 + w;
    final bar = Paint()
      ..color = BasicStyle.soft
      ..strokeWidth = 2;
    canvas.drawLine(Offset(x0, y), Offset(x1, y), bar);
    canvas.drawLine(Offset(x0, y - 8), Offset(x0, y), bar);
    canvas.drawLine(Offset(x1, y - 8), Offset(x1, y), bar);
    final tp = TextPainter(
      text: TextSpan(
          text: label, style: BasicStyle.sans(18 * t, color: BasicStyle.soft)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(x1 + 12 * t, y - 4 - tp.height / 2));
  }

  /// [pts] as 14 px dashes with 12 px gaps, carried across corners.
  static void _dashed(Canvas canvas, List<Offset> pts, Paint paint) {
    const dash = 14.0, gap = 12.0;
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
  bool shouldRepaint(_BasicCoverageRoutePainter old) =>
      old.route != route || old.miles != miles || old.textScale != textScale;
}
