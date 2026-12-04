// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart';
import '../../services/airtime_model.dart';
import '../panel/panel.dart';
import '../panel_screens/start/start_kit.dart';
import '../theme/app_theme.dart';

/// Reports older than this are not shown (the radio normally reports every
/// minute, so this means the link or the radio's reporting stopped).
const radioStatsMaxAge = Duration(minutes: 30);

/// "2 min ago" style age for [at] relative to [now].
String formatStatsAge(DateTime at, DateTime now) {
  final s = now.difference(at).inSeconds;
  if (s < 90) return 'just now';
  final m = (s / 60).round();
  if (m < 60) return '$m min ago';
  return '${(m / 60).round()} h ago';
}

/// "Radio: TX 1.2%/h · channel 8% · 2 min ago": what the radio itself
/// measured, next to our own "Air" estimate. Nothing while unknown or
/// stale. The channel figure is amber above
/// [AirtimeModel.channelPoliteLimitPercent].
class RadioStatsReadout extends ConsumerStatefulWidget {
  /// Text colour; the theme's secondary text colour when null.
  final Color? color;
  final double fontSize;

  const RadioStatsReadout({
    super.key,
    this.color,
    this.fontSize = 12,
  });

  @override
  ConsumerState<RadioStatsReadout> createState() => _RadioStatsReadoutState();
}

class _RadioStatsReadoutState extends ConsumerState<RadioStatsReadout> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Keep the "x min ago" text fresh between reports.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(radioChannelStatsProvider).valueOrNull;
    if (stats == null) return const SizedBox.shrink();
    final now = DateTime.now();
    if (now.difference(stats.measuredAt) > radioStatsMaxAge) {
      return const SizedBox.shrink();
    }
    final busy = stats.channelUtilizationPercent >
        AirtimeModel.channelPoliteLimitPercent;
    final theme = Theme.of(context);
    final style = theme.readout.value.copyWith(
      color: widget.color ?? theme.colorScheme.onSurfaceVariant,
      fontSize: widget.fontSize,
      fontWeight: FontWeight.w400,
    );
    return Tooltip(
      message: 'Measured by your node\'s radio: how much of the last hour it '
          'transmitted (everything it sends, not just pings) and how busy '
          'the channel was over the last minute'
          '${busy ? ' (high: your node holds back optional traffic)' : ''}',
      child: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text.rich(
          TextSpan(style: style, children: [
            TextSpan(
                text: 'Radio: TX '
                    '${stats.airUtilTxPercent.toStringAsFixed(1)}%/h · channel '),
            TextSpan(
              text: '${stats.channelUtilizationPercent.round()}%',
              style: busy
                  ? TextStyle(
                      color: theme.status.warning, fontWeight: FontWeight.bold)
                  : null,
            ),
            TextSpan(text: ' · ${formatStatsAge(stats.measuredAt, now)}'),
          ]),
        ),
      ),
    );
  }
}

/// The details sheet's one airtime tile (live view 1.1): our own estimate
/// ("Air x %", last minute), and what the node's radio measured: how much
/// of the last hour it transmitted and how busy the channel was over the
/// last minute (amber above [AirtimeModel.channelPoliteLimitPercent]).
/// The same words and style in a Link test and a Survey. [retriedNote] is
/// added to the estimate's tooltip when pings retried.
class AirtimeChannelTiles extends ConsumerStatefulWidget {
  const AirtimeChannelTiles({super.key, this.retriedNote});

  final String? retriedNote;

  @override
  ConsumerState<AirtimeChannelTiles> createState() =>
      _AirtimeChannelTilesState();
}

class _AirtimeChannelTilesState extends ConsumerState<AirtimeChannelTiles> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = context.status;
    final duty = ref.watch(airtimeDutyProvider).valueOrNull ?? 0;
    final warn = duty > AirtimeModel.warnDuty;
    final stats = ref.watch(radioChannelStatsProvider).valueOrNull;
    final now = DateTime.now();
    final fresh =
        stats != null && now.difference(stats.measuredAt) <= radioStatsMaxAge;
    final busy = fresh &&
        stats.channelUtilizationPercent >
            AirtimeModel.channelPoliteLimitPercent;
    final pct = (duty * 100).toStringAsFixed(1);

    Widget tile(
            {required Key key,
            required String label,
            required String value,
            required String caption,
            required String tip,
            Color? color}) =>
        Tooltip(
          message: tip,
          child: Semantics(
            label: '$label: $value, $caption',
            excludeSemantics: true,
            child: StatTile(
              key: key,
              tile: ReadoutTile(
                  label: label, value: value, valueColor: color, lcd: true),
              caption: caption,
              captionColor: color,
            ),
          ),
        );

    return Column(
      key: const ValueKey('details-airtime'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatTileGrid(tiles: [
          tile(
            key: const ValueKey('details-air'),
            label: 'Air',
            value: '$pct %',
            caption: warn ? 'high, last minute' : 'last minute',
            color: warn ? status.warning : null,
            tip: 'Airtime of your node\'s radio over the last minute (our '
                'estimate)${warn ? ' (high: pings may be throttled)' : ''}'
                '${widget.retriedNote == null ? '' : '. Note: ${widget.retriedNote}'}',
          ),
          tile(
            key: const ValueKey('details-radio-tx'),
            label: 'Radio TX',
            value:
                fresh ? '${stats.airUtilTxPercent.toStringAsFixed(1)} %' : '—',
            caption: fresh ? 'last hour' : 'not reported yet',
            tip: 'Measured by your node\'s radio: how much of the last hour '
                'it transmitted (everything it sends, not just pings)',
          ),
          tile(
            key: const ValueKey('details-channel'),
            label: 'Channel',
            value: fresh ? '${stats.channelUtilizationPercent.round()} %' : '—',
            caption: fresh
                ? (busy ? 'busy, last minute' : 'in use, last minute')
                : 'not reported yet',
            color: busy ? status.warning : null,
            tip: 'Measured by your node\'s radio: how busy the channel was '
                'over the last minute'
                '${busy ? ' (high: your node holds back optional traffic)' : ''}',
          ),
        ]),
        if (fresh)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Radio TX and Channel measured by your node\'s radio, '
              '${formatStatsAge(stats.measuredAt, now)}.',
              style:
                  PanelText.body(context, color: PanelColors.of(context).muted)
                      .copyWith(fontSize: 12),
            ),
          ),
      ],
    );
  }
}
