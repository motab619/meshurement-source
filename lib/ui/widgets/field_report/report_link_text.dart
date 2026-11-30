// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../../services/field_report/field_report_data.dart';
import 'report_parts.dart';
import 'report_style.dart';

// The test mesh lines of a Field Report, as words every style uses: "Both
// directions" (out and back margin, which leg is the weak side) and "Path"
// (direct / via relay / no contact). Relays are never named: a shared
// image carries no node names.

const bothWaysLabel = 'Both directions';
const pathLabel = 'Path';

String _leg(String name, double? v) =>
    v == null ? '$name not measured' : '$name ${reportDb(v)}';

/// A comparison side without any direct answer from the base.
const noDirectAnswers = 'No direct answers';

/// A comparison side that sent no ping.
const noPingsOnAir = 'No pings on air';

/// "Out +8 dB · Back +14 dB · out is the weak side".
String bothWaysText(ReportBothWays b) =>
    b.outMarginDb == null && b.backMarginDb == null
        ? noDirectAnswers
        : [
            _leg('Out', b.outMarginDb),
            _leg('Back', b.backMarginDb),
            if (b.weakSide case final w?) w,
          ].join(' · ');

/// A narrow column's form: "Out +8 · Back +14 dB · out weaker".
String bothWaysShort(ReportBothWays b) {
  final out = b.outMarginDb, back = b.backMarginDb;
  if (out == null && back == null) return noDirectAnswers;
  final String legs;
  if (out != null && back != null) {
    final o = reportDb(out);
    legs = 'Out ${o.substring(0, o.length - 3)} · Back ${reportDb(back)}';
  } else {
    legs = '${_leg('Out', out)} · ${_leg('Back', back)}';
  }
  return [legs, if (b.weakSideShort case final w?) w].join(' · ');
}

String _pct(int whole, int count) =>
    whole == 0 && count > 0 ? '<1%' : '$whole%';

/// "Direct 62% · via relay 21% · no contact 17%" (parts at 0 left out,
/// direct always shown).
String pathText(ReportPathShares p) {
  if (p.onAir == 0) return noPingsOnAir;
  final pct = p.percents;
  return [
    'Direct ${_pct(pct[0], p.direct)}',
    if (p.viaRelay > 0) 'via relay ${_pct(pct[1], p.viaRelay)}',
    if (p.lost > 0) 'no contact ${_pct(pct[2], p.lost)}',
  ].join(' · ');
}

/// (label, value) rows of the lines [data] has, in card order.
List<(String, String)> linkLineRows(FieldReportData data) => [
      if (data.bothWays case final b?) (bothWaysLabel, bothWaysText(b)),
      if (data.paths case final p?) (pathLabel, pathText(p)),
    ];

/// Short rows for a comparison column (no labels: the words say it).
List<String> linkLineShortRows(FieldReportData data) => [
      if (data.bothWays case final b?) bothWaysShort(b),
      if (data.paths case final p?) pathText(p),
    ];

/// Whether any side of a comparison shows the lines (then every side has
/// them: `ComparisonReportData.build` forces them).
bool anyLinkLines(Iterable<FieldReportData> sides) =>
    sides.any((d) => d.hasLinkLines);

/// One line of text, shrunk to fit its width rather than wrapped or cut.
class FitLine extends StatelessWidget {
  const FitLine(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, maxLines: 1, softWrap: false, style: style),
      );
}

/// Night: the lines in a panel, label left in the setup tiles' orange
/// mono, value right.
class LinkLinesPanel extends StatelessWidget {
  const LinkLinesPanel({super.key, required this.data, this.scale = 1});

  final FieldReportData data;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final rows = linkLineRows(data);
    return ReportPanel(
      key: const ValueKey('report-link-lines'),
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
                  width: 230 * s,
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

/// The themed comparison cards' form: a small table under the setups, one
/// row per side (name, both directions, path) under a header of
/// [headerStyle] labels; each cell shrinks to fit rather than wrap. Only
/// the columns some side has are drawn.
class LinkLinesTable extends StatelessWidget {
  const LinkLinesTable({
    super.key,
    required this.sides,
    required this.nameStyle,
    required this.valueStyle,
    required this.headerStyle,
    this.rowGap = 6,
    this.columnGap = 20,
    this.rule,
    this.header = true,
  });

  /// Draw the column labels (dropped where height is short: the values
  /// say what they are).
  final bool header;

  /// (name, data) per side.
  final List<(String, FieldReportData)> sides;
  final TextStyle nameStyle, valueStyle, headerStyle;
  final double rowGap, columnGap;

  /// A hairline between rows, in this colour; none when null.
  final Color? rule;

  @override
  Widget build(BuildContext context) {
    final both = sides.any((s) => s.$2.bothWays != null);
    final path = sides.any((s) => s.$2.paths != null);
    Widget cells(Widget name, Widget? b, Widget? p) => Row(
          children: [
            Expanded(flex: 3, child: name),
            if (both) ...[
              SizedBox(width: columnGap),
              Expanded(flex: 5, child: b ?? const SizedBox.shrink()),
            ],
            if (path) ...[
              SizedBox(width: columnGap),
              Expanded(flex: 5, child: p ?? const SizedBox.shrink()),
            ],
          ],
        );
    return Column(
      key: const ValueKey('report-link-table'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (header)
          cells(
            const SizedBox.shrink(),
            FitLine(bothWaysLabel.toUpperCase(), style: headerStyle),
            FitLine(pathLabel.toUpperCase(), style: headerStyle),
          ),
        for (final (i, (name, d)) in sides.indexed) ...[
          if (header || i > 0) ...[
            SizedBox(height: rowGap / 2),
            if (rule != null) Container(height: 1, color: rule),
            SizedBox(height: rowGap / 2),
          ],
          cells(
            Text(name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: nameStyle),
            d.bothWays == null
                ? null
                : FitLine(bothWaysShort(d.bothWays!), style: valueStyle),
            d.paths == null
                ? null
                : FitLine(pathText(d.paths!), style: valueStyle),
          ),
        ],
      ],
    );
  }
}
