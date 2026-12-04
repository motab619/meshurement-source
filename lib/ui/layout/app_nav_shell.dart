// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';

import '../panel/panel.dart';

/// One tab of the app's shell.
class AppNavDestination {
  const AppNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// The app's tab shell: a bottom bar of panel keys on every window size.
/// A side rail on wide windows was tried and dropped (Andy, 2026-11-10: it
/// takes ~80 pt of width an upright iPad can't spare). Kept as its own
/// widget so the shell can be tested at any size.
class AppNavShell extends StatelessWidget {
  const AppNavShell({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.destinations,
    required this.body,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<AppNavDestination> destinations;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: body,
      bottomNavigationBar: PanelTabBar(
        selectedIndex: selectedIndex,
        onSelect: onSelect,
        destinations: destinations,
      ),
    );
  }
}

/// The bottom tab bar as a row of panel keys: icon and a silkscreen
/// legend on each, the selected key lit (orange frame, its LED on).
/// Each key is `ValueKey('tab-<label>')` ("tab-live").
class PanelTabBar extends StatelessWidget {
  const PanelTabBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<AppNavDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.faceTop, c.face],
        ),
        border: Border(top: BorderSide(color: c.edge, width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              // An iPad: keys stay key-sized in the middle of the bar.
              constraints: const BoxConstraints(maxWidth: 560),
              child: Row(
                children: [
                  for (var i = 0; i < destinations.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _TabKey(
                        key: ValueKey(
                            'tab-${destinations[i].label.toLowerCase()}'),
                        destination: destinations[i],
                        selected: i == selectedIndex,
                        onPressed: () => onSelect(i),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabKey extends StatefulWidget {
  const _TabKey({
    super.key,
    required this.destination,
    required this.selected,
    required this.onPressed,
  });

  final AppNavDestination destination;
  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_TabKey> createState() => _TabKeyState();
}

class _TabKeyState extends State<_TabKey> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final on = widget.selected;
    final d = widget.destination;
    const travel = 2.0;
    final drop = _down ? 0.0 : travel;
    final ink = on ? c.accentInk : c.silkscreen;
    return Semantics(
      button: true,
      selected: on,
      label: d.label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          constraints: const BoxConstraints(minHeight: 50),
          margin: EdgeInsets.only(top: travel - drop, bottom: drop),
          padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
          decoration: BoxDecoration(
            color: on ? c.keyFaceSelected : c.keyFace,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: on ? c.accent : c.keyEdge, width: 2),
            boxShadow: drop > 0
                ? [BoxShadow(color: c.keyShadow, offset: Offset(0, drop))]
                : null,
          ),
          child: Stack(
            children: [
              Positioned(top: 0, right: 0, child: KeyLed(on: on)),
              Center(
                heightFactor: 1,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(on ? d.selectedIcon : d.icon,
                        size: 20, color: on ? c.accentInk : c.legend),
                    const SizedBox(height: 3),
                    UnbrokenText(
                      d.label.toUpperCase(),
                      style: PanelText.legend(context, size: 11.5, color: ink)
                          .copyWith(letterSpacing: 1.6),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
