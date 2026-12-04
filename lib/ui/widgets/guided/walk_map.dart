// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers.dart';
import '../../../services/guided/plan_models.dart';
import '../../../services/radio_roles.dart' show RadioRole;
import '../../../utils/link_margin.dart';
import '../../live/elements/live_words.dart';
import '../../live/elements/margin_meter.dart';
import '../../live/elements/meter_logic.dart';
import '../../panel/panel.dart';
import '../../../utils/constants.dart';
import '../../theme/app_theme.dart';
import '../base_map_layers.dart';

String _mmss(int sec) {
  final m = sec ~/ 60, s = sec % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

/// "4 S AGO" / "2 MIN AGO" for the display.
String _ago(DateTime? at, DateTime now) {
  if (at == null) return '';
  final d = now.difference(at);
  if (d.inSeconds < 60) return '${d.inSeconds.clamp(0, 59)} s ago';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  return '${d.inHours} h ago';
}

/// The base's state on a walk, as the lamp shows it.
enum WalkBaseLamp {
  /// Answering now.
  heard,

  /// Was heard, has gone quiet (out of range, or no answer for a while).
  lost,

  /// The phone's Bluetooth link to its node is down.
  linkLost,

  /// Not heard yet on this walk.
  waiting,
}

/// How long without an answer before the lamp says LOST when the
/// out-of-range monitor has no verdict yet.
const walkBaseStaleAfter = Duration(seconds: 90);

/// The lamp state from the out-of-range monitor's [range] (the same
/// verdict as the Live map's base bar), else from when the base was last
/// heard. Field test: the old green "Base heard" band stayed green after
/// the base was lost, because the walk's flag only says "heard at least
/// once".
WalkBaseLamp walkBaseLamp({
  required RangeState? range,
  required bool everHeard,
  required DateTime? lastHeard,
  required DateTime now,
}) {
  switch (range) {
    case RangeState.radioLost:
      return WalkBaseLamp.linkLost;
    case RangeState.outOfRange:
      return everHeard || lastHeard != null
          ? WalkBaseLamp.lost
          : WalkBaseLamp.waiting;
    case RangeState.inRange:
      return WalkBaseLamp.heard;
    case RangeState.unknown:
    case null:
      if (lastHeard != null) {
        return now.difference(lastHeard) > walkBaseStaleAfter
            ? WalkBaseLamp.lost
            : WalkBaseLamp.heard;
      }
      return everHeard ? WalkBaseLamp.heard : WalkBaseLamp.waiting;
  }
}

/// The walk's display: the live link margin big, an S-meter on the margin
/// scale, the band, SNR and when the base last answered, and a BASE lamp
/// that goes to LOST when the base stops answering (the "I can't see real
/// time signal strength" complaint from the field). Live values come from
/// the providers the Live map's signal readout uses, read-only: the latest
/// direct packet from the base node, else the walk's own last SNR.
class WalkLcd extends ConsumerStatefulWidget {
  const WalkLcd({super.key, required this.state, this.now});

  final WalkState state;

  /// Injected by tests; defaults to the clock.
  final DateTime? now;

  @override
  ConsumerState<WalkLcd> createState() => _WalkLcdState();
}

class _WalkLcdState extends ConsumerState<WalkLcd> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // "4 s ago" and the stale check move on their own.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.now == null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final w = widget.state;
    final now = widget.now ?? DateTime.now();
    final radio = ref.watch(meshRadioProvider);
    final scale = MarginScale.of(radio.currentPreset);
    final baseNode = ref.watch(radioRolesProvider).nodeOf(RadioRole.base);
    final live = ref.watch(liveSignalProvider).valueOrNull;
    // Only a direct packet from the base says how the link to it is.
    final fromBase = live != null &&
        baseNode != null &&
        live.sourceNodeId == baseNode &&
        live.hopCount == 0 &&
        !live.viaMqtt &&
        (live.rxSnr != null || live.rxRssi != null);
    var lastHeard = w.baseLastHeardAt;
    if (fromBase && (lastHeard == null || live.timestamp.isAfter(lastHeard))) {
      lastHeard = live.timestamp;
    }
    final snr = fromBase && live.rxSnr != null ? live.rxSnr : w.lastSnr;
    final rssi = fromBase ? live.rxRssi : null;
    final lamp = walkBaseLamp(
      range: ref.watch(rangeStateProvider).valueOrNull,
      everHeard: w.baseHeard,
      lastHeard: lastHeard,
      now: now,
    );
    final heard = lamp == WalkBaseLamp.heard;
    final margin = heard ? scale.marginDb(snr: snr, rssi: rssi) : null;
    final ago = _ago(lastHeard, now);
    // The big line: the margin (the meter core shared with the Live
    // screen's Link test meter), else the lamp's word.
    final headline = switch (lamp) {
      WalkBaseLamp.heard => null,
      WalkBaseLamp.lost => 'NO REPLY',
      WalkBaseLamp.linkLost => 'NO LINK',
      WalkBaseLamp.waiting => 'LISTENING',
    };
    final (lampLabel, lampColour) = switch (lamp) {
      WalkBaseLamp.heard => ('Base heard', null),
      WalkBaseLamp.lost => ('Base lost', c.danger),
      WalkBaseLamp.linkLost => ('Link lost', c.danger),
      WalkBaseLamp.waiting => ('Waiting', null),
    };
    final snrText = heard && snr != null
        ? 'SNR ${snr >= 0 ? '+' : '-'}${snr.abs().toStringAsFixed(1)} dB'
        : null;
    final baseText = switch (lamp) {
      WalkBaseLamp.heard => ago.isEmpty ? 'Base heard' : 'Base heard $ago',
      WalkBaseLamp.lost => ago.isEmpty ? 'Base quiet' : 'Base last heard $ago',
      WalkBaseLamp.linkLost => 'Base: no link',
      WalkBaseLamp.waiting => 'Base not heard yet',
    };
    final lcd = Semantics(
      liveRegion: true,
      container: true,
      child: LiveLcdWindow(
        key: ValueKey('walk-lcd-${lamp.name}'),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: MarginMeter(
          marginDb: margin,
          headline: headline,
          unit: 'dB margin',
          numberSize: 32,
          freshness: heard && lastHeard != null
              ? meterFreshness(now.difference(lastHeard))
              : MeterFreshness.fresh,
          status: baseText,
          statusRight: snrText,
          semanticLabel: [
            if (margin != null)
              'Link margin ${spokenMargin(margin)}'
            else
              headline!.toLowerCase(),
            baseText,
            if (snrText != null) snrText,
          ].join('. '),
          trailing: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Lamp(
                label: lampLabel,
                on: lamp != WalkBaseLamp.waiting,
                color: lampColour,
                semanticValue: switch (lamp) {
                  WalkBaseLamp.heard => 'answering',
                  WalkBaseLamp.lost => 'not answering',
                  WalkBaseLamp.linkLost => 'Bluetooth link down',
                  WalkBaseLamp.waiting => 'not heard yet',
                },
              ),
              const SizedBox(height: 4),
              const Lamp(label: 'Rec', on: true),
            ],
          ),
        ),
      ),
    );
    final note = switch (lamp) {
      WalkBaseLamp.lost => const PanelNote(
          key: ValueKey('walk-lost-note'),
          kind: PanelNoteKind.caution,
          text: "The base isn't answering here. Keep going: this stretch "
              'counts as no margin.'),
      WalkBaseLamp.linkLost => const PanelNote(
          key: ValueKey('walk-link-note'),
          kind: PanelNoteKind.warning,
          text: 'The Bluetooth link to your node is down. Nothing is '
              'recorded until it reconnects.'),
      _ => null,
    };
    if (note == null) return lcd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [lcd, const SizedBox(height: 10), note],
    );
  }
}

/// Four readouts: ELAPSED / PLANNED / ROUTE MATCH / PINGS, two by two
/// when the window is narrow.
class WalkHud extends StatelessWidget {
  const WalkHud({super.key, required this.state, this.probeLabel = 'PINGS'});

  final WalkState state;

  /// "PINGS" on Meshtastic, "LINK CHECKS" on MeshCore.
  final String probeLabel;

  @override
  Widget build(BuildContext context) {
    final match = state.routeMatchPct;
    final tiles = [
      ReadoutTile(label: 'Elapsed', value: _mmss(state.elapsedSec)),
      ReadoutTile(label: 'Planned', value: _mmss(state.plannedSec)),
      ReadoutTile(
        label: 'Route match',
        value: match == null ? '—' : '${match.round()}',
        unit: match == null ? null : '%',
      ),
      ReadoutTile(
          label: probeLabel,
          value: '${state.pingsAnswered}/${state.pingsSent}'),
    ];
    return LayoutBuilder(builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final four = (box.maxWidth - 24) / 4 >= scaler.scale(78);
      // No IntrinsicHeight: a tile's label measures itself with a
      // LayoutBuilder. The tiles carry the same two lines, so they line up.
      Widget row(List<Widget> ts) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < ts.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: ts[i]),
              ],
            ],
          );
      if (four) return row(tiles);
      return Column(
        children: [
          row(tiles.sublist(0, 2)),
          const SizedBox(height: 8),
          row(tiles.sublist(2)),
        ],
      );
    });
  }
}

/// The walk's map: this walk's track as a 3 px ink line, the ghost route
/// (first pass) as a dashed cyan line, the base as an orange diamond with
/// "BASE", my position cyan, and a small legend. Follows the walker; a pan
/// or zoom pauses that for [resumeFollowAfter] (or until the locate button),
/// like the Live map. TestFlight 2026-11-10: following stopped for good
/// after any touch, e.g. a page scroll that started on the map.
class WalkMap extends StatefulWidget {
  const WalkMap({
    super.key,
    required this.state,
    this.base,
    this.height = 300,
  });

  /// How long a pan or zoom keeps the map where the walker put it.
  static const resumeFollowAfter = Duration(seconds: 15);

  final WalkState state;

  /// Where the base stands (the map's base location), if known.
  final LatLng? base;
  final double height;

  @override
  State<WalkMap> createState() => _WalkMapState();
}

class _WalkMapState extends State<WalkMap> {
  final _controller = MapController();
  bool _follow = true;
  Timer? _resume;

  List<LatLng> get _all => [
        ...widget.state.ghostRoute,
        ...widget.state.track,
        if (widget.base != null) widget.base!,
      ];

  LatLng? get _me =>
      widget.state.track.isNotEmpty ? widget.state.track.last : null;

  @override
  void didUpdateWidget(WalkMap old) {
    super.didUpdateWidget(old);
    final me = _me;
    final was = old.state.track.isNotEmpty ? old.state.track.last : null;
    if (_follow && me != null && me != was) _centre(me);
  }

  void _centre(LatLng p) {
    try {
      _controller.move(p, _controller.camera.zoom);
    } catch (_) {
      // Not laid out yet.
    }
  }

  /// The person moved the map: stop following for a while.
  void _pause() {
    _resume?.cancel();
    _resume = Timer(WalkMap.resumeFollowAfter, _followAgain);
    if (_follow) setState(() => _follow = false);
  }

  void _followAgain() {
    _resume?.cancel();
    if (!mounted) return;
    setState(() => _follow = true);
    if (_me case final me?) _centre(me);
  }

  @override
  void dispose() {
    _resume?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chrome = theme.mapChrome;
    final points = _all;
    final me = widget.state.track.isNotEmpty ? widget.state.track.last : null;
    final distinct = points.toSet();
    final ink = scheme.onSurface;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        ),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                interactionOptions: northUpInteraction,
                initialCenter: me ??
                    widget.base ??
                    const LatLng(
                        AppConstants.defaultMapLat, AppConstants.defaultMapLon),
                initialZoom: 16,
                initialCameraFit: distinct.length >= 2
                    ? CameraFit.coordinates(
                        coordinates: points,
                        padding: const EdgeInsets.all(28),
                        maxZoom: 18,
                      )
                    : null,
                onPositionChanged: (_, hasGesture) {
                  if (hasGesture) _pause();
                },
              ),
              children: [
                const BaseMapLayers(),
                if (widget.state.ghostRoute.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: widget.state.ghostRoute,
                        color: scheme.secondary.withValues(alpha: 0.75),
                        strokeWidth: 4,
                        pattern: StrokePattern.dashed(segments: const [8, 7]),
                      ),
                    ],
                  ),
                if (widget.state.track.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: widget.state.track,
                        color: ink,
                        strokeWidth: 3,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    if (widget.base != null)
                      Marker(
                        point: widget.base!,
                        width: 72,
                        height: 24,
                        alignment: Alignment.centerRight,
                        child: _BaseDiamond(
                            color: scheme.primary,
                            label: ink,
                            bg: scheme.surface),
                      ),
                    if (me != null)
                      Marker(
                        point: me,
                        width: 22,
                        height: 22,
                        child: _MyDot(color: scheme.secondary),
                      ),
                  ],
                ),
              ],
            ),
            if (!_follow && me != null)
              Positioned(
                right: 8,
                bottom: 8,
                child: Material(
                  color: chrome.overlay,
                  shape: const CircleBorder(),
                  child: IconButton(
                    key: const ValueKey('walk-map-follow'),
                    tooltip: 'Follow me',
                    icon: Icon(Icons.my_location, color: scheme.secondary),
                    onPressed: _followAgain,
                  ),
                ),
              ),
            // Tile credit always visible (OSM tile policy), not behind the
            // attribution button's tap.
            const Positioned(
              right: 8,
              top: 8,
              child: MapCreditChip(),
            ),
            Positioned(
              left: 10,
              right: 60,
              bottom: 10,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: chrome.overlay,
                    border: Border.all(color: chrome.hairline),
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _LegendLine(
                          color: ink,
                          label: 'this walk',
                          fg: chrome.onOverlayMuted),
                      if (widget.state.ghostRoute.isNotEmpty) ...[
                        _LegendLine(
                            color: scheme.secondary,
                            label: 'walk 1 (follow it)',
                            fg: chrome.onOverlayMuted),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendLine extends StatelessWidget {
  const _LegendLine(
      {required this.color, required this.label, required this.fg});

  final Color color, fg;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 14, height: 3, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(label, style: TextStyle(fontSize: 12, color: fg)),
          ),
        ],
      );
}

/// Orange diamond with "BASE" to its right.
class _BaseDiamond extends StatelessWidget {
  const _BaseDiamond(
      {required this.color, required this.label, required this.bg});

  final Color color, label, bg;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(width: 12, height: 12, color: color),
          ),
          const SizedBox(width: 8),
          Text(
            'BASE',
            style: TextStyle(
              fontFamily: ReadoutStyles.monoFamily,
              fontSize: 11,
              color: label,
              shadows: [Shadow(color: bg, blurRadius: 3)],
            ),
          ),
        ],
      );
}

/// My position: a cyan dot with a soft halo.
class _MyDot extends StatelessWidget {
  const _MyDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.25), shape: BoxShape.circle),
          ),
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ],
      );
}
