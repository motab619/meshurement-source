// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../providers.dart';
import '../../services/last_radio.dart';
import '../../services/radio_roles.dart';
import '../../utils/platform_text.dart';
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';
import 'session_radios.dart';

/// Settings → My nodes: one row per node the app remembers as the base or
/// the mobile, each with "Forget" (tester 2026-11-14: no way to remove a
/// node, the way a known Wi-Fi network or Bluetooth item can be removed).
/// Forgetting only clears what the app remembers: the role, the Bluetooth
/// id it reconnects to and the last-connected entry. The node's settings
/// and its backups are untouched.
class MyNodesTiles extends ConsumerWidget {
  const MyNodesTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = ref.watch(radioRolesProvider);
    // Rebuild the link lamps when the Bluetooth link changes.
    ref.watch(meshLinkStateProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final role in RadioRole.values)
          if (roles.nodeOf(role) case final num?)
            _RememberedNodeTile(role: role, nodeNum: num),
        for (final relay in roles.relays) _RelayNodeTile(relay: relay),
      ],
    );
  }
}

class _RememberedNodeTile extends ConsumerWidget {
  final RadioRole role;
  final int nodeNum;
  const _RememberedNodeTile({required this.role, required this.nodeNum});

  String get _roleName => role == RadioRole.base ? 'Base node' : 'Mobile node';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radio = ref.read(meshRadioProvider);
    return FutureBuilder<Node?>(
      future: ref.read(databaseProvider).getNodeByMeshId(nodeNum),
      builder: (context, snap) {
        final label = radioIdentityLabel(nodeNum,
            dbNode: snap.data, live: radio.nodes[nodeNum]);
        return _NodeCard(
          key: ValueKey('my-node-${role.name}'),
          title: _roleName,
          tag: role == RadioRole.base ? 'Base' : 'Mobile',
          label: label,
          nodeNum: nodeNum,
          forget: PanelTextKey(
            key: ValueKey('forget-node-${role.name}'),
            label: 'Forget',
            onPressed: () => _forget(context, ref, label),
          ),
        );
      },
    );
  }

  Future<void> _forget(
      BuildContext context, WidgetRef ref, String label) async {
    final messenger = ScaffoldMessenger.of(context);
    if (ref.read(sessionManagerProvider).activeSession != null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('A session is recording. End it before forgetting '
              'a node.')));
      return;
    }
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Forget this ${_roleName.toLowerCase()}?'),
        content: Text(
          '$label\n\n'
          'The app stops treating it as your ${_roleName.toLowerCase()} and '
          'no longer reconnects to it. Its settings and its backups stay as '
          'they are; to undo what Node Setup changed, use Node backups '
          'first.\n\n'
          'The phone keeps its own Bluetooth pairing: to remove that too, '
          'forget the node in ${PlatformText.bluetoothDevices}.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              key: const ValueKey('forget-node-confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Forget')),
        ],
      ),
    );
    if (sure != true) return;
    final roles = ref.read(radioRolesProvider);
    final radio = ref.read(meshRadioProvider);
    final deviceId = roles.deviceOf(role);
    final connectedToIt = radio.myNodeId == nodeNum;
    await LastRadio(ref.read(sharedPreferencesProvider)).forget(deviceId);
    await roles.clearNode(nodeNum);
    if (connectedToIt) {
      try {
        await radio.disconnect();
      } catch (e) {
        print('Forget node: disconnect failed: $e');
      }
    }
    messenger.showSnackBar(SnackBar(content: Text('Forgot $label')));
  }
}

/// A relay of the test mesh (Node Setup → Relay nodes). Forgetting it only
/// drops it from the app: the node keeps its test settings and stays on the
/// "Put the test mesh back" list.
class _RelayNodeTile extends ConsumerWidget {
  final RelayNode relay;
  const _RelayNodeTile({required this.relay});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radio = ref.read(meshRadioProvider);
    return FutureBuilder<Node?>(
      future: ref.read(databaseProvider).getNodeByMeshId(relay.nodeNum),
      builder: (context, snap) {
        final label = radioIdentityLabel(relay.nodeNum,
            dbNode: snap.data, live: radio.nodes[relay.nodeNum]);
        return _NodeCard(
          key: ValueKey('my-node-relay-${relay.nodeNum}'),
          title: 'Relay node ${relay.index}',
          tag: 'Relay',
          label: label,
          nodeNum: relay.nodeNum,
          forget: PanelTextKey(
            key: ValueKey('forget-node-relay-${relay.nodeNum}'),
            label: 'Forget',
            onPressed: () => _forget(context, ref, label),
          ),
        );
      },
    );
  }

  Future<void> _forget(
      BuildContext context, WidgetRef ref, String label) async {
    final messenger = ScaffoldMessenger.of(context);
    if (ref.read(sessionManagerProvider).activeSession != null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('A session is recording. End it before forgetting '
              'a node.')));
      return;
    }
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forget this relay node?'),
        content: Text(
          '$label\n\n'
          'The app stops treating it as a relay of your test mesh. The node '
          'keeps its test settings and keeps relaying until you put it '
          'back: Node Setup → Put the test mesh back.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              key: const ValueKey('forget-relay-confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Forget')),
        ],
      ),
    );
    if (sure != true) return;
    await ref.read(radioRolesProvider).removeRelay(relay.nodeNum);
    messenger.showSnackBar(SnackBar(content: Text('Forgot $label')));
  }
}

/// One remembered node as a small LCD card: its role tag and name above,
/// the display with its identity, firmware (when it is the connected
/// node) and a LINK lamp, and the Forget key.
class _NodeCard extends ConsumerWidget {
  const _NodeCard({
    super.key,
    required this.title,
    required this.tag,
    required this.label,
    required this.nodeNum,
    required this.forget,
  });

  final String title;
  final String tag;
  final String label;
  final int nodeNum;
  final Widget forget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radio = ref.read(meshRadioProvider);
    final linked = radio.myNodeId == nodeNum && radio.isReady;
    final fw = linked ? radio.capabilities.firmwareVersion : '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(panelGutter, 10, panelGutter, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Expanded(
              child: Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PanelTag(tag),
                  Text(title, style: panelRowTitle(context)),
                ],
              ),
            ),
            forget,
          ]),
          const SizedBox(height: 6),
          LcdReadout(
            lines: [
              LcdLine('Node', label),
              if (fw.isNotEmpty) LcdLine('FW', fw),
            ],
            lamps: [
              Lamp(
                label: 'Link',
                on: linked,
                semanticValue: linked ? 'connected' : 'not connected',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
