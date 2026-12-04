// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../demo/demo_mode.dart';
import '../../providers.dart';
import '../theme/app_theme.dart';
import '../widgets/create_map_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/get_started_card.dart';
import '../../data/database/network_queries.dart';
import 'coverage_map_detail_screen.dart';
import 'network_map_detail_screen.dart';
import 'all_drives_screen.dart';
import '../widgets/network/all_drives_providers.dart';
import 'guided/guided_test_flow.dart';
import '../../utils/user_errors.dart';
import '../layout/window_class.dart';
import '../panel/panel.dart';
import '../panel_screens/coverage/coverage_panel_parts.dart';
import '../panel_screens/coverage/map_list_summary.dart';

class CoverageMapListScreen extends ConsumerWidget {
  const CoverageMapListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mapsAsync = ref.watch(coverageMapsProvider);
    final gap = WindowClass.of(context).isWide ? 24.0 : 20.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Results')),
      body: WideColumn(
        child: mapsAsync.when(
          data: (maps) {
            // Survey maps (Network Mode drives) and Link test maps (a
            // base), each in its own panel; the Get started procedure and
            // "Plan a test" above them.
            final survey = [
              for (final m in maps)
                if (m.isNetwork) m
            ];
            final linkTest = [
              for (final m in maps)
                if (!m.isNetwork) m
            ];
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                const GetStartedCard(),
                const PlanATestKey(),
                if (maps.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: EmptyState(
                      icon: Icons.layers_outlined,
                      tile: false,
                      title: 'No maps yet',
                      message: 'A map is a place with a base node.',
                    ),
                  ),
                if (survey.isNotEmpty) ...[
                  SizedBox(height: gap),
                  _MapSection(
                    id: 'survey',
                    title: 'Survey maps',
                    maps: survey,
                    leading: const _AllDrivesRow(),
                  ),
                ],
                if (linkTest.isNotEmpty) ...[
                  SizedBox(height: gap),
                  _MapSection(
                    id: 'link',
                    title: 'Link test maps',
                    maps: linkTest,
                  ),
                ],
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(userMessage(e, doing: 'loading the maps'),
                      textAlign: TextAlign.center))),
        ),
      ),
      // While the Get started card shows and no map exists, its "New map"
      // is the way in; a + next to it would be a second button for the
      // same thing.
      floatingActionButton: _showFab(ref)
          ? FloatingActionButton(
              tooltip: 'New coverage map',
              onPressed: () => _showCreateDialog(context, ref),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  /// The + shows once a map exists, or when the checklist doesn't show
  /// (hidden, or demo mode).
  bool _showFab(WidgetRef ref) {
    if (DemoMode.enabled || ref.watch(checklistHiddenProvider)) return true;
    return (ref.watch(coverageMapsProvider).valueOrNull?.length ?? 0) > 0;
  }

  void _showCreateDialog(BuildContext context, WidgetRef ref) {
    showCreateMapDialog(context, ref);
  }
}

/// One panel of maps: SURVEY MAPS or LINK TEST MAPS, newest first. Folded
/// by default to the newest [previewCount] (Andy 2026-11-30: a preview of
/// each kind of result, expand for the rest); "Show all N" opens it.
class _MapSection extends StatefulWidget {
  const _MapSection(
      {required this.id, required this.title, required this.maps, this.leading});

  /// For keys: `survey` or `link`.
  final String id;
  final String title;
  final List<CoverageMap> maps;

  /// A row above the maps (Survey maps: "All drives").
  final Widget? leading;

  /// Maps shown while folded.
  static const previewCount = 3;

  @override
  State<_MapSection> createState() => _MapSectionState();
}

class _MapSectionState extends State<_MapSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final maps = [...widget.maps]
      ..sort((a, b) {
        final t = b.createdAt.compareTo(a.createdAt);
        return t != 0 ? t : b.id.compareTo(a.id);
      });
    final folds = maps.length > _MapSection.previewCount;
    final shown =
        folds && !_open ? maps.take(_MapSection.previewCount).toList() : maps;
    return PanelSurface(
      headerLeft: widget.title,
      headerRight: '${maps.length} ${maps.length == 1 ? 'map' : 'maps'}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: panelGutter - 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.leading case final l?) l,
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _MapRow(map: shown[i]),
            ],
            if (folds)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: ValueKey('map-section-toggle-${widget.id}'),
                  style: TextButton.styleFrom(
                      foregroundColor: c.accentInk,
                      minimumSize: const Size(48, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 4)),
                  onPressed: () => setState(() => _open = !_open),
                  icon: Icon(_open ? Icons.expand_less : Icons.expand_more,
                      size: 20),
                  label: Text(
                      _open ? 'Show fewer' : 'Show all ${maps.length}',
                      style: PanelText.legend(context,
                          size: 13, color: c.accentInk)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "All drives" at the top of the Survey maps, once a Survey drive
/// exists: every drive of every Survey map on one map, with the nodes
/// heard.
class _AllDrivesRow extends ConsumerWidget {
  const _AllDrivesRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drives = ref.watch(surveyDriveCountProvider).valueOrNull ?? 0;
    if (drives == 0) return const SizedBox.shrink();
    final c = PanelColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PanelRowFrame(
        key: const ValueKey('all-drives-row'),
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        onTap: () => openAllDrives(context),
        child: Row(
          children: [
            Icon(Icons.layers, color: c.accentInk),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('All drives',
                      style: PanelText.legend(context, size: 15)
                          .copyWith(letterSpacing: 0.3)),
                  const SizedBox(height: 3),
                  Text(
                      'Every Survey drive on one map, and where each node '
                      'was heard',
                      style: PanelText.body(context, color: c.muted)
                          .copyWith(fontSize: 12.5)),
                  const SizedBox(height: 6),
                  Text(
                    '$drives drive${drives == 1 ? '' : 's'}'.toUpperCase(),
                    style: PanelText.silkscreen(context, color: c.display)
                        .copyWith(
                            fontSize: 11.5,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: c.silkscreen),
          ],
        ),
      ),
    );
  }
}

/// A map as a panel row: its name, a one-line readout (sessions or
/// drives, last date, readings or nodes heard) and the More menu.
class _MapRow extends ConsumerWidget {
  const _MapRow({required this.map});

  final CoverageMap map;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final summary = ref.watch(mapListSummaryProvider(map)).valueOrNull;
    String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
    // Readout chunks: each stays on one line; the row wraps between them.
    final readout = summary == null
        ? null
        : [
            plural(summary.sessions, map.isNetwork ? 'drive' : 'session'),
            if (summary.last case final t?) shortDate(t),
            if (summary.nodes case final n?)
              plural(n, 'node')
            else if (summary.readings > 0)
              plural(summary.readings, 'reading'),
          ];
    final sub = map.description.isEmpty
        ? 'Created ${map.createdAt.toLocal().toString().substring(0, 16)}'
        : map.description;
    return PanelRowFrame(
      key: ValueKey('map-tile-${map.id}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 0, 10),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => map.isNetwork
              ? NetworkMapDetailScreen(map: map)
              : CoverageMapDetailScreen(map: map),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(map.name,
                        style: PanelText.legend(context, size: 15)
                            .copyWith(letterSpacing: 0.3)),
                    // A network map has no base: its own detail screen,
                    // and a tag.
                    if (map.isNetwork)
                      const PanelTag('Survey',
                          key: ValueKey('network-map-tag')),
                  ],
                ),
                const SizedBox(height: 3),
                Text(sub,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PanelText.body(context, color: c.muted)
                        .copyWith(fontSize: 12.5)),
                if (readout != null) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    key: ValueKey('map-readout-${map.id}'),
                    spacing: 16,
                    runSpacing: 2,
                    children: [
                      for (final chunk in readout)
                        Text(
                          chunk.toUpperCase(),
                          style: PanelText.silkscreen(context, color: c.display)
                              .copyWith(
                                  fontSize: 11.5,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w700),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: Icon(Icons.more_vert, color: c.silkscreen),
            onSelected: (action) {
              if (action == 'delete') {
                deleteMapConfirmed(context, ref, map);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'delete',
                child: Text('Delete'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Plan a test": the guided test's front door, at the top of the
/// Coverage tab under the Get started card. A dashed secondary key while
/// the checklist still has a node to connect or Node Setup to run (a
/// guided test needs both nodes set up, and the brightest key on a 1/4
/// checklist pulled new users in too early); a full hard key once that is
/// done or the checklist is hidden. PRO tag for a free user.
class PlanATestKey extends ConsumerWidget {
  const PlanATestKey({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open() => GuidedTestFlow.open(context);
    // Guided tests are Pro: say so on the front door, not only at Next.
    final pro = ref.watch(isProProvider).valueOrNull ??
        ref.read(proEntitlementProvider).isPro;
    final primary = radioSetupDone(ref);
    final Widget key = primary
        ? PanelKey(
            legend: 'Guided',
            title: 'Plan a test',
            description:
                'Step by step: antennas, range settings or power, same route.',
            trailing: pro
                ? null
                : const PanelTag('Pro', key: ValueKey('plan-a-test-pro')),
            onPressed: open,
          )
        : pro
            ? PanelKeySecondary(title: 'Plan a test', onPressed: open)
            : KeyedSubtree(
                key: const ValueKey('plan-a-test-pro'),
                child: PanelKeySecondary(
                    title: 'Plan a test', tag: 'Pro', onPressed: open),
              );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: key,
    );
  }
}

/// Delete [map] after confirming; never the map being recorded into.
/// True when it was deleted. (Coverage list, network map detail.)
Future<bool> deleteMapConfirmed(
    BuildContext context, WidgetRef ref, CoverageMap map) async {
  final messenger = ScaffoldMessenger.of(context);
  void stopFirst() => messenger.showSnackBar(const SnackBar(
        content: Text('Stop the session first: this map is recording.'),
      ));
  final sessions = ref.read(sessionManagerProvider);
  if (sessions.isRecordingInto(map.id)) {
    stopFirst();
    return false;
  }

  final db = ref.read(databaseProvider);
  final counts = await db.coverageMapCounts(map.id);
  if (!context.mounted) return false;
  String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
  final confirm = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete map?'),
      content: Text(
        'Delete "${map.name}" with its '
        '${plural(counts.sessions, 'session')} '
        '(${plural(counts.packets, 'recorded packet')})? '
        'This can\'t be undone; export CSV first to keep a copy.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ctx.status.danger,
            foregroundColor: ctx.status.onDanger,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirm != true) return false;
  // A session may have started on this map while the dialog was open.
  if (sessions.isRecordingInto(map.id)) {
    stopFirst();
    return false;
  }
  await db.deleteCoverageMap(map.id);
  return true;
}
