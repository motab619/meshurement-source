// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../data/radio/radio_types.dart';
import '../panel/panel.dart';
import '../protocol_text.dart';

/// Small boxed tag naming a radio's protocol in a node list ("MESHCORE").
class ProtocolTag extends StatelessWidget {
  final RadioProtocol protocol;
  const ProtocolTag(this.protocol, {super.key});

  @override
  Widget build(BuildContext context) =>
      PanelTag(protocolLabel(protocol), color: PanelColors.of(context).body);
}
