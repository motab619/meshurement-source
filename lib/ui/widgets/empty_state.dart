// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../panel/panel.dart';

/// The one empty-state pattern, front-panel style: a short manual NOTE
/// (title as its caption, one sentence of what to do) and at most one key
/// under it ([action], usually a [RecKey] or [PanelButton]). Never wider
/// than a phone column. [icon] and [tile] are kept for callers; the panel
/// look draws no icon tile (a tile next to a FAB reads as another
/// button).
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  /// Kept for callers; the note has no icon tile either way.
  final bool tile;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.tile = true,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding:
              EdgeInsets.symmetric(horizontal: 16, vertical: tile ? 32 : 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelNote(title: title, text: message ?? ''),
              if (action != null) ...[
                const SizedBox(height: 16),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
