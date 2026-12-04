// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

/// Colours of the front-panel kit (docs/design/front-panel/README.md).
///
/// Two real designs, not one inverted: Night is a charcoal instrument with
/// a backlit cyan LCD; Bright (direct sunlight) is a pale warm-grey panel
/// with dark silkscreen and a dark-on-pale reflective LCD. Every kit widget
/// takes its colours from here and nowhere else.
@immutable
class PanelColors extends ThemeExtension<PanelColors> {
  const PanelColors({
    required this.face,
    required this.faceTop,
    required this.edge,
    required this.screw,
    required this.screwSlot,
    required this.keyFace,
    required this.keyFaceSelected,
    required this.keyEdge,
    required this.keyShadow,
    required this.legend,
    required this.silkscreen,
    required this.body,
    required this.muted,
    required this.hairline,
    required this.lcdBackground,
    required this.lcdEdge,
    required this.lcdText,
    required this.lcdTextDim,
    required this.lcdSegmentOff,
    required this.lampOn,
    required this.lampOnRim,
    required this.lampOff,
    required this.accent,
    required this.accentRim,
    required this.onAccent,
    required this.accentInk,
    required this.display,
    required this.ok,
    required this.fix,
    required this.danger,
    required this.onDanger,
  });

  /// The panel's face, and a slightly lighter tone at its top edge (the
  /// face is a very gentle vertical gradient, like brushed sheet metal).
  final Color face, faceTop;

  /// The panel's 2 px frame.
  final Color edge;

  /// Corner screw head and its slot.
  final Color screw, screwSlot;

  /// A hard key at rest and when selected (lit), its frame and the hard
  /// shadow line under it that makes it read as raised.
  final Color keyFace, keyFaceSelected, keyEdge, keyShadow;

  /// Key legends and step labels: the brightest ink on the face.
  final Color legend;

  /// Printed labels on the face (header strip, MODE, tile labels).
  final Color silkscreen;

  /// Sentences in the normal UI font (key descriptions, step subtitles).
  final Color body;

  /// Footnotes, waiting states, unlit text.
  final Color muted;

  /// Hairlines and leader dots.
  final Color hairline;

  /// The LCD window: background, frame, main text, secondary text and the
  /// unlit meter segment.
  final Color lcdBackground, lcdEdge, lcdText, lcdTextDim, lcdSegmentOff;

  /// A status LED lit (with its brighter rim) and dark.
  final Color lampOn, lampOnRim, lampOff;

  /// Arcade orange as a fill (REC key, lit key frame), its rim, the text
  /// on it, and orange used as text or a line on the face ([accentInk]:
  /// darker in Bright so it stays readable on the pale face).
  final Color accent, accentRim, onAccent, accentInk;

  /// Cyan, the "display" colour, for tags and values on the face.
  final Color display;

  /// Status words: OK, FIX (needs a fix or a warning) and danger (Stop).
  final Color ok, fix, danger, onDanger;

  static const dark = PanelColors(
    face: Color(0xFF16171C),
    faceTop: Color(0xFF1B1C22),
    edge: Color(0xFF3B3D46),
    screw: Color(0xFF22242B),
    screwSlot: Color(0xFF5A5D69),
    keyFace: Color(0xFF1E2027),
    keyFaceSelected: Color(0xFF2A1C10),
    keyEdge: Color(0xFF4A4D58),
    keyShadow: Color(0xFF0B0B0F),
    legend: Color(0xFFE9E4D4),
    silkscreen: Color(0xFF9A9788),
    body: Color(0xFFBDB8A6),
    muted: Color(0xFF75736A),
    hairline: Color(0xFF3B3D46),
    lcdBackground: Color(0xFF06221F),
    lcdEdge: Color(0xFF0E3A35),
    lcdText: Color(0xFF39E6D2),
    lcdTextDim: Color(0xFF23B8A8),
    lcdSegmentOff: Color(0xFF0F4A44),
    lampOn: Color(0xFFFF7A1A),
    lampOnRim: Color(0xFFFFB070),
    lampOff: Color(0xFF3A2A1E),
    accent: Color(0xFFFF7A1A),
    accentRim: Color(0xFFFFB070),
    onAccent: Color(0xFF16171C),
    accentInk: Color(0xFFFF8A33),
    display: Color(0xFF39E6D2),
    ok: Color(0xFF39E6D2),
    fix: Color(0xFFFF8A33),
    danger: Color(0xFFE2473E),
    onDanger: Color(0xFFFFF4F2),
  );

  /// Bright: a pale warm-grey panel for direct sunlight. Silkscreen and
  /// ink are near-black, the LCD is reflective (dark segments on pale
  /// grey-green), orange text is burnt so it keeps 4.5:1 on the face.
  static const light = PanelColors(
    face: Color(0xFFE4E1D6),
    faceTop: Color(0xFFECE9DF),
    edge: Color(0xFF8E8A7C),
    screw: Color(0xFFD2CEC2),
    screwSlot: Color(0xFF6E6A5E),
    keyFace: Color(0xFFF6F4ED),
    keyFaceSelected: Color(0xFFFFE6D1),
    keyEdge: Color(0xFF6F6B5F),
    keyShadow: Color(0xFFA8A497),
    legend: Color(0xFF15140F),
    silkscreen: Color(0xFF3B3931),
    body: Color(0xFF2E2C25),
    muted: Color(0xFF615D52),
    hairline: Color(0xFF9F9B8E),
    lcdBackground: Color(0xFFC6D2C2),
    lcdEdge: Color(0xFF6F7D6D),
    lcdText: Color(0xFF0B2622),
    lcdTextDim: Color(0xFF2B4A44),
    lcdSegmentOff: Color(0xFFACBBAA),
    lampOn: Color(0xFFFF6A00),
    lampOnRim: Color(0xFFB84300),
    lampOff: Color(0xFFBDB8AA),
    accent: Color(0xFFF26A12),
    accentRim: Color(0xFFB84300),
    onAccent: Color(0xFF140A00),
    accentInk: Color(0xFFAD3E00),
    display: Color(0xFF00655F),
    ok: Color(0xFF00655F),
    fix: Color(0xFFAD3E00),
    danger: Color(0xFFB3261E),
    onDanger: Color(0xFFFFFFFF),
  );

  static PanelColors forBrightness(Brightness b) =>
      b == Brightness.dark ? dark : light;

  /// The kit's colours for [context], with a fallback by brightness so a
  /// widget pumped under a plain `MaterialApp` still draws properly.
  static PanelColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<PanelColors>() ?? forBrightness(theme.brightness);
  }

  @override
  PanelColors copyWith({
    Color? face,
    Color? faceTop,
    Color? edge,
    Color? screw,
    Color? screwSlot,
    Color? keyFace,
    Color? keyFaceSelected,
    Color? keyEdge,
    Color? keyShadow,
    Color? legend,
    Color? silkscreen,
    Color? body,
    Color? muted,
    Color? hairline,
    Color? lcdBackground,
    Color? lcdEdge,
    Color? lcdText,
    Color? lcdTextDim,
    Color? lcdSegmentOff,
    Color? lampOn,
    Color? lampOnRim,
    Color? lampOff,
    Color? accent,
    Color? accentRim,
    Color? onAccent,
    Color? accentInk,
    Color? display,
    Color? ok,
    Color? fix,
    Color? danger,
    Color? onDanger,
  }) =>
      PanelColors(
        face: face ?? this.face,
        faceTop: faceTop ?? this.faceTop,
        edge: edge ?? this.edge,
        screw: screw ?? this.screw,
        screwSlot: screwSlot ?? this.screwSlot,
        keyFace: keyFace ?? this.keyFace,
        keyFaceSelected: keyFaceSelected ?? this.keyFaceSelected,
        keyEdge: keyEdge ?? this.keyEdge,
        keyShadow: keyShadow ?? this.keyShadow,
        legend: legend ?? this.legend,
        silkscreen: silkscreen ?? this.silkscreen,
        body: body ?? this.body,
        muted: muted ?? this.muted,
        hairline: hairline ?? this.hairline,
        lcdBackground: lcdBackground ?? this.lcdBackground,
        lcdEdge: lcdEdge ?? this.lcdEdge,
        lcdText: lcdText ?? this.lcdText,
        lcdTextDim: lcdTextDim ?? this.lcdTextDim,
        lcdSegmentOff: lcdSegmentOff ?? this.lcdSegmentOff,
        lampOn: lampOn ?? this.lampOn,
        lampOnRim: lampOnRim ?? this.lampOnRim,
        lampOff: lampOff ?? this.lampOff,
        accent: accent ?? this.accent,
        accentRim: accentRim ?? this.accentRim,
        onAccent: onAccent ?? this.onAccent,
        accentInk: accentInk ?? this.accentInk,
        display: display ?? this.display,
        ok: ok ?? this.ok,
        fix: fix ?? this.fix,
        danger: danger ?? this.danger,
        onDanger: onDanger ?? this.onDanger,
      );

  @override
  PanelColors lerp(ThemeExtension<PanelColors>? other, double t) {
    if (other is! PanelColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return PanelColors(
      face: l(face, other.face),
      faceTop: l(faceTop, other.faceTop),
      edge: l(edge, other.edge),
      screw: l(screw, other.screw),
      screwSlot: l(screwSlot, other.screwSlot),
      keyFace: l(keyFace, other.keyFace),
      keyFaceSelected: l(keyFaceSelected, other.keyFaceSelected),
      keyEdge: l(keyEdge, other.keyEdge),
      keyShadow: l(keyShadow, other.keyShadow),
      legend: l(legend, other.legend),
      silkscreen: l(silkscreen, other.silkscreen),
      body: l(body, other.body),
      muted: l(muted, other.muted),
      hairline: l(hairline, other.hairline),
      lcdBackground: l(lcdBackground, other.lcdBackground),
      lcdEdge: l(lcdEdge, other.lcdEdge),
      lcdText: l(lcdText, other.lcdText),
      lcdTextDim: l(lcdTextDim, other.lcdTextDim),
      lcdSegmentOff: l(lcdSegmentOff, other.lcdSegmentOff),
      lampOn: l(lampOn, other.lampOn),
      lampOnRim: l(lampOnRim, other.lampOnRim),
      lampOff: l(lampOff, other.lampOff),
      accent: l(accent, other.accent),
      accentRim: l(accentRim, other.accentRim),
      onAccent: l(onAccent, other.onAccent),
      accentInk: l(accentInk, other.accentInk),
      display: l(display, other.display),
      ok: l(ok, other.ok),
      fix: l(fix, other.fix),
      danger: l(danger, other.danger),
      onDanger: l(onDanger, other.onDanger),
    );
  }
}
