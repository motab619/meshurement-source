// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../providers.dart';
import '../../services/rig_math.dart';
import '../../utils/user_errors.dart';
import '../widgets/empty_state.dart';
import '../layout/window_class.dart';
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';
import '../widgets/network/network_providers.dart';

/// The Nodes list's filter: our own nodes and every node heard outside a
/// network drive, or the strangers heard only on drives (Network Mode), so
/// hundreds of them don't bury the base and mobile.
enum NodeListFilter { mine, drives }

final nodeListFilterProvider =
    StateProvider.autoDispose<NodeListFilter>((ref) => NodeListFilter.mine);

class NodeListScreen extends ConsumerWidget {
  const NodeListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nodesAsync = ref.watch(nodesProvider);
    final driveOnly =
        ref.watch(driveOnlyNodeIdsProvider).valueOrNull ?? const <int>{};
    final filter = ref.watch(nodeListFilterProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Nodes')),
      body: WideColumn(
        child: nodesAsync.when(
          data: (all) {
            if (all.isEmpty) {
              return const EmptyState(
                icon: Icons.device_hub_outlined,
                title: 'No nodes heard yet',
                message:
                    'Connect to your node and the nodes it hears will appear here.',
              );
            }

            // The filter shows once a drive has heard strangers.
            final filtered = driveOnly.isNotEmpty;
            final drives = filter == NodeListFilter.drives && filtered;
            final nodes = !filtered
                ? all
                : [
                    for (final n in all)
                      if (driveOnly.contains(n.id) == drives) n
                  ];
            if (drives) {
              nodes.sort((a, b) => b.lastHeardAt.compareTo(a.lastHeardAt));
            }
            return ListView.builder(
              itemCount: nodes.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (filtered) ...[
                          PanelSelector<NodeListFilter>(
                            key: const ValueKey('node-list-filter'),
                            values: NodeListFilter.values,
                            selected: filter,
                            label: (v) => v == NodeListFilter.mine
                                ? 'My nodes'
                                : 'Heard on drives (${driveOnly.length})',
                            onChanged: (v) => ref
                                .read(nodeListFilterProvider.notifier)
                                .state = v,
                          ),
                          const SizedBox(height: 14),
                        ],
                        Silkscreen(
                            '${nodes.length} node${nodes.length == 1 ? '' : 's'} · tap to name'),
                      ],
                    ),
                  );
                }
                return _NodeTile(node: nodes[index - 1]);
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Text(userMessage(e, doing: 'loading the node list')),
          ),
        ),
      ),
    );
  }
}

class _NodeTile extends ConsumerWidget {
  final Node node;

  const _NodeTile({required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final displayName = node.userLabel?.isNotEmpty == true
        ? node.userLabel!
        : node.longName.isNotEmpty
            ? node.longName
            : shortNodeId(node.nodeId);

    final lastHeard = DateTime.now().difference(node.lastHeardAt);
    final lastHeardStr = lastHeard.inMinutes < 60
        ? '${lastHeard.inMinutes}m ago'
        : lastHeard.inHours < 24
            ? '${lastHeard.inHours}h ago'
            : '${lastHeard.inDays}d ago';

    final c = PanelColors.of(context);
    // The lamp says how fresh: lit (cyan) within 30 min, orange within
    // 2 h, dark after that.
    final fresh = lastHeard.inMinutes < 30;
    final recent = !fresh && lastHeard.inHours < 2;
    final short = node.shortName.isNotEmpty
        ? node.shortName
            .substring(0, node.shortName.length > 4 ? 4 : node.shortName.length)
        : '#';

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        leading: SizedBox(
          width: 52,
          child: Row(children: [
            Semantics(
              label: 'Last heard',
              value: fresh
                  ? 'in the last 30 minutes'
                  : recent
                      ? 'in the last 2 hours'
                      : 'a while ago',
              child: KeyLed(on: fresh || recent, color: fresh ? c.ok : null),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(short.toUpperCase(),
                  style:
                      PanelText.legend(context, size: 11, color: c.silkscreen)),
            ),
          ]),
        ),
        title: Text(displayName, style: panelRowTitle(context)),
        subtitle: Text(
          radioModelName(node.hwModel).isNotEmpty
              ? radioModelName(node.hwModel)
              : 'Unknown',
          style: PanelText.body(context),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PanelReadout(lastHeardStr, color: fresh ? c.display : c.silkscreen),
            IconButton(
              tooltip: 'Edit name',
              icon: Icon(Icons.edit, size: 20, color: c.silkscreen),
              onPressed: () => _showLabelDialog(context, ref, node),
            ),
          ],
        ),
        onTap: () => _showLabelDialog(context, ref, node),
      ),
    );
  }

  void _showLabelDialog(BuildContext context, WidgetRef ref, Node node) {
    final controller = TextEditingController(text: node.userLabel ?? '');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set node label'),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: 'Label',
            hintText: node.longName.isNotEmpty
                ? node.longName
                : shortNodeId(node.nodeId),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await ref
                  .read(databaseProvider)
                  .updateNodeLabel(node.id, controller.text);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
