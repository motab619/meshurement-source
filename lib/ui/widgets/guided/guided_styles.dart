// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../panel/panel.dart';

/// Text styles and small pieces every guided-test screen shares. The
/// guided test is the app's clearest operating-manual procedure, so the
/// pieces are the front-panel kit's (docs/design/front-panel/README.md):
/// silkscreen captions, hard keys, a REC-style primary key, NOTE boxes.
extension GuidedStyles on BuildContext {
  /// Silkscreen caption in the accent ink ("WHAT DO YOU WANT TO FIND
  /// OUT?", "THIS WALK WILL BE SAVED AS").
  TextStyle get guidedCaption =>
      PanelText.silkscreen(this, color: PanelColors.of(this).accentInk)
          .copyWith(fontSize: 11.5, letterSpacing: 1.8);

  /// Small silkscreen label under a readout ("MINUTES", "TO THE BASE").
  TextStyle get guidedMonoLabel =>
      PanelText.silkscreen(this).copyWith(fontSize: 10.5, letterSpacing: 1.4);

  /// Mono text at body size (a distance pill, SNR).
  TextStyle get guidedMono =>
      PanelText.value(this, size: 14).copyWith(fontWeight: FontWeight.w400);

  /// The screen title: the panel's brightest ink, bold, sentence case.
  TextStyle get guidedTitle =>
      PanelText.body(this, color: PanelColors.of(this).legend)
          .copyWith(fontSize: 22, fontWeight: FontWeight.w700, height: 1.25);

  /// The one big instruction sentence on a Run step.
  TextStyle get guidedBig =>
      PanelText.body(this, color: PanelColors.of(this).legend)
          .copyWith(fontSize: 20, height: 1.35);

  /// Footnotes (muted).
  TextStyle get guidedFine =>
      PanelText.body(this, color: PanelColors.of(this).muted)
          .copyWith(fontSize: 12.5);

  /// Soft-ink paragraph.
  TextStyle get guidedSoft => PanelText.body(this).copyWith(fontSize: 14);
}

/// Key taps tick; a completed step thumps.
abstract final class GuidedHaptics {
  static void tap() => HapticFeedback.selectionClick();
  static void stepDone() => HapticFeedback.mediumImpact();
}

/// The one primary key of a screen: the kit's big key, orange (or red for
/// a stop), label in caps. [tall] is kept for callers; every primary key
/// is at least 56 px now (gloves, outdoors).
class GuidedKey extends StatelessWidget {
  const GuidedKey(
    this.label, {
    super.key,
    required this.onPressed,
    this.tall = false,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool tall;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: RecKey(
        label: label,
        kind: danger ? RecKeyKind.danger : RecKeyKind.rec,
        showSymbol: danger,
        onPressed: onPressed == null
            ? null
            : () {
                GuidedHaptics.tap();
                onPressed!();
              },
      ),
    );
  }
}

/// A secondary key: the kit's dashed key, one line, centred like the
/// primary key above it.
class GuidedGhostKey extends StatelessWidget {
  const GuidedGhostKey(this.label, {super.key, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return PanelKeySecondary(
      title: label,
      centered: true,
      onPressed: onPressed == null
          ? null
          : () {
              GuidedHaptics.tap();
              onPressed!();
            },
    );
  }
}

/// A small text link under the primary key ("Pause", "I'm stuck",
/// "Finish anyway"): sentence case in the display colour, 48 px target.
class GuidedTextLink extends StatelessWidget {
  const GuidedTextLink(this.label, {super.key, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: c.display,
        disabledForegroundColor: c.muted,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        minimumSize: const Size(48, 48),
        textStyle: PanelText.legend(context, size: 13)
            .copyWith(fontWeight: FontWeight.w400, letterSpacing: 0.6),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

/// A recessed box on the panel face (a sub-panel: a fix list, NEXT STEP):
/// hairline frame, no Material card.
class GuidedCard extends StatelessWidget {
  const GuidedCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.keyFace.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.hairline),
      ),
      padding: padding,
      child: child,
    );
  }
}

/// One guided screen's panel: a [PanelSurface] with its header strip
/// ("GUIDED TEST" · "PROCEDURE 2 · PLAN") and the content inset by the
/// panel gutter.
class GuidedPanel extends StatelessWidget {
  const GuidedPanel({
    super.key,
    required this.headerLeft,
    this.headerRight,
    required this.children,
    this.footer,
  });

  final String headerLeft;
  final String? headerRight;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return PanelSurface(
      headerLeft: headerLeft,
      headerRight: headerRight,
      footer: footer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: panelGutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }
}

/// Footer under a screen's body: the panel face with a hairline on top,
/// the keys, safe area.
class GuidedFooter extends StatelessWidget {
  const GuidedFooter({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.face,
        border: Border(top: BorderSide(color: c.edge, width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A variant name drawn as a tappable value: dashed underline in the
/// display colour.
TextSpan variantValueSpan(BuildContext context, String name,
    {VoidCallback? onTap}) {
  final c = PanelColors.of(context);
  return TextSpan(
    text: name,
    style: TextStyle(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dashed,
      decorationColor: c.display,
      color: onTap == null ? null : c.display,
    ),
    recognizer: onTap == null ? null : (TapGestureRecognizer()..onTap = onTap),
  );
}
