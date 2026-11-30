# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""The Mac's stand-ins for a base logger and a walker (`radios/hop_logger.py`)
against a fake Meshtastic serial interface: what they answer, with which
hop limit, and what they ignore. Also the `.meshlog` reader and fixture."""

from __future__ import annotations

import base64
import contextlib
import io
import json
import zipfile
from datetime import datetime, timezone
from types import SimpleNamespace
from typing import Any, Iterator

from bench import meshlog
from bench.hop_wire import PRIVATE_APP, HopPing, HopPong, ms_of_utc_day
from bench.radios import hop_logger

BASE, WALKER = 0x20, 0x10
AT = datetime(2026, 11, 20, 12, 0, 1, tzinfo=timezone.utc)


class FakeIface:
    def __init__(self, me: int) -> None:
        lc = SimpleNamespace(lora=SimpleNamespace(tx_power=22, hop_limit=3), device=SimpleNamespace(role=0))
        self.localNode = SimpleNamespace(nodeNum=me, localConfig=lc)
        self.sent: list[dict[str, Any]] = []
        self.telemetry = 0

    def sendData(self, data: bytes, **kw: Any) -> None:  # noqa: N802 - the API's name
        self.sent.append({"data": data, **kw})

    def sendTelemetry(self) -> None:  # noqa: N802
        self.telemetry += 1


def opener(iface: FakeIface, opened: list[str]) -> Any:
    @contextlib.contextmanager
    def connect(port: str) -> Iterator[FakeIface]:
        opened.append(port)
        yield iface
        opened.append("closed")
    return connect


def packet(payload: bytes, *, frm: int, to: int, hop_start: int = 3, hop_limit: int = 3,
           relay: int | None = None, port: Any = "PRIVATE_APP", channel: int = 0) -> dict[str, Any]:
    p: dict[str, Any] = {"from": frm, "to": to, "decoded": {"portnum": port, "payload": payload},
                         "rxSnr": -6.25, "rxRssi": -104, "channel": channel}
    if hop_start:
        p["hopStart"] = hop_start
    if hop_limit:
        p["hopLimit"] = hop_limit
    if relay is not None:
        p["relayNode"] = relay
    return p


def responder(iface: FakeIface, subs: list[Any], opened: list[str], **kw: Any) -> hop_logger.HopResponder:
    return hop_logger.HopResponder("/dev/cu.base", connect=opener(iface, opened), subscribe=subs.append,
                                   unsubscribe=subs.remove, clock=lambda: AT,
                                   perf=iter([1.0, 1.004] * 10).__next__, **kw)


def test_responder_answers_like_the_apps_base_logger() -> None:
    iface, subs, opened = FakeIface(BASE), [], []
    with responder(iface, subs, opened) as r:
        assert subs == [r.on_receive] and opened == ["/dev/cu.base"]
        ping = HopPing(0xBEEF, 513, 1, 1)
        r.on_receive(packet(ping.encode(), frm=WALKER, to=BASE, hop_start=3, hop_limit=1, relay=0x3F))
    assert subs == [] and opened[-1] == "closed"
    assert len(iface.sent) == 1
    sent = iface.sent[0]
    assert sent["destinationId"] == WALKER and sent["portNum"] == PRIVATE_APP
    assert sent["wantAck"] is False and sent["hopLimit"] == 3, "the ping's hop_start"
    pong = HopPong.decode(sent["data"])
    assert pong == HopPong(0xBEEF, 513, hops=2, snr_db=-6.25, rssi_dbm=-104, relay_byte=0x3F,
                           base_tx_power_dbm=22, base_role=0, base_rx_ms_of_day=ms_of_utc_day(AT),
                           base_proc_ms=4)
    h = r.heard[0]
    assert (h.hop_start, h.hop_limit, h.hops, h.answered, h.pong_hop_limit) == (3, 1, 2, True, 3)


def test_responder_direct_only_ping_is_answered_on_hop_limit_zero() -> None:
    iface, subs, opened = FakeIface(BASE), [], []
    with responder(iface, subs, opened) as r:
        # Sent with hop limit 0: the API leaves both fields out; heard
        # straight from the sender (relay byte = its last byte).
        r.on_receive(packet(HopPing(1, 2).encode(), frm=WALKER, to=BASE, hop_start=0, hop_limit=0,
                            relay=WALKER & 0xFF))
    assert iface.sent[0]["hopLimit"] == 0
    assert HopPong.decode(iface.sent[0]["data"]).hops == 0  # type: ignore[union-attr]
    assert (r.heard[0].hop_start, r.heard[0].hop_limit) == (0, 0)


def test_responder_ignores_other_traffic_and_pauses() -> None:
    iface, subs, opened = FakeIface(BASE), [], []
    with responder(iface, subs, opened) as r:
        r.on_receive(packet(HopPing(1, 1).encode(), frm=WALKER, to=0x99))             # not ours
        r.on_receive(packet(b"ping", frm=WALKER, to=BASE))                             # ASCII ping
        r.on_receive(packet(HopPing(1, 1).encode(), frm=WALKER, to=BASE, port="TEXT_MESSAGE_APP"))
        r.on_receive(packet(HopPong(1, 1).encode(), frm=WALKER, to=BASE))              # a pong
        r.on_receive(packet(HopPing(1, 1).encode(), frm=WALKER, to=BASE), interface=object())
        assert iface.sent == [] and r.heard == []
        r.pause()
        r.on_receive(packet(HopPing(1, 2).encode(), frm=WALKER, to=BASE, port=PRIVATE_APP))
        assert iface.sent == [] and len(r.heard) == 1 and not r.heard[0].answered
        r.resume()
        r.on_receive(packet(base64.b64encode(HopPing(1, 3).encode()).decode(), frm=WALKER, to=BASE))  # type: ignore[arg-type]
        assert len(iface.sent) == 1 and [h.ping.seq for h in r.answered] == [3]


def test_walker_sends_pings_and_keeps_its_pongs() -> None:
    iface, subs, opened = FakeIface(WALKER), [], []
    w = hop_logger.HopWalker("/dev/cu.mobile", BASE, run_id=0xBE5C, tx_power_dbm=20, role=1,
                             connect=opener(iface, opened), subscribe=subs.append, unsubscribe=subs.remove,
                             clock=lambda: AT)
    with w:
        w.send(1)
        w.send(2, hop_limit=0)
        assert HopPing.decode(iface.sent[0]["data"]) == HopPing(0xBE5C, 1, 20, 1)
        assert iface.sent[0]["destinationId"] == BASE and iface.sent[1]["hopLimit"] == 0
        w.on_receive(packet(HopPong(0xBE5C, 1, hops=0, snr_db=-5.5).encode(), frm=BASE, to=WALKER))
        w.on_receive(packet(HopPong(0x1111, 2, hops=0).encode(), frm=BASE, to=WALKER))   # other run
        w.on_receive(packet(HopPong(0xBE5C, 2, hops=0).encode(), frm=0x77, to=WALKER))   # other node
    assert list(w.pongs) == [1] and w.pongs[1].pong.snr_db == -5.5
    assert len(w.others) == 1 and w.sent.keys() == {1, 2}


def test_send_telemetry() -> None:
    iface, opened = FakeIface(BASE), []
    sleeps: list[float] = []
    n = hop_logger.send_telemetry("/dev/cu.base", 3, gap_s=5, connect=opener(iface, opened),
                                  sleep=sleeps.append)
    assert n == 3 and iface.telemetry == 3 and sleeps == [5, 5, 3]


# -- .meshlog ------------------------------------------------------------------


def test_fixture_round_trips_and_is_readable() -> None:
    data = meshlog.build_fixture(
        node_num=BASE, node_name="Base", started=AT, ended=AT, walker=WALKER, run_id=0x4242,
        probes=[meshlog.HeardProbe(at=AT, seq=3)],
        packets=[meshlog.HeardPacket(at=AT, mesh_packet_id=77)], log_uuid="u")
    ml = meshlog.read(data)
    assert ml.problems() == []
    assert ml.log["uuid"] == "u" and ml.log["install_id"] == "bench-fixture"
    probe = ml.tables["probes.csv"][0]
    assert (probe["run_id"], probe["seq"], probe["from_node_num"], probe["answered"]) == \
        ("16962", "3", str(WALKER), "false")
    assert ml.tables["packets.csv"][0]["mesh_packet_id"] == "77"
    assert ml.headers["probes.csv"] == meshlog.PROBE_COLUMNS
    assert probe["timestamp_utc"].endswith("Z")


def test_reader_names_what_is_wrong() -> None:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("manifest.json", json.dumps({"format": "other", "version": 2, "base_log": {},
                                                "files": {"probes.csv": 5}}))
        z.writestr("probes.csv", "timestamp_utc,seq\n1,2\n")
    problems = meshlog.read(buf.getvalue()).problems()
    assert "format 'other'" in problems and "version 2" in problems
    assert "no uuid / install_id" in problems and "packets.csv missing" in problems
    assert any("probes.csv lacks" in p for p in problems)
    assert any("manifest says 5 rows, file has 1" in p for p in problems)
    for bad in (b"not a zip", _zip_without_manifest()):
        try:
            meshlog.read(bad)
        except ValueError:
            continue
        raise AssertionError("read() accepted a non-meshlog")


def _zip_without_manifest() -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("probes.csv", "a\n")
    return buf.getvalue()


def test_db_time() -> None:
    assert meshlog.parse_db_time(1_700_000_000) == datetime.fromtimestamp(1_700_000_000, timezone.utc)
    assert meshlog.parse_db_time("2026-11-20T12:00:01Z") == AT
