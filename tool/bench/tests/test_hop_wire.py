# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""The Python hop codec against the vectors of `test/hop_probe_test.dart`
same bytes in, same
values out, so the bench's stand-in logger and walker speak exactly what
the app speaks."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone

import pytest

from bench.hop_wire import (
    HOP_PING_BYTES, HOP_PONG_BYTES, HOP_PONG_MIN_BYTES, SOURCE_DEVICE, SOURCE_RADIO, HopPing,
    HopPong, decode_hop_frame, hops_travelled, ms_of_utc_day, pong_hop_limit_for,
)


# -- Hop vectors ---------------------------------------------------------------

def test_ping_with_tx_power_and_role_in_7_bytes() -> None:
    ping = HopPing(0xBEEF, 513, 1, 0)
    b = ping.encode()
    assert len(b) == HOP_PING_BYTES
    assert list(b) == [0x13, 0xBE, 0xEF, 0x02, 0x01, 0x01, 0x00]
    assert HopPing.decode(b) == ping
    assert list(HopPing(1, 1).encode()[5:]) == [0x80, 0xFF]
    assert HopPing.decode(HopPing(1, 1).encode()) == HopPing(1, 1)
    neg = HopPing.decode(HopPing(1, 1, -9, 2).encode())
    assert neg is not None and neg.tx_power_dbm == -9 and neg.role == 2


def test_old_5_byte_ping_and_9_byte_pong() -> None:
    assert HopPing.decode([0x13, 0xBE, 0xEF, 0x02, 0x01]) == HopPing(0xBEEF, 513)
    old = HopPong(7, 12, hops=2, snr_db=-3.25, rssi_dbm=-104, relay_byte=0x3F).encode()[:HOP_PONG_MIN_BYTES]
    assert HopPong.decode(old) == HopPong(7, 12, 2, -3.25, -104, 0x3F)


def test_extended_pong_in_27_bytes() -> None:
    full = HopPong(7, 12, hops=2, snr_db=-3.25, rssi_dbm=-104, relay_byte=0x3F,
                   base_tx_power_dbm=1, base_role=0, base_rx_ms_of_day=86_399_999,
                   base_proc_ms=42, base_lat=33.6803123, base_lon=-116.2378456,
                   base_source=SOURCE_DEVICE, base_accuracy_m=6)
    b = full.encode()
    assert len(b) == HOP_PONG_BYTES and b[0] == 0x14
    assert HopPong.decode(b) == full
    r = HopPong.decode(HopPong(7, 12, base_lat=33.6803123, base_lon=-116.2378456,
                               base_source=SOURCE_RADIO).encode())
    assert r is not None and r.base_source == SOURCE_RADIO and r.base_accuracy_m is None


def test_unknowns_and_clamping() -> None:
    b = HopPong(1, 1).encode()
    assert list(b[5:9]) == [0xFF, 0x80, 0, 0]
    assert list(b[9:]) == [0x80, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F, 0xFF, 0xFF,
                           0xFF, 0x7F, 0xFF, 0xFF, 0xFF, 0, 0xFF]
    assert HopPong.decode(b) == HopPong(1, 1)
    c = HopPong.decode(HopPong(1, 1, hops=0, snr_db=40, rssi_dbm=-200, base_proc_ms=1_000_000,
                               base_accuracy_m=999, base_lat=1, base_lon=2,
                               base_source=SOURCE_DEVICE).encode())
    assert c == HopPong(1, 1, hops=0, snr_db=31.75, rssi_dbm=-128, base_proc_ms=0xFFFE,
                        base_lat=1, base_lon=2, base_source=SOURCE_DEVICE, base_accuracy_m=254)
    # Half a position, or one out of range, is no position; a receive time
    # outside the day is unknown.
    assert HopPong.decode(HopPong(1, 1, base_lat=33, base_source=SOURCE_DEVICE,
                                  base_accuracy_m=5, base_rx_ms_of_day=86_400_000).encode()) \
        == HopPong(1, 1)
    assert HopPong.decode(HopPong(1, 1, base_lat=91, base_lon=0).encode()) == HopPong(1, 1)
    with pytest.raises(ValueError):
        HopPing(0x10000, 1).encode()
    with pytest.raises(ValueError):
        HopPong(1, -1).encode()


def test_short_frames_other_versions_trailing_bytes() -> None:
    assert HopPong.decode([0x14, 0, 1, 0, 2]) is None
    assert HopPong.decode([0x14, 0, 1, 0, 2, 0, 0, 0]) is None
    assert decode_hop_frame([0x23, 0, 1, 0, 2]) is None
    assert HopPing.decode([0x13]) is None
    assert HopPing.decode([0x13, 0, 1, 0, 2, 0]) == HopPing(1, 2)
    longer = HopPong(3, 4, hops=1, base_proc_ms=9).encode() + bytes(13)
    assert HopPong.decode(longer) == HopPong(3, 4, hops=1, base_proc_ms=9)
    ping = HopPing(3, 4, 20).encode() + bytes(5)
    assert HopPing.decode(ping) == HopPing(3, 4, 20)


def test_ms_of_utc_day() -> None:
    t = datetime(2026, 11, 18, 23, 59, 59, 900_000, tzinfo=timezone.utc)
    assert ms_of_utc_day(t) == 86_399_900
    assert ms_of_utc_day(t + timedelta(milliseconds=400)) == 300


# -- Meshurement frames --------------------------------------------------------

def test_ascii_ping_and_plan_frames_are_not_hop_frames() -> None:
    ascii_ = list(b"ping")
    assert ascii_[0] >> 4 == 7
    assert decode_hop_frame(ascii_) is None
    assert decode_hop_frame(ascii_ + [0] * 30) is None
    assert decode_hop_frame([0x11, 0x12, 0x34, 0, 3, 1, 2, 3]) is None
    assert decode_hop_frame([0x12, 0x12, 0x34, 0, 3, 4, 0, 10, 0, 0]) is None
    assert decode_hop_frame([]) is None
    assert HopPong.decode(HopPing(1, 2).encode()) is None
    assert HopPing.decode(HopPong(1, 2).encode()) is None
    assert isinstance(decode_hop_frame(HopPong(1, 2).encode()), HopPong)


def test_never_raises_on_short_input() -> None:
    for n in range(HOP_PONG_BYTES):
        for first in (0x13, 0x14):
            decode_hop_frame([first] + [0xFF] * n)


def test_pong_cut_keeps_only_old_fields() -> None:
    full = HopPong(9, 10, hops=1, base_proc_ms=5, base_tx_power_dbm=20).encode()
    assert HopPong.decode(full[:20]) == HopPong(9, 10, hops=1)


def test_rssi_zero_and_quarter_db() -> None:
    p = HopPong.decode(HopPong(1, 1, rssi_dbm=0, snr_db=7.75).encode())
    assert p is not None and p.rssi_dbm == -1 and p.snr_db == 7.75
    q = HopPong.decode(HopPong(1, 1, snr_db=-40).encode())
    assert q is not None and q.snr_db == -31.75


def test_tx_power_zero_and_unknown() -> None:
    assert HopPing.decode(HopPing(1, 1, 0).encode()).tx_power_dbm == 0  # type: ignore[union-attr]
    assert HopPing.decode(HopPing(1, 1, -128).encode()).tx_power_dbm == -127  # type: ignore[union-attr]
    assert HopPing.decode(HopPing(1, 1, role=0xFF).encode()).role is None  # type: ignore[union-attr]


def test_u16_edges() -> None:
    for v in (0, 1, 0xFF, 0x100, 0x7FFF, 0x8000, 0xFFFF):
        assert HopPing.decode(HopPing(v, 0xFFFF - v).encode()) == HopPing(v, 0xFFFF - v)
        assert HopPong.decode(HopPong(v, v).encode()) == HopPong(v, v)


def test_negative_coordinates_round_half_up() -> None:
    p = HopPong.decode(HopPong(1, 1, base_lat=-33.68031235, base_lon=10).encode())
    assert p is not None
    assert p.base_lat == pytest.approx(-33.6803123, abs=1e-9)
    assert p.base_lon == 10.0


# -- the logger's header rules (hop_probe_radio.dart) -----------------------------

def test_hops_travelled_and_pong_hop_limit() -> None:
    assert hops_travelled(3, 1, 0x3F, 0x10) == 2
    assert hops_travelled(1, 1, 0x10, 0x10) == 0
    # Direct only: sent with no hops left, heard straight from the sender.
    assert hops_travelled(0, 0, 0x10, 0x10) == 0
    assert hops_travelled(None, None, None, 0x10) is None
    assert pong_hop_limit_for(3, 2) == 3
    assert pong_hop_limit_for(9, 0) == 7
    assert pong_hop_limit_for(0, 0) == 0
    assert pong_hop_limit_for(None, None, configured=4) == 4
    # Direct only on 2.7.26: 0/0 and no relay byte (bench 2026-11-23).
    assert pong_hop_limit_for(0, None, configured=5, hop_limit=0) == 0
    assert pong_hop_limit_for(0, None, configured=5) == 5
    assert pong_hop_limit_for(None, None) == 3
