# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""The two ends of the hop test, played by the Mac over a node's USB
serial port (Meshtastic Python API), so one phone can test both:

- `HopResponder` stands in for a base logger at the base: it answers every
  0x13 HOP_PING addressed to its node with a 0x14 HOP_PONG built like the
  app's `BaseLogger._answer` (hops, SNR, RSSI and relay of the ping as the
  base radio heard it, the base's tx power and role, its receive time and
  processing time; no position) and sends it with the ping's hop_start
  (`pong_hop_limit_for`). `pause()` / `resume()` stop and restart answering
  with the port held open ("the logger stopped").
- `HopWalker` stands in for a walker: sends 0x13 pings to a base and
  collects the pongs that come back (for the app as the logger).

Both keep the serial API open while they run. On an ESP32 board that turns
the node's Bluetooth off until a reboot (CLAUDE.md, Bench), so use them on
a node the phone is NOT connected to, and reboot an ESP32 afterwards
(`meshtastic.serial_session` does). On nRF52 the node's own Bluetooth
link blips once when the port opens. Opening a Heltec V3's port also
resets it (~10 s of boot before it answers).
"""

from __future__ import annotations

import threading
import time
from contextlib import ExitStack
from dataclasses import dataclass
from datetime import datetime
from typing import Any, Callable

from ..hop_wire import (
    PRIVATE_APP, HopPing, HopPong, hops_travelled, ms_of_utc_day, pong_hop_limit_for, utc_now,
)

Log = Callable[[str], None]


def _pub_subscribe(fn: Callable[..., None]) -> None:
    from pubsub import pub  # the meshtastic package's dependency
    pub.subscribe(fn, "meshtastic.receive")


def _pub_unsubscribe(fn: Callable[..., None]) -> None:
    from pubsub import pub
    try:
        pub.unsubscribe(fn, "meshtastic.receive")
    except Exception:  # noqa: BLE001 - already gone
        pass


def _default_connect(port: str) -> Any:
    from . import meshtastic as mt
    return mt.connect(port)


def _is_private_app(decoded: dict[str, Any]) -> bool:
    p = decoded.get("portnum")
    return p in ("PRIVATE_APP", PRIVATE_APP)


def _payload(decoded: dict[str, Any]) -> bytes:
    p = decoded.get("payload", b"")
    if isinstance(p, str):  # some API versions hand base64 text
        import base64
        return base64.b64decode(p)
    return bytes(p)


def _node_num(iface: Any) -> int:
    for get in (lambda: iface.localNode.nodeNum, lambda: iface.myInfo.my_node_num):
        try:
            n = get()
            if isinstance(n, int) and n > 0:
                return n
        except Exception:  # noqa: BLE001 - API shape differs between versions
            continue
    raise RuntimeError("could not read the node's own number over serial")


@dataclass
class HeardPing:
    """One 0x13 the responder heard, with its header as the radio saw it."""
    at: datetime
    sender: int
    ping: HopPing
    hop_start: int
    hop_limit: int
    relay: int | None
    hops: int | None
    snr: float | None
    rssi: int | None
    answered: bool
    pong_hop_limit: int | None = None


class _SerialEnd:
    """Shared plumbing: one open serial API connection plus the receive
    subscription, both closed on exit."""

    def __init__(self, port: str, *, log: Log | None = None,
                 connect: Callable[[str], Any] = _default_connect,
                 subscribe: Callable[[Callable[..., None]], None] = _pub_subscribe,
                 unsubscribe: Callable[[Callable[..., None]], None] = _pub_unsubscribe) -> None:
        self.port = port
        self.log = log or (lambda s: None)
        self._connect, self._subscribe, self._unsubscribe = connect, subscribe, unsubscribe
        self._stack: ExitStack | None = None
        self.iface: Any = None
        self.me = 0
        self._lock = threading.Lock()

    def __enter__(self) -> "_SerialEnd":
        self._stack = ExitStack()
        self.iface = self._stack.enter_context(self._connect(self.port))
        self.me = _node_num(self.iface)
        self._opened()
        self._subscribe(self.on_receive)
        return self

    def __exit__(self, *exc: object) -> None:
        self._unsubscribe(self.on_receive)
        if self._stack is not None:
            self._stack.close()
        self._stack, self.iface = None, None

    def _opened(self) -> None:
        pass

    def on_receive(self, packet: dict[str, Any], interface: Any = None) -> None:  # pubsub listener
        raise NotImplementedError


class HopResponder(_SerialEnd):
    """A base logger stand-in on the base's serial port (see the module)."""

    def __init__(self, port: str, *, answering: bool = True, clock: Callable[[], datetime] = utc_now,
                 perf: Callable[[], float] = time.perf_counter, **kw: Any) -> None:
        super().__init__(port, **kw)
        self.answering = answering
        self.heard: list[HeardPing] = []
        self._clock, self._perf = clock, perf
        self.tx_power: int | None = None
        self.role: int | None = None
        self.configured_hop_limit: int | None = None

    def _opened(self) -> None:
        try:
            lc = self.iface.localNode.localConfig
            self.tx_power = int(lc.lora.tx_power)
            self.role = int(lc.device.role)
            self.configured_hop_limit = int(lc.lora.hop_limit) or None
        except Exception:  # noqa: BLE001 - unknown is a valid answer
            pass
        self.log(f"hop responder on {self.port} as !{self.me:08x}"
                 f" (tx {self.tx_power} dBm, role {self.role})")

    def pause(self) -> None:
        """Stop answering (the logger was closed); pings are still heard."""
        self.answering = False

    def resume(self) -> None:
        self.answering = True

    @property
    def answered(self) -> list[HeardPing]:
        return [h for h in self.heard if h.answered]

    def on_receive(self, packet: dict[str, Any], interface: Any = None) -> None:
        if interface is not None and self.iface is not None and interface is not self.iface:
            return
        decoded = packet.get("decoded") or {}
        if not _is_private_app(decoded) or packet.get("to") != self.me:
            return
        ping = HopPing.decode(_payload(decoded))
        if ping is None:
            return
        t0, at = self._perf(), self._clock()
        sender = int(packet.get("from", 0))
        hop_start = int(packet.get("hopStart", 0) or 0)
        hop_limit = int(packet.get("hopLimit", 0) or 0)
        relay = packet.get("relayNode")
        hops = hops_travelled(hop_start, hop_limit, relay, sender)
        snr, rssi = packet.get("rxSnr"), packet.get("rxRssi")
        heard = HeardPing(at=at, sender=sender, ping=ping, hop_start=hop_start, hop_limit=hop_limit,
                          relay=relay, hops=hops, snr=snr, rssi=rssi, answered=False)
        with self._lock:
            self.heard.append(heard)
        if not self.answering:
            self.log(f"  heard 0x13 #{ping.seq} from !{sender:08x} (not answering)")
            return
        pong = HopPong(
            ping.run_id, ping.seq, hops=hops, snr_db=snr, rssi_dbm=rssi,
            relay_byte=relay if (hops or 0) > 0 else None,
            base_tx_power_dbm=self.tx_power, base_role=self.role,
            base_rx_ms_of_day=ms_of_utc_day(at),
            base_proc_ms=int((self._perf() - t0) * 1000))
        limit = pong_hop_limit_for(hop_start, hops, self.configured_hop_limit, hop_limit=hop_limit)
        self.iface.sendData(pong.encode(), destinationId=sender, portNum=PRIVATE_APP,
                            wantAck=False, hopLimit=limit,
                            channelIndex=int(packet.get("channel", 0) or 0))
        heard.answered, heard.pong_hop_limit = True, limit
        self.log(f"  0x13 #{ping.seq} from !{sender:08x} (hop_start {hop_start}, hop_limit "
                 f"{hop_limit}, relay {relay}, snr {snr}) -> 0x14 with hop limit {limit}")


@dataclass
class PongHeard:
    at: datetime
    pong: HopPong
    hop_start: int
    hop_limit: int
    snr: float | None
    rssi: int | None


class HopWalker(_SerialEnd):
    """A walker stand-in on the mobile's serial port: sends 0x13 pings to
    `base` and keeps the 0x14 pongs that answer them (see the module)."""

    def __init__(self, port: str, base: int, *, run_id: int = 0xBE5C, tx_power_dbm: int | None = None,
                 role: int | None = None, clock: Callable[[], datetime] = utc_now, **kw: Any) -> None:
        super().__init__(port, **kw)
        self.base, self.run_id = base, run_id
        self.tx_power, self.role = tx_power_dbm, role
        self.sent: dict[int, datetime] = {}
        self.pongs: dict[int, PongHeard] = {}
        self.others: list[dict[str, Any]] = []
        self._clock = clock

    def send(self, seq: int, *, hop_limit: int = 1) -> None:
        frame = HopPing(self.run_id, seq, self.tx_power, self.role).encode()
        self.sent[seq] = self._clock()
        self.iface.sendData(frame, destinationId=self.base, portNum=PRIVATE_APP, wantAck=False,
                            hopLimit=hop_limit)
        self.log(f"  0x13 #{seq} -> !{self.base:08x} (hop limit {hop_limit})")

    def on_receive(self, packet: dict[str, Any], interface: Any = None) -> None:
        if interface is not None and self.iface is not None and interface is not self.iface:
            return
        decoded = packet.get("decoded") or {}
        if not _is_private_app(decoded) or packet.get("from") != self.base:
            return
        pong = HopPong.decode(_payload(decoded))
        if pong is None or pong.run_id != self.run_id:
            with self._lock:
                self.others.append(packet)
            return
        with self._lock:
            self.pongs[pong.seq] = PongHeard(
                at=self._clock(), pong=pong,
                hop_start=int(packet.get("hopStart", 0) or 0),
                hop_limit=int(packet.get("hopLimit", 0) or 0),
                snr=packet.get("rxSnr"), rssi=packet.get("rxRssi"))
        self.log(f"  0x14 #{pong.seq} from !{self.base:08x}: base heard us at {pong.snr_db} dB, "
                 f"{pong.hops} hops")


def send_telemetry(port: str, n: int, *, gap_s: float = 5, log: Log | None = None,
                   connect: Callable[[str], Any] = _default_connect,
                   sleep: Callable[[float], None] = time.sleep) -> int:
    """Have the node on `port` broadcast `n` device-telemetry packets on
    its primary channel, `gap_s` apart (ordinary mesh traffic for a
    Network Mode drive to hear). Returns how many went out."""
    sent = 0
    with connect(port) as iface:
        for i in range(n):
            if i:
                sleep(gap_s)
            iface.sendTelemetry()
            sent += 1
            (log or (lambda s: None))(f"  telemetry broadcast {sent}/{n} from {port}")
        sleep(3)  # let the last one leave before the port closes (a Heltec resets)
    return sent
