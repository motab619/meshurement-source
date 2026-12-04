// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../panel/panel.dart';

/// Small helpers the start flow and the recording panel need that the
/// front-panel kit (lib/ui/panel/) doesn't have yet. Local on purpose:
/// the kit is shared and frozen for this pass.

/// The two session modes on the start panel. UI names: Survey (code:
/// network) and Link test (code: base).
enum StartMode { survey, linkTest }

/// Pref: the mode the start panel last showed, so it opens on it again.
const startModePrefKey = 'session_start_mode_v1';

/// The remembered mode; Link test when nothing is stored (the form the
/// app always opened on before the modes had keys).
StartMode readStartMode(SharedPreferences prefs) =>
    prefs.getString(startModePrefKey) == 'survey'
        ? StartMode.survey
        : StartMode.linkTest;

Future<void> writeStartMode(SharedPreferences prefs, StartMode mode) =>
    prefs.setString(
        startModePrefKey, mode == StartMode.survey ? 'survey' : 'linkTest');

/// What the start panel offers first, read from what is set up: nobody
/// should have to work out "session or planned test, link or survey"
/// before the app says what it can do right now (Andy, 2026-11-27).
enum StartSuggestion {
  /// No node on Bluetooth yet.
  connect,

  /// The phone is on the base node: the walker's node is the other one.
  onBase,

  /// Base and mobile are set up on the private channel: a link test can
  /// start now.
  linkTest,

  /// The node is on a mesh's own channel: a Survey is what it can do.
  survey,

  /// On a private channel with no base node known: Node Setup first.
  setUpNodes,
}

StartSuggestion suggestStart({
  required bool connected,
  required bool onPublicChannel,
  required bool baseKnown,
  required bool onBase,
}) {
  if (!connected) return StartSuggestion.connect;
  if (onPublicChannel) return StartSuggestion.survey;
  if (onBase) return StartSuggestion.onBase;
  return baseKnown ? StartSuggestion.linkTest : StartSuggestion.setUpNodes;
}

/// The mode the panel opens on: the remembered one, else what the node
/// can do now (Survey on a mesh's channel, otherwise Link test).
StartMode initialStartMode(SharedPreferences prefs, StartSuggestion s) =>
    prefs.containsKey(startModePrefKey)
        ? readStartMode(prefs)
        : s == StartSuggestion.survey
            ? StartMode.survey
            : StartMode.linkTest;

/// Padding with the panel's inner gutter.
Widget gutter(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: panelGutter),
      child: child,
    );

/// One short sentence on the panel face in the normal UI font; [color]
/// for a problem ([PanelColors.fix]) or a good state ([PanelColors.ok]).
class PanelLine extends StatelessWidget {
  const PanelLine(this.text, {super.key, this.color, this.small = false});

  final String text;
  final Color? color;

  /// Muted and a size smaller: a footnote.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final style =
        PanelText.body(context, color: color ?? (small ? c.muted : null));
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(text,
          style: small ? style.copyWith(fontSize: 12, height: 1.35) : style),
    );
  }
}

/// A folded section on the panel face: a silkscreen title with a chevron
/// and a one-line summary; tap to show [children]. For quiet, optional
/// things (names, profiles, setup facts) so the procedure stays short.
class PanelDisclosure extends StatefulWidget {
  const PanelDisclosure({
    super.key,
    required this.title,
    this.summary,
    this.initiallyExpanded = false,
    required this.children,
  });

  /// Shown upper-cased.
  final String title;
  final String? summary;
  final bool initiallyExpanded;
  final List<Widget> children;

  @override
  State<PanelDisclosure> createState() => _PanelDisclosureState();
}

class _PanelDisclosureState extends State<PanelDisclosure> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.title.toUpperCase(),
                            style: PanelText.silkscreen(context)
                                .copyWith(color: c.body)),
                        if (widget.summary case final s?
                            when s.isNotEmpty && !_open)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(s,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: PanelText.body(context, color: c.muted)
                                    .copyWith(fontSize: 12)),
                          ),
                      ],
                    ),
                  ),
                  Icon(_open ? Icons.expand_less : Icons.expand_more,
                      color: c.silkscreen, size: 22),
                ],
              ),
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: widget.children,
            ),
          ),
      ],
    );
  }
}

/// A two-way switch drawn as two small keys side by side ("NEW MAP" /
/// "CONTINUE"); the selected one is lit. Not a mode choice ([PanelKey]s
/// are): a setting inside a procedure step.
class PanelChoice<T> extends StatelessWidget {
  const PanelChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  /// Value, label and an optional key for each segment.
  final List<(T, String, Key?)> options;
  final T selected;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Row(
      children: [
        for (final (i, (value, label, key)) in options.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              selected: value == selected,
              child: InkWell(
                key: key,
                borderRadius: BorderRadius.circular(4),
                onTap: onChanged == null ? null : () => onChanged!(value),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.center,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: value == selected ? c.keyFaceSelected : c.keyFace,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                        color: value == selected ? c.accent : c.keyEdge,
                        width: 1.5),
                  ),
                  child: Text(
                    label.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: PanelText.legend(context,
                            size: 12,
                            color: value == selected ? c.accentInk : c.body)
                        .copyWith(letterSpacing: 1.2),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// An on/off setting on the panel: a caps label, one sentence under it
/// and a switch. [detailColor] for a sentence that warns.
class PanelToggle extends StatelessWidget {
  const PanelToggle({
    super.key,
    required this.label,
    this.detail,
    this.detailColor,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? detail;
  final Color? detailColor;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Text(label.toUpperCase(),
                        style: PanelText.legend(context, size: 13)),
                    if (detail != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(detail!,
                            style: PanelText.body(context,
                                    color: detailColor ?? c.muted)
                                .copyWith(fontSize: 12.5)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: c.onAccent,
                activeTrackColor: c.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A [ReadoutTile] with an optional caption under it (what the number
/// means or a measured detail), so nothing the old stat cells said is lost.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.tile,
    this.caption,
    this.captionColor,
  });

  final ReadoutTile tile;
  final String? caption;
  final Color? captionColor;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        tile,
        if (caption != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 3, 2, 0),
            child: Text(
              caption!,
              style: PanelText.body(context, color: captionColor ?? c.muted)
                  .copyWith(fontSize: 11.5, height: 1.3),
            ),
          ),
      ],
    );
  }
}

/// Tiles in equal columns: 3 across, 2 when that leaves them narrower
/// than ~96 px at the current text size.
class StatTileGrid extends StatelessWidget {
  const StatTileGrid({super.key, required this.tiles, this.columns = 3});

  final List<Widget> tiles;

  /// Columns when there is room (2 on a narrow panel or large text).
  final int columns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth < MediaQuery.textScalerOf(context).scale(300)
          ? 2
          : columns;
      const gap = 8.0;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    });
  }
}

/// A [gpsStatusLine] text as a procedure step's subtitle: the step is
/// already labelled GPS, so "GPS: fix ±5 m" reads "Fix ±5 m".
String gpsStepText(String line) {
  final t = line.startsWith('GPS: ') ? line.substring(5) : line;
  return t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';
}
