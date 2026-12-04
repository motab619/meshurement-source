// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers.dart';
import '../../panel/panel.dart';
import 'go_to_compass.dart' show formatGoToDistance;
import 'guided_styles.dart';

/// What the person chose on the risk sheet.
enum RiskChoice {
  /// "Change base from here": the sheet is marked as seen.
  changeHere,

  /// "I'll walk to it instead": the Bluetooth path.
  walkInstead,
}

/// Whether the full risk sheet has been read on this phone.
bool riskSheetSeen(WidgetRef ref) =>
    ref.read(sharedPreferencesProvider).getBool(guidedRiskSeenKey) ?? false;

/// "Changing the base from here" (design §5). The checkbox gates the
/// primary key. Resolves null when dismissed. [reminder] shows the same
/// sheet from the ⓘ later: the checkbox is pre-ticked.
Future<RiskChoice?> showRiskSheet(
  BuildContext context, {
  required String targetName,
  required double? baseDistanceM,
  bool reminder = false,
}) {
  return showModalBottomSheet<RiskChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: PanelColors.of(context).face,
    builder: (_) => RiskSheet(
      targetName: targetName,
      baseDistanceM: baseDistanceM,
      reminder: reminder,
    ),
  );
}

/// The sheet: what happens, a CAUTION note on what can go wrong, a NOTE on
/// what the app does about it, the checkbox and the two keys.
class RiskSheet extends ConsumerStatefulWidget {
  const RiskSheet({
    super.key,
    required this.targetName,
    required this.baseDistanceM,
    this.reminder = false,
  });

  final String targetName;
  final double? baseDistanceM;
  final bool reminder;

  @override
  ConsumerState<RiskSheet> createState() => _RiskSheetState();
}

class _RiskSheetState extends ConsumerState<RiskSheet> {
  late bool _canReach = widget.reminder;

  Future<void> _confirm() async {
    await ref.read(sharedPreferencesProvider).setBool(guidedRiskSeenKey, true);
    if (mounted) Navigator.of(context).pop(RiskChoice.changeHere);
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final p = PanelText.body(context).copyWith(fontSize: 14);
    final bold = p.copyWith(fontWeight: FontWeight.w700, color: c.legend);
    final distance = formatGoToDistance(widget.baseDistanceM);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('REMOTE CHANGE', style: context.guidedCaption),
            const SizedBox(height: 4),
            Text('Changing the base from here', style: context.guidedTitle),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(style: p, children: [
                const TextSpan(
                    text: 'The app will tell the base node to switch to '),
                TextSpan(text: widget.targetName, style: bold),
                const TextSpan(
                    text: ', then switch your node to match. The base '
                        'restarts to do it.'),
              ]),
            ),
            const SizedBox(height: 12),
            PanelNote(
              key: const ValueKey('risk-caution'),
              kind: PanelNoteKind.caution,
              title: 'Caution · what can go wrong',
              text: "If the base restarts on a setting your node can't reach "
                  "from here, you'll have to walk to the base and fix it in "
                  'Node Setup. The base is $distance away right now.',
            ),
            const SizedBox(height: 12),
            const PanelNote(
              title: 'What the app does to keep you safe',
              text: "Saves the base's settings first · changes the base first "
                  'and your node second · listens for the base for two '
                  'minutes on the new setting · if the base stays silent, '
                  'puts your node back and stops with directions to the '
                  'base.',
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              key: const ValueKey('risk-check'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: c.accent,
              checkColor: c.onAccent,
              value: _canReach,
              onChanged: (v) {
                GuidedHaptics.tap();
                setState(() => _canReach = v ?? false);
              },
              title: Text('I can get to the base if I need to',
                  style: PanelText.body(context, color: c.legend)
                      .copyWith(fontSize: 15)),
            ),
            const SizedBox(height: 4),
            GuidedKey(
              'Change base from here',
              tall: true,
              onPressed: _canReach ? _confirm : null,
            ),
            const SizedBox(height: 10),
            GuidedGhostKey(
              "I'll walk to it instead",
              onPressed: () =>
                  Navigator.of(context).pop(RiskChoice.walkInstead),
            ),
          ],
        ),
      ),
    );
  }
}

/// After the sheet has been read once: a one-line CAUTION, "Changing the
/// base from here has a risk ⓘ", the ⓘ reopening the sheet.
class RiskReminderLine extends StatelessWidget {
  const RiskReminderLine({super.key, required this.onInfo});

  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.accentInk.withValues(alpha: 0.07),
        border: Border(left: BorderSide(color: c.accentInk, width: 3)),
      ),
      padding: const EdgeInsets.only(left: 11),
      child: Row(
        children: [
          Text('CAUTION',
              style: PanelText.silkscreen(context, color: c.accentInk)
                  .copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2)),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Changing the base from here has a risk',
                style: PanelText.body(context)),
          ),
          IconButton(
            tooltip: 'What can go wrong?',
            icon: Icon(Icons.info_outline, size: 20, color: c.display),
            onPressed: onInfo,
          ),
        ],
      ),
    );
  }
}
