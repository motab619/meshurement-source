# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""An ESP32 board held in reset over its USB-UART (the Heltec V3's CP2102
with the usual auto-reset wiring: RTS -> EN, DTR -> IO0, as esptool uses).

RTS asserted with DTR released holds EN low: the chip is off, no radio, no
Bluetooth, for as long as the port stays open that way. Releasing RTS lets
it boot normally (IO0 high, not the download mode). This works whatever
firmware is on the board, so it is the bench's "base out of range" for a
MeshCore companion build, which has no USB console to change settings on.
"""

from __future__ import annotations

from typing import Any


class ResetHold:
    """`start()` holds the board in reset, `release()` lets it boot. Always
    `release()` (a `finally`), or the board stays off until unplugged."""

    def __init__(self, port: str, *, serial_factory: Any = None) -> None:
        self.port = port
        self._factory = serial_factory
        self._ser: Any = None

    @property
    def held(self) -> bool:
        return self._ser is not None

    def start(self) -> None:
        if self._ser is not None:
            return
        factory = self._factory
        if factory is None:
            import serial  # pyserial, a bench dependency
            factory = serial.Serial
        ser = factory()
        ser.port = self.port
        ser.baudrate = 115200
        # Set before open so the lines come up already in the reset state.
        ser.dtr = False
        ser.rts = True
        ser.open()
        ser.dtr = False
        ser.rts = True
        self._ser = ser

    def release(self) -> None:
        ser, self._ser = self._ser, None
        if ser is None:
            return
        try:
            ser.dtr = False
            ser.rts = False   # EN high, IO0 high: a normal boot
        finally:
            ser.close()
