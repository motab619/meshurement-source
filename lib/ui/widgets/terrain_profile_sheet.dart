// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../providers.dart';
import '../../services/terrain/elevation_source.dart';
import '../../services/terrain/geo.dart';
import '../../services/terrain/los_verdict.dart';
import '../../services/terrain/path_loss_model.dart';
import '../../services/terrain/terrain_profile.dart';
import '../../services/terrain/terrain_settings.dart';
import '../theme/app_theme.dart';
import 'terrain_profile_chart.dart';
import '../../utils/user_errors.dart';
import '../panel/panel.dart';
import '../panel_screens/coverage/coverage_panel_parts.dart';

/// A measured reading (for "measured -104 dBm here").
class ProfileReading {
  const ProfileReading(this.point, {this.rssi, this.snr});
  final LatLng point;
  final int? rssi;
  final double? snr;
}

/// Closest reading within [maxM] metres of [target] that has a value.
ProfileReading? nearestReading(
  LatLng target,
  Iterable<ProfileReading> readings, {
  double maxM = 50,
}) {
  ProfileReading? best;
  var bestD = maxM;
  for (final r in readings) {
    if (r.rssi == null && r.snr == null) continue;
    final d = greatCircleDistanceM(target, r.point);
    if (d <= bestD) {
      bestD = d;
      best = r;
    }
  }
  return best;
}

/// Opens the line-of-sight profile sheet from [base] to [target].
Future<void> showTerrainProfileSheet(
  BuildContext context, {
  required LatLng base,
  required LatLng target,
  List<ProfileReading> readings = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: PanelColors.of(context).face,
    builder: (_) => TerrainProfileSheet(
      base: base,
      target: target,
      readings: readings,
    ),
  );
}

/// Bottom sheet: terrain cross-section, verdict, distance, predicted loss
/// and the nearest measurement.
class TerrainProfileSheet extends ConsumerStatefulWidget {
  const TerrainProfileSheet({
    super.key,
    required this.base,
    required this.target,
    this.readings = const [],
  });

  final LatLng base;
  final LatLng target;
  final List<ProfileReading> readings;

  @override
  ConsumerState<TerrainProfileSheet> createState() =>
      _TerrainProfileSheetState();
}

class _TerrainProfileSheetState extends ConsumerState<TerrainProfileSheet> {
  late final TerrainSettings _settings;
  late final double _freq;
  TerrainProfile? _profile;
  String? _error; // user-facing
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _settings = TerrainSettings.load(ref.read(sharedPreferencesProvider));
    _freq = ref.read(meshRadioProvider).regionFrequencyMHz;
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await TerrainProfile.build(
        ref.read(elevationSourceProvider),
        widget.base,
        widget.target,
        frequencyMHz: _freq,
        baseHeightM: _settings.baseHeightM,
        mobileHeightM: _settings.mobileHeightM,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
        if (profile == null) _error = 'No elevation data for this path';
      });
    } on ElevationQuotaExceeded {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Daily terrain data limit reached — try again tomorrow '
            '(areas you have already viewed still work)';
      });
    } on ElevationDisabled {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = ElevationDisabled.userMessage;
      });
    } on ElevationUnavailable {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Terrain data unavailable offline';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userMessage(e, doing: 'loading the terrain profile');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = theme.status;
    final c = PanelColors.of(context);
    final distance = greatCircleDistanceM(widget.base, widget.target);
    final profile = _profile;
    final verdict = profile == null ? null : LosVerdictRules.evaluate(profile);
    final prediction = PathLossModel(frequencyMHz: _freq)
        .predict(distanceM: distance, profile: profile);
    final measured = nearestReading(widget.target, widget.readings);
    final ready = !_loading && _error == null;

    final verdictColor = switch (verdict?.kind) {
      LosKind.clear => status.ok,
      LosKind.partial => status.warning,
      LosKind.blocked => status.danger,
      null => status.muted,
    };
    final (distValue, distUnit) = _distParts(distance);

    return PanelSheetBody(
      title: 'Line of sight',
      right: 'Modelled',
      children: [
        if (_loading)
          SizedBox(
            height: 190,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: c.display),
                  const SizedBox(height: 12),
                  Text('Fetching terrain…', style: PanelText.body(context)),
                ],
              ),
            ),
          )
        else if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: PanelNote(
                kind: PanelNoteKind.caution,
                title: 'No profile',
                text: _error!),
          )
        else ...[
          TerrainProfileChart(
            profile: profile,
            baseHeightM: _settings.baseHeightM,
            mobileHeightM: _settings.mobileHeightM,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: KeyLed(on: true, color: verdictColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  verdict!.text,
                  style: PanelText.legend(context,
                      size: 14.5, color: verdictColor),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        ReadoutGrid(
          minTileWidth: 90,
          tiles: [
            ReadoutTile(label: 'Distance', value: distValue, unit: distUnit),
            if (ready) ...[
              ReadoutTile(
                  label: 'Predicted loss',
                  value: '${prediction.totalLossDb.round()}',
                  unit: 'dB'),
              ReadoutTile(
                  label: 'Predicted RSSI',
                  value: '${prediction.rssiDbm.round()}',
                  unit: 'dBm'),
            ],
            if (measured != null)
              ReadoutTile(
                label: 'Measured here',
                value: measured.rssi != null
                    ? '${measured.rssi}'
                    : measured.snr!.toStringAsFixed(1),
                unit: measured.rssi != null ? 'dBm' : 'dB SNR',
                lcd: true,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          [
            if (ready && prediction.diffractionDb > 0.5)
              'Loss includes ${prediction.diffractionDb.round()} dB of '
                  'terrain; uncalibrated.',
            'Antennas ${_settings.baseHeightM.toStringAsFixed(1)} m (base) '
                'and ${_settings.mobileHeightM.toStringAsFixed(1)} m (you) '
                'above ground · ${_freq.round()} MHz · from public terrain '
                'data, not measured.',
          ].join(' '),
          style: PanelText.body(context, color: c.muted).copyWith(fontSize: 12),
        ),
      ],
    );
  }

  static (String, String) _distParts(double m) =>
      m >= 1000 ? ((m / 1000).toStringAsFixed(2), 'km') : ('${m.round()}', 'm');
}
