// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../../../data/radio/mesh_radio.dart';
import '../../../services/live/live_mode.dart';
import '../../panel/panel.dart';

/// One node on the Live mode line, read-only words: its mesh tag, the
/// range setting it is tuned to and its name ("MESHTASTIC Long Fast ·
/// Cove Rover"), with the frequency and channel where there is room.
///
/// The range setting never truncates (it answers "what is it tuned to");
/// the name gives way first (ellipsis), then the frequency is left out.
/// The whole entry is one tap target ([onTap]: the node sheet).
class LiveNodeEntry extends StatelessWidget {
  const LiveNodeEntry({
    super.key,
    required this.node,
    this.shortTag = false,
    this.suffix,
    this.suffixAlarm = false,
    this.status,
    this.onTap,
    this.semanticHint,
    this.chevron = true,
  });

  /// The "›" after the entry (left out where two entries share a line;
  /// the entry is a tap target all the same).
  final bool chevron;

  final LiveNodeLine node;

  /// "MT" / "MC" instead of the full mesh name (two nodes on one line).
  final bool shortTag;

  /// A role word after the name in a Link test ("MOBILE"); never in a
  /// Survey (the caller decides).
  final String? suffix;

  /// The suffix is worth flagging (the phone is on the base).
  final bool suffixAlarm;

  /// A state word in place of the frequency ("connecting…").
  final String? status;

  final VoidCallback? onTap;
  final String? semanticHint;

  static String tagOf(RadioProtocol p, {required bool short}) => short
      ? (p == RadioProtocol.meshcore ? 'MC' : 'MT')
      : (p == RadioProtocol.meshcore ? 'MESHCORE' : 'MESHTASTIC');

  TextStyle _value(BuildContext context, Color ink) =>
      PanelText.value(context, size: 14, color: ink)
          .copyWith(letterSpacing: 0.3, height: 1.2);
  TextStyle _name(BuildContext context, Color ink) =>
      PanelText.body(context, color: ink)
          .copyWith(fontSize: 14, height: 1.2, fontWeight: FontWeight.w600);
  TextStyle _dim(BuildContext context) => PanelText.silkscreen(context)
      .copyWith(fontSize: 10.5, letterSpacing: 1, height: 1.2);

  /// The width the entry needs to show everything but the frequency
  /// (tag, range setting, name, role, chevron) at the current text size.
  double naturalWidth(BuildContext context) => _naturalWidth(context, shortTag);

  double _naturalWidth(BuildContext context, bool shortTag) {
    final c = PanelColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    double w(String t, TextStyle s) => (TextPainter(
          text: TextSpan(text: t, style: s),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout())
            .width;
    final tag = tagOf(node.protocol, short: shortTag);
    final range = node.rangeSetting;
    final name = node.identity;
    final dim = _dim(context);
    final nameStyle = _name(context, c.legend);
    final value = _value(context, c.legend);
    return w(tag, dim) +
        20 +
        (range == null ? 0 : w(range, PanelText.forNumber(value, range))) +
        (name.isEmpty ? 0 : w(' · ', nameStyle) + w(name, nameStyle)) +
        (suffix == null ? 0 : 6 + w(suffix!.toUpperCase(), dim)) +
        (onTap == null || !chevron ? 0 : 18);
  }

  @override
  Widget build(BuildContext context) {
    // The full mesh name only where the line still has room for the
    // node's name; else its initials (a 320 pt phone at large text).
    if (!shortTag) {
      return LayoutBuilder(builder: (context, box) {
        final short = naturalWidth(context) > box.maxWidth;
        return _build(context, short);
      });
    }
    return _build(context, true);
  }

  Widget _build(BuildContext context, bool shortTag) {
    final c = PanelColors.of(context);
    final tag = tagOf(node.protocol, short: shortTag);
    final range = node.rangeSetting;
    final name = node.identity;
    final detail = status ?? (node.detail.isEmpty ? null : node.detail);
    final ink = node.ready ? c.legend : c.silkscreen;
    final value = _value(context, ink);
    final nameStyle = _name(context, ink);
    final dim = _dim(context);

    final spoken = [
      tag == 'MT' || tag == 'MESHTASTIC' ? 'Meshtastic' : 'MeshCore',
      if (range != null) range,
      if (name.isNotEmpty) name,
      if (suffix != null) suffix!.toLowerCase(),
      if (detail != null) detail,
    ].join(', ');

    return Semantics(
      button: onTap != null,
      label: spoken,
      hint: semanticHint,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 34),
          child: LayoutBuilder(builder: (context, box) {
            final scaler = MediaQuery.textScalerOf(context);
            double w(String t, TextStyle s) {
              final p = TextPainter(
                text: TextSpan(text: t, style: s),
                textDirection: TextDirection.ltr,
                textScaler: scaler,
                maxLines: 1,
              )..layout();
              return p.width;
            }

            final rangeStyle =
                range == null ? value : PanelText.forNumber(value, range);
            final detailText = detail?.toUpperCase();
            final detailStyle =
                detailText == null ? dim : PanelText.forNumber(dim, detailText);
            // The frequency/channel only where the whole line fits with
            // it (a phone held upright with one node, iPad): the name
            // never gives way to it.
            final needed = _naturalWidth(context, shortTag);
            final showDetail = detailText != null &&
                needed + 12 + w(detailText, detailStyle) <= box.maxWidth;
            return Row(
              children: [
                _Tag(tag),
                const SizedBox(width: 7),
                if (range != null)
                  Text(range, maxLines: 1, softWrap: false, style: rangeStyle),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      if (name.isNotEmpty) ...[
                        if (range != null)
                          TextSpan(
                              text: ' · ',
                              style: nameStyle.copyWith(
                                  color: c.silkscreen,
                                  fontWeight: FontWeight.w400)),
                        TextSpan(text: name, style: nameStyle),
                      ],
                      if (suffix != null)
                        TextSpan(
                          text: '  ${suffix!.toUpperCase()}',
                          style: dim.copyWith(
                              color: suffixAlarm ? c.fix : c.silkscreen,
                              fontWeight: FontWeight.w700),
                        ),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: nameStyle,
                  ),
                ),
                if (showDetail)
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(detailText,
                        maxLines: 1, softWrap: false, style: detailStyle),
                  ),
                if (onTap != null && chevron)
                  Icon(Icons.chevron_right, size: 18, color: c.silkscreen),
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// The mesh tag: a small boxed silkscreen word in the display colour.
class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: c.display, width: 1.1),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: PanelText.silkscreen(context, color: c.display).copyWith(
            fontSize: 9.5, letterSpacing: 1.2, fontWeight: FontWeight.w700),
      ),
    );
  }
}
