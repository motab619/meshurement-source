// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../../data/database/app_database.dart';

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
    final scheme = Theme.of(context).colorScheme;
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
              ? Colors.green
              : battery.last >= 25
                  ? Colors.orange
                  : Colors.red,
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
          colour: scheme.primary,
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
          colour: Colors.blue,
          label: 'Humidity',
          value: '${hum.last.round()}%',
          series: hum,
        ),
      if (press.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-pressure'),
          icon: Icons.speed,
          colour: scheme.tertiary,
          label: 'Pressure',
          value: '${press.last.round()} hPa',
          series: press,
        ),
      if (alt.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-altitude'),
          icon: Icons.terrain,
          colour: Colors.brown,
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
          colour: busy.last > 25 ? Colors.orange : Colors.green,
          label: 'Channel busy',
          value: '${busy.last.toStringAsFixed(busy.last < 10 ? 1 : 0)}%',
          bar: (busy.last / 50).clamp(0.0, 1.0),
          series: busy,
        ),
      if (air.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-airtime'),
          icon: Icons.cell_tower,
          colour: air.last > 10 ? Colors.orange : Colors.green,
          label: 'Its airtime',
          value: '${air.last.toStringAsFixed(air.last < 10 ? 1 : 0)}%',
          bar: (air.last / 20).clamp(0.0, 1.0),
        ),
      if (up.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-uptime'),
          icon: Icons.schedule,
          colour: scheme.onSurfaceVariant,
          label: 'Running for',
          value: uptimeLabel(up.last.round()),
        ),
      if (sats.isNotEmpty)
        _Tile(
          key: const ValueKey('reading-satellites'),
          icon: Icons.satellite_alt,
          colour: scheme.onSurfaceVariant,
          label: 'Satellites',
          value: '${sats.last.round()}',
        ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      final w = (box.maxWidth - gap) / 2;
      return Wrap(
        key: const ValueKey('node-reading-tiles'),
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    });
  }
}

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
    final theme = Theme.of(context);
    final dim = theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: colour),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: dim)),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Text(value, style: theme.textTheme.headlineSmall),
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
                        style:
                            theme.textTheme.bodyMedium?.copyWith(color: dim)),
                  ),
                ),
              ],
              if (series.length >= 3) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 56,
                  height: 24,
                  child: CustomPaint(painter: _Spark(series, colour)),
                ),
              ],
            ],
          ),
          if (bar != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: bar,
                minHeight: 6,
                color: colour,
                backgroundColor: theme.colorScheme.outlineVariant,
              ),
            ),
          ],
        ],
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
    final scheme = Theme.of(context).colorScheme;
    return Row(
      key: const ValueKey('node-hop-dots'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 7; i++)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: Icon(
              i <= maxHops ? Icons.circle : Icons.circle_outlined,
              size: 12,
              color: i <= minHops
                  ? scheme.primary
                  : i <= maxHops
                      ? scheme.primary.withValues(alpha: 0.45)
                      : scheme.outline,
              semanticLabel: i == 1 ? '$minHops to $maxHops of 7 hops' : null,
            ),
          ),
      ],
    );
  }
}
