// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/network/network_card.dart';
import '../../../services/network/network_coverage.dart';
import '../../../services/network/network_summary.dart';
import '../../../services/units.dart';
import '../field_report/report_link_text.dart' show FitLine;
import '../field_report/report_painters.dart' show RouteFrame, RouteView;
import '../field_report/report_parts.dart';
import '../field_report/report_style.dart';
import 'network_summary_card.dart' show routeLengthText;

/// The shareable card of a Network Mode drive, or of a network map's
/// drives together (`docs/design/network-mode.md` D6), in the Field
/// Report's night look and formats. It shows nodes per mile or km, the
/// covered share of the route, how many nodes were heard, the hop mix,
/// the time, the hardware and the coverage route: no node positions, no
/// coordinates, no map tiles, and the route is turned
/// ([NetworkCardRoute]). The strongest node's name is on the card only
/// with [showNodeNames].
class NetworkShareCard extends StatelessWidget {
  const NetworkShareCard({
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

  List<(String, String)> get _stats {
    final counts = data.nodeCounts;
    return [
      ('${_s.uniqueNodes}', _s.uniqueNodes == 1 ? 'NODE HEARD' : 'NODES HEARD'),
      if (counts != null) ('${counts.direct}', 'HEARD DIRECTLY'),
      (routeLengthText(_s), 'ROUTE'),
      (reportDuration(_s.duration), 'TIME'),
      if (data.drives > 1) ('${data.drives}', 'DRIVES'),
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

  String? get _routeNote {
    if (!route.endsHidden) return null;
    if (route.isEmpty) {
      return 'The route is too short to show with its start and end hidden.';
    }
    return 'The start and end of the route are not shown.';
  }

  @override
  Widget build(BuildContext context) {
    final wide = format == ReportFormat.wide;
    final header = ReportHeader(
      kicker: data.drives > 1 ? 'MESH NETWORK DRIVES' : 'MESH NETWORK DRIVE',
      title: title,
      subtitle: _subtitle,
      scale: wide ? 0.72 : 1,
    );
    final map = _RouteBlock(
        route: route, miles: _miles, note: _routeNote, scale: wide ? 0.8 : 1);
    return MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.noScaling),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: switch (format) {
          ReportFormat.feed => _feed(header, map),
          ReportFormat.story => _story(header, map),
          ReportFormat.wide => _wide(header, map),
        },
      ),
    );
  }

  Widget _rateTile(double scale) => _KpiTile(
      key: const ValueKey('network-card-rate'),
      value: _rate.$1,
      caption: _rate.$2,
      glow: true,
      scale: scale);

  Widget _coveredTile(double scale) => _KpiTile(
      key: const ValueKey('network-card-covered'),
      value: _covered.$1,
      caption: _covered.$2,
      sub: _covered.$3,
      scale: scale);

  Widget _feed(Widget header, Widget map) => ReportFrame(
        size: format.size,
        padding: const EdgeInsets.fromLTRB(50, 46, 50, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 26),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: map),
                  const SizedBox(width: 24),
                  SizedBox(
                    width: 340,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(child: ScaleDownBox(child: _rateTile(1))),
                        const SizedBox(height: 20),
                        Flexible(
                            child: ScaleDownBox(
                                alignment: Alignment.bottomCenter,
                                child: _coveredTile(1))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _StatsPanel(stats: _stats),
            const SizedBox(height: 20),
            SizedBox(height: 190, child: _HopMixPanel(mix: _s.hopMix)),
            if (_facts.isNotEmpty) ...[
              const SizedBox(height: 20),
              _FactsPanel(rows: _facts),
            ],
            const SizedBox(height: 22),
            const ReportFooter(),
          ],
        ),
      );

  Widget _story(Widget header, Widget map) => ReportFrame(
        size: format.size,
        padding: const EdgeInsets.fromLTRB(50, 70, 50, 60),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 36),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _rateTile(1.1)),
                  const SizedBox(width: 26),
                  Expanded(child: _coveredTile(1.1)),
                ],
              ),
            ),
            const SizedBox(height: 26),
            Expanded(child: map),
            const SizedBox(height: 26),
            _StatsPanel(stats: _stats),
            const SizedBox(height: 26),
            SizedBox(height: 210, child: _HopMixPanel(mix: _s.hopMix)),
            if (_facts.isNotEmpty) ...[
              const SizedBox(height: 26),
              _FactsPanel(rows: _facts, scale: 1.1),
            ],
            const SizedBox(height: 30),
            const ReportFooter(),
          ],
        ),
      );

  Widget _wide(Widget header, Widget map) {
    final hops = networkCardHopText(_s.hopMix);
    final line1 = [
      for (final (value, label) in _stats) '$value ${_lower(label)}',
    ].join('   ');
    final line2 = [
      if (hops != null) hops,
      for (final (label, value) in _facts) '$label $value',
    ].join('   ');
    return ReportFrame(
      size: format.size,
      padding: const EdgeInsets.fromLTRB(40, 30, 40, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 22),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: map),
                const SizedBox(width: 22),
                SizedBox(
                  width: 470,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: ScaleDownBox(child: _rateTile(0.85))),
                      const SizedBox(height: 16),
                      Flexible(
                          child: ScaleDownBox(
                              alignment: Alignment.bottomCenter,
                              child: _coveredTile(0.85))),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FitLine(line1, style: ReportStyle.sans(17, color: ReportStyle.soft)),
          if (line2.isNotEmpty) ...[
            const SizedBox(height: 4),
            FitLine(line2,
                style: ReportStyle.sans(17, color: ReportStyle.soft)),
          ],
          const SizedBox(height: 12),
          const ReportFooter(scale: 0.62),
        ],
      ),
    );
  }

  static String _lower(String label) => label.toLowerCase();
}

/// The card's default title: range setting and date, never the map's or
/// the drive's name (it may be a street or a town).
String networkCardTitle(NetworkCardData d) => defaultReportTitle(
    d.presets.length == 1 ? d.presets.single : '', d.startedAt);

const _hopColors = [
  ReportStyle.cyan,
  ReportStyle.violet,
  ReportStyle.magenta,
  ReportStyle.orange,
];

String _hopLabel(int h) => switch (h) {
      0 => 'Direct',
      1 => '1 hop',
      3 => '3+ hops',
      _ => '$h hops',
    };

/// "Direct 62% · 1 hop 30% · 3+ hops 8%"; null when nothing was heard.
String? networkCardHopText(HopMix m) {
  if (m.total == 0) return null;
  return [
    for (var h = 0; h <= 3; h++)
      if (m.countFor(h) > 0) '${_hopLabel(h)} ${m.percentFor(h).round()}%',
  ].join(' · ');
}

/// A big number with a caption (and a small line under it).
class _KpiTile extends StatelessWidget {
  const _KpiTile({
    super.key,
    required this.value,
    required this.caption,
    this.sub,
    this.glow = false,
    this.scale = 1,
  });

  final String value, caption;
  final String? sub;
  final bool glow;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final color = glow ? ReportStyle.cyan : ReportStyle.text;
    return ReportPanel(
      glow: glow,
      padding: EdgeInsets.fromLTRB(28 * s, 18 * s, 28 * s, 20 * s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: ReportStyle.figure(92 * s, color: color, bold: true)
                    .copyWith(shadows: [
                  if (glow)
                    Shadow(
                        color: ReportStyle.cyan.withValues(alpha: 0.6),
                        blurRadius: 24),
                ])),
          ),
          SizedBox(height: 6 * s),
          Text(caption,
              maxLines: 2,
              style: ReportStyle.sans(26 * s, color: ReportStyle.soft)),
          if (sub != null) ...[
            SizedBox(height: 4 * s),
            Text(sub!,
                maxLines: 2,
                style: ReportStyle.sans(19 * s, color: ReportStyle.soft)),
          ],
        ],
      ),
    );
  }
}

/// A row of figures over small labels (the Field Report's stat row).
class _StatsPanel extends StatelessWidget {
  const _StatsPanel({required this.stats});

  final List<(String, String)> stats;

  @override
  Widget build(BuildContext context) {
    return ReportPanel(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Row(
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0)
              Container(width: 1.5, height: 60, color: ReportStyle.border),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(stats[i].$1,
                          style: ReportStyle.figure(38, bold: true)),
                    ),
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(stats[i].$2,
                          style: ReportStyle.mono(15,
                              color: ReportStyle.soft, spacing: 3.5)),
                    ),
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

/// Packets by hop count: one bar split by share, and its key.
class _HopMixPanel extends StatelessWidget {
  const _HopMixPanel({required this.mix});

  final HopMix mix;

  @override
  Widget build(BuildContext context) {
    final hops = [
      for (var h = 0; h <= 3; h++)
        if (mix.countFor(h) > 0) h
    ];
    return ReportPanel(
      key: const ValueKey('network-card-hops'),
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('PACKETS BY HOPS',
              style: ReportStyle.mono(17,
                  color: ReportStyle.orange, bold: true, spacing: 3)),
          const SizedBox(height: 14),
          if (hops.isEmpty)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Nothing heard on this drive.',
                    style: ReportStyle.sans(22, color: ReportStyle.soft)),
              ),
            )
          else ...[
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 18),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < hops.length; i++) ...[
                        if (i > 0) const SizedBox(width: 3),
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
            ),
            const SizedBox(height: 14),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < hops.length; i++) ...[
                    if (i > 0) const SizedBox(width: 30),
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: _hopColors[hops[i]],
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                        '${_hopLabel(hops[i])} '
                        '${mix.percentFor(hops[i]).round()}%',
                        style: ReportStyle.figure(22, bold: true)),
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

/// Label and value lines (strongest, hardware, range setting).
class _FactsPanel extends StatelessWidget {
  const _FactsPanel({required this.rows, this.scale = 1});

  final List<(String, String)> rows;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return ReportPanel(
      key: const ValueKey('network-card-facts'),
      padding: EdgeInsets.fromLTRB(22 * s, 14 * s, 22 * s, 14 * s),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) SizedBox(height: 8 * s),
            Row(
              children: [
                SizedBox(
                  width: 200 * s,
                  child: Text(rows[i].$1.toUpperCase(),
                      maxLines: 1,
                      style: ReportStyle.mono(17 * s,
                          color: ReportStyle.orange,
                          bold: true,
                          spacing: 3 * s)),
                ),
                Expanded(
                  child: FitLine(rows[i].$2,
                      style: ReportStyle.figure(22 * s, bold: true)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The route box with its key (and the hidden-ends note) under it.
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
    final states = {for (final p in route.pieces) p.state};
    final unknown = states.any((st) => st.unknown);
    Widget key(Color color, String label, {bool dashed = false}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 34 * s,
              height: 8 * s,
              child: CustomPaint(painter: _KeyLine(color, dashed: dashed)),
            ),
            SizedBox(width: 8 * s),
            Text(label,
                style: ReportStyle.sans(17 * s, color: ReportStyle.soft)),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Container(
            key: const ValueKey('network-card-route'),
            decoration: BoxDecoration(
              color: ReportStyle.panel,
              borderRadius: BorderRadius.circular(ReportStyle.radius),
              border: Border.all(color: ReportStyle.border, width: 2),
            ),
            child: CustomPaint(
              painter: _CoverageRoutePainter(route: route, miles: miles),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        if (!route.isEmpty) ...[
          SizedBox(height: 10 * s),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                key(_routeColor(RouteStepState.covered), 'Covered'),
                SizedBox(width: 22 * s),
                key(_routeColor(RouteStepState.uncovered), 'Not covered'),
                if (unknown) ...[
                  SizedBox(width: 22 * s),
                  key(_routeColor(RouteStepState.noGps), 'Unknown',
                      dashed: true),
                ],
              ],
            ),
          ),
        ],
        if (note != null) ...[
          SizedBox(height: 6 * s),
          Text(note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ReportStyle.sans(17 * s, color: ReportStyle.soft)),
        ],
      ],
    );
  }
}

Color _routeColor(RouteStepState state) => switch (state) {
      RouteStepState.covered => ReportStyle.cyan,
      RouteStepState.uncovered => ReportStyle.track,
      RouteStepState.radioOffline ||
      RouteStepState.noGps =>
        const Color(0xFF8A93A8),
    };

class _KeyLine extends CustomPainter {
  _KeyLine(this.color, {required this.dashed});
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height * 0.7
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

/// The coverage route on the plain grid: heard stretches bright over the
/// rest, unknown ones dashed. No start or end mark, no node positions.
class _CoverageRoutePainter extends CustomPainter {
  _CoverageRoutePainter({required this.route, required this.miles});

  final NetworkCardRoute route;
  final bool miles;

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
    canvas.clipRRect(RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(ReportStyle.radius)));
    final gridPaint = Paint()
      ..color = ReportStyle.grid
      ..strokeWidth = 1.5;
    final step = size.width / 12;
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (route.isEmpty) {
      canvas.restore();
      return;
    }

    final view = RouteView(_frame(route), size);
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
        ..strokeWidth = state == RouteStepState.covered ? 8 : 5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      for (final piece in route.pieces) {
        if (piece.state != state) continue;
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

    final (m, label) =
        niceScaleBar(size.width * 0.3 / view.scale, miles: miles);
    final w = m * view.scale;
    final y = size.height - 30;
    final x1 = size.width - 30, x0 = x1 - w;
    canvas.drawLine(
        Offset(x0, y),
        Offset(x1, y),
        Paint()
          ..color = ReportStyle.soft
          ..strokeWidth = 3);
    final tp = TextPainter(
      text: TextSpan(
          text: label, style: ReportStyle.figure(20, color: ReportStyle.soft)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
        canvas, Offset((x0 + x1) / 2 - tp.width / 2, y - 22 - tp.height / 2));
    canvas.restore();
  }

  /// [pts] as 14 px dashes with 12 px gaps, carried across corners.
  static void _dashed(Canvas canvas, List<Offset> pts, Paint paint) {
    const dash = 14.0, gap = 12.0;
    var phase = 0.0; // distance into the current dash + gap cycle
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
  bool shouldRepaint(_CoverageRoutePainter old) =>
      old.route != route || old.miles != miles;
}
