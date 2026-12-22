// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../demo/demo_mode.dart';
import '../../providers.dart';
import '../../services/diag_log.dart';
import '../../utils/map_tiles.dart';
import '../protocol_text.dart';
import 'onboarding/welcome_flow.dart';
import '../../utils/user_errors.dart';
import '../../utils/app_info.dart';
import '../widgets/wordmark.dart';
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';

/// About's one line about the website (Andy, 2026-12-15).
const websiteInvite = 'To learn more, give suggestions, or contribute in any '
    'way visit www.${AppInfo.website}';
const websiteUrl = 'https://www.${AppInfo.website}';

const supportUrl = 'https://${AppInfo.website}/support';

const sourceCodeUrl = 'https://github.com/motab619/meshurement-source';
const plateauNerdUrl = 'https://plateaunerd.com';
const osmCopyrightUrl = 'https://www.openstreetmap.org/copyright';

/// Our own mark: US application 50225681 (filed 2026-11-18, pending, so ™
/// and "trademark", never ® until it registers).
const ownTrademarkNotice =
    '${AppInfo.displayName}™ is a trademark of Andy Brunker.';

/// Meshtastic's required notice, word for word from their licensing and
/// trademark page (checked 2026-11-05), plus our no-endorsement line.
/// MeshCore: US application 79451538 by MeshCore Technologies Limited
/// (pending, so ™ and "trademark", never ®; checked 2026-11-11).
const trademarkNotice =
    'Meshtastic® is a registered trademark of Meshtastic LLC. Meshtastic '
    'software components are released under various licenses, see GitHub '
    'for details. No warranty is provided - use at your own risk. This app '
    'is not affiliated with or endorsed by Meshtastic LLC. MeshCore™ is a '
    'trademark of MeshCore Technologies Limited. This app is not affiliated '
    'with or endorsed by MeshCore Technologies Limited.';

/// Adds our NOTICE, the Meshtastic protobuf license and OSM attribution to
/// Flutter's license page (package licenses are added automatically).
/// Call once at startup.
void registerAppLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['${AppInfo.displayName} — third-party notices'],
      await rootBundle.loadString('NOTICE'),
    );
    yield LicenseEntryWithLineBreaks(
      const ['Meshtastic protobufs'],
      'Message definitions from https://github.com/meshtastic/protobufs '
      '(v2.8.2), © Meshtastic LLC, licensed GPL-3.0.\n\n$trademarkNotice\n\n'
      '${await rootBundle.loadString('lib/proto/LICENSE')}',
    );
    yield const LicenseEntryWithLineBreaks(
      ['MeshCore protocol references'],
      'MeshCore support was written from reading these MIT-licensed '
      'projects; no code is copied from them.\n\n'
      'MeshCore firmware, https://github.com/meshcore-dev/MeshCore, '
      '© Scott Powell / rippleradios.com, MIT License.\n'
      'MeshMapper, https://github.com/DaveWoodCom/MeshMapper_Flutter_App, '
      '© MeshMapper, MIT License.\n'
      'meshcore-open, https://github.com/zjs81/meshcore-open, © zjs81, '
      'MIT License.\n\n'
      '$meshCoreCompatibilityNotice',
    );
    yield LicenseEntryWithLineBreaks(
      const ['B612 typeface'],
      await rootBundle.loadString('assets/fonts/OFL-B612.txt'),
    );
    yield LicenseEntryWithLineBreaks(
      const ['Courier Prime typeface'],
      await rootBundle.loadString('assets/fonts/OFL-CourierPrime.txt'),
    );
    yield LicenseEntryWithLineBreaks(
      const ['Fredoka typeface'],
      await rootBundle.loadString('assets/fonts/OFL-Fredoka.txt'),
    );
    yield const LicenseEntryWithLineBreaks(
      ['OpenStreetMap'],
      'Map data © OpenStreetMap contributors, available under the Open '
      'Database License (ODbL) 1.0. $osmCopyrightUrl',
    );
  });
}

/// Who serves map tiles, for the "Your data" paragraph.
String mapTilesPrivacyText(MapTileConfig config) => config.anyRemoteHosted
    ? 'these hosts: our map tile server (CloudFront) inside '
        '${config.regionName ?? 'the covered region'} and '
        'tile.openstreetmap.org elsewhere, for map tiles'
    : 'two hosts: tile.openstreetmap.org for map tiles';

class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key});

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  PackageInfo? _info;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((i) {
      if (mounted) setState(() => _info = i);
    });
  }

  Future<void> _shareDiagnostics() async {
    final path = await DiagLog.instance.path();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (path == null) {
      messenger
          .showSnackBar(const SnackBar(content: Text('Nothing logged yet.')));
      return;
    }
    // iPad (and some iOS versions) need to know where the share sheet
    // pops from; anchor it to this screen.
    final box = context.findRenderObject() as RenderBox?;
    final origin =
        box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      await Share.shareXFiles([XFile(path)],
          subject: '${AppInfo.displayName} diagnostics',
          sharePositionOrigin: origin);
    } catch (e) {
      // A share that silently does nothing is the worst outcome in the
      // field: say what went wrong.
      messenger.showSnackBar(SnackBar(
          content: Text('Couldn\'t open the share sheet. ${userMessage(e)}')));
    }
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  /// Hidden switch for App Review (docs/app-review-notes.md): a long-press
  /// on the app name opens the sample-data demo from the next launch, or
  /// turns it off again. iOS apps can't relaunch themselves, so the user
  /// closes and reopens the app.
  Future<void> _toggleDemoOnLaunch() async {
    final prefs = ref.read(sharedPreferencesProvider);
    final on = prefs.getBool(DemoMode.nextLaunchPref) ?? false;
    final turnOn = !on;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(turnOn ? 'Open the demo?' : 'Leave the demo?'),
        content: Text(turnOn
            ? 'From the next launch the app shows sample data: a pretend '
                'node and recorded sessions. '
                'Nothing is sent over Bluetooth and your own maps are not '
                'touched. Long-press here again to turn it off.'
            : 'From the next launch the app goes back to your own nodes '
                'and maps.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(turnOn ? 'Open demo' : 'Leave demo'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await prefs.setBool(DemoMode.nextLaunchPref, turnOn);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Close the app (swipe it away) and open it again.')));
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final version =
        info == null ? '' : 'Version ${info.version} (${info.buildNumber})';
    final muted = PanelText.body(context, color: PanelColors.of(context).muted)
        .copyWith(fontSize: 12.5);
    final c = PanelColors.of(context);
    Widget open() => Icon(Icons.open_in_new, size: 18, color: c.silkscreen);

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: PanelPage(
        children: [
          PanelSection(
            title: AppInfo.displayName,
            right: info == null ? null : 'v${info.version}',
            dividers: false,
            children: [
              ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: panelGutter),
                title: const Padding(
                  padding: EdgeInsets.only(top: 4, bottom: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wordmark(key: ValueKey('wordmark'), height: 36),
                  ),
                ),
                subtitle: Text(
                  '$version\nMaps how far your LoRa mesh nodes reach.',
                  style: PanelText.body(context),
                ),
                isThreeLine: true,
                onLongPress: _toggleDemoOnLaunch,
              ),
            ],
          ),
          PanelSection(
            title: 'App',
            children: [
              PanelRow(
                icon: Icons.waving_hand_outlined,
                title: 'Show welcome again',
                subtitle: 'What the app does, privacy, node setup',
                onTap: () => showWelcomeFlow(context),
              ),
              PanelRow(
                icon: Icons.checklist_outlined,
                title: 'Show checklist again',
                subtitle: 'The four Get started steps, Results tab',
                onTap: () async {
                  ref.read(checklistHiddenProvider.notifier).state = false;
                  await ref
                      .read(sharedPreferencesProvider)
                      .remove(onboardingChecklistHiddenKey);
                  ref.read(mainTabProvider.notifier).state = 1;
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ),
          PanelSection(
            title: 'Help',
            children: [
              PanelRow(
                key: const ValueKey('about-website'),
                icon: Icons.public,
                title: AppInfo.website,
                subtitle: websiteInvite,
                trailing: open(),
                onTap: () => _open(websiteUrl),
              ),
              PanelRow(
                icon: Icons.help_outline,
                title: 'Support',
                trailing: open(),
                onTap: () => _open(supportUrl),
              ),
              PanelRow(
                icon: Icons.bug_report_outlined,
                title: 'Share diagnostics log',
                subtitle: 'Alerts, GPS, Bluetooth and app state events — no '
                    'positions or keys. Attach it to a bug report.',
                trailing: Icon(Icons.ios_share, size: 18, color: c.silkscreen),
                onTap: _shareDiagnostics,
              ),
              PanelRow(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy policy',
                trailing: open(),
                onTap: () => _open(AppInfo.privacyPolicyUrl),
              ),
            ],
          ),
          PanelSection(
            title: 'Licence',
            right: 'GPL-3.0',
            children: [
              PanelRow(
                icon: Icons.code,
                title: 'Source code',
                subtitle: 'github.com/motab619/meshurement-source (GPL-3.0)',
                trailing: open(),
                onTap: () => _open(sourceCodeUrl),
              ),
              PanelRow(
                icon: Icons.description_outlined,
                title: 'Licenses',
                subtitle: 'Open-source components and notices',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: AppInfo.displayName,
                  applicationVersion: version,
                  applicationLegalese: '© 2026 Andy Brunker (Plateau Nerd). '
                      'Free software under the GNU GPL v3 or later. '
                      'Source: $sourceCodeUrl',
                ),
              ),
              PanelRow(
                icon: Icons.map_outlined,
                title: '© OpenStreetMap contributors',
                subtitle: 'Map data, ODbL',
                trailing: open(),
                onTap: () => _open(osmCopyrightUrl),
              ),
              PanelRow(
                icon: Icons.terrain,
                title: 'Built by Plateau Nerd',
                trailing: open(),
                onTap: () => _open(plateauNerdUrl),
              ),
            ],
          ),
          PanelSection(
            title: 'Your data',
            dividers: false,
            children: [
              Gutter(Text(
                'Your sessions, positions and signal readings stay on this '
                'phone. The app contacts only '
                '${mapTilesPrivacyText(ref.watch(mapTileConfigProvider))} '
                '(this reveals the '
                'area you are viewing), and, only if you turn on Online '
                'terrain data in Settings, api.opentopodata.org for '
                'elevations (this sends coordinates of the map area). '
                'Nothing else is sent anywhere. There is no analytics or '
                'tracking. Data leaves the phone only when you export or '
                'share it yourself.',
                style: PanelText.body(context),
              )),
            ],
          ),
          PanelSection(
            title: 'Notices',
            dividers: false,
            children: [
              Gutter(Text(ownTrademarkNotice,
                  key: const ValueKey('own-trademark'), style: muted)),
              const SizedBox(height: 8),
              Gutter(Text(trademarkNotice, style: muted)),
              const SizedBox(height: 8),
              Gutter(Text(meshCoreCompatibilityNotice, style: muted)),
            ],
          ),
        ],
      ),
    );
  }
}
