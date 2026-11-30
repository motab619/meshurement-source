// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart';
import '../../services/base_logger_providers.dart';
import '../theme/app_theme.dart';

/// Amber card on the Live map when the base logger stopped answering
/// mid-session (test mesh requirements §5): the base node still gives its
/// receipt, so the logger device is off, unplugged or out of Bluetooth
/// range of the base node. Pings carry on as one-way round trips; a pong
/// coming back hides it again.
class LoggerStoppedBanner extends ConsumerWidget {
  const LoggerStoppedBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(loggerStoppedProvider) == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final status = theme.status;
    final fg = status.onWarningContainer;
    return Container(
      key: const ValueKey('logger-stopped-banner'),
      padding: const EdgeInsets.fromLTRB(10, 8, 2, 8),
      decoration: BoxDecoration(
        color: status.warningContainer.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.podcasts, size: 18, color: fg),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Semantics(
              liveRegion: true,
              child: Text(
                'The base logger stopped answering. The base node still '
                'replies, so pings now measure the round trip only. Check '
                'the device at the base (power, Bluetooth link to the base '
                'node).',
                style: theme.textTheme.bodySmall?.copyWith(color: fg),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('logger-stopped-close'),
            tooltip: 'Close',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close, size: 18, color: fg),
            onPressed: () =>
                ref.read(activeProbeServiceProvider).dismissLoggerStopped(),
          ),
        ],
      ),
    );
  }
}
