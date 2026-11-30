# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""The hop-test frames in Python: a byte-for-byte port of
`lib/data/radio/hop_probe.dart` (the 0x13 HOP_PING / 0x14 HOP_PONG,
PRIVATE_APP port 256), so the bench can stand in for a base logger
(answer the app's pings) or a walker (send pings to the app's logger).
`tests/test_hop_wire.py` runs the Dart file's vectors
(`test/hop_probe_test.dart`).

  byte 0      version 1 in the high nibble, type in the low: 0x13 / 0x14
  bytes 1..2  run id, u16 big-endian
  bytes 3..4  seq, u16 big-endian
  ping:  5 tx power int8 dBm (-128 unknown), 6 device role (0xFF unknown)
  pong:  5 hops (0xFF unknown), 6 SNR int8 dB x4 (-128 unknown), 7 RSSI
         int8 dBm (0 unknown), 8 relay's last byte (0 none), 9 base tx
         power, 10 base role, 11..14 base receive ms since UTC midnight
         u32 (0xFFFFFFFF unknown), 15..16 processing ms u16 (0xFFFF
         unknown, saturates 0xFFFE), 17..20 / 21..24 lat / lon int32 1e-7
         deg (0x7FFFFFFF unknown), 25 position source (1 device, 2 radio),
         26 accuracy m (0xFF unknown, saturates 254)
"""

from __future__ import annotations

import math
import struct
from dataclasses import dataclass
from datetime import datetime, timezone

HOP_FRAME_VERSION = 1
HOP_PING_BYTE = (HOP_FRAME_VERSION << 4) | 3  # 0x13
HOP_PONG_BYTE = (HOP_FRAME_VERSION << 4) | 4  # 0x14
HOP_PING_MIN_BYTES = 5
HOP_PONG_MIN_BYTES = 9
HOP_PING_BYTES = 7
HOP_PONG_BYTES = 27
MS_PER_DAY = 86_400_000
#: Meshtastic PRIVATE_APP, where both frames travel.
PRIVATE_APP = 256

_HOPS_UNKNOWN = 0xFF
_INT8_UNKNOWN = -128
_ROLE_UNKNOWN = 0xFF
_U32_UNKNOWN = 0xFFFFFFFF
_U16_UNKNOWN = 0xFFFF
_DEG_UNKNOWN = 0x7FFFFFFF
_ACC_UNKNOWN = 0xFF

#: Pong byte 25.
SOURCE_DEVICE, SOURCE_RADIO = 1, 2


def _js_round(x: float) -> int:
    """JavaScript's Math.round (halves go up), as both apps encode."""
    return math.floor(x + 0.5)


def _clamp(v: int, lo: int, hi: int) -> int:
    return lo if v < lo else hi if v > hi else v


def _known(n: float | int | None) -> bool:
    return n is not None and math.isfinite(n)


def _int8(b: int) -> int:
    return b - 256 if b > 127 else b


def _u16(n: int, what: str) -> int:
    if n < 0 or n > 0xFFFF:
        raise ValueError(f"{what} {n} does not fit in 16 bits")
    return n


def _tx_byte(dbm: int | None) -> int:
    return (_clamp(dbm, -127, 127) if _known(dbm) else _INT8_UNKNOWN) & 0xFF  # type: ignore[arg-type]


def _role_byte(role: int | None) -> int:
    return role if _known(role) and 0 <= role < _ROLE_UNKNOWN else _ROLE_UNKNOWN  # type: ignore[operator,return-value]


def _header(first: int, run_id: int, seq: int, length: int) -> bytearray:
    b = bytearray(length)
    r, s = _u16(run_id, "run_id"), _u16(seq, "seq")
    b[0] = first
    b[1], b[2] = r >> 8, r & 0xFF
    b[3], b[4] = s >> 8, s & 0xFF
    return b


@dataclass(frozen=True)
class HopPing:
    run_id: int
    seq: int
    tx_power_dbm: int | None = None
    role: int | None = None

    def encode(self) -> bytes:
        b = _header(HOP_PING_BYTE, self.run_id, self.seq, HOP_PING_BYTES)
        b[5] = _tx_byte(self.tx_power_dbm)
        b[6] = _role_byte(self.role)
        return bytes(b)

    @staticmethod
    def decode(data: bytes | bytearray | list[int]) -> "HopPing | None":
        b = bytes(data)
        if len(b) < HOP_PING_MIN_BYTES or b[0] != HOP_PING_BYTE:
            return None
        run_id, seq = (b[1] << 8) | b[2], (b[3] << 8) | b[4]
        if len(b) < HOP_PING_BYTES:
            return HopPing(run_id, seq)
        tx = _int8(b[5])
        return HopPing(run_id, seq, None if tx == _INT8_UNKNOWN else tx,
                       None if b[6] == _ROLE_UNKNOWN else b[6])


@dataclass(frozen=True)
class HopPong:
    run_id: int
    seq: int
    hops: int | None = None
    snr_db: float | None = None
    rssi_dbm: int | None = None
    relay_byte: int | None = None
    base_tx_power_dbm: int | None = None
    base_role: int | None = None
    base_rx_ms_of_day: int | None = None
    base_proc_ms: int | None = None
    base_lat: float | None = None
    base_lon: float | None = None
    base_source: int | None = None
    base_accuracy_m: int | None = None

    def encode(self) -> bytes:
        b = _header(HOP_PONG_BYTE, self.run_id, self.seq, HOP_PONG_BYTES)
        b[5] = _clamp(self.hops, 0, 254) if _known(self.hops) else _HOPS_UNKNOWN  # type: ignore[arg-type]
        b[6] = (_clamp(_js_round(self.snr_db * 4), -127, 127)  # type: ignore[operator]
                if _known(self.snr_db) else -128) & 0xFF
        if _known(self.rssi_dbm):
            r = _clamp(self.rssi_dbm, -128, 127)  # type: ignore[arg-type]
            b[7] = (-1 if r == 0 else r) & 0xFF  # 0 means unknown
        b[8] = (self.relay_byte or 0) & 0xFF
        b[9] = _tx_byte(self.base_tx_power_dbm)
        b[10] = _role_byte(self.base_role)
        rx = self.base_rx_ms_of_day
        struct.pack_into(">I", b, 11, rx if rx is not None and 0 <= rx < MS_PER_DAY else _U32_UNKNOWN)
        struct.pack_into(">H", b, 15, _clamp(self.base_proc_ms, 0, 0xFFFE)  # type: ignore[arg-type]
                         if _known(self.base_proc_ms) else _U16_UNKNOWN)
        lat, lon = _deg_int(self.base_lat, 90), _deg_int(self.base_lon, 180)
        both = lat != _DEG_UNKNOWN and lon != _DEG_UNKNOWN
        struct.pack_into(">i", b, 17, lat if both else _DEG_UNKNOWN)
        struct.pack_into(">i", b, 21, lon if both else _DEG_UNKNOWN)
        b[25] = self.base_source if both and self.base_source is not None else 0
        b[26] = (_clamp(self.base_accuracy_m, 0, _ACC_UNKNOWN - 1)  # type: ignore[arg-type]
                 if both and _known(self.base_accuracy_m) else _ACC_UNKNOWN)
        return bytes(b)

    @staticmethod
    def decode(data: bytes | bytearray | list[int]) -> "HopPong | None":
        b = bytes(data)
        if len(b) < HOP_PONG_MIN_BYTES or b[0] != HOP_PONG_BYTE:
            return None
        run_id, seq = (b[1] << 8) | b[2], (b[3] << 8) | b[4]
        snr, rssi = _int8(b[6]), _int8(b[7])
        hops = None if b[5] == _HOPS_UNKNOWN else b[5]
        snr_db = None if snr == _INT8_UNKNOWN else snr / 4
        rssi_dbm = None if rssi == 0 else rssi
        relay = None if b[8] == 0 else b[8]
        if len(b) < HOP_PONG_BYTES:
            return HopPong(run_id, seq, hops, snr_db, rssi_dbm, relay)
        tx = _int8(b[9])
        (rx,) = struct.unpack_from(">I", b, 11)
        (proc,) = struct.unpack_from(">H", b, 15)
        (lat,) = struct.unpack_from(">i", b, 17)
        (lon,) = struct.unpack_from(">i", b, 21)
        has_pos = (lat != _DEG_UNKNOWN and lon != _DEG_UNKNOWN
                   and abs(lat) <= 900_000_000 and abs(lon) <= 1_800_000_000)
        return HopPong(
            run_id, seq, hops, snr_db, rssi_dbm, relay,
            base_tx_power_dbm=None if tx == _INT8_UNKNOWN else tx,
            base_role=None if b[10] == _ROLE_UNKNOWN else b[10],
            base_rx_ms_of_day=rx if rx < MS_PER_DAY else None,
            base_proc_ms=None if proc == _U16_UNKNOWN else proc,
            base_lat=lat / 1e7 if has_pos else None,
            base_lon=lon / 1e7 if has_pos else None,
            base_source=b[25] if has_pos and b[25] in (SOURCE_DEVICE, SOURCE_RADIO) else None,
            base_accuracy_m=b[26] if has_pos and b[26] != _ACC_UNKNOWN else None,
        )


def _deg_int(deg: float | None, limit: float) -> int:
    return _js_round(deg * 1e7) if _known(deg) and abs(deg) <= limit else _DEG_UNKNOWN  # type: ignore[arg-type,operator]


def decode_hop_frame(data: bytes | bytearray | list[int]) -> HopPing | HopPong | None:
    return HopPing.decode(data) or HopPong.decode(data)


def ms_of_utc_day(t: datetime) -> int:
    ms = int(round(t.timestamp() * 1000))
    return ms % MS_PER_DAY


def hops_travelled(hop_start: int | None, hop_limit: int | None, relay: int | None,
                   sender: int) -> int | None:
    """`hopsTravelled` (hop_probe_radio.dart): hops a packet took, from its
    header as the Python API reports it (a field the protobuf left at 0 is
    missing there: pass None or 0)."""
    start = hop_start or 0
    left = hop_limit or 0
    if start > 0:
        return start - left if start > left else 0
    if left == 0 and relay is not None and relay == (sender & 0xFF):
        return 0
    return None


def pong_hop_limit_for(hop_start: int | None, hops: int | None, configured: int | None = None,
                       hop_limit: int | None = None) -> int:
    """`pongHopLimitFor`: the ping's own hop_start, 0 for a ping sent with
    no hops left (Direct only: hop_start 0 and hop_limit 0, no relay byte on
    2.7.26), else the radio's hop limit, else 3. The Python API leaves zero
    fields out, so pass 0 for an absent hopStart/hopLimit of a 2.3+ packet."""
    start = hop_start or 0
    if start > 0:
        return _clamp(start, 0, 7)
    if hop_limit is not None and hop_limit == 0:
        return 0
    if hops == 0:
        return 0
    return _clamp(configured if configured is not None else 3, 0, 7)


def utc_now() -> datetime:
    return datetime.now(timezone.utc)
