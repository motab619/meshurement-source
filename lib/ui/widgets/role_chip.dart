// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../services/radio_roles.dart';
import '../panel/panel.dart';

/// Small "BASE" / "MOBILE" tag: a boxed silkscreen label like the kit's
/// [PanelTag], with the role's icon. The base is orange (connecting the
/// phone to it is usually a mix-up), the mobile in the display colour.
class RoleChip extends StatelessWidget {
  final RadioRole role;

  const RoleChip(this.role, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final base = role == RadioRole.base;
    return PanelIconTag(
      icon: base ? Icons.cell_tower : Icons.directions_walk,
      text: role.label,
      color: base ? c.accentInk : c.display,
    );
  }
}

/// Small "RELAY 1" tag for a relay node of the test mesh.
class RelayChip extends StatelessWidget {
  final RelayNode relay;

  const RelayChip(this.relay, {super.key});

  @override
  Widget build(BuildContext context) => PanelIconTag(
        icon: Icons.alt_route,
        text: relay.label,
        color: PanelColors.of(context).body,
      );
}

/// A boxed silkscreen tag with a small icon before the text (upper-cased).
class PanelIconTag extends StatelessWidget {
  const PanelIconTag({
    super.key,
    required this.text,
    required this.color,
    this.icon,
  });

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 1.2),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                text.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PanelText.silkscreen(context, color: color).copyWith(
                    fontSize: 10,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
