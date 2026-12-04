// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import 'panel.dart';

/// Every kit widget in realistic states, composed like the approved
/// reference (mode panel + pre-drive procedure) plus a recording panel.
/// Not shown in the app; rendered by test/panel/panel_gallery_test.dart.
class PanelGallery extends StatefulWidget {
  const PanelGallery({super.key, this.scrollable = true});

  /// Off for rendering the whole gallery to one image.
  final bool scrollable;

  @override
  State<PanelGallery> createState() => _PanelGalleryState();
}

class _PanelGalleryState extends State<PanelGallery> {
  int _mode = 0;

  @override
  Widget build(BuildContext context) {
    final panels = [
      _modePanel(),
      _procedurePanel(),
      _recordingPanel(),
      _linkTestPanel(),
    ];
    final body = LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 900) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Wrap(
            spacing: 24,
            runSpacing: 24,
            children: [
              for (final p in panels) SizedBox(width: 440, child: p),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < panels.length; i++) ...[
              if (i > 0) const SizedBox(height: 20),
              panels[i],
            ],
          ],
        ),
      );
    });
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: widget.scrollable
          ? SingleChildScrollView(child: SafeArea(child: body))
          : body,
    );
  }

  Widget _gutter(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: panelGutter),
        child: child,
      );

  Widget _modePanel() {
    return PanelSurface(
      headerLeft: 'Meshurement',
      headerRight: 'Node · Live',
      footer: 'Select a mode, then follow the checklist',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _gutter(const LcdReadout(
            big: '906.875',
            bigUnit: 'MHz',
            lines: [
              LcdLine('Node', 'MeshTest Mobile'),
              LcdLine('Ch', 'MeshTest · Short Fast'),
            ],
            lamps: [
              Lamp(label: 'BLE', on: true),
              Lamp(label: 'GPS', on: true),
            ],
            child: SMeter(value: 0.32),
          )),
          const SizedBox(height: 16),
          _gutter(const Silkscreen('Mode')),
          const SizedBox(height: 10),
          _gutter(PanelKeyRow(keys: [
            PanelKey(
              legend: 'F1',
              title: 'Survey',
              description: 'Map a mesh. Drive and log every node you hear.',
              selected: _mode == 0,
              onPressed: () => setState(() => _mode = 0),
            ),
            PanelKey(
              legend: 'F2',
              title: 'Link test',
              description:
                  'Test your own link. Base and mobile, private channel.',
              selected: _mode == 1,
              onPressed: () => setState(() => _mode = 1),
            ),
          ])),
          const SizedBox(height: 12),
          _gutter(PanelKeySecondary(
            legend: 'F3',
            title: 'Compare two setups',
            tag: 'Pro',
            onPressed: () {},
          )),
        ],
      ),
    );
  }

  Widget _procedurePanel() {
    return PanelSurface(
      headerLeft: 'Survey',
      headerRight: 'Procedure 1 · Pre-drive',
      footer: 'Step 2 must read OK before recording',
      footerCentered: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProcedureList(steps: [
            const ProcedureStep(
              number: '1',
              label: 'Node connected',
              status: 'OK',
              statusKind: ProcedureStatus.ok,
              subtitle: 'MeshTest Mobile over Bluetooth',
            ),
            ProcedureStep(
              number: '2',
              label: 'Channel',
              status: 'Fix',
              statusKind: ProcedureStatus.fix,
              subtitle: "On your private channel. It can't hear the mesh.",
              action: PanelButton(
                label: 'Switch to public mesh',
                onPressed: () {},
              ),
            ),
            const ProcedureStep(
              number: '3',
              label: 'GPS fix',
              status: 'OK',
              statusKind: ProcedureStatus.ok,
              subtitle: 'Accuracy 5 m',
            ),
            const ProcedureStep(
              number: '4',
              label: 'Map',
              status: 'New',
              subtitle: 'Drive 2026-11-27, or continue an earlier one',
            ),
            const ProcedureStep(
              number: '5',
              label: 'Base beacon',
              status: 'Wait',
              statusKind: ProcedureStatus.wait,
            ),
          ]),
          const SizedBox(height: 16),
          _gutter(const PanelNote(
            text: 'Survey only listens, and sends a trace route when the '
                'mesh goes quiet.',
          )),
          const SizedBox(height: 18),
          _gutter(RecKey(
            legend: 'Rec',
            label: 'Start drive',
            onPressed: () {},
          )),
        ],
      ),
    );
  }

  Widget _recordingPanel() {
    return PanelSurface(
      headerLeft: 'Link test',
      headerRight: 'Rec 00:42:17',
      footer: 'Base node MeshTest Base · !a3f29c1d',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _gutter(const LcdReadout(
            big: '+14',
            bigUnit: 'dB margin',
            lines: [
              LcdLine('Band', 'Good'),
              LcdLine('Back', 'SNR -3.5 · RSSI -112'),
            ],
            lamps: [
              Lamp(label: 'Base', on: true),
              Lamp(label: 'GPS', on: true),
              Lamp(label: 'Relay', on: false),
            ],
            child: SMeter.margin(marginDb: 14),
          )),
          const SizedBox(height: 14),
          _gutter(const Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              Lamp(label: 'Rec', on: true),
              Lamp(label: 'Base heard', on: true),
              Lamp(label: 'Out of range', on: false),
            ],
          )),
          const SizedBox(height: 16),
          _gutter(const Silkscreen('Session')),
          const SizedBox(height: 10),
          _gutter(LayoutBuilder(builder: (context, box) {
            final cols =
                box.maxWidth < MediaQuery.textScalerOf(context).scale(300)
                    ? 2
                    : 3;
            const gap = 8.0;
            final w = (box.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final t in const [
                  ReadoutTile(
                      label: 'Round trips',
                      value: '41',
                      unit: '/ 48',
                      bar: 41 / 48),
                  ReadoutTile(label: 'Distance', value: '3.8', unit: 'mi'),
                  ReadoutTile(label: 'Beacons', value: '112'),
                  ReadoutTile(
                      label: 'Air',
                      value: '4.1',
                      unit: '%',
                      bar: 0.164,
                      lcd: true),
                  ReadoutTile(label: 'Farthest', value: '2.2', unit: 'mi'),
                  ReadoutTile(label: 'First try', value: '86', unit: '%'),
                ])
                  SizedBox(width: w, child: t),
              ],
            );
          })),
          const SizedBox(height: 16),
          _gutter(const PanelNote(
            kind: PanelNoteKind.caution,
            text: 'The base hasn\'t answered for 2 minutes. Keep driving: it '
                'counts as no margin here.',
          )),
          const SizedBox(height: 18),
          _gutter(RecKey(
            legend: 'Stop',
            label: 'End session',
            kind: RecKeyKind.danger,
            onPressed: () {},
          )),
        ],
      ),
    );
  }

  Widget _linkTestPanel() {
    return PanelSurface(
      headerLeft: 'Link test',
      headerRight: 'Procedure 2 · Setup',
      screws: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ProcedureList(steps: [
            ProcedureStep(
              number: '1',
              label: 'Base node',
              status: 'OK',
              statusKind: ProcedureStatus.ok,
              subtitle: 'MeshTest Base, set up 2 days ago',
            ),
            ProcedureStep(
              number: '2',
              label: 'Mobile node GPS sharing over Bluetooth',
              status: '2 of 3',
              subtitle: 'Long labels wrap before the leader.',
            ),
          ]),
          const SizedBox(height: 16),
          _gutter(const PanelNote(
            kind: PanelNoteKind.warning,
            text: 'Applying writes new settings to both nodes. A backup is '
                'made first.',
          )),
          const SizedBox(height: 16),
          _gutter(const Silkscreen('Keys', hairline: true)),
          const SizedBox(height: 10),
          _gutter(PanelKeyRow(keys: [
            const PanelKey(
              legend: 'F4',
              title: 'Trace',
              description: 'Needs a relay node.',
            ),
            PanelKey(
              legend: 'F5',
              title: 'Logger',
              description: 'Answer pings from the base.',
              trailing: const PanelTag('Free'),
              onPressed: () {},
            ),
          ])),
          const SizedBox(height: 14),
          _gutter(RecKey(
            label: 'Apply to both nodes',
            kind: RecKeyKind.neutral,
            onPressed: () {},
          )),
          const SizedBox(height: 10),
          _gutter(const RecKey(label: 'Start session')),
        ],
      ),
    );
  }
}
