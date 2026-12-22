// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What the AI helpers and the Pro paywall kept in preferences until 1.1.1:
/// saved answers, consent, install and attestation ids, the cached
/// subscription and trial. All unused since 1.2.0.
const _keys = {
  'ai_device_id',
  'ai_attest_key_v1',
  'ai_attest_pending_key_v1',
  'plan_ai_consent_offered_v1',
  _proCache,
  'pro_trial_v1',
};

/// Saved answers (`ai_analysis_<hash>`) and the consent
/// (`ai_analysis_consent`).
const _prefix = 'ai_analysis_';

/// The Pro status 1.0 to 1.1.1 cached from StoreKit:
/// `{"plan": "yearly", "expiryMs": …}`.
const _proCache = 'pro_entitlement_v1';

/// Set when the cache said a yearly plan was still running: when its
/// current period ends (ms since epoch). [freeNoticeUntil] reads it.
const freeNoticePref = 'free_notice_until_v1';

/// Deletes them; a no-op once done. First, if this phone's cache says the
/// old yearly plan (or its free trial) was still running, remembers when
/// it ends for the one "Meshurement is free now" notice. The app never
/// asks the App Store: the cache is all it knows.
Future<void> removeRetiredPrefs(SharedPreferences prefs, {DateTime? now}) async {
  final raw = prefs.getString(_proCache);
  if (raw != null) {
    try {
      final j = jsonDecode(raw) as Map;
      final ms = j['expiryMs'];
      if (j['plan'] == 'yearly' &&
          ms is int &&
          DateTime.fromMillisecondsSinceEpoch(ms)
              .isAfter(now ?? DateTime.now())) {
        await prefs.setInt(freeNoticePref, ms);
      }
    } catch (_) {
      // Unreadable: no notice.
    }
  }
  for (final k in prefs.getKeys().toList()) {
    if (_keys.contains(k) || k.startsWith(_prefix)) await prefs.remove(k);
  }
}

/// When the old plan's current period ends, if the notice is still to be
/// shown; else null.
DateTime? freeNoticeUntil(SharedPreferences prefs) {
  final ms = prefs.getInt(freeNoticePref);
  return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
}

/// The notice was shown: never again.
Future<void> markFreeNoticeShown(SharedPreferences prefs) =>
    prefs.remove(freeNoticePref);
