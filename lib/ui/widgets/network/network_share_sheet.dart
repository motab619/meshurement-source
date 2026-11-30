// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/database/app_database.dart';
import '../../../services/diag_log.dart';
import '../../../services/network/network_card.dart';
import '../../../services/network/network_coverage.dart';
import '../../../services/network/network_drive_loader.dart';
import '../../../services/network/network_links.dart';
import '../../../services/rig_math.dart';
import '../../../utils/user_errors.dart';
import '../../protocol_text.dart';
import '../field_report/field_report_card.dart' show probeProtocolLabel;
import '../field_report/field_report_sheet.dart' show renderReportPng;
import '../../../providers.dart';
import '../../../services/pro_entitlement.dart';
import '../../screens/pro_paywall_screen.dart';
import '../field_report/report_style.dart';
import '../field_report/report_theme.dart';
import '../pro_tag.dart';
import 'themes/basic_network_card.dart';
import 'themes/bridge_network_card.dart';
import 'themes/mission_network_card.dart';
import 'themes/pop_network_card.dart';
import 'network_share_card.dart';

/// What a network card is made from: [report]'s summary of one drive
/// ([sessionId]) or of every drive of the map, with the hardware and
/// range settings of [sessions]. Null when there is no such drive.
({NetworkCardData data, List<RouteSegment> segments})? networkCardFor(
    NetworkMapReport report, List<Session> sessions,
    {int? sessionId, Map<int, String> nodeNames = const {}}) {
  final picked = [
    for (final s in sessions)
      if (sessionId == null || s.id == sessionId) s
  ]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  if (picked.isEmpty) return null;
  final summary =
      sessionId == null ? report.combined : report.summaryFor(sessionId);
  if (summary == null) return null;
  final protocols = {for (final s in picked) s.protocol};
  final best = sessionId == null
      ? report.bestConnected
      : bestConnectedNode(report.drives.where((d) => d.sessionId == sessionId),
          exclude: report.analysis.paintable.exclude);
  return (
    data: NetworkCardData(
      summary: summary,
      drives: picked.length,
      startedAt: picked.first.startedAt,
      bestConnectedRelays: best?.relays,
      bestConnectedName: best == null ? null : nodeNames[best.node],
      nodeCounts: sessionId == null
          ? report.mapNodeCounts
          : report.nodeCounts[sessionId],
      hardware: {
        for (final s in picked)
          if (RigSpec.decode(s.mobileRigJson)?.name case final n?
              when n.isNotEmpty)
            n
      }.toList(),
      presets: {
        for (final s in picked)
          if (s.loraPreset.isNotEmpty) anyPresetDisplayName(s.loraPreset)
      }.toList(),
      protocolLabel:
          protocols.length == 1 ? probeProtocolLabel(protocols.single) : '',
    ),
    segments: summary.coverage.segments,
  );
}

/// Pref: the drive report's style (a [ReportTheme] name), kept apart from
/// the Field Report's own choice.
const networkReportThemePref = 'network_report_theme';

/// The drive report in [theme]: every style takes the same content.
Widget networkCardIn(
  ReportTheme theme, {
  required NetworkCardData data,
  required String title,
  required ReportFormat format,
  required NetworkCardRoute route,
  required bool showNodeNames,
}) =>
    switch (theme) {
      ReportTheme.night => NetworkShareCard(
          data: data,
          title: title,
          format: format,
          route: route,
          showNodeNames: showNodeNames),
      ReportTheme.basic => BasicNetworkCard(
          data: data,
          title: title,
          format: format,
          route: route,
          showNodeNames: showNodeNames),
      ReportTheme.pop => PopNetworkCard(
          data: data,
          title: title,
          format: format,
          route: route,
          showNodeNames: showNodeNames),
      ReportTheme.bridge => BridgeNetworkCard(
          data: data,
          title: title,
          format: format,
          route: route,
          showNodeNames: showNodeNames),
      ReportTheme.mission => MissionNetworkCard(
          data: data,
          title: title,
          format: format,
          route: route,
          showNodeNames: showNodeNames),
    };

/// Open the share sheet for a network map's drives, or one of them.
Future<void> showNetworkShareCard(
  BuildContext context, {
  required NetworkMapReport report,
  required List<Session> sessions,
  int? sessionId,
  ReportFormat format = ReportFormat.feed,
  Map<int, String> nodeNames = const {},
}) {
  final card = networkCardFor(report, sessions,
      sessionId: sessionId, nodeNames: nodeNames);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.94,
      child: NetworkShareSheet(
          data: card?.data,
          segments: card?.segments ?? const [],
          initialFormat: format),
    ),
  );
}

/// The share sheet of a network card: preview, title, format, and the two
/// privacy choices of D6. "Show node names" is off every time the sheet
/// opens and "Hide start and end" is on; neither is remembered, and both
/// change only the image.
class NetworkShareSheet extends ConsumerStatefulWidget {
  const NetworkShareSheet({
    super.key,
    required this.data,
    required this.segments,
    this.initialFormat = ReportFormat.feed,
  });

  final NetworkCardData? data;
  final List<RouteSegment> segments;
  final ReportFormat initialFormat;

  @override
  ConsumerState<NetworkShareSheet> createState() => _NetworkShareSheetState();
}

class _NetworkShareSheetState extends ConsumerState<NetworkShareSheet> {
  late final _title = TextEditingController(
      text: widget.data == null ? '' : networkCardTitle(widget.data!));
  final _cardKey = GlobalKey();
  final _shareKey = GlobalKey();
  late ReportFormat _format = widget.initialFormat;
  bool _showNames = false;
  bool _hideEnds = true;

  /// The style, remembered ([networkReportThemePref]). A Pro style can be
  /// previewed without Pro; sharing it opens the paywall.
  late ReportTheme _theme = ReportTheme.fromName(
      ref.read(sharedPreferencesProvider).getString(networkReportThemePref));

  bool get _isPro =>
      ref.read(isProProvider).value ?? ref.read(proEntitlementProvider).isPro;
  bool _sharing = false;

  late NetworkCardRoute _hiddenRoute = NetworkCardRoute.of(widget.segments);
  late NetworkCardRoute _wholeRoute =
      NetworkCardRoute.of(widget.segments, hideEndsM: 0);

  @override
  void didUpdateWidget(NetworkShareSheet old) {
    super.didUpdateWidget(old);
    if (!identical(old.segments, widget.segments)) {
      _hiddenRoute = NetworkCardRoute.of(widget.segments);
      _wholeRoute = NetworkCardRoute.of(widget.segments, hideEndsM: 0);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Rect _shareOrigin() {
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    return box == null
        ? const Rect.fromLTWH(0, 0, 1, 1)
        : box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _share() async {
    if (_theme.isPro && !_isPro) {
      await showProPaywall(context, feature: ProFeature.reportStyles);
      return;
    }
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final path = await renderReportPng(boundary);
      await Share.shareXFiles([XFile(path, mimeType: 'image/png')],
          sharePositionOrigin: _shareOrigin());
    } catch (e) {
      DiagLog.instance.log('report', 'network card share failed: $e');
      messenger?.showSnackBar(
          SnackBar(content: Text(userMessage(e, doing: 'making the image'))));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPro = ref.watch(isProProvider).value ??
        ref.read(proEntitlementProvider).isPro;
    final data = widget.data;
    if (data == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Nothing recorded to make a report from.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      );
    }
    final size = _format.size;
    final title = _title.text.trim().isEmpty
        ? networkCardTitle(data)
        : _title.text.trim();
    final hasName = data.strongestLine(showName: true) !=
            data.strongestLine(showName: false) ||
        data.bestConnectedLine(showName: true) !=
            data.bestConnectedLine(showName: false);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
          child: Row(children: [
            Expanded(
              child:
                  Text('Share drive report', style: theme.textTheme.titleLarge),
            ),
            IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              LayoutBuilder(builder: (context, box) {
                const maxH = 400.0;
                final w =
                    math.min(box.maxWidth, maxH * size.width / size.height);
                return Center(
                  child: SizedBox(
                    key: const ValueKey('network-card-preview'),
                    width: w,
                    height: w * size.height / size.width,
                    child: FittedBox(
                      child: RepaintBoundary(
                        key: _cardKey,
                        child: SizedBox.fromSize(
                          size: size,
                          child: networkCardIn(
                            _theme,
                            data: data,
                            title: title,
                            format: _format,
                            route: _hideEnds ? _hiddenRoute : _wholeRoute,
                            showNodeNames: _showNames,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('network-card-title'),
                controller: _title,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Report title',
                  helperText: 'Only on the report; the map keeps its own name.',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Text('Style', style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                key: const ValueKey('network-card-style'),
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final t in ReportTheme.values)
                    ChoiceChip(
                      key: ValueKey('network-card-style-${t.name}'),
                      selected: _theme == t,
                      showCheckmark: false,
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(t.label),
                          if (t.isPro && !isPro) ...[
                            const SizedBox(width: 6),
                            const ProTag(),
                          ],
                        ],
                      ),
                      onSelected: (_) {
                        setState(() => _theme = t);
                        ref
                            .read(sharedPreferencesProvider)
                            .setString(networkReportThemePref, t.name);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Format', style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              SegmentedButton<ReportFormat>(
                key: const ValueKey('network-card-format'),
                showSelectedIcon: false,
                segments: [
                  for (final f in ReportFormat.values)
                    ButtonSegment(value: f, label: Text(f.label)),
                ],
                selected: {_format},
                onSelectionChanged: (s) => setState(() => _format = s.first),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                key: const ValueKey('network-card-hide-ends'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Hide start and end'),
                subtitle: const Text(
                    'Leaves the first and last 500 m (about a third of a '
                    'mile) of each drive out of the picture. The route is '
                    'also turned and drawn without streets, so it can\'t be '
                    'laid over a map. The image carries no location.'),
                value: _hideEnds,
                onChanged: (v) => setState(() => _hideEnds = v),
              ),
              SwitchListTile(
                key: const ValueKey('network-card-names'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Show node names'),
                subtitle: Text(hasName
                    ? 'Puts the names of the strongest and the '
                        'best-connected node on the report. They are other '
                        "people's nodes: off unless you turn it on, every "
                        'time.'
                    : 'These nodes have no name to show.'),
                value: _showNames && hasName,
                onChanged:
                    hasName ? (v) => setState(() => _showNames = v) : null,
              ),
              Text(
                'Node positions are never on the report. Your map and exports '
                "don't change.",
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: _shareKey,
                onPressed: _sharing ? null : _share,
                icon: const Icon(Icons.ios_share),
                label: const Text('Share'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
