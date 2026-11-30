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
import '../../field_report/report_painters.dart' show RouteFrame, RouteView;
import '../../field_report/report_parts.dart' show ScaleDownBox;
import '../../field_report/report_style.dart';
import '../../field_report/themes/mission_card.dart';
import '../network_share_card.dart' show networkCardTitle;
import '../network_summary_card.dart' show routeLengthText;

/// The Mission style of the network drive card: the same content as
/// [NetworkShareCard] (rate, covered share, nodes heard, hop mix, the
/// strongest and best-connected lines, hardware, range setting and the
/// coverage route) on the Field Report's Mission page (cream paper, ink,
/// one red spot colour, typed labels, dotted leaders, ruled figures). No
/// agency names or marks. Same privacy as the night card: no node numbers,
/// names only through [NetworkCardData]'s `...Line(showName:)`, no start
/// or end mark, no coordinates, no tiles.
class MissionNetworkCard extends StatelessWidget {
  const MissionNetworkCard({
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
        _s.uniqueNodes == 1 ? 'Node heard.' : 'Nodes heard.'
      );
    }
    return (
      r < 10 ? r.toStringAsFixed(1) : '${r.round()}',
      'Nodes per ${_miles ? 'mile' : 'km'} of route.'
    );
  }

  /// The covered share, its caption and the unknown share.
  (String, String, String?) get _covered {
    final c = _s.coverage;
    final pct = c.coveredPercent;
    if (pct == null) return ('—', 'No route recorded.', null);
    final unknown = [
      if (c.radioOfflinePercent.round() >= 1)
        '${c.radioOfflinePercent.round()}% radio offline',
      if (c.noGpsPercent.round() >= 1) '${c.noGpsPercent.round()}% no GPS',
    ].join(' · ');
    return (
      '${pct.round()}%',
      'Of the route covered.',
      unknown.isEmpty ? null : 'Unknown: $unknown.'
    );
  }

  List<(String, String)> get _stats {
    final counts = data.nodeCounts;
    return [
      (_s.uniqueNodes == 1 ? 'NODE HEARD' : 'NODES HEARD', '${_s.uniqueNodes}'),
      if (counts != null) ('HEARD DIRECTLY', '${counts.direct}'),
      ('ROUTE LENGTH', routeLengthText(_s).toUpperCase()),
      ('ELAPSED TIME', reportDuration(_s.duration).toUpperCase()),
      if (data.drives > 1) ('DRIVES', '${data.drives}'),
    ];
  }

  List<(String, String)> get _facts => [
        if (data.strongestLine(showName: showNodeNames) case final line?)
          ('STRONGEST', line),
        if (data.bestConnectedLine(showName: showNodeNames) case final line?)
          ('BEST CONNECTED', line),
        if (data.hardware.isNotEmpty) ('HARDWARE', data.hardware.join(', ')),
        if (data.presets.isNotEmpty) ('RANGE SETTING', data.presets.join(', ')),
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
    return MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.noScaling),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox.fromSize(
          size: format.size,
          child: DecoratedBox(
            decoration: missionPaper,
            child: switch (format) {
              ReportFormat.feed => _feed(),
              ReportFormat.story => _story(),
              ReportFormat.wide => _wide(),
            },
          ),
        ),
      ),
    );
  }

  Widget _header(double s, {int titleLines = 1, bool compact = false}) =>
      MissionHeader(
        kicker: _kicker,
        date: data.startedAt,
        title: title,
        subtitle: _subtitle,
        scale: s,
        titleLines: titleLines,
        compact: compact,
      );

  Widget _summary(double s, {bool sideBySide = false}) => _Summary(
        rate: _rate,
        covered: _covered,
        scale: s,
        sideBySide: sideBySide,
      );

  Widget _fig1(double s) => _RouteFigure(
        route: route,
        miles: _miles,
        note: _routeNote,
        scale: s,
      );

  Widget _fig2(double s) => _HopFigure(mix: _s.hopMix, scale: s);

  Widget _table1(double s) => _Table(
        number: 'TABLE 1',
        title: 'DRIVE DATA',
        rows: _stats,
        scale: s,
        key: const ValueKey('network-card-stats'),
      );

  Widget _table2(double s) => _Table(
        number: 'TABLE 2',
        title: 'FINDINGS AND EQUIPMENT',
        rows: _facts,
        scale: s,
        key: const ValueKey('network-card-facts'),
      );

  Widget _feed() {
    const s = 1.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 48, 56, 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(s),
          const SizedBox(height: 22),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 11, child: _fig1(s)),
                const SizedBox(width: 34),
                Expanded(
                  flex: 8,
                  child: MissionSpread(children: [
                    _summary(s),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: SizedBox(height: 204, child: _fig2(s)),
                    ),
                    _table1(s),
                  ]),
                ),
              ],
            ),
          ),
          if (_facts.isNotEmpty) ...[
            const SizedBox(height: 22),
            _table2(s),
          ],
          const SizedBox(height: 18),
          const MissionFooter(scale: s),
        ],
      ),
    );
  }

  Widget _story() {
    const s = 1.12;
    return Padding(
      padding: const EdgeInsets.fromLTRB(64, 70, 64, 52),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(s, titleLines: 2),
          const SizedBox(height: 30),
          _summary(s, sideBySide: true),
          const SizedBox(height: 32),
          Expanded(child: _fig1(s)),
          const SizedBox(height: 32),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _table1(s)),
              const SizedBox(width: 40),
              Expanded(child: SizedBox(height: 250, child: _fig2(s))),
            ],
          ),
          if (_facts.isNotEmpty) ...[
            const SizedBox(height: 32),
            _table2(s),
          ],
          const SizedBox(height: 26),
          const MissionFooter(scale: s),
        ],
      ),
    );
  }

  Widget _wide() {
    const s = 0.78;
    // The right column reads at a larger size than the header.
    const r = 0.9;
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 30, 40, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(s, compact: true),
          const SizedBox(height: 16),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 440, child: _fig1(s)),
                const SizedBox(width: 30),
                Expanded(
                  child: ScaleDownBox(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _summary(r, sideBySide: true),
                        const SizedBox(height: 18),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _table1(r)),
                            const SizedBox(width: 26),
                            Expanded(
                                child:
                                    SizedBox(height: 214 * r, child: _fig2(r))),
                          ],
                        ),
                        if (_facts.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          _table2(r),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const MissionFooter(scale: s),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Summary and tables.

/// The double-ruled summary box: the rate (or node count) and the covered
/// share, stacked or side by side, and the unknown share as a note.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.rate,
    required this.covered,
    required this.scale,
    this.sideBySide = false,
  });

  final (String, String) rate;
  final (String, String, String?) covered;
  final double scale;
  final bool sideBySide;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    Widget figure(String value, String caption, double size, Key key) => Column(
          key: key,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: missionSans(size * s, bold: true, spacing: -1 * s)
                      .copyWith(height: 1.0)),
            ),
            SizedBox(height: 6 * s),
            Text(caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: missionSans(24 * s, italic: true)),
          ],
        );
    final first =
        figure(rate.$1, rate.$2, 84, const ValueKey('network-card-rate'));
    final second = figure(covered.$1, covered.$2, sideBySide ? 84 : 66,
        const ValueKey('network-card-covered'));
    final note = covered.$3;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: MissionInk.ink, width: 2.5),
      ),
      padding: EdgeInsets.all(5 * s),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: MissionInk.ink, width: 1),
        ),
        padding: EdgeInsets.fromLTRB(22 * s, 14 * s, 22 * s, 18 * s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(width: 14 * s, height: 14 * s, color: MissionInk.red),
                SizedBox(width: 10 * s),
                Text('SUMMARY',
                    style: missionMono(18 * s,
                        color: MissionInk.red, bold: true, spacing: 4 * s)),
              ],
            ),
            SizedBox(height: 10 * s),
            if (sideBySide)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: first),
                    SizedBox(width: 22 * s),
                    Container(width: 1, color: MissionInk.faint),
                    SizedBox(width: 22 * s),
                    Expanded(child: second),
                  ],
                ),
              )
            else ...[
              first,
              SizedBox(height: 12 * s),
              Container(height: 1, color: MissionInk.faint),
              SizedBox(height: 12 * s),
              second,
            ],
            if (note != null) ...[
              SizedBox(height: 12 * s),
              Container(height: 1, color: MissionInk.faint),
              SizedBox(height: 10 * s),
              Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: 'NOTE: ',
                      style: missionMono(17 * s,
                          color: MissionInk.red, bold: true)),
                  TextSpan(
                      text: note,
                      style: missionSans(17 * s, color: MissionInk.soft)),
                ]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A numbered table of LABEL ........ VALUE rows.
class _Table extends StatelessWidget {
  const _Table({
    super.key,
    required this.number,
    required this.title,
    required this.rows,
    required this.scale,
  });

  final String number, title;
  final List<(String, String)> rows;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        MissionSectionLabel(number, title, scale: s),
        for (final (k, v) in rows)
          Padding(
            padding: EdgeInsets.only(top: 9 * s),
            child: _FitLeader(label: k, value: v, scale: s),
          ),
      ],
    );
  }
}

/// LABEL ........ VALUE like [MissionLeader], but a value too long for the
/// row (four hardware names) is shrunk to fit rather than cut off; at least
/// a few leader dots always stay between them.
class _FitLeader extends StatelessWidget {
  const _FitLeader(
      {required this.label, required this.value, required this.scale});

  final String label, value;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final style = missionMono(19 * s);
    final valueStyle = missionSans(20 * s, bold: true);
    return LayoutBuilder(builder: (context, box) {
      double widthOf(String t, TextStyle st) {
        final tp = TextPainter(
          text: TextSpan(text: t, style: st),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        final w = tp.width + 1;
        tp.dispose();
        return w;
      }

      final gap = 12 * s, minDots = 40 * s;
      final room = math.max(0.0, box.maxWidth - gap - minDots);
      final labelFull = widthOf(label, style);
      final valueFull = widthOf(value, valueStyle);
      // The label keeps its width unless the value needs the room, and
      // then still at least 40% of it.
      final labelW =
          math.min(labelFull, math.max(room * 0.4, room - valueFull));
      final valueRoom = math.max(0.0, room - labelW);
      final Widget valueText;
      final double valueW;
      if (valueFull <= valueRoom) {
        valueW = valueFull;
        valueText =
            Text(value, maxLines: 1, softWrap: false, style: valueStyle);
      } else if (valueFull * 0.85 <= valueRoom) {
        valueW = valueRoom;
        valueText = FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(value, maxLines: 1, softWrap: false, style: valueStyle),
        );
      } else {
        // Too long for one line: two lines, right-aligned.
        valueW = valueRoom;
        valueText = Text(value,
            maxLines: 2,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: valueStyle);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          SizedBox(
            width: labelW,
            child: Text(label,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
          ),
          SizedBox(width: gap / 2),
          Expanded(
            child: Text('.' * 160,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: missionMono(19 * s, color: MissionInk.faint)),
          ),
          SizedBox(width: gap / 2),
          SizedBox(width: valueW, child: valueText),
        ],
      );
    });
  }
}

// ---------------------------------------------------------------------------
// FIG. 1: the coverage route.

Color _routeInk(RouteStepState state) => switch (state) {
      RouteStepState.covered => MissionInk.sigGreen,
      RouteStepState.uncovered => MissionInk.red,
      RouteStepState.radioOffline || RouteStepState.noGps => MissionInk.soft,
    };

/// The ruled route figure, its key and its caption.
class _RouteFigure extends StatelessWidget {
  const _RouteFigure({
    required this.route,
    required this.miles,
    required this.note,
    required this.scale,
  });

  final NetworkCardRoute route;
  final bool miles;
  final String? note;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final unknown = route.pieces.any((p) => p.state.unknown);
    final keyStyle = missionMono(16 * s);
    Widget key(RouteStepState state, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 38 * s,
              height: 12 * s,
              child: CustomPaint(painter: _KeyLine(state, s)),
            ),
            SizedBox(width: 8 * s),
            Text(label, style: keyStyle),
          ],
        );
    final detail = [
      'Track rotated; no coordinates.',
      if (note != null) note!,
    ].join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CustomPaint(
            key: const ValueKey('network-card-route'),
            painter: _MissionCoveragePlot(route: route, miles: miles, scale: s),
            child: const SizedBox.expand(),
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
                key(RouteStepState.covered, 'COVERED'),
                SizedBox(width: 24 * s),
                key(RouteStepState.uncovered, 'NOT COVERED'),
                if (unknown) ...[
                  SizedBox(width: 24 * s),
                  key(RouteStepState.noGps, 'UNKNOWN'),
                ],
              ],
            ),
          ),
        ],
        SizedBox(height: 8 * s),
        Text.rich(
          TextSpan(children: [
            missionMonoSpan('FIG. 1',
                missionMono(17 * s, color: MissionInk.red, bold: true)),
            TextSpan(
                text: ' — ROUTE COVERAGE. ',
                style: missionMono(17 * s, bold: true)),
            TextSpan(
                text: detail,
                style:
                    missionSans(17 * s, italic: true, color: MissionInk.soft)),
          ]),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

/// Draws a route stretch in [state]'s ink: covered heavy green over an ink
/// edge, not covered thin red, unknown dashed grey.
void _strokeRoute(
    Canvas canvas, List<Offset> pts, RouteStepState state, double s) {
  if (pts.length < 2) return;
  Path path() {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final q in pts.skip(1)) {
      p.lineTo(q.dx, q.dy);
    }
    return p;
  }

  Paint stroke(Color c, double w) => Paint()
    ..color = c
    ..strokeWidth = w
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  switch (state) {
    case RouteStepState.covered:
      canvas.drawPath(path(), stroke(MissionInk.ink, 9 * s));
      canvas.drawPath(path(), stroke(_routeInk(state), 5.5 * s));
    case RouteStepState.uncovered:
      canvas.drawPath(path(), stroke(_routeInk(state), 3.5 * s));
    case RouteStepState.radioOffline || RouteStepState.noGps:
      _dashed(
          canvas,
          pts,
          stroke(_routeInk(state), 3.5 * s)..strokeCap = StrokeCap.butt,
          12 * s,
          9 * s);
  }
}

/// [pts] as dashes carried across corners.
void _dashed(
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

class _KeyLine extends CustomPainter {
  _KeyLine(this.state, this.scale);
  final RouteStepState state;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    _strokeRoute(
        canvas,
        [Offset(5 * scale, y), Offset(size.width - 5 * scale, y)],
        state,
        scale);
  }

  @override
  bool shouldRepaint(_KeyLine old) => old.state != state || old.scale != scale;
}

/// The coverage route on graph paper in a ticked frame, with a scale bar;
/// no start or end mark, no node positions.
class _MissionCoveragePlot extends CustomPainter {
  _MissionCoveragePlot(
      {required this.route, required this.miles, required this.scale});

  final NetworkCardRoute route;
  final bool miles;
  final double scale;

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
    final s = scale;
    final rect = Offset.zero & size;

    // Graph-paper ruling, a heavier line every fifth, from the centre.
    final cell = 24.0 * s;
    final fine = Paint()
      ..color = MissionInk.ink.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    final major = Paint()
      ..color = MissionInk.ink.withValues(alpha: 0.15)
      ..strokeWidth = 1.2;
    final cx = size.width / 2, cy = size.height / 2;
    var i = 0;
    for (var x = cx; x < size.width; x += cell, i++) {
      for (final xx in {x, 2 * cx - x}) {
        canvas.drawLine(
            Offset(xx, 0), Offset(xx, size.height), i % 5 == 0 ? major : fine);
      }
    }
    i = 0;
    for (var y = cy; y < size.height; y += cell, i++) {
      for (final yy in {y, 2 * cy - y}) {
        canvas.drawLine(
            Offset(0, yy), Offset(size.width, yy), i % 5 == 0 ? major : fine);
      }
    }

    // Inward tick marks on the frame.
    final frameInk = Paint()
      ..color = MissionInk.ink
      ..strokeWidth = 1.5;
    i = 0;
    for (var x = cx; x < size.width; x += cell, i++) {
      final len = (i % 5 == 0 ? 16 : 8) * s;
      for (final xx in {x, 2 * cx - x}) {
        canvas.drawLine(Offset(xx, 0), Offset(xx, len), frameInk);
        canvas.drawLine(
            Offset(xx, size.height), Offset(xx, size.height - len), frameInk);
      }
    }
    i = 0;
    for (var y = cy; y < size.height; y += cell, i++) {
      final len = (i % 5 == 0 ? 16 : 8) * s;
      for (final yy in {y, 2 * cy - y}) {
        canvas.drawLine(Offset(0, yy), Offset(len, yy), frameInk);
        canvas.drawLine(
            Offset(size.width, yy), Offset(size.width - len, yy), frameInk);
      }
    }

    canvas.save();
    canvas.clipRect(rect);
    if (route.isEmpty) {
      missionText(
          canvas,
          'ROUTE NOT SHOWN',
          size.center(Offset.zero),
          missionMono(22 * s,
              color: MissionInk.soft, bold: true, spacing: 3 * s),
          ax: 0.5,
          ay: 0.5,
          backing: MissionInk.paper,
          pad: 10 * s);
    } else {
      final view = RouteView(_frame(route), size);
      Offset at(double x, double y) => view.at(x, y);
      // Heard stretches last, so they sit on top where drives overlap.
      const order = [
        RouteStepState.noGps,
        RouteStepState.radioOffline,
        RouteStepState.uncovered,
        RouteStepState.covered,
      ];
      final pts = <Offset>[];
      for (final state in order) {
        for (final piece in route.pieces) {
          if (piece.state != state) continue;
          final line = [for (final p in piece.points) at(p.x, p.y)];
          pts.addAll(line);
          _strokeRoute(canvas, line, state, s);
        }
      }
      _scaleBar(canvas, size, view.scale, pts);
    }
    canvas.restore();

    canvas.drawRect(
        rect.deflate(1.25),
        Paint()
          ..color = MissionInk.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
  }

  /// Four alternating cells, "0" and the length under it, in whichever
  /// corner covers the fewest route points.
  void _scaleBar(Canvas canvas, Size size, double mpp, List<Offset> pts) {
    final s = scale;
    final maxM =
        math.max(size.width * 0.3, math.min(size.width * 0.6, 130 * s)) / mpp;
    final (m, text) = niceScaleBar(maxM, miles: miles);
    final w = m * mpp;
    final h = 9 * s;
    final m30 = 30 * s;
    final corners = [
      (size.width - m30, size.height - 48 * s),
      (m30 + w, size.height - 48 * s),
      (size.width - m30, 30 * s),
      (m30 + w, 30 * s),
    ];
    var best = corners.first;
    var bestHits = 1 << 30;
    for (final c in corners) {
      final box = Rect.fromLTRB(
          c.$1 - w - 14 * s, c.$2 - 14 * s, c.$1 + 14 * s, c.$2 + h + 36 * s);
      final hits = pts.where(box.contains).length;
      if (hits < bestHits) {
        best = c;
        bestHits = hits;
      }
    }
    final x1 = best.$1, x0 = x1 - w;
    final y = best.$2;
    final labelStyle = missionSans(17 * s, bold: true);
    for (var k = 0; k < 4; k++) {
      canvas.drawRect(Rect.fromLTWH(x0 + k * w / 4, y, w / 4, h),
          Paint()..color = k.isEven ? MissionInk.ink : MissionInk.paper);
    }
    canvas.drawRect(
        Rect.fromLTWH(x0, y, w, h),
        Paint()
          ..color = MissionInk.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    final tp = TextPainter(
      text: TextSpan(text: text.toUpperCase(), style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final lengthW = tp.width;
    tp.dispose();
    if (w > lengthW + 24 * s) {
      missionText(canvas, '0', Offset(x0, y + h + 5 * s), labelStyle,
          backing: MissionInk.paper, pad: 3 * s);
    }
    missionText(
        canvas, text.toUpperCase(), Offset(x1, y + h + 5 * s), labelStyle,
        ax: 1, backing: MissionInk.paper, pad: 3 * s);
  }

  @override
  bool shouldRepaint(_MissionCoveragePlot old) =>
      old.route != route || old.miles != miles || old.scale != scale;
}

// ---------------------------------------------------------------------------
// FIG. 2: packets by hops.

String _hopLabel(int h) => switch (h) {
      0 => 'DIRECT',
      1 => '1 HOP',
      3 => '3+ HOPS',
      _ => '$h HOPS',
    };

/// Bars of each hop count's share on a ruled percentage axis, and the
/// caption.
class _HopFigure extends StatelessWidget {
  const _HopFigure({required this.mix, required this.scale});

  final HopMix mix;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final total = mix.total;
    final detail = total == 0
        ? 'Nothing heard on this drive.'
        : 'Share of ${_thousands(total)} '
            '${total == 1 ? 'packet' : 'packets'} heard.';
    return Column(
      key: const ValueKey('network-card-hops'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CustomPaint(
            painter: _HopPlot(mix, scale: s),
            child: const SizedBox.expand(),
          ),
        ),
        SizedBox(height: 8 * s),
        Text.rich(
          TextSpan(children: [
            missionMonoSpan('FIG. 2',
                missionMono(17 * s, color: MissionInk.red, bold: true)),
            TextSpan(
                text: ' — PACKETS BY HOPS. ',
                style: missionMono(17 * s, bold: true)),
            TextSpan(
                text: detail,
                style:
                    missionSans(17 * s, italic: true, color: MissionInk.soft)),
          ]),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

String _thousands(int n) {
  final t = '$n';
  final b = StringBuffer();
  for (var i = 0; i < t.length; i++) {
    if (i > 0 && (t.length - i) % 3 == 0) b.write(',');
    b.write(t[i]);
  }
  return b.toString();
}

class _HopPlot extends CustomPainter {
  _HopPlot(this.mix, {required this.scale});
  final HopMix mix;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final s = scale;
    final label = missionMono(17 * s);
    final small = missionMono(14 * s, color: MissionInk.soft);
    final value = missionSans(18 * s, bold: true);
    var labelW = 0.0;
    for (var h = 0; h <= 3; h++) {
      final tp = TextPainter(
        text: TextSpan(text: _hopLabel(h), style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      labelW = math.max(labelW, tp.width);
      tp.dispose();
    }
    final left = labelW + 18 * s;
    final right = 64 * s; // room for "100%"
    final top = 4 * s, bottom = 26 * s;
    final w = math.max(1.0, size.width - left - right);
    final h = math.max(1.0, size.height - top - bottom);
    final ink = Paint()
      ..color = MissionInk.ink
      ..strokeWidth = 2;

    // Dotted guides every 25 %, labels under the axis.
    final guide = Paint()
      ..color = MissionInk.ink.withValues(alpha: 0.35)
      ..strokeWidth = 1.2;
    for (var p = 0; p <= 100; p += 25) {
      final x = left + w * p / 100;
      if (p > 0) {
        for (var y = top; y < top + h; y += 8 * s) {
          canvas.drawLine(Offset(x, y), Offset(x, y + 2 * s), guide);
        }
      }
      canvas.drawLine(Offset(x, top + h), Offset(x, top + h + 6 * s), ink);
      missionText(
          canvas, p == 100 ? '100%' : '$p', Offset(x, top + h + 8 * s), small,
          ax: 0.5);
    }
    canvas.drawLine(Offset(left, top), Offset(left, top + h), ink);
    canvas.drawLine(Offset(left, top + h), Offset(left + w, top + h), ink);

    final rowH = h / 4;
    final barH = math.min(rowH * 0.58, 34 * s);
    for (var hop = 0; hop <= 3; hop++) {
      final cy = top + rowH * (hop + 0.5);
      missionText(canvas, _hopLabel(hop), Offset(0, cy), label, ay: 0.5);
      if (mix.total == 0) continue;
      final pct = mix.percentFor(hop);
      final bw = w * pct / 100;
      final bar = Rect.fromLTWH(left, cy - barH / 2, bw, barH);
      if (bw > 0.5) {
        _fill(canvas, bar, hop, s);
        canvas.drawRect(
            bar,
            Paint()
              ..color = MissionInk.ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5);
      }
      missionText(
          canvas, '${pct.round()}%', Offset(left + bw + 8 * s, cy), value,
          ay: 0.5, backing: MissionInk.paper, pad: 2 * s);
    }
    if (mix.total == 0) {
      missionText(canvas, 'NOTHING HEARD', Offset(left + w / 2, top + h / 2),
          missionMono(18 * s, color: MissionInk.soft, bold: true),
          ax: 0.5, ay: 0.5, backing: MissionInk.paper, pad: 6 * s);
    }
  }

  /// Print fills told apart without colour: solid ink (direct), close
  /// hatching (1 hop), open hatching (2 hops), red spot tint (3+ hops).
  static void _fill(Canvas canvas, Rect r, int hop, double s) {
    switch (hop) {
      case 0:
        canvas.drawRect(r, Paint()..color = MissionInk.ink);
      case 1 || 2:
        canvas.save();
        canvas.clipRect(r);
        canvas.drawRect(r, Paint()..color = MissionInk.paperLight);
        final step = (hop == 1 ? 6 : 11) * s;
        final p = Paint()
          ..color = MissionInk.ink
          ..strokeWidth = 1.6 * s;
        for (var d = -r.height; d < r.width + r.height; d += step) {
          canvas.drawLine(Offset(r.left + d, r.bottom),
              Offset(r.left + d + r.height, r.top), p);
        }
        canvas.restore();
      default:
        canvas.drawRect(
            r, Paint()..color = MissionInk.red.withValues(alpha: 0.55));
    }
  }

  @override
  bool shouldRepaint(_HopPlot old) => old.mix != mix || old.scale != scale;
}
