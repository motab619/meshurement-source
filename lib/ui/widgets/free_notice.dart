// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/retired_prefs.dart';
import '../../utils/app_info.dart';

const manageSubscriptionsUrl = 'https://apps.apple.com/account/subscriptions';
const appleRefundUrl = 'https://reportaproblem.apple.com';

Future<void> _openUrl(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// Once, after the update, to someone whose old yearly plan or free trial
/// was still running on this phone: everything is free, cancel it. Apple
/// doesn't tell them and the app can't cancel for them.
Future<void> maybeShowFreeNotice(
    BuildContext context, SharedPreferences prefs) async {
  final until = freeNoticeUntil(prefs);
  if (until == null) return;
  await markFreeNoticeShown(prefs);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      key: const ValueKey('free-notice'),
      title: const Text('${AppInfo.displayName} is free now'),
      content: SingleChildScrollView(
        child: Text(
          'Everything that was in ${AppInfo.displayName} Pro is now free for '
          "everyone, so you don't need your subscription any more.\n\n"
          'Its current period ends on ${DateFormat.yMMMd().format(until)}. '
          "To make sure it doesn't renew, open your subscriptions and cancel "
          'it if it is still on. Thank you for supporting the app.',
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('free-notice-refund'),
          onPressed: () => _openUrl(appleRefundUrl),
          child: const Text('Ask Apple for a refund'),
        ),
        TextButton(
          key: const ValueKey('free-notice-ok'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
        FilledButton(
          key: const ValueKey('free-notice-manage'),
          onPressed: () {
            Navigator.of(context).pop();
            _openUrl(manageSubscriptionsUrl);
          },
          child: const Text('Open subscriptions'),
        ),
      ],
    ),
  );
}
