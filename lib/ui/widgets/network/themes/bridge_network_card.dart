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
import '../../field_report/report_style.dart';
import '../../field_report/themes/bridge_card.dart';
import '../network_share_card.dart' show networkCardTitle, networkCardHopText;
import '../network_summary_card.dart' show routeLengthText;

/// The Bridge style of the network drive card: the same content as
/// [NetworkShareCard] (nodes per mile or km, covered route, nodes heard,
/// hop mix, time, hardware, the coverage route) drawn in the Field
/// Report's Bridge look (`bridge_card.dart`): tick rulers with section
/// codes, hairline strips, bracketed readouts, the route on a dark scanner
/// grid. No node positions, no coordinates, no map tiles, no start or end
/// mark; the strongest node's name only with [showNodeNames].
class BridgeNetworkCard extends StatelessWidget {
  const BridgeNetworkCard({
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

  /// Nodes per mile or km, or the node count when the route is too short
  /// for a rate: (value, caption, tag).
  (String, String, String) get _rate {
    final r = _s.nodesPerUnit;
    if (r == null) {
      return (
        '${_s.uniqueNodes}',
        _s.uniqueNodes == 1 ? 'node heard' : 'nodes heard',
        'NODES HEARD',
      );
    }
    return (
      r < 10 ? r.toStringAsFixed(1) : '${r.round()}',
      'nodes per ${_miles ? 'mile' : 'km'}',
      'NODE DENSITY',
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
    return MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.noScaling),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox.fromSize(
          size: format.size,
          child: ColoredBox(
            color: BridgeColors.bg,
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

  Widget _header(double s) => BridgeHeader(
        info: data.drives > 1 ? 'MESH NETWORK DRIVES' : 'MESH NETWORK DRIVE',
        tag: '${_s.uniqueNodes} ${_s.uniqueNodes == 1 ? 'NODE' : 'NODES'}',
        s: s,
      );

  Widget _title(double s) =>
      BridgeTitle(title: title, subtitle: _subtitle, s: s);

  Widget _rateTile(double s, double valueSize, {int captionLines = 2}) => _Kpi(
        key: const ValueKey('network-card-rate'),
        tag: _rate.$3,
        value: _rate.$1,
        caption: _rate.$2,
        valueColor: BridgeColors.teal,
        accent: BridgeColors.pale,
        valueSize: valueSize,
        captionLines: captionLines,
        s: s,
      );

  Widget _coveredTile(double s, double valueSize, {int captionLines = 2}) =>
      _Kpi(
        key: const ValueKey('network-card-covered'),
        tag: 'ROUTE COVERED',
        tagColor: BridgeColors.teal,
        value: _covered.$1,
        caption: _covered.$2,
        sub: _covered.$3,
        valueColor: BridgeColors.pale,
        accent: BridgeColors.teal,
        valueSize: valueSize,
        captionLines: captionLines,
        s: s,
      );

  Widget _scan(double s) => _RouteBlock(
        route: route,
        miles: _miles,
        note: _routeNote,
        s: s,
      );

  Widget _feed() {
    const s = 1.0;
    final facts = _facts;
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 36, 36, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 58, child: _header(s)),
          const SizedBox(height: 14),
          SizedBox(height: 82, child: _title(s)),
          const SizedBox(height: 16),
          SizedBox(
            height: 520,
            child: BridgeSection(
              code: 'SCAN',
              color: BridgeColors.teal,
              s: s,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _scan(s)),
                  const SizedBox(width: 18),
                  SizedBox(
                    width: 360,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _rateTile(s, 120)),
                        const SizedBox(height: 14),
                        Expanded(child: _coveredTile(s, 120)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 112,
            child: BridgeSection(
              code: 'DATA',
              color: BridgeColors.steel,
              s: s,
              child: _Stats(stats: _stats, s: s),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: BridgeSection(
              code: 'HOPS',
              color: BridgeColors.pale,
              s: s,
              child: _HopLevels(mix: _s.hopMix, s: s),
            ),
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 34.0 + 32 * facts.length + 27 * _extraLines(facts, 60),
              child: BridgeSection(
                code: 'CONF',
                color: BridgeColors.teal,
                s: s,
                child: _Facts(rows: facts, s: s),
              ),
            ),
          ],
          const SizedBox(height: 14),
          const SizedBox(height: 34, child: BridgeFooter(s: s)),
        ],
      ),
    );
  }

  Widget _story() {
    const s = 1.0;
    final facts = _facts;
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 44, 40, 38),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 62, child: _header(s)),
          const SizedBox(height: 16),
          SizedBox(height: 88, child: _title(s)),
          const SizedBox(height: 18),
          SizedBox(
            height: 300,
            child: BridgeSection(
              code: 'MESH',
              color: BridgeColors.pale,
              s: s,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _rateTile(s, 136)),
                  const SizedBox(width: 18),
                  Expanded(child: _coveredTile(s, 136)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 700,
            child: BridgeSection(
              code: 'SCAN',
              color: BridgeColors.teal,
              s: s,
              child: _scan(s),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 124,
            child: BridgeSection(
              code: 'DATA',
              color: BridgeColors.steel,
              s: s,
              child: _Stats(stats: _stats, s: s),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: BridgeSection(
              code: 'HOPS',
              color: BridgeColors.pale,
              s: s,
              child: _HopLevels(mix: _s.hopMix, s: s),
            ),
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 38.0 + 36 * facts.length + 29 * _extraLines(facts, 56),
              child: BridgeSection(
                code: 'CONF',
                color: BridgeColors.teal,
                s: s,
                child: _Facts(rows: facts, s: s, valueSize: 24),
              ),
            ),
          ],
          const SizedBox(height: 18),
          const SizedBox(height: 36, child: BridgeFooter(s: s)),
        ],
      ),
    );
  }

  Widget _wide() {
    const s = 0.8;
    final hops = networkCardHopText(_s.hopMix);
    final rows = [
      ('Hops', hops ?? 'Nothing heard'),
      ..._facts,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 26, 28, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 46, child: _header(s)),
          const SizedBox(height: 10),
          SizedBox(height: 62, child: _title(s)),
          const SizedBox(height: 12),
          Expanded(
            child: BridgeSection(
              code: 'SCAN',
              color: BridgeColors.teal,
              s: s,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 470, child: _scan(s)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 168,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                  child: _rateTile(s, 84, captionLines: 1)),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: _coveredTile(s, 84, captionLines: 1)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                            height: 80, child: _Stats(stats: _stats, s: s)),
                        const SizedBox(height: 10),
                        Expanded(
                          child: _Facts(
                              key: const ValueKey('network-card-hops'),
                              rows: rows,
                              s: s,
                              labelW: 200),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const SizedBox(height: 28, child: BridgeFooter(s: s)),
        ],
      ),
    );
  }
}

/// Lines past the first that the facts' values wrap to, at about
/// [perLine] characters a line (an estimate: the panel shrinks to fit when
/// it is short).
int _extraLines(List<(String, String)> rows, int perLine) =>
    rows.fold(0, (n, r) => n + math.min(2, (r.$2.length - 1) ~/ perLine));

/// A big readout: a filled tag, the value (scaled to fit the height it is
/// given) and a dim caption, with an optional smaller line under it.
class _Kpi extends StatelessWidget {
  const _Kpi({
    super.key,
    required this.tag,
    required this.value,
    required this.caption,
    required this.valueColor,
    required this.accent,
    required this.valueSize,
    required this.s,
    this.sub,
    this.tagColor = BridgeColors.pale,
    this.captionLines = 2,
  });

  final String tag, value, caption;
  final String? sub;
  final Color valueColor, accent, tagColor;
  final double valueSize, s;
  final int captionLines;

  @override
  Widget build(BuildContext context) {
    return BridgeReadout(
      s: s,
      accent: accent,
      padding: EdgeInsets.fromLTRB(18 * s, 16 * s, 18 * s, 14 * s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: BridgeTag(tag, s: s, color: tagColor),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style:
                        bridgeSans(valueSize * s, color: valueColor, bold: true)
                            .copyWith(height: 1.05)),
              ),
            ),
          ),
          Text(caption,
              maxLines: captionLines,
              overflow: TextOverflow.ellipsis,
              style: bridgeSans(bridgeSmall(22, s), color: BridgeColors.white)),
          if (sub != null) ...[
            SizedBox(height: 3 * s),
            Text(sub!.toUpperCase(),
                maxLines: captionLines,
                overflow: TextOverflow.ellipsis,
                style: bridgeMono(bridgeSmall(16, s),
                    color: BridgeColors.dim, spacing: 1 * s)),
          ],
        ],
      ),
    );
  }
}

/// The stat row as readout blocks, the last one in pale.
class _Stats extends StatelessWidget {
  const _Stats({required this.stats, required this.s});

  final List<(String, String)> stats;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < stats.length; i++) ...[
          if (i > 0) SizedBox(width: 8 * s),
          Expanded(
            child: BridgeStat(
              label: stats[i].$2,
              value: stats[i].$1,
              s: s,
              accent: i == 0 ? BridgeColors.pale : BridgeColors.steel,
            ),
          ),
        ],
      ],
    );
  }
}

const _hopColors = [
  BridgeColors.teal,
  BridgeColors.steel,
  BridgeColors.pale,
  BridgeColors.dim,
];

String _hopLabel(int h) => switch (h) {
      0 => 'DIRECT',
      1 => '1 HOP',
      3 => '3+ HOPS',
      _ => '$h HOPS',
    };

/// Packets by hop count as 20-segment level bars, one per hop count.
class _HopLevels extends StatelessWidget {
  const _HopLevels({required this.mix, required this.s});

  final HopMix mix;
  final double s;

  static const _segments = 20;

  @override
  Widget build(BuildContext context) {
    return BridgeReadout(
      key: const ValueKey('network-card-hops'),
      s: s,
      padding: EdgeInsets.fromLTRB(16 * s, 14 * s, 16 * s, 12 * s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('PACKETS BY HOPS',
                  style: bridgeMono(19 * s,
                      color: BridgeColors.teal, bold: true, spacing: 2 * s)),
              SizedBox(width: 10 * s),
              Expanded(
                child: Text(mix.total == 0 ? '' : '${mix.total} PACKETS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: bridgeMono(bridgeSmall(15, s),
                        color: BridgeColors.dim, spacing: 1 * s)),
              ),
            ],
          ),
          SizedBox(height: 6 * s),
          Container(height: 2, color: BridgeColors.line),
          Expanded(
            child: mix.total == 0
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Nothing heard on this drive.',
                        style: bridgeSans(bridgeSmall(22, s),
                            color: BridgeColors.dim)),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (var h = 0; h <= 3; h++) Flexible(child: _row(h)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(int h) {
    final pct = mix.percentFor(h);
    final colour = _hopColors[h];
    final lit =
        mix.countFor(h) == 0 ? 0 : math.max(1, (pct * _segments / 100).round());
    return Row(
      children: [
        SizedBox(
          width: 130 * s,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(_hopLabel(h),
                maxLines: 1,
                style: bridgeMono(bridgeSmall(18, s),
                    color: lit == 0 ? BridgeColors.dim : BridgeColors.white,
                    bold: true)),
          ),
        ),
        SizedBox(width: 8 * s),
        Expanded(
          child: SizedBox(
            height: 22 * s,
            child: Row(
              children: [
                for (var i = 0; i < _segments; i++)
                  Expanded(
                    child: Container(
                      margin: EdgeInsets.only(right: 3 * s),
                      color: i < lit ? colour : BridgeColors.unlit,
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: 76 * s,
          child: Text('${pct.round()}%',
              textAlign: TextAlign.right,
              style: bridgeMono(23 * s,
                  color: lit == 0 ? BridgeColors.dim : BridgeColors.white,
                  bold: true)),
        ),
      ],
    );
  }
}

/// Label and value lines (strongest, best connected, hardware, range
/// setting; on the wide card the hop mix first) in a ticked panel.
class _Facts extends StatelessWidget {
  const _Facts({
    super.key,
    required this.rows,
    required this.s,
    this.valueSize = 22,
    this.labelW = 230,
  });

  final List<(String, String)> rows;
  final double s, valueSize, labelW;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      key: key == null ? const ValueKey('network-card-facts') : null,
      foregroundPainter: _TickPainter(BridgeColors.teal, s),
      child: Container(
        padding: EdgeInsets.fromLTRB(16 * s, 14 * s, 16 * s, 10 * s),
        decoration: BoxDecoration(
          color: BridgeColors.panel,
          border: Border.all(color: BridgeColors.line, width: 1.5),
        ),
        child: BridgeFitColumn(
          children: [
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 8 * s),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    SizedBox(
                      width: labelW * s,
                      child: Text(rows[i].$1.toUpperCase(),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: bridgeMono(bridgeSmall(16, s),
                              color: BridgeColors.dim, spacing: 1.5 * s)),
                    ),
                    SizedBox(width: 8 * s),
                    Expanded(
                      child: Text(rows[i].$2,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style:
                              bridgeSans(bridgeSmall(valueSize, s), bold: true)
                                  .copyWith(height: 1.15)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A short thick accent line on the top-left of a box, and a small one on
/// the bottom-right (as on the Bridge setup boxes).
class _TickPainter extends CustomPainter {
  _TickPainter(this.color, this.s);
  final Color color;
  final double s;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    canvas.drawRect(Rect.fromLTWH(0, 0, 30 * s, 4 * s), p);
    canvas.drawRect(Rect.fromLTWH(0, 0, 4 * s, 12 * s), p);
    canvas.drawRect(
        Rect.fromLTWH(size.width - 10 * s, size.height - 3 * s, 10 * s, 3 * s),
        Paint()..color = color.withValues(alpha: 0.6));
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.color != color || old.s != s;
}

/// The scanner with its key and the hidden-ends note under it.
class _RouteBlock extends StatelessWidget {
  const _RouteBlock({
    required this.route,
    required this.miles,
    required this.note,
    required this.s,
  });

  final NetworkCardRoute route;
  final bool miles;
  final String? note;
  final double s;

  @override
  Widget build(BuildContext context) {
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
                style: bridgeMono(bridgeSmall(16, s),
                    color: BridgeColors.dim, spacing: 1.5 * s)),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Container(
            key: const ValueKey('network-card-route'),
            decoration: BoxDecoration(
              color: BridgeColors.panel,
              border: Border.all(color: BridgeColors.line, width: 1.5),
            ),
            child: CustomPaint(
              size: Size.infinite,
              painter:
                  _CoverageScannerPainter(route: route, miles: miles, s: s),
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
                key(_routeColor(RouteStepState.covered), 'COVERED'),
                SizedBox(width: 22 * s),
                key(_routeColor(RouteStepState.uncovered), 'NOT COVERED'),
                if (unknown) ...[
                  SizedBox(width: 22 * s),
                  key(_routeColor(RouteStepState.noGps), 'UNKNOWN',
                      dashed: true),
                ],
              ],
            ),
          ),
        ],
        if (note != null) ...[
          SizedBox(height: 8 * s),
          _Note(text: note!, s: s),
        ],
      ],
    );
  }
}

/// The note line, behind a NOTE tag.
class _Note extends StatelessWidget {
  const _Note({required this.text, required this.s});

  final String text;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BridgeTag('NOTE', s: s, color: BridgeColors.steel),
        SizedBox(width: 10 * s),
        Expanded(
          child: Text(text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: bridgeSans(bridgeSmall(18, s), color: BridgeColors.dim)),
        ),
      ],
    );
  }
}

Color _routeColor(RouteStepState state) => switch (state) {
      RouteStepState.covered => BridgeColors.teal,
      RouteStepState.uncovered => const Color(0xFF34536A),
      RouteStepState.radioOffline || RouteStepState.noGps => BridgeColors.dim,
    };

class _KeyLine extends CustomPainter {
  _KeyLine(this.color, {required this.dashed});
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height * 0.7;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    final step = size.width / 5;
    for (var i = 0; i < 5; i += 2) {
      canvas.drawLine(Offset(i * step, y), Offset((i + 1) * step, y), paint);
    }
  }

  @override
  bool shouldRepaint(_KeyLine old) =>
      old.color != color || old.dashed != dashed;
}

/// The coverage route on the Bridge scanner grid: covered stretches in
/// teal over the rest, unknown ones dashed, a bracket-ended scale bar in
/// the emptiest corner and bracket corners on the frame. The grid is
/// centred on the box, not on the first fix, so it marks no start; no
/// start or end mark, no node positions.
class _CoverageScannerPainter extends CustomPainter {
  _CoverageScannerPainter(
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
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);

    // Grid through the centre of the box, with ticks on the frame.
    final step = 56 * s;
    final grid = Paint()
      ..color = BridgeColors.teal.withValues(alpha: 0.09)
      ..strokeWidth = 1.5;
    final tick = Paint()
      ..color = BridgeColors.teal.withValues(alpha: 0.5)
      ..strokeWidth = 2;
    final c = rect.center;
    double first(double v) => v - (v / step).floor() * step;
    for (var x = first(c.dx); x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      canvas.drawLine(Offset(x, 0), Offset(x, 10 * s), tick);
      canvas.drawLine(
          Offset(x, size.height), Offset(x, size.height - 10 * s), tick);
    }
    for (var y = first(c.dy); y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
      canvas.drawLine(Offset(0, y), Offset(10 * s, y), tick);
      canvas.drawLine(
          Offset(size.width, y), Offset(size.width - 10 * s, y), tick);
    }

    if (route.isEmpty) {
      _text(
          canvas,
          'NO ROUTE TO SHOW',
          c,
          bridgeMono(bridgeSmall(20, s),
              color: BridgeColors.dim, bold: true, spacing: 3 * s),
          backing: BridgeColors.panel);
    } else {
      final view = RouteView(_frame(route), size);
      // Heard stretches last, so they sit on top where drives overlap.
      const order = [
        RouteStepState.noGps,
        RouteStepState.radioOffline,
        RouteStepState.uncovered,
        RouteStepState.covered,
      ];
      final pts = <Offset>[];
      for (final state in order) {
        final paint = Paint()
          ..color = _routeColor(state)
          ..strokeWidth = (state == RouteStepState.covered ? 6 : 4.5) * s
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.miter
          ..strokeCap = StrokeCap.butt;
        for (final piece in route.pieces) {
          if (piece.state != state) continue;
          final p = [for (final q in piece.points) view.at(q.x, q.y)];
          pts.addAll(p);
          if (state.unknown) {
            _dashed(canvas, p, paint, s);
          } else {
            final path = Path()..moveTo(p.first.dx, p.first.dy);
            for (final q in p.skip(1)) {
              path.lineTo(q.dx, q.dy);
            }
            canvas.drawPath(path, paint);
          }
        }
      }

      // Scale bar, bracket-ended on a dark backing, in the corner with the
      // fewest drawn points.
      final (barM, barLabel) =
          niceScaleBar(size.width * 0.28 / view.scale, miles: miles);
      final barW = barM * view.scale;
      final lp = _layoutText(
          barLabel,
          bridgeSans(bridgeSmall(17, s),
              color: BridgeColors.white, bold: true));
      final boxW = math.max(barW, lp.width) + 20 * s;
      final boxH = lp.height + 30 * s;
      final inset = 22 * s;
      Rect? box;
      var fewest = 1 << 30;
      for (final (left, top) in const [
        (false, false),
        (true, false),
        (false, true),
        (true, true),
      ]) {
        final x = left ? inset : size.width - inset - boxW;
        final y = top ? inset : size.height - inset - boxH;
        final b = Rect.fromLTWH(x, y, boxW, boxH);
        final hit = b.inflate(8 * s);
        final n = pts.where(hit.contains).length;
        if (n < fewest) {
          fewest = n;
          box = b;
        }
      }
      final b = box!;
      canvas.drawRect(
          b, Paint()..color = BridgeColors.panel.withValues(alpha: 0.9));
      final bar = Paint()
        ..color = BridgeColors.white
        ..strokeWidth = 2.5 * s;
      final x0 = b.center.dx - barW / 2, x1 = b.center.dx + barW / 2;
      final y = b.bottom - 10 * s;
      canvas.drawLine(Offset(x0, y), Offset(x1, y), bar);
      canvas.drawLine(Offset(x0, y - 9 * s), Offset(x0, y + 2), bar);
      canvas.drawLine(Offset(x1, y - 9 * s), Offset(x1, y + 2), bar);
      lp.paint(canvas, Offset(b.center.dx - lp.width / 2, b.top + 6 * s));
    }

    // Frame brackets.
    bridgeBrackets(
        canvas,
        rect.deflate(6 * s),
        26 * s,
        Paint()
          ..color = BridgeColors.teal
          ..strokeWidth = 3 * s
          ..style = PaintingStyle.stroke);

    canvas.restore();
  }

  /// [pts] as dashes carried across corners.
  static void _dashed(Canvas canvas, List<Offset> pts, Paint paint, double s) {
    final dash = 12.0 * s, gap = 10.0 * s;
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
  bool shouldRepaint(_CoverageScannerPainter old) =>
      old.route != route || old.miles != miles || old.s != s;
}

TextPainter _layoutText(String text, TextStyle style) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();

void _text(Canvas canvas, String text, Offset center, TextStyle style,
    {Color? backing}) {
  final tp = _layoutText(text, style);
  final dx = center.dx - tp.width / 2, dy = center.dy - tp.height / 2;
  if (backing != null) {
    canvas.drawRect(
        Rect.fromLTWH(dx - 10, dy - 6, tp.width + 20, tp.height + 12),
        Paint()..color = backing);
  }
  tp.paint(canvas, Offset(dx, dy));
}
