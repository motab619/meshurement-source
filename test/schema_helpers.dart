// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// Helpers for migration tests that build an older database from the
// current table DDL.

/// The columns schema v15 added (Network Mode), as they appear in the table
/// DDL: `coverage_maps.kind`, the sessions' mode, Pro flag, UUID and channel,
/// and `packet_events.radio_rx_time`. (`test_steps.kind` has no default and
/// stays.)
String withoutV15Columns(String ddl) => ddl
    .replaceAll(
        RegExp(r',\s*"(kind|mode)" TEXT NOT NULL DEFAULT ' "'base'"), '')
    .replaceAll(
        RegExp(r',\s*"recorded_with_pro" INTEGER NOT NULL DEFAULT 0 '
            r'CHECK \("recorded_with_pro" IN \(0, 1\)\)'),
        '')
    .replaceAll(
        RegExp(r',\s*"(uuid|channel_name|radio_rx_time)" (INTEGER|TEXT) NULL'),
        '');

extension WithoutV15 on String {
  /// This table DDL without the schema v15 columns.
  String get withoutV15 => withoutV15Columns(this);
}

/// The packet_events columns schema v13 added, as they appear in the table
/// DDL, and those of every later version ([withoutV15Columns]). (Its
/// `session_relays` table may stay: drift creates tables with IF NOT
/// EXISTS.)
String withoutV13Columns(String ddl) => withoutV15Columns(ddl).replaceAll(
    RegExp(r',\s*"(relay_rx_snr|relay_rx_rssi|route_out|route_back|'
        r'snr_out_hops|snr_back_hops|trace_error)" (INTEGER|TEXT|REAL) NULL'),
    '');

/// The columns schema v12 added, as they appear in the table DDL
/// (`hop_limit` only in packet_events: sessions has its own since v9), and
/// those of every later version ([withoutV13Columns]).
String withoutV12Columns(String ddl) {
  var out = withoutV13Columns(ddl).replaceAll(
      RegExp(r',\s*"(from_node_num|to_node_num|hop_start|'
          r'relay_node|uplink_rssi|uplink_hop_count|uplink_relay|'
          r'base_rx_at|out_leg_ms|back_leg_ms|base_processing_ms|'
          r'base_tx_power_dbm|base_device_role|run_id|probe_kind|'
          r'lost_window_sec)" (INTEGER|TEXT) NULL'),
      '');
  if (out.contains('CREATE TABLE "packet_events"')) {
    out = out.replaceAll(RegExp(r',\s*"hop_limit" INTEGER NULL'), '');
  }
  return out;
}

extension WithoutV13 on String {
  /// This table DDL without the schema v13 columns.
  String get withoutV13 => withoutV13Columns(this);
}

extension WithoutV12 on String {
  /// This table DDL without the schema v12 columns.
  String get withoutV12 => withoutV12Columns(this);
}
