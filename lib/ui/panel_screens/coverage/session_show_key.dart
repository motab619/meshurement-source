// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../panel/panel.dart';

/// A session row's square LED key: lit = shown on the map (or, with
/// [danger], picked for Move / Delete). A 48 px target; null [onChanged]
/// is disabled. Reads as a checkbox to VoiceOver.
class SessionShowKey extends StatelessWidget {
  const SessionShowKey({
    super.key,
    required this.on,
    required this.onChanged,
    required this.semanticLabel,
    this.danger = false,
  });

  final bool on;
  final ValueChanged<bool>? onChanged;
  final String semanticLabel;

  /// Picking for deletion: the LED lights red.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final enabled = onChanged != null;
    return Semantics(
      checked: on,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Material(
          color: on ? c.keyFaceSelected : c.keyFace,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: BorderSide(
                color: on ? (danger ? c.danger : c.accent) : c.keyEdge,
                width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? () => onChanged!(!on) : null,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  KeyLed(on: on, color: danger ? c.danger : null),
                  const SizedBox(height: 4),
                  Text(danger ? 'PICK' : 'SHOW',
                      style: PanelText.silkscreen(context)
                          .copyWith(fontSize: 8.5, letterSpacing: 1.2)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
