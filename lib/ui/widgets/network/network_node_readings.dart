// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../../data/database/app_database.dart';
import '../../panel/panel.dart';

/// What a heard node said about itself (`node_readings`, schema v17), as
/// tiles: battery, temperature, humidity, pressure, altitude, how busy it
/// hears the channel, its own airtime, uptime, satellites. Each tile shows
/// the newest value and, when it was heard three times or more, a small
/// line of how the value moved. Nothing is drawn for a value the node
/// never sent; [NodeReadingTiles.hasAny] says whether there is any.
class NodeReadingTiles extends StatelessWidget {
  /// Oldest first.
  final List<NodeReadingRow> readings;

  /// Feet and °F instead of metres and °C.
  final bool imperial;

  const NodeReadingTiles(
      {super.key, required this.readings, this.imperial = false});

  static bool hasAny(List<NodeReadingRow> r) => r.any((x) =>
      x.batteryPct != null ||
      x.voltage != null ||
      x.channelUtilPct != null ||
      x.airUtilTxPct != null ||
      x.uptimeSec != null ||
      x.temperatureC != null ||
      x.humidityPct != null ||
      x.pressureHpa != null ||
      x.altitudeM != null ||
      x.satellites != null);

  /// The newest role a node gave ("Router"), or null.
  static String? roleOf(List<NodeReadingRow> r) {
    for (final x in r.reversed) {
      final role = x.role;
      if (role != null && role.isNotEmpty) return roleLabel(role);
    }
    return null;
  }

  /// "CLIENT_MUTE" → "Client mute".
  static String roleLabel(String role) {
    final words = role.toLowerCase().split('_').join(' ');
    return words.isEmpty ? '' : words[0].toUpperCase() + words.substring(1);
  }

  /// "up 12 d", "up 5 h", "up 40 min".
  static String uptimeLabel(int sec) {
    if (sec >= 2 * 86400) return '${sec ~/ 86400} d';
    if (sec >= 2 * 3600) return '${sec ~/ 3600} h';
    return '${(sec / 60).ceil()} min';
  }

  List<double> _series(num? Function(NodeReadingRow) f) => [
        for (final r in readings)
          if (f(r) case final v?) v.toDouble()
      ];

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final battery = _series((r) => r.batteryPct);
    final volts = _series((r) => r.voltage);
    final temp = _series((r) => r.temperatureC);
    final hum = _series((r) => r.humidityPct);
    final press = _series((r) => r.pressureHpa);
    final alt = _series((r) => r.altitudeM);
    final busy = _series((r) => r.channelUtilPct);
    final air = _series((r) => r.airUtilTxPct);
    final up = _series((r) => r.uptimeSec);
    final sats = _series((r) => r.satellites);

    final tiles = <Widget>[
      if (battery.isNotEmpty || volts.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-battery'),
          icon: battery.isEmpty
              ? Icons.bolt
              : battery.last > 100
                  ? Icons.power
                  : battery.last >= 60
                      ? Icons.battery_full
                      : battery.last >= 25
                          ? Icons.battery_4_bar
                          : Icons.battery_alert,
          colour: battery.isEmpty || battery.last >= 60
              ? c.ok
              : battery.last >= 25
                  ? c.fix
                  : c.danger,
          label: 'Battery',
          value: battery.isEmpty
              ? '${volts.last.toStringAsFixed(2)} V'
              : battery.last > 100
                  ? 'Powered'
                  : '${battery.last.round()}%',
          sub: battery.isNotEmpty && volts.isNotEmpty
              ? '${volts.last.toStringAsFixed(2)} V'
              : null,
          series: battery.where((b) => b <= 100).toList(),
        ),
      if (temp.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-temperature'),
          icon: Icons.thermostat,
          colour: c.display,
          label: 'Temperature',
          value: imperial
              ? '${(temp.last * 9 / 5 + 32).round()} °F'
              : '${temp.last.toStringAsFixed(1)} °C',
          series: temp,
        ),
      if (hum.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-humidity'),
          icon: Icons.water_drop_outlined,
          colour: c.display,
          label: 'Humidity',
          value: '${hum.last.round()}%',
          series: hum,
        ),
      if (press.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-pressure'),
          icon: Icons.speed,
          colour: c.display,
          label: 'Pressure',
          value: '${press.last.round()} hPa',
          series: press,
        ),
      if (alt.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-altitude'),
          icon: Icons.terrain,
          colour: c.display,
          label: 'Altitude',
          value: imperial
              ? '${(alt.last * 3.28084).round()} ft'
              : '${alt.last.round()} m',
        ),
      if (busy.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-channel'),
          icon: Icons.graphic_eq,
          // The firmware's own "be polite" limit is 25 %.
          colour: busy.last > 25 ? c.fix : c.ok,
          label: 'Channel busy',
          value: '${busy.last.toStringAsFixed(busy.last < 10 ? 1 : 0)}%',
          bar: (busy.last / 50).clamp(0.0, 1.0),
          series: busy,
        ),
      if (air.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-airtime'),
          icon: Icons.cell_tower,
          colour: air.last > 10 ? c.fix : c.ok,
          label: 'Its airtime',
          value: '${air.last.toStringAsFixed(air.last < 10 ? 1 : 0)}%',
          bar: (air.last / 20).clamp(0.0, 1.0),
        ),
      if (up.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-uptime'),
          icon: Icons.schedule,
          colour: c.silkscreen,
          label: 'Running for',
          value: uptimeLabel(up.last.round()),
        ),
      if (sats.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-satellites'),
          icon: Icons.satellite_alt,
          colour: c.silkscreen,
          label: 'Satellites',
          value: '${sats.last.round()}',
        ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      // Three across where there is room (iPad, the side panel), else two.
      final cols =
          box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 520
              ? 3
              : 2;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        key: const ValueKey('node-reading-tiles'),
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    });
  }
}

/// One reading as a little LCD window: label and icon, the value big,
/// a trend line (3+ readings) or a second value, an optional level bar.
/// [colour] carries the meaning (ok / needs a look / bad).
class _Tile extends StatelessWidget {
  final IconData icon;
  final Color colour;
  final String label;
  final String value;
  final String? sub;

  /// 0..1: a level bar under the value.
  final double? bar;

  /// A small line of the values over time, drawn from 3 points.
  final List<double> series;

  const _Tile({
    super.key,
    required this.icon,
    required this.colour,
    required this.label,
    required this.value,
    this.sub,
    this.bar,
    this.series = const [],
  });

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    // On the pale Bright LCD the status colours are inked darker.
    final ink = dark ? colour : Color.lerp(colour, c.lcdText, 0.3)!;
    return Semantics(
      label: label,
      value: [value, if (sub != null) sub!].join(', '),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
        decoration: BoxDecoration(
          color: c.lcdBackground,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: c.lcdEdge, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: c.lcdTextDim),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PanelText.silkscreen(context, color: c.lcdTextDim)
                          .copyWith(fontSize: 10, letterSpacing: 1.4)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Text(value,
                        style: PanelText.forNumber(
                            PanelText.value(context, size: 22, color: ink),
                            value)),
                  ),
                ),
                if (sub != null && series.length < 3) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(sub!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PanelText.forNumber(
                              PanelText.silkscreen(context, color: c.lcdTextDim)
                                  .copyWith(fontSize: 12, letterSpacing: 0.6),
                              sub!)),
                    ),
                  ),
                ],
                if (series.length >= 3) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 52,
                    height: 22,
                    child: CustomPaint(painter: _Spark(series, c.lcdText)),
                  ),
                ],
              ],
            ),
            if (bar != null) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(1),
                child: SizedBox(
                  height: 5,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: c.lcdSegmentOff),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: bar!.clamp(0.0, 1.0),
                        child: ColoredBox(color: ink),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Spark extends CustomPainter {
  final List<double> v;
  final Color colour;
  _Spark(this.v, this.colour);

  @override
  void paint(Canvas canvas, Size size) {
    var lo = v.first, hi = v.first;
    for (final x in v) {
      if (x < lo) lo = x;
      if (x > hi) hi = x;
    }
    final span = hi - lo == 0 ? 1.0 : hi - lo;
    final path = Path();
    for (var i = 0; i < v.length; i++) {
      final x = size.width * i / (v.length - 1);
      final y = size.height - (v[i] - lo) / span * size.height;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_Spark old) => old.v != v || old.colour != colour;
}

/// Seven dots, filled up to how many relays a packet passed: [minHops] in
/// the strong colour, up to [maxHops] lighter (a node heard by short and
/// long routes).
class HopDots extends StatelessWidget {
  final int minHops, maxHops;
  const HopDots({super.key, required this.minHops, required this.maxHops});

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Row(
      key: const ValueKey('node-hop-dots'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 7; i++)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: Icon(
              i <= maxHops ? Icons.circle : Icons.circle_outlined,
              size: 14,
              color: i <= minHops
                  ? c.lampOn
                  : i <= maxHops
                      ? c.lampOn.withValues(alpha: 0.45)
                      : c.keyEdge,
              semanticLabel: i == 1 ? '$minHops to $maxHops of 7 hops' : null,
            ),
          ),
      ],
    );
  }
}
