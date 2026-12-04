// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// OWNER: package B (Live screen shell).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../../services/gps_service.dart';
import '../../services/live/live_alert.dart' show liveClockProvider;
import '../../services/live/live_mode.dart';
import '../panel/panel.dart';
import '../widgets/connection_banner.dart';
import 'live_details_sheet.dart';
import 'shell/live_node_entry.dart';

/// The read-only mode line at the top of the Live screen, one strip of
/// panel face: the REC lamp and time recorded, the mode word (SURVEY /
/// LINK TEST; the chosen mode while idle), the Bluetooth and GPS lamps,
/// then each connected node as mesh tag + range setting + name
/// ([liveModeLineProvider]). Never a control for the mode: a node entry
/// opens that node's sheet (main node: switch / disconnect) and with no
/// node the entry is the CONNECT A NODE key.
///
/// Layout: the first row never wraps (the lamps keep their place, the
/// mode word scales down at a huge text size); each node takes a row of
/// its own (its name ellipsised, its range setting never), so a second
/// node adds one row and a 320 pt phone at text 1.3 still fits.
class LiveModeLine extends ConsumerWidget {
  const LiveModeLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final line = ref.watch(liveModeLineProvider);
    final second = line.second;
    return DecoratedBox(
      key: const ValueKey('live-mode-line'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.faceTop, c.face],
        ),
        border: Border(bottom: BorderSide(color: c.edge, width: 1.5)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 10, 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatusRow(line: line),
              LayoutBuilder(builder: (context, box) {
                if (second == null) return const ConnectionBanner();
                LiveNodeEntry secondEntry({required bool chevron}) =>
                    LiveNodeEntry(
                      key: const ValueKey('live-node-second'),
                      node: second,
                      shortTag: true,
                      chevron: chevron,
                      status: second.ready
                          ? null
                          : second.link == RadioConnectionState.disconnected
                              ? 'link lost'
                              : 'connecting…',
                      // The second node's link and name are in the details.
                      onTap: () => LiveDetailsSheet.show(context,
                          focus: LiveDetailsFocus.nodes),
                      semanticHint: 'Opens the details',
                    );
                // Two nodes share the line when both fit whole (a phone
                // held upright at normal text), each given room in
                // proportion to what it says; else a row each.
                const gap = 14.0;
                final main = line.main;
                final needA = main == null
                    ? 160.0
                    : LiveNodeEntry(node: main, shortTag: true, chevron: false)
                        .naturalWidth(context);
                final needB = secondEntry(chevron: false).naturalWidth(context);
                if (needA + needB + gap <= box.maxWidth) {
                  return Row(children: [
                    Flexible(
                        flex: needA.round(),
                        fit: FlexFit.tight,
                        child: const ConnectionBanner(
                            shortTag: true, chevron: false)),
                    const SizedBox(width: gap),
                    Flexible(
                        flex: needB.round(),
                        fit: FlexFit.tight,
                        child: secondEntry(chevron: false)),
                  ]);
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const ConnectionBanner(shortTag: true),
                    secondEntry(chevron: true),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

/// REC lamp + time · mode word · BT and GPS lamps.
class _StatusRow extends ConsumerWidget {
  const _StatusRow({required this.line});
  final LiveModeLineData line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final rec = line.recording;
    final nodes = line.nodes;
    // Bluetooth: every node's link up = lit; one connecting = amber;
    // one down while recording = red; nothing connected while idle = off.
    final links = [for (final n in nodes) n.link];
    final mainLink = ref.watch(meshLinkStateProvider).valueOrNull;
    if (nodes.isEmpty && mainLink != null) links.add(mainLink);
    final allUp =
        links.isNotEmpty && links.every((l) => l == RadioConnectionState.ready);
    final anyDown = links.isEmpty ||
        links.any((l) => l == RadioConnectionState.disconnected);
    final (bool btOn, Color? btColour, String btSpoken) = allUp
        ? (true, c.ok, 'connected')
        : anyDown
            ? (rec, rec ? c.danger : null, rec ? 'link lost' : 'not connected')
            : (true, c.fix, 'connecting');

    final gps = ref.watch(gpsStatusProvider).valueOrNull?.status;
    final (bool gpsOn, Color? gpsColour, String gpsSpoken) = switch (gps) {
      GpsStatus.fix => (true, c.ok, 'fix'),
      GpsStatus.searching => (true, c.fix, 'searching'),
      GpsStatus.off || GpsStatus.denied => (
          rec,
          rec ? c.danger : null,
          gps == GpsStatus.off ? 'location off' : 'not allowed'
        ),
      _ => (false, null, 'not started'),
    };

    final modeStyle = PanelText.legend(context, size: 14)
        .copyWith(letterSpacing: 2.2, height: 1.1);
    // On a narrow line the lit lamp and the time say "recording"; the
    // REC word gives its room to the mode word.
    final roomy = MediaQuery.sizeOf(context).width >=
        MediaQuery.textScalerOf(context).scale(360);
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(22),
      child: Row(
        children: [
          Semantics(
            label: rec ? 'Recording' : 'Not recording',
            excludeSemantics: true,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _RecDot(on: rec),
              if (!rec || roomy) ...[
                const SizedBox(width: 6),
                Text('REC',
                    style: PanelText.silkscreen(context,
                            color: rec ? c.legend : c.silkscreen)
                        .copyWith(
                            fontSize: 10.5,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w700)),
              ],
              if (rec && line.startedAt != null) ...[
                const SizedBox(width: 6),
                _Elapsed(line: line),
              ],
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(line.modeWord,
                    key: const ValueKey('live-mode-word'),
                    maxLines: 1,
                    semanticsLabel:
                        line.mode == StartMode.survey ? 'Survey' : 'Link test',
                    style: modeStyle),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Lamp(
              key: const ValueKey('live-lamp-bt'),
              label: 'BT',
              on: btOn,
              color: btColour,
              semanticValue: 'Bluetooth $btSpoken'),
          const SizedBox(width: 9),
          Lamp(
              key: const ValueKey('live-lamp-gps'),
              label: 'GPS',
              on: gpsOn,
              color: gpsColour,
              semanticValue: 'GPS $gpsSpoken'),
        ],
      ),
    );
  }
}

/// The REC lamp: red while recording (the usual recording sign), dark
/// otherwise.
class _RecDot extends StatelessWidget {
  const _RecDot({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Container(
      key: const ValueKey('live-rec-lamp'),
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? c.danger : c.lampOff,
        border: Border.all(color: on ? c.danger : c.screwSlot, width: 1),
        boxShadow: on
            ? [
                BoxShadow(
                    color: c.danger.withValues(alpha: 0.55), blurRadius: 6)
              ]
            : null,
      ),
    );
  }
}

/// Time recorded, ticking once a second while it shows.
class _Elapsed extends ConsumerStatefulWidget {
  const _Elapsed({required this.line});
  final LiveModeLineData line;

  @override
  ConsumerState<_Elapsed> createState() => _ElapsedState();
}

class _ElapsedState extends ConsumerState<_Elapsed> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(liveClockProvider)();
    final text = widget.line.elapsedLabel(now) ?? '';
    return Text(text,
        key: const ValueKey('live-elapsed'),
        maxLines: 1,
        style: PanelText.value(context, size: 14)
            .copyWith(letterSpacing: 0.6, height: 1.1));
  }
}
