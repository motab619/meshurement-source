// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers.dart';
import '../../services/privacy_settings.dart';
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';
import '../widgets/ai_analysis_card.dart' show showAiConsentSheet;
import '../widgets/export_dialog.dart' show exportPrivacyNote;
import '../widgets/info_button.dart';
import 'pro_paywall_screen.dart' show privacyPolicyUrl;

/// Settings → Privacy: every choice about what leaves the phone, in one
/// place. The switches are the same prefs the features read.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(privacyProvider);
    final notifier = ref.read(privacyProvider.notifier);
    final aiAvailable = ref.watch(aiAnalysisAvailableProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: PanelPage(
        children: [
          PanelSection(
            title: 'Privacy',
            right: 'On this phone',
            dividers: false,
            children: [
              Gutter(Text(
                'Your signal data, routes and node details stay on this '
                'phone. '
                'These are the only things that can leave it, and you '
                'choose each one.',
                style: PanelText.body(context).copyWith(fontSize: 14),
              )),
            ],
          ),
          PanelSection(
            title: 'Sent to other servers',
            children: [
              PanelSwitchRow(
                title: 'Map tiles',
                titleWidget: _titleWithInfo(
                    context,
                    'Map tiles',
                    'Inside the United States and parts of Alaska, the map '
                        '(streets, hillshade and contour lines) comes from '
                        'our own tile server on Amazon CloudFront. It keeps '
                        'no logs: no record of your IP address or of which '
                        'map areas you view. Elsewhere, and for any tile our '
                        'server doesn\'t have, tiles come from '
                        'OpenStreetMap\'s servers, which see your IP address '
                        'and the area you are viewing, as with any web '
                        'request. Field Report map backgrounds use the same '
                        'tiles. Turn this off and no map background is '
                        'requested at all.'),
                subtitle: 'The tile server '
                    '(${ref.watch(mapTileConfigProvider).tileServersPhrase}) '
                    'sees which map area you look at, including the Terrain '
                    'map\'s hillshade. Off: no basemap is requested.',
                value: s.mapTiles,
                onChanged: notifier.setMapTiles,
              ),
              PanelSwitchRow(
                title: 'Ground height lookups',
                titleWidget: _titleWithInfo(
                    context,
                    'Ground height lookups',
                    'Coordinates of your measurement points (and so your '
                        'base) go to Open Topo Data, a public elevation '
                        'service (not our map server), to look up ground '
                        'height for the terrain-aware estimate and '
                        'line-of-sight profile. Heights already looked up '
                        'stay on the phone.'),
                subtitle: 'Your measurement points (and so your base) go '
                    'to Open Topo Data for ground heights. Heights looked '
                    'up stay on the phone.',
                value: s.terrain,
                onChanged: notifier.setTerrain,
              ),
              if (aiAvailable)
                PanelSwitchRow(
                  title: 'AI helpers',
                  titleWidget: _titleWithInfo(
                      context,
                      'AI helpers',
                      'Two uses. Analyze (Pro): a numbers-only summary of a '
                          'comparison, test result or Survey (signal levels, '
                          'counts, rig names; a Survey\'s node names, never '
                          'where they are). Planning a test: the sentence you '
                          'type. Each goes to our server and on to Anthropic '
                          'only when you tap Analyze, or type a request and '
                          'tap Next. No positions, node ids or keys. On '
                          'iPhone with Pro, an app check (Apple App Attest) '
                          'and your purchase record go to our server only, '
                          'to confirm the request. Off: test requests are '
                          'read on the phone.'),
                  subtitle: 'A numbers-only summary (Analyze, Pro) or the '
                      'test request you type goes to our server and '
                      'Anthropic, only when you tap. No positions, node ids '
                      'or keys.',
                  value: s.aiConsent,
                  onChanged: (on) => _setAi(context, notifier, on),
                ),
            ],
          ),
          const PanelSection(
            title: 'Stays under your control',
            children: [
              PanelRow(
                icon: Icons.ios_share,
                title: 'Exports',
                subtitle:
                    'Exports only go where you send them. $exportPrivacyNote',
              ),
              PanelRow(
                icon: Icons.home_outlined,
                title: 'Base location',
                subtitle: 'Chosen per map: open a coverage map, then the menu '
                    '(top right) → Set base location.',
              ),
            ],
          ),
          PanelSection(
            title: 'More',
            footer: 'No ads, analytics or tracking.',
            children: [
              PanelRow(
                icon: Icons.policy_outlined,
                title: 'Privacy policy',
                trailing: Icon(Icons.open_in_new,
                    size: 18, color: PanelColors.of(context).silkscreen),
                onTap: () => launchUrl(Uri.parse(privacyPolicyUrl),
                    mode: LaunchMode.externalApplication),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A switch title with an ⓘ that holds the full wording.
  static Widget _titleWithInfo(
          BuildContext context, String title, String body) =>
      Row(children: [
        Flexible(child: Text(title, style: panelRowTitle(context))),
        InfoButton(title: title, body: body),
      ]);

  Future<void> _setAi(
      BuildContext context, PrivacyNotifier notifier, bool on) async {
    if (on) {
      if (await showAiConsentSheet(context, confirmLabel: 'Allow')) {
        await notifier.setAiConsent(true);
      }
      return;
    }
    await notifier.setAiConsent(false);
    if (!context.mounted) return;
    final clear = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear saved analyses?'),
        content: const Text(
            'AI analysis is off. Delete the answers already saved on this '
            'phone too?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep them')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (clear == true) await notifier.clearAiResults();
  }
}
