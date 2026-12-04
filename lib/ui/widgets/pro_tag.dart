// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../panel/panel.dart';

/// A small "PRO" tag beside a setting or row that needs Pro: the panel
/// kit's boxed tag, in the display colour.
class ProTag extends StatelessWidget {
  const ProTag({super.key, this.color});

  /// Text and border colour; the panel's display colour by default. Pass
  /// the button's foreground when the tag sits on a filled button.
  final Color? color;

  @override
  Widget build(BuildContext context) => PanelTag('Pro', color: color);
}
