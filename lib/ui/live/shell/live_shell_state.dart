// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Small state the Live screen's parts share (live view 1.1, package B).

/// A session whose dots the Live map must redraw from the database (its
/// points were trimmed from the alert slot's "Stop & trim"). The map reads
/// and clears it.
final liveDotsReloadProvider = StateProvider<int?>((ref) => null);
