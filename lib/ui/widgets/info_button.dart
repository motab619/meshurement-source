// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../panel/panel.dart';

/// Shows the long explanation behind an ⓘ: a bottom sheet with a title and
/// a scrollable body. [body] is text, or any widget for richer content.
Future<void> showInfoSheet(BuildContext context,
    {required String title, String? body, Widget? child}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: PanelColors.of(context).face,
    builder: (ctx) {
      return SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(panelGutter, 0, panelGutter, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title.toUpperCase(),
                    style: PanelText.legend(ctx, size: 15)),
                const SizedBox(height: 6),
                Container(height: 1, color: PanelColors.of(ctx).hairline),
                const SizedBox(height: 10),
                if (body != null) Text(body, style: PanelText.body(ctx)),
                if (child != null) child,
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// A small ⓘ that opens [showInfoSheet]. Keeps a control's own helper text
/// to one sentence; the rest lives behind it.
class InfoButton extends StatelessWidget {
  final String title;
  final String? body;

  /// Built when the sheet opens (for content that reads providers or the
  /// current choice).
  final WidgetBuilder? builder;

  const InfoButton({super.key, required this.title, this.body, this.builder});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'About $title',
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.info_outline,
          size: 20, color: PanelColors.of(context).silkscreen),
      onPressed: () => showInfoSheet(context,
          title: title,
          body: body,
          child: builder == null ? null : Builder(builder: builder!)),
    );
  }
}
