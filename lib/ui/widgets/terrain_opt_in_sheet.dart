// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../demo/demo_mode.dart';
import '../../services/privacy_settings.dart';
import '../panel/panel.dart';
import '../panel_screens/coverage/coverage_panel_parts.dart';

/// True when terrain elevation may be fetched. When it is off, explains what
/// would be sent and asks; "Turn on" sets the same switch as
/// Settings → Privacy. Demo mode uses synthetic terrain, so never asks.
Future<bool> ensureTerrainOptIn(BuildContext context, WidgetRef ref) async {
  if (DemoMode.enabled || ref.read(privacyProvider).terrain) return true;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: PanelColors.of(context).face,
    builder: (_) => const TerrainOptInSheet(),
  );
  if (ok != true) return false;
  await ref.read(privacyProvider.notifier).setTerrain(true);
  return true;
}

class TerrainOptInSheet extends StatelessWidget {
  const TerrainOptInSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return PanelSheetBody(
      title: 'Look up terrain elevation?',
      children: [
        Text(
            'To draw the ground between two points, the app sends the '
            'coordinates of those points (this can include your base '
            'location) to Open Topo Data, api.opentopodata.org. Nothing else '
            'is sent. Elevations already looked up stay on the phone and '
            'work offline.',
            style: PanelText.body(context)),
        const SizedBox(height: 12),
        const PanelNote(
            text: 'You can switch this off any time in Settings → Privacy.'),
        const SizedBox(height: 18),
        Row(
          children: [
            PanelButton(
              label: 'Not now',
              color: c.silkscreen,
              onPressed: () => Navigator.pop(context, false),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: RecKey(
                label: 'Turn on',
                kind: RecKeyKind.neutral,
                onPressed: () => Navigator.pop(context, true),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
