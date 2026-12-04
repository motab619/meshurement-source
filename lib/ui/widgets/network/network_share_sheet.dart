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
import '../../panel/panel.dart';
import '../../panel_screens/survey-map/survey_panel_parts.dart';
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
    backgroundColor: PanelColors.of(context).face,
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
    final c = PanelColors.of(context);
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
              Text('Nothing recorded to make a report from.',
                  textAlign: TextAlign.center,
                  style: PanelText.body(context).copyWith(fontSize: 15)),
              const SizedBox(height: 12),
              PanelButton(
                label: 'Close',
                onPressed: () => Navigator.of(context).pop(),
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
    final shareLocked = _theme.isPro && !isPro;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(panelGutter, 0, 8, 4),
          child: Row(children: [
            Expanded(
              child: Text('Share drive report'.toUpperCase(),
                  style: PanelText.legend(context, size: 17)
                      .copyWith(letterSpacing: 2)),
            ),
            IconButton(
              tooltip: 'Close',
              icon: Icon(Icons.close, color: c.legend),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(panelGutter, 4, panelGutter, 16),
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
              const SizedBox(height: 18),
              const Silkscreen('Title'),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('network-card-title'),
                controller: _title,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                style: PanelText.body(context, color: c.legend)
                    .copyWith(fontSize: 16),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: c.keyFace,
                  helperText: 'Only on the report; the map keeps its name.',
                  helperStyle: PanelText.body(context, color: c.silkscreen)
                      .copyWith(fontSize: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(5),
                    borderSide: BorderSide(color: c.keyEdge, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(5),
                    borderSide: BorderSide(color: c.accent, width: 2),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              const Silkscreen('Style'),
              const SizedBox(height: 10),
              PanelChoiceKeys<ReportTheme>(
                key: const ValueKey('network-card-style'),
                values: ReportTheme.values,
                selected: _theme,
                label: (t) => t.label,
                keyOf: (t) => ValueKey('network-card-style-${t.name}'),
                tagOf: (t) => t.isPro && !isPro ? 'Pro' : null,
                onSelected: (t) {
                  setState(() => _theme = t);
                  ref
                      .read(sharedPreferencesProvider)
                      .setString(networkReportThemePref, t.name);
                },
              ),
              const SizedBox(height: 18),
              const Silkscreen('Format'),
              const SizedBox(height: 10),
              PanelChoiceKeys<ReportFormat>(
                key: const ValueKey('network-card-format'),
                values: ReportFormat.values,
                selected: _format,
                label: (f) => f.label,
                onSelected: (f) => setState(() => _format = f),
              ),
              const SizedBox(height: 18),
              const Silkscreen('Privacy'),
              const SizedBox(height: 4),
              PanelSwitchRow(
                key: const ValueKey('network-card-hide-ends'),
                title: 'Hide start and end',
                subtitle: 'Leaves out the first and last 500 m of each '
                    'drive. No streets, no location in the image.',
                value: _hideEnds,
                onChanged: (v) => setState(() => _hideEnds = v),
              ),
              const PanelRule(),
              PanelSwitchRow(
                key: const ValueKey('network-card-names'),
                title: 'Show node names',
                subtitle: hasName
                    ? "Other people's nodes: off each time you open this."
                    : 'These nodes have no name to show.',
                value: _showNames && hasName,
                onChanged:
                    hasName ? (v) => setState(() => _showNames = v) : null,
              ),
              const SizedBox(height: 8),
              const PanelNote(
                text: 'Node positions are never on the report. Your map and '
                    "exports don't change.",
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(panelGutter, 8, panelGutter, 12),
            child: SizedBox(
              width: double.infinity,
              child: RecKey(
                key: _shareKey,
                label: 'Share',
                legend: shareLocked ? 'Pro' : null,
                showSymbol: false,
                onPressed: _sharing ? null : _share,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
