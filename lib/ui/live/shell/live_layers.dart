// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers.dart';
import '../../../services/appearance.dart';
import '../../../services/live/live_mode.dart' show StartMode;
import '../../../services/privacy_settings.dart';
import '../../../utils/constants.dart';
import '../../../utils/link_margin.dart';
import '../../../utils/map_tiles.dart';
import '../../../utils/signal_color_mapper.dart';
import '../../panel/panel.dart';
import '../../panel_screens/live/live_chrome.dart';
import '../../widgets/base_map_layers.dart' show prefMapLayersOpened;
import '../../widgets/network/network_map_layers.dart';
import '../../widgets/network/network_providers.dart';
import '../../widgets/network/network_summary_card.dart' show setNetworkDensity;
import '../../widgets/signal_legend.dart';

// The Live map's one layers key (live view 1.1): map style and
// appearance, the Survey's Signal / + Density choice and the colour key,
// all behind one tap. The map itself keeps only a small folded key
// (Settings → Display → "Show color key on the Live map").

/// What the Live map is drawing, for the layers sheet and the key.
class LiveLayersContext {
  const LiveLayersContext({
    required this.mode,
    this.networkMapId,
    this.hasRelayedDot = false,
  });

  /// The mode of the recording, or the one chosen while idle.
  final StartMode mode;

  /// The Survey's map, while one records (cells and density).
  final int? networkMapId;

  /// A relayed (small) dot is on the Link test map.
  final bool hasRelayedDot;
}

/// The map's layers key: a panel key with the layers glyph, labelled
/// LAYERS until it has been opened once ([prefMapLayersOpened]).
class LiveLayersKey extends ConsumerStatefulWidget {
  const LiveLayersKey({super.key, required this.layers});
  final LiveLayersContext layers;

  @override
  ConsumerState<LiveLayersKey> createState() => _LiveLayersKeyState();
}

class _LiveLayersKeyState extends ConsumerState<LiveLayersKey> {
  Future<void> _open() async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(prefMapLayersOpened) != true) {
      unawaited(prefs.setBool(prefMapLayersOpened, true));
      setState(() {});
    }
    await showLiveLayersSheet(context, widget.layers);
  }

  @override
  Widget build(BuildContext context) {
    final labelled =
        ref.read(sharedPreferencesProvider).getBool(prefMapLayersOpened) !=
            true;
    return LiveHardKey(
      key: const ValueKey('live-layers'),
      semanticLabel: 'Map layers and color key',
      tooltip: 'Map layers',
      minSize: 56,
      padding: labelled
          ? const EdgeInsets.symmetric(horizontal: 12)
          : EdgeInsets.zero,
      onPressed: _open,
      child: labelled
          ? const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.layers_outlined),
              SizedBox(width: 6),
              Text('LAYERS'),
            ])
          : const Icon(Icons.layers_outlined),
    );
  }
}

/// The layers sheet: MAP (style, appearance; while map tiles are on),
/// SURVEY CELLS (Signal / + Density, a Survey recording) and COLOR KEY.
Future<void> showLiveLayersSheet(
        BuildContext context, LiveLayersContext layers) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PanelColors.of(context).face,
      builder: (_) => _LayersSheet(layers: layers),
    );

class _LayersSheet extends ConsumerWidget {
  const _LayersSheet({required this.layers});
  final LiveLayersContext layers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tiles = ref.watch(mapTilesEnabledProvider);
    final config = ref.watch(mapTileConfigProvider);
    final style = config.effectiveStyle(ref.watch(mapStyleProvider));
    final appearance = ref.watch(appearanceProvider);
    final mapId = layers.networkMapId;
    final survey = layers.mode == StartMode.survey;
    final report = mapId == null
        ? null
        : ref.watch(networkReportProvider(mapId)).valueOrNull;
    final density =
        ref.watch(networkDensityOnProvider) &&
            (report?.densityAvailable ?? false);
    final data = mapId == null
        ? null
        : ref.watch(networkMapDataProvider(mapId)).valueOrNull;

    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          key: const ValueKey('live-layers-sheet'),
          padding: const EdgeInsets.fromLTRB(panelGutter, 18, panelGutter, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (tiles) ...[
                const Silkscreen('Map'),
                const SizedBox(height: 8),
                if (config.terrainAvailable) ...[
                  _Choices(children: [
                    for (final s in MapStyle.values)
                      _Choice(
                        key: ValueKey('layers-style-${s.name}'),
                        label: s.label,
                        selected: s == style,
                        onTap: () => ref.read(mapStyleProvider.notifier).set(s),
                      ),
                  ]),
                  const SizedBox(height: 8),
                ],
                _Choices(children: [
                  for (final a in Appearance.values)
                    _Choice(
                      key: ValueKey('appearance-${a.name}'),
                      label: a.label,
                      selected: a == appearance,
                      onTap: () => ref.read(appearanceProvider.notifier).set(a),
                    ),
                ]),
                const SizedBox(height: 18),
              ],
              if (survey && mapId != null && (report?.densityUseful ?? false)) ...[
                const Silkscreen('Survey cells'),
                const SizedBox(height: 8),
                NetworkDensityToggle(
                  density: density,
                  locked: !(report?.proAvailable ?? false),
                  onChanged: (on) =>
                      setNetworkDensity(context, ref, report, on),
                ),
                const SizedBox(height: 18),
              ],
              const Silkscreen('Color key'),
              const SizedBox(height: 8),
              if (survey)
                NetworkLegend(
                  // As the old on-map key: which shape is which when both
                  // meshes are on the map, and the faint earlier drives.
                  meshes: data?.meshes ?? const [],
                  hasEarlier: (data?.earlierCells.isNotEmpty ?? false) &&
                      mapId != null &&
                      ref.watch(networkFilterProvider(mapId)) == null,
                  density: density,
                  blue: ref.watch(networkDensityBlueProvider),
                  densityMax: report?.density.maxCount ?? 0,
                  hasRoute:
                      report?.combined.coverage.segments.isNotEmpty ?? false,
                )
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: SignalLegend(showRelayedNote: layers.hasRelayedDot),
                ),
              const SizedBox(height: 10),
              Text(
                survey
                    ? 'Round marks are Meshtastic nodes, diamonds MeshCore; '
                        'the colour is the link margin.'
                    : 'Each dot is a reading where you were; its colour is '
                        'the link margin.',
                style: PanelText.body(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: children);
}

/// One choice key: an LED and a word, the selected one lit with a
/// neutral face (no alarm colour for "selected").
class _Choice extends StatelessWidget {
  const _Choice(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? c.keyFaceSelected : c.keyFace,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
                color: selected ? c.legend : c.keyEdge,
                width: selected ? 2 : 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            KeyLed(on: selected),
            const SizedBox(width: 8),
            Text(label.toUpperCase(),
                style: PanelText.legend(context, size: 12)
                    .copyWith(letterSpacing: 1.2)),
          ]),
        ),
      ),
    );
  }
}

/// The folded colour key on the map: the four band swatches; one tap
/// opens the layers sheet with the whole key in words. Shown only while the Settings switch "Show color key on
/// the Live map" is on (on by default) and something is drawn.
class LiveMapKeyChip extends ConsumerWidget {
  const LiveMapKeyChip({super.key, required this.layers});
  final LiveLayersContext layers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final rssi = layers.mode == StartMode.linkTest &&
        ref
                .read(sharedPreferencesProvider)
                .getString(AppConstants.prefColorMetric) ==
            'rssi';
    return Semantics(
      button: true,
      label: 'Color key: strong, good, weak, below limit. Opens the map '
          'layers.',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('live-map-key'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showLiveLayersSheet(context, layers),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: LiveStrip(
              padding: const EdgeInsets.fromLTRB(8, 5, 6, 5),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('KEY',
                    style: PanelText.silkscreen(context)
                        .copyWith(fontSize: 9.5, letterSpacing: 1.6)),
                const SizedBox(width: 6),
                for (final (i, b) in MarginBand.values.indexed) ...[
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: rssi
                          ? SignalColorMapper.fromRssi(signalLevels[i].$3)
                          : b.colour,
                      shape: layers.mode == StartMode.survey
                          ? BoxShape.rectangle
                          : BoxShape.circle,
                      border: Border.all(color: c.keyEdge, width: 1),
                    ),
                  ),
                  const SizedBox(width: 3),
                ],
                Icon(Icons.chevron_right, size: 16, color: c.silkscreen),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
