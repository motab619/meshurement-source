# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""The test mesh, two-way, base logger and Network Mode scenarios end to
end against a scripted bench (`World`): a phone app that follows the app's
rules (classic pings wait past a relay's receipt, the probe detector, the
base logger, the base-log merge, Network Mode rows and traces) and nodes
reached over fake serial ports. Each scenario passes when the world
behaves like the app should, and the right check fails when it doesn't."""

from __future__ import annotations

import base64
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any

import pytest

from bench import config, meshlog
from bench.app import BenchCommandError
from bench.radios import hop_logger
from bench.radios import meshtastic as mt
from bench.scenarios import (
    ALL, Context, base_logger, common, network_drive, radio_setup, relay_setup, test_mesh_put_back,
    two_way,
)

from .conftest import FakeApp, FakeClock, base_state, make_snapshot

PSK = bytes(range(32))
BASE, MOBILE, RELAY = 0xA385, 0x1234, 0x5577
PORTS = {"base": "/dev/cu.base", "mobile": "/dev/cu.mobile", "relay": "/dev/cu.relay"}
MOBILE_PUB = "ab" * 32
REPLY_MS = common.REPLY_TIMEOUT_SEC * 1000
T0 = datetime(2026, 11, 20, 12, tzinfo=timezone.utc)


def cfg(*, relay: bool = True, base_board: str = "heltec-v3", relay_board: str = "t1000-e") -> config.BenchConfig:
    c = config.BenchConfig(path=Path("/dev/null"), reports_dir=Path("/tmp"), firmware_cache=Path("/tmp"))
    c.radios["base"] = config.RadioConfig("base", "B1", base_board, "meshtastic", "base")
    c.radios["mobile"] = config.RadioConfig("mobile", "M1", "t1000-e", "meshtastic", "mobile")
    if relay:
        c.radios["relay"] = config.RadioConfig("relay", "R1", relay_board, "meshtastic", "relay")
    return c


class World:
    """The phone app and the nodes, one probe slot per `tick`."""

    def __init__(self, app: FakeApp) -> None:
        self.app = app
        self.prefs: dict[str, Any] = {"test_channel_psk": base64.b64encode(PSK).decode()}
        self.base_key = self.mobile_key = PSK
        self.relays: list[dict[str, Any]] = []
        self.relay_on_air = False          # a relay on MeshTest passing pings on
        self.relay_device = {"role": "CLIENT", "rebroadcast_mode": "ALL"}
        self.relay_admin: list[str] = []
        self.relay_writes_once = False     # an app that leaves the relay on core packets only
        self.relay_router = False          # an app that still makes the relay a ROUTER
        self.putback: dict[int, dict[str, Any]] = {}
        self.sessions: dict[int, dict[str, Any]] = {}
        self.session: dict[int, Any] | None = None
        self.rows: list[dict[str, Any]] = []   # packet_events (a few columns)
        self.corr: list[dict[str, Any]] = []   # ping_correlations
        self.session_relays: list[dict[str, Any]] = []
        self.track: list[tuple[int, float]] = []
        self.gaps: list[dict[str, Any]] = []
        self.serial: list[tuple[str, str, Any]] = []
        self.ticks = 0
        self.now = T0
        # two-way
        self.responder: Any = None
        self.retry_sec: int | None = None
        self.mode: str | None = None
        self.losses = 0
        self.stopped_at: str | None = None
        self.last_hop_tick = 0
        self.seq = 0
        self.app_follows_logger = True     # a broken app never leaves classic
        self.implicit_at_once = False      # a broken app reports a relay receipt at once
        # base logger
        self.connected = MOBILE
        self.mobile_cleared = False        # `backups` put the mobile back already
        self.logger_on = False
        self.logger_answered = 0
        self.logger_probes: list[int] = []
        self.base_logs: list[dict[str, Any]] = []
        self.imported: list[dict[str, Any]] = []
        self.walker: Any = None
        # network
        self.quiet_ticks: int | None = None
        self.paint_originator = False      # a broken paint rule
        app.on_poll = self.tick
        app.query_handler = self.query
        h = app.handlers
        h.update({
            "channelKey.get": lambda a: self.prefs.get("test_channel_psk"),
            "prefs.get": lambda a: self.prefs.get(a["key"]),
            "prefs.set": self._prefs_set,
            "map.create": lambda a: 1,
            "gps.set": self._gps,
            "session.start": self.start,
            "session.end": self.end,
            "radio.reconnect": self.reconnect,
            "radio.scan": lambda a: [{"id": "BLE-R", "name": "SOLR_5577", "protocol": "meshtastic", "rssi": -40},
                                     {"id": "BLE-B", "name": "BASE_a385", "protocol": "meshtastic", "rssi": -40}],
            "relay.setup": self.relay_setup,
            "testmesh.list": self.testmesh_list,
            "testmesh.putBack": self.putback_node,
            "probe.hopRetrySec": self._retry,
            "session.counts": self.counts,
            "session.pathSummary": self.path_summary,
            "logger.start": self.logger_start,
            "logger.stop": self.logger_stop,
            "logger.state": lambda a: self._logger_state(),
            "baselog.list": lambda a: [dict(l) for l in self.base_logs + self.imported],
            "baselog.export": self.export,
            "baselog.import": self.import_,
            "baselog.merge": self.merge,
            "network.start": self.network_start,
            "network.state": self.network_state,
            "network.paint": self.paint,
        })
        self.refresh()

    # -- state -------------------------------------------------------------

    def _prefs_set(self, a: dict[str, Any]) -> bool:
        if a["value"] is None:
            self.prefs.pop(a["key"], None)
        else:
            self.prefs[a["key"]] = a["value"]
        return True

    def _retry(self, a: dict[str, Any]) -> dict[str, Any]:
        self.retry_sec = a["sec"]
        return self.probe_state()

    @property
    def reachable(self) -> bool:
        return self.base_key == self.mobile_key

    @property
    def on_public(self) -> bool:
        key = self.mobile_key if self.connected == MOBILE else self.base_key
        return len(key) <= 1

    @property
    def direct_only(self) -> bool:
        return bool(self.prefs.get("probe_direct_only")) and bool(self.relays)

    def probe_state(self) -> dict[str, Any]:
        n = len(self.relays)
        return {"mode": self.mode, "loggerStoppedAt": self.stopped_at, "directOnly": self.direct_only,
                "hopProbeHopLimit": 0 if self.direct_only else max(min(n, 3), 1),
                "classicHopLimit": max(min(n, 3), 1), "hopRetrySec": self.retry_sec}

    def refresh(self) -> None:
        st = self.app.state_data
        st["app"]["platform"] = "ios"
        st["radio"].update({"ready": True, "state": "ready", "nodeId": self.connected,
                            "onPublicChannel": self.on_public,
                            "primaryChannel": "" if self.on_public else "MeshTest"})
        st["roles"].update({"base": BASE, "mobile": None if self.mobile_cleared else MOBILE,
                            "baseDevice": "BLE-B", "mobileDevice": None if self.mobile_cleared else "BLE-M",
                            "basePreset": "MEDIUM_FAST", "relays": [dict(r) for r in self.relays]})
        ids = {BASE: "BLE-B", MOBILE: "BLE-M", RELAY: "BLE-R"}
        st["radio"]["descriptor"] = {"id": ids[self.connected], "name": ""}
        s = self.session
        st["session"] = None if s is None else {"id": s["id"], "mode": s["mode"], "runId": s["run_id"],
                                                 "probeKind": s["probe_kind"]}
        st["probe"] = self.probe_state()

    def _gps(self, a: dict[str, Any]) -> bool:
        if self.session and self.session["mode"] == "network":
            self.track.append((self.session["id"], a["lat"]))
        return True

    # -- sessions ----------------------------------------------------------

    def _new_session(self, mode: str, *, run_id: int | None = None) -> dict[str, Any]:
        sid = len(self.sessions) + 1
        row = {"id": sid, "coverage_map_id": 1, "ping_interval_sec": 10, "lora_preset": "MEDIUM_FAST",
               "protocol": "meshtastic", "mode": mode, "run_id": run_id,
               "probe_kind": "classic" if run_id else None, "started_at": self.now.timestamp(),
               "ended_at": None, "channel_name": "" if self.on_public else "MeshTest"}
        self.sessions[sid] = row
        self.session = row
        self.mode = "detecting" if run_id else None
        self.losses, self.stopped_at, self.last_hop_tick = 0, None, self.ticks
        if mode == "base":
            for r in self.relays:
                self.session_relays.append({"session_id": sid, "node_num": r["nodeNum"],
                                            "name": r["name"], "first_heard_at": None})
        self.app.emit("session", id=sid, active=True)
        self.refresh()
        return row

    def start(self, a: dict[str, Any]) -> int:
        if self.on_public:
            raise BenchCommandError("session.start: Your node is on the public channel — run "
                                    "Settings → Node Setup first")
        if self.logger_on:
            raise BenchCommandError("session.start: This device is the base logger.")
        return self._new_session("base", run_id=0x4242)["id"]

    def end(self, a: dict[str, Any]) -> bool:
        if self.session is not None:
            self.session["ended_at"] = self.now.timestamp()
            self.app.emit("session", id=self.session["id"], active=False)
        self.session, self.mode = None, None
        self.refresh()
        return True

    def reconnect(self, a: dict[str, Any]) -> dict[str, Any]:
        target = {"BLE-B": BASE, "BLE-M": MOBILE, "BLE-R": RELAY}.get(a.get("id", ""), self.connected)
        self.connected = target
        self.app.emit("link", state="disconnected")
        self.app.emit("link", state="ready")
        self.refresh()
        return dict(self.app.state_data["radio"])

    # -- the probe slot ------------------------------------------------------

    def _row(self, **kw: Any) -> dict[str, Any]:
        r = {"id": len(self.rows) + 1, "session_id": self.session["id"] if self.session else 0,  # type: ignore[index]
             "timestamp": self.now.timestamp(), "hop_count": 0, "hop_start": None, "relay_node": None,
             "seq": None, "uplink_snr": None, "uplink_hop_count": None, "source_kind": "passive",
             "from_node_num": None, "mesh_packet_id": None, "route_out": None, "trace_error": None, **kw}
        self.rows.append(r)
        return r

    def tick(self) -> None:
        self.ticks += 1
        self.now += timedelta(seconds=10)
        s = self.session
        if s is None or s["ended_at"] is not None:
            return
        if s["mode"] == "network":
            self._network_tick(s)
            return
        if s["run_id"] is None:
            self._classic()
            return
        kind = "hop"
        if self.mode == "hop" and self.losses >= 3:
            kind = "classic"
        elif self.mode == "classic":
            retry_ticks = max(1, (self.retry_sec or 300) // 10)
            kind = "hop" if self.ticks - self.last_hop_tick >= retry_ticks else "classic"
        if kind == "classic":
            status = self._classic()
            if self.mode == "hop":
                self.losses = 0
                if status == "received":
                    self.mode = "classic"
                    self.stopped_at = self.now.isoformat()
                    self.app.emit("probe", **self.probe_state())
                    self.refresh()
            return
        self._hop(s)

    def _classic(self) -> str:
        tx = self._row(direction="tx", from_node_num=MOBILE, mesh_packet_id=9000 + len(self.rows))
        if self.reachable:
            status, ms = "received", 900
            self._row(direction="ack", from_node_num=BASE)
        elif self.relay_on_air:
            status, ms = "implicit", 900 if self.implicit_at_once else REPLY_MS
        else:
            status, ms = "timeout", REPLY_MS
        self.corr.append({"tx": tx["id"], "status": status})
        self.app.emit("ping", status=status, fromBase=status == "received", ms=ms)
        self.refresh()
        return status

    def _hop(self, s: dict[str, Any]) -> None:
        self.seq += 1
        limit = self.probe_state()["hopProbeHopLimit"]
        tx = self._row(direction="tx", from_node_num=MOBILE, seq=self.seq, hop_start=limit)
        self.last_hop_tick = self.ticks
        r = self.responder
        answered = False
        if r is not None and r.open and self.reachable:
            heard = hop_logger.HeardPing(at=self.now, sender=MOBILE, ping=hop_logger.HopPing(0x4242, self.seq),
                                         hop_start=limit, hop_limit=limit, relay=None, hops=0,
                                         snr=-6.25, rssi=-101, answered=r.answering,
                                         pong_hop_limit=limit if r.answering else None)
            r.heard.append(heard)
            answered = r.answering
        status = "received" if answered else "timeout"
        if answered:
            self._row(direction="ack", from_node_num=BASE, seq=self.seq, uplink_snr=-6.25, uplink_hop_count=0)
        self.corr.append({"tx": tx["id"], "status": status})
        self.app.emit("ping", status=status, fromBase=answered, ms=900 if answered else REPLY_MS)
        before = self.mode
        if self.mode == "detecting":
            self.mode = "hop" if answered else "classic"
        elif self.mode == "hop":
            self.losses = 0 if answered else self.losses + 1
        elif self.mode == "classic" and answered and self.app_follows_logger:
            self.mode, self.stopped_at = "hop", None
        if self.mode == "hop" and before != "hop":
            s["probe_kind"] = "hop"
        if self.mode != before:
            self.app.emit("probe", **self.probe_state())
        self.refresh()

    # -- relay / put back ------------------------------------------------------

    def relay_setup(self, a: dict[str, Any]) -> dict[str, Any]:
        self.app.emit("setup", role="relay", step="Connecting to the relay node…")
        self.app.emit("setup", role="relay", step="Backing up…")
        self.app.emit("setup", role="relay", step="Making it a relay…")
        self.relay_device = {"role": "ROUTER" if self.relay_router else "CLIENT",
                             "rebroadcast_mode": "CORE_PORTNUMS_ONLY" if self.relay_writes_once else "ALL"}
        if a.get("allowRemoteChanges", True):
            self.relay_admin = [MOBILE_PUB]
        relay = {"nodeNum": RELAY, "name": "MeshTest Relay 1", "index": 1, "label": "Relay 1",
                 "deviceId": a["id"], "remoteAdminNode": MOBILE if self.relay_admin else None}
        self.relays = [relay]
        self.relay_on_air = True
        self.putback.setdefault(RELAY, {"nodeNum": RELAY, "role": "relay", "name": "Relay 1",
                                        "restored": False, "hasOriginal": True})
        self.refresh()
        return relay

    def testmesh_list(self, a: dict[str, Any]) -> list[dict[str, Any]]:
        for node, role in ((MOBILE, "mobile"), (BASE, "base")):
            self.putback.setdefault(node, {"nodeNum": node, "role": role, "name": role,
                                           "restored": False, "hasOriginal": True})
        return [dict(e) for e in self.putback.values()]

    def putback_node(self, a: dict[str, Any]) -> dict[str, Any]:
        node = a.get("nodeNum", self.connected)
        if node != self.connected:
            raise BenchCommandError("testmesh.putBack: not the connected node")
        self.testmesh_list({})
        revoked = False
        if node == RELAY:
            self.relay_device = {"role": "CLIENT", "rebroadcast_mode": "ALL"}
            revoked = bool(self.relay_admin)
            self.relay_admin = []
            self.relays = []
            self.relay_on_air = False
        self.putback[node]["restored"] = True
        self.app.emit("link", state="disconnected")
        self.app.emit("link", state="ready")
        self.refresh()
        return {"backup": {"nodeNum": node, "original": True}, "steps": ["Restoring…", "Done"],
                "reboots": True, "revokedMobileKey": revoked, "adminKeys": 0, "rolesCleared": True}

    def counts(self, a: dict[str, Any]) -> dict[str, int]:
        rows = [r for r in self.rows if r["session_id"] == a["sessionId"]]
        relayed = sum(1 for r in rows if r["direction"] == "rx" and r["hop_count"] > 0)
        return {"all": len(rows), "baseMode": len(rows) - relayed, "relayed": relayed, "relayedInBaseMode": 0}

    def path_summary(self, a: dict[str, Any]) -> dict[str, Any]:
        sid = a["sessionId"]
        txs = {r["id"] for r in self.rows if r["session_id"] == sid and r["direction"] == "tx"}
        st = [c["status"] for c in self.corr if c["tx"] in txs]
        direct = st.count("received")
        lost = sum(s in common.LOST_STATUSES for s in st)
        return {"relays": [{"nodeNum": r["nodeNum"]} for r in self.relays], "onAir": direct + lost,
                "direct": direct, "viaRelay": 0, "lost": lost,
                "text": f"Direct on {direct * 100 // max(direct + lost, 1)} % of the route."}

    # -- base logger -------------------------------------------------------------

    def _logger_state(self) -> dict[str, Any]:
        return {"on": self.logger_on, "answering": self.logger_on, "logging": self.logger_on,
                "answered": self.logger_answered,
                "logId": self.base_logs[-1]["id"] if self.logger_on and self.base_logs else None}

    def logger_start(self, a: dict[str, Any]) -> dict[str, Any]:
        if self.on_public:
            return {"refused": "The node is on the public channel. The base logger only answers "
                               "on the private test channel", **self._logger_state()}
        self.logger_on = True
        self.base_logs.append({"id": len(self.base_logs) + 1, "uuid": "own-1", "imported": False,
                               "node_num": BASE, "ended_at": None, "probes": 0})
        return {"refused": None, **self._logger_state()}

    def logger_stop(self, a: dict[str, Any]) -> dict[str, Any]:
        self.logger_on = False
        for l in self.base_logs:
            l["ended_at"] = l["ended_at"] or 1
        return self._logger_state()

    def walker_ping(self, walker: Any, seq: int) -> None:
        """The app's logger hears a 0x13 from the Mac's walker and answers."""
        if not (self.logger_on and self.connected == BASE and self.reachable):
            return
        self.logger_answered += 1
        self.logger_probes.append(seq)
        walker.pongs[seq] = hop_logger.PongHeard(
            at=self.now, pong=hop_logger.HopPong(walker.run_id, seq, hops=0, snr_db=-5.5, rssi_dbm=-99,
                                                 base_tx_power_dbm=22, base_role=0,
                                                 base_rx_ms_of_day=1000, base_proc_ms=4),
            hop_start=1, hop_limit=1, snr=-4.0, rssi=-98)

    def export(self, a: dict[str, Any]) -> dict[str, Any]:
        log = next(l for l in self.base_logs if l["id"] == a["logId"])
        data = meshlog.build_fixture(node_num=BASE, node_name="MeshTest Base", started=T0,
                                     ended=self.now, walker=MOBILE, run_id=0xBE5C,
                                     probes=[meshlog.HeardProbe(at=self.now, seq=s) for s in self.logger_probes],
                                     install_id="this-phone", log_uuid=log["uuid"])
        return {"logId": log["id"], "fileName": "MeshTest-Base-2026-11-20.meshlog", "size": len(data),
                "data": base64.b64encode(data).decode()}

    def import_(self, a: dict[str, Any]) -> dict[str, Any]:
        ml = meshlog.read(base64.b64decode(a["data"]))
        if ml.log["install_id"] == "this-phone":
            raise BenchCommandError("baselog.import: FormatException: This base log was recorded on "
                                    "this device: it is already here.")
        replaced = any(l["uuid"] == ml.log["uuid"] for l in self.imported)
        self.imported = [l for l in self.imported if l["uuid"] != ml.log["uuid"]]
        self.imported.append({"id": 100 + len(self.imported), "uuid": ml.log["uuid"], "imported": True,
                              "ml": ml})
        return {"logId": self.imported[-1]["id"], "replaced": replaced,
                "nodeName": ml.log.get("node_name"), "rows": len(ml.tables["probes.csv"])}

    def merge(self, a: dict[str, Any]) -> dict[str, Any] | None:
        if not self.imported:
            return None
        ml = self.imported[-1]["ml"]
        seqs = {int(r["seq"]) for r in ml.tables["probes.csv"]}
        pids = {int(r["mesh_packet_id"]) for r in ml.tables["packets.csv"]}
        sid = a["sessionId"]
        lost = []
        for c in self.corr:
            tx = self.rows[c["tx"] - 1]
            if tx["session_id"] != sid or c["status"] not in common.LOST_STATUSES:
                continue
            heard = (tx["seq"] in seqs) if tx["seq"] is not None else (tx["mesh_packet_id"] in pids)
            lost.append({"txEventId": tx["id"], "kind": "baseHeard" if heard else "baseNeverHeard"})
        heard = sum(l["kind"] == "baseHeard" for l in lost)
        return {"lostTotal": len(lost), "lostOutside": 0, "lostUnmatched": 0, "baseHeard": heard,
                "baseNeverHeard": len(lost) - heard, "lost": lost, "sentence": f"Of {len(lost)} lost pings"}

    # -- network -----------------------------------------------------------------

    def network_start(self, a: dict[str, Any]) -> int:
        row = self._new_session("network")
        self.quiet_ticks = None
        return row["id"]

    def network_state(self, a: dict[str, Any]) -> dict[str, Any]:
        on = bool(self.prefs.get("network_auto_trace", True))
        running = self.session is not None and self.session["mode"] == "network" and on
        return {"running": running, "blocked": None if running else ("off" if not on else "noSession"),
                "quietWindowSec": max(30, int(self.prefs.get("network_quiet_window_sec") or 60)),
                "tracesInLastHour": 0, "decision": "Waiting"}

    def heard_telemetry(self, n: int) -> None:
        s = self.session
        if s is None or s["mode"] != "network":
            return
        for _ in range(n):
            self._row(direction="rx", from_node_num=BASE)
        self.quiet_ticks = 0

    def _network_tick(self, s: dict[str, Any]) -> None:
        if self.quiet_ticks is None or not self.prefs.get("network_auto_trace", True):
            return
        self.quiet_ticks += 1
        quiet = max(30, int(self.prefs.get("network_quiet_window_sec") or 60))
        if self.quiet_ticks * 10 >= quiet + 20:
            self._row(direction="rx", from_node_num=BASE, source_kind="traceroute", route_out="[]")
            self.quiet_ticks = None

    def paint(self, a: dict[str, Any]) -> list[dict[str, Any]]:
        return [{"eventId": r["id"], "from": r["from_node_num"], "hops": r["hop_count"], "relayByte": None,
                 "paintsFor": r["from_node_num"], "viaRelay": False}
                for r in self.rows if r["session_id"] == a["sessionId"] and r["direction"] == "rx"
                and r["source_kind"] != "traceroute"]

    def reboot_mobile(self) -> None:
        s = self.session
        self.app.emit("link", state="disconnected")
        self.app.emit("link", state="ready")
        if s is not None and s["mode"] == "network":
            self.gaps.append({"session_id": s["id"], "start": 1, "end": 2})

    # -- the database ----------------------------------------------------------

    def query(self, sql: str) -> list[dict[str, Any]]:
        s = " ".join(sql.split()).lower()
        sid = None
        for key in ("session_id = ", "where id = "):
            if key in s:
                sid = int(s.split(key)[1].split()[0].rstrip(")"))
                break
        rows = [r for r in self.rows if r["session_id"] == sid]
        if s.startswith("select * from sessions"):
            return [dict(self.sessions[sid])]
        if "from sessions where id" in s and "probe_kind = '" in s:
            want = s.split("probe_kind = '")[1].split("'")[0]
            return [{"n": int(self.sessions[sid]["probe_kind"] == want)}]
        if "from sessions where id" in s:
            return [dict(self.sessions[sid])]
        if "from session_relays" in s:
            return [r for r in self.session_relays if r["session_id"] == sid]
        if "from track_points" in s:
            return [{"n": sum(1 for t in self.track if t[0] == sid)}]
        if "from session_link_gaps" in s:
            return [g for g in self.gaps if g["session_id"] == sid]
        if "group by p.ack_status" in s:
            txs = {r["id"] for r in rows if r["direction"] == "tx"}
            st = [c["status"] for c in self.corr if c["tx"] in txs]
            return [{"s": k, "n": st.count(k)} for k in set(st)]
        if "p.ack_status = 'received'" in s:
            txs = {r["id"] for r in rows if r["direction"] == "tx"}
            return [{"n": sum(1 for c in self.corr if c["tx"] in txs and c["status"] == "received")}]
        if "join ping_correlations" in s and "e.direction = 'tx'" in s:
            by = {c["tx"]: c["status"] for c in self.corr}
            return [{"id": r["id"], "timestamp": r["timestamp"], "seq": r["seq"],
                     "mesh_packet_id": r["mesh_packet_id"], "from_node_num": r["from_node_num"],
                     "ack_status": by[r["id"]]} for r in rows if r["direction"] == "tx"]
        if "from base_log_probes" in s:
            return [{"n": len(self.logger_probes)}]
        if "from base_log_packets" in s:
            return [{"n": len(self.logger_probes) + 2}]
        if "from base_log_counters" in s:
            return [{"n": 1}]
        if "from base_logs" in s:
            return [dict(l) for l in self.base_logs if l["id"] == sid]
        if "source_kind = 'traceroute'" in s:
            tr = [r for r in rows if r["source_kind"] == "traceroute"]
            return [{"n": len(tr)}] if "count(*)" in s else tr
        if "direction = 'ack'" in s and "count(*)" in s:
            return [{"n": sum(1 for r in rows if r["direction"] == "ack" and r["uplink_snr"] is not None)}]
        if "direction = 'ack'" in s:
            return [r for r in rows if r["direction"] == "ack" and r["uplink_snr"] is not None]
        if "direction = 'rx' and hop_count > 0" in s:
            return [r for r in rows if r["direction"] == "rx" and r["hop_count"] > 0]
        if "direction = 'tx' and seq is not null" in s:
            return [r for r in rows if r["direction"] == "tx" and r["seq"] is not None]
        if "count(*) from packet_events" in s and "direction = 'rx'" in s:
            return [{"n": sum(1 for r in rows if r["direction"] == "rx" and r["source_kind"] != "traceroute")}]
        if "select mode, ended_at, channel_name from sessions" in s:
            return [dict(self.sessions[sid])]
        raise AssertionError(f"fake DB: no answer for {sql!r}")


# -- fixtures ------------------------------------------------------------------


@pytest.fixture
def clock(monkeypatch: pytest.MonkeyPatch) -> FakeClock:
    c = FakeClock()
    for mod in (common, relay_setup, base_logger, network_drive, test_mesh_put_back):
        monkeypatch.setattr(mod, "time", c)
    return c


@pytest.fixture
def world(clock: FakeClock, monkeypatch: pytest.MonkeyPatch, tmp_path: Path) -> World:
    monkeypatch.setattr(config.RadioConfig, "port", lambda self: PORTS[self.name])
    monkeypatch.setattr(radio_setup, "_CACHE", tmp_path / "snapshots")
    app = FakeApp(base_state())
    w = World(app)

    def set_primary_psk(port: str, psk: bytes, *, name: str | None = None, settle_s: int = 20) -> None:
        w.serial.append(("set_primary_psk", port, psk))
        if port == PORTS["base"]:
            w.base_key = psk
        elif port == PORTS["mobile"]:
            w.mobile_key = psk
        w.refresh()

    def reboot(port: str, *, wait_s: int = 25) -> None:
        w.serial.append(("reboot", port, wait_s))
        if port == PORTS["mobile"] and wait_s == 0:
            w.reboot_mobile()

    def snap(port: str) -> mt.RadioSnapshot:
        if port == PORTS["relay"]:
            return make_snapshot(
                port=port, node_num=RELAY, node_id=f"!{RELAY:08x}", owner={"shortName": "SOLR"},
                channels=[{"index": 0, "role": "PRIMARY", "name": "MeshTest" if w.relay_on_air else "",
                           "psk": PSK.hex() if w.relay_on_air else "01", "enabled": True}],
                lora={"modem_preset": "MEDIUM_FAST" if w.relay_on_air else "LONG_FAST"},
                device=dict(w.relay_device), security={"admin_key": list(w.relay_admin), "public_key": "cc" * 32})
        if port == PORTS["mobile"]:
            return make_snapshot(port=port, device={"role": "CLIENT_MUTE", "rebroadcast_mode": "LOCAL_ONLY"},
                                 security={"admin_key": [], "public_key": MOBILE_PUB})
        return make_snapshot(port=port, node_num=BASE, security={"admin_key": [MOBILE_PUB], "public_key": "bb" * 32})

    def read_then_reboot(radio: config.RadioConfig, log: Any = None) -> mt.RadioSnapshot:
        w.serial.append(("read", radio.port(), None))
        out = snap(radio.port())
        if mt.bluetooth_off_after_serial(radio):
            w.serial.append(("reboot", radio.port(), 25))
        return out

    monkeypatch.setattr(mt, "set_primary_psk", set_primary_psk)
    monkeypatch.setattr(mt, "reboot", reboot)
    monkeypatch.setattr(mt, "snapshot", snap)
    monkeypatch.setattr(mt, "read_then_reboot", read_then_reboot)
    return w


def ctx_for(w: World, bench: config.BenchConfig | None = None, **options: Any) -> Context:
    return Context(cfg=bench or cfg(), app=w.app, log=lambda s: None, options=dict(options))


def run(name: str, w: World, bench: config.BenchConfig | None = None, **options: Any):
    return ALL[name](ctx_for(w, bench, **options))


def bad(res: Any) -> list[str]:
    return [f"{c['name']} [{c['detail']}]" for c in res.checks if not c["ok"]]


# -- relay-setup -------------------------------------------------------------------


def test_relay_setup_passes_and_reads_back_in_the_right_order(world: World) -> None:
    res = run("relay-setup", world)
    assert res.passed, bad(res)
    names = [c["name"] for c in res.checks]
    assert "relay: rebroadcast ALL" in names
    assert "relay: role CLIENT (an ESP32 ROUTER turns Bluetooth off)" in names
    assert "relay: admin key is the mobile's public key" in names
    assert "mobile: role CLIENT_MUTE (never relays)" in names
    # Read the relay before the phone connects, then after: each read is
    # followed by an ESP32 reboot only (the T1000-E relay keeps Bluetooth).
    reads = [(k, p) for k, p, _ in world.serial]
    assert reads[0] == ("read", PORTS["relay"])
    assert ("reboot", PORTS["relay"]) not in reads
    setup = world.app.called("relay.setup")
    assert setup == [{"id": "BLE-R", "name": "SOLR_5577", "protocol": "meshtastic", "rename": True,
                      "allowRemoteChanges": True}]
    assert radio_setup.cached("R1") is not None and radio_setup.cached("R1").device["role"] == "CLIENT"


def test_relay_setup_esp32_relay_is_rebooted_after_each_read(world: World) -> None:
    res = run("relay-setup", world, cfg(relay_board="heltec-v3"))
    assert res.passed, bad(res)
    ops = [(k, p) for k, p, _ in world.serial if p == PORTS["relay"]]
    assert ops == [("read", PORTS["relay"]), ("reboot", PORTS["relay"])] * 2


def test_relay_setup_flags_a_router_relay(world: World) -> None:
    world.relay_router = True
    res = run("relay-setup", world)
    assert bad(res) and all("role CLIENT" in b for b in bad(res)), bad(res)


def test_relay_setup_catches_a_relay_not_relaying_everything(world: World) -> None:
    world.relay_writes_once = True
    res = run("relay-setup", world)
    assert bad(res) and all("rebroadcast ALL" in b for b in bad(res)), bad(res)


def test_relay_setup_skips_without_a_relay_node(world: World) -> None:
    res = run("relay-setup", world, cfg(relay=False))
    assert res.skipped and "relay" in res.skipped and world.app.called("relay.setup") == []


def test_relay_session_needs_relay_setup(world: World) -> None:
    res = run("relay-session", world)
    assert not res.passed and "relay-setup" in res.checks[0]["detail"]


# -- relay-session -------------------------------------------------------------------


def test_relay_session_passes_on_an_open_bench(world: World) -> None:
    world.relay_setup({"id": "BLE-R"})
    res = run("relay-session", world)
    assert res.passed, bad(res)
    base_writes = [p for k, p, a in world.serial if k == "set_primary_psk"]
    assert base_writes == [PORTS["base"], PORTS["base"]]
    assert world.base_key == PSK and world.session is None
    statuses = [c["status"] for c in world.corr]
    assert "implicit" in statuses and "received" in statuses
    names = [c["name"] for c in res.checks]
    assert "a relay-only receipt resolves at the reply timeout, not at once" in names
    assert "relayed rows stored (rf_isolated)" not in names


def test_relay_session_flags_a_relay_receipt_taken_at_once(world: World) -> None:
    world.relay_setup({"id": "BLE-R"})
    world.implicit_at_once = True
    res = run("relay-session", world)
    assert [b for b in bad(res) if "not at once" in b] and len(bad(res)) == 1, bad(res)


def test_relay_session_rf_isolated_requires_the_relay_path(world: World) -> None:
    world.relay_setup({"id": "BLE-R"})
    res = run("relay-session", world, rf_isolated="true")
    failed_ = bad(res)
    assert any("relayed rows stored" in f for f in failed_)
    assert any("only through the relay" in f for f in failed_)


# -- two-way -------------------------------------------------------------------------


class FakeResponder:
    """`HopResponder` as the scenario sees it; the world answers through it."""
    instances: list["FakeResponder"] = []

    def __init__(self, port: str, *, answering: bool = True, log: Any = None, **kw: Any) -> None:
        self.port, self.answering, self.open = port, answering, False
        self.heard: list[hop_logger.HeardPing] = []
        FakeResponder.instances.append(self)

    def __enter__(self) -> "FakeResponder":
        self.open = True
        WORLD[0].responder = self
        return self

    def __exit__(self, *exc: object) -> None:
        self.open = False

    def pause(self) -> None:
        self.answering = False

    def resume(self) -> None:
        self.answering = True

    @property
    def answered(self) -> list[hop_logger.HeardPing]:
        return [h for h in self.heard if h.answered]


WORLD: list[World] = []


@pytest.fixture
def responder(world: World, monkeypatch: pytest.MonkeyPatch) -> type[FakeResponder]:
    WORLD[:] = [world]
    FakeResponder.instances.clear()
    monkeypatch.setattr(two_way, "HopResponder", FakeResponder)
    return FakeResponder


def test_two_way_passes_late_logger_stopped_logger_direct_only(world: World, responder: Any) -> None:
    world.relay_setup({"id": "BLE-R"})
    res = run("two-way", world)
    assert res.passed, bad(res)
    r = responder.instances[0]
    assert r.port == PORTS["base"] and not r.open
    names = [c["name"] for c in res.checks]
    assert any(n.startswith("logger started late is picked up") for n in names)
    assert "Direct only: the base radio heard the probe with hop_start 0, hop_limit 0" in names
    # The bench knob was set, then put back; the pref restored; the Heltec
    # base rebooted after the serial session.
    assert [a["sec"] for a in world.app.called("probe.hopRetrySec")] == [60, None]
    assert world.prefs.get("probe_direct_only") is None
    assert world.serial[-1] == ("reboot", PORTS["base"], 25)


def test_two_way_without_relays_skips_direct_only(world: World, responder: Any) -> None:
    res = run("two-way", world)
    assert res.passed, bad(res)
    assert not any(c["name"].startswith("Direct only") for c in res.checks)


def test_two_way_catches_an_app_that_ignores_a_late_logger(world: World, responder: Any) -> None:
    world.app_follows_logger = False
    res = run("two-way", world)
    assert any("picked up within the retry" in b for b in bad(res)), bad(res)


def test_two_way_reboots_an_nrf52_base_so_it_accepts_a_new_pairing(world: World, responder: Any) -> None:
    # Bench 2026-11-23: after the logger's serial session a T1000-E base
    # refused the phone's pairing in base-logger until it restarted.
    res = run("two-way", world, cfg(base_board="t1000-e"))
    assert res.passed, bad(res)
    assert ("reboot", PORTS["base"], 25) in world.serial


def test_two_way_needs_a_bench_build(world: World, responder: Any) -> None:
    def refuse(a: dict[str, Any]) -> Any:
        raise BenchCommandError("probe.hopRetrySec: Bad state: bench builds only")
    world.app.handlers["probe.hopRetrySec"] = refuse
    res = run("two-way", world)
    assert len(res.checks) == 1 and "BENCH=true" in res.checks[0]["detail"]
    assert world.app.called("session.start") == []


# -- base-logger ---------------------------------------------------------------------


class FakeWalker:
    def __init__(self, port: str, base: int, *, log: Any = None, **kw: Any) -> None:
        self.port, self.base, self.run_id = port, base, 0xBE5C
        self.pongs: dict[int, Any] = {}
        self.open = False

    def __enter__(self) -> "FakeWalker":
        self.open = True
        return self

    def __exit__(self, *exc: object) -> None:
        self.open = False

    def send(self, seq: int, *, hop_limit: int = 1) -> None:
        WORLD[0].walker_ping(self, seq)


@pytest.fixture
def walker(world: World, monkeypatch: pytest.MonkeyPatch) -> None:
    WORLD[:] = [world]
    monkeypatch.setattr(base_logger, "HopWalker", FakeWalker)


def test_base_logger_passes(world: World, walker: None, tmp_path: Path) -> None:
    res = run("base-logger", world, meshlog_dir=str(tmp_path))
    assert res.passed, bad(res)
    # On the base, then back on the mobile; the logger stopped.
    targets = [a.get("id") for a in world.app.called("radio.reconnect")]
    assert targets[0] == "BLE-B" and targets[-1] == "BLE-M"
    assert world.connected == MOBILE and not world.logger_on
    # The public-channel check put the base back on MeshTest.
    keys = [a for k, p, a in world.serial if k == "set_primary_psk"]
    assert keys == [mt.DEFAULT_PSK, PSK]
    saved = list(tmp_path.glob("*.meshlog"))
    assert len(saved) == 1 and meshlog.read(saved[0].read_bytes()).problems() == []


def test_base_logger_catches_a_logger_that_answers_on_the_public_channel(world: World, walker: None,
                                                                          tmp_path: Path) -> None:
    real = world.logger_start

    def lax(a: dict[str, Any]) -> dict[str, Any]:
        key, world.base_key = world.base_key, PSK
        try:
            return real(a)
        finally:
            world.base_key = key
    world.app.handlers["logger.start"] = lax
    res = run("base-logger", world, meshlog_dir=str(tmp_path))
    assert any("refuses the public channel" in b for b in bad(res)), bad(res)


# -- base-log-import -----------------------------------------------------------------


def test_base_log_import_passes(world: World) -> None:
    res = run("base-log-import", world)
    assert res.passed, bad(res)
    imports = world.app.called("baselog.import")
    assert len(imports) == 2  # the fixture, then again (replaced)
    ml = meshlog.read(base64.b64decode(imports[0]["data"]))
    assert ml.log["install_id"] == "bench-fixture"


def test_base_log_import_refuses_own_log_check(world: World, walker: None, tmp_path: Path) -> None:
    run("base-logger", world, meshlog_dir=str(tmp_path))
    res = run("base-log-import", world)
    assert res.passed, bad(res)
    assert "this phone's own base log is refused on import" in [c["name"] for c in res.checks]


def test_base_log_import_catches_a_wrong_split(world: World) -> None:
    real = world.merge

    def wrong(a: dict[str, Any]) -> dict[str, Any] | None:
        m = real(a)
        assert m is not None
        for l in m["lost"]:
            l["kind"] = "baseNeverHeard"
        m["baseNeverHeard"], m["baseHeard"] = m["lostTotal"], 0
        return m
    world.app.handlers["baselog.merge"] = wrong
    res = run("base-log-import", world)
    assert any("the base heard" in b for b in bad(res))
    assert any("each lost ping split" in b for b in bad(res))


# -- network-drive -------------------------------------------------------------------


@pytest.fixture
def sender(world: World, monkeypatch: pytest.MonkeyPatch) -> list[tuple[str, int]]:
    calls: list[tuple[str, int]] = []

    def send(port: str, n: int, *, gap_s: float = 5, log: Any = None) -> int:
        calls.append((port, n))
        world.heard_telemetry(n)
        return n
    monkeypatch.setattr(network_drive, "send_telemetry", send)
    return calls


def test_network_drive_passes(world: World, sender: list[tuple[str, int]]) -> None:
    res = run("network-drive", world)
    assert res.passed, bad(res)
    assert sender == [(PORTS["base"], 4)]
    # Public check: default key on the mobile with traces off, then back.
    keys = [(p, a) for k, p, a in world.serial if k == "set_primary_psk"]
    assert keys == [(PORTS["mobile"], mt.DEFAULT_PSK), (PORTS["mobile"], PSK)]
    assert world.mobile_key == PSK
    # Prefs put back as they were.
    assert "network_auto_trace" not in world.prefs and "network_quiet_window_sec" not in world.prefs
    assert ("reboot", PORTS["mobile"], 0) in world.serial  # the link-gap stand-in
    assert ("reboot", PORTS["base"], 25) in world.serial   # the Heltec sender after its serial session


def test_network_drive_catches_a_paint_rule_that_paints_our_own_node(world: World,
                                                                    sender: list[tuple[str, int]]) -> None:
    real = world.paint

    def own(a: dict[str, Any]) -> list[dict[str, Any]]:
        return real(a) + [{"eventId": 999, "from": MOBILE, "hops": 0, "relayByte": None,
                           "paintsFor": MOBILE, "viaRelay": False}]
    world.app.handlers["network.paint"] = own
    res = run("network-drive", world)
    assert [b for b in bad(res) if "own node never paints" in b] and len(bad(res)) == 1, bad(res)


def test_network_drive_catches_a_missing_trace(world: World, sender: list[tuple[str, int]]) -> None:
    world.prefs["network_auto_trace"] = True
    orig = world._network_tick
    world._network_tick = lambda s: None  # type: ignore[method-assign]
    res = run("network-drive", world, public_check="false", link_gap="false")
    world._network_tick = orig  # type: ignore[method-assign]
    assert any("automatic traceroute" in b for b in bad(res)), bad(res)


# -- test-mesh-put-back --------------------------------------------------------------


def test_put_back_restores_the_relay_and_base_and_ends_on_the_mobile(world: World) -> None:
    assert run("relay-setup", world).passed
    res = run("test-mesh-put-back", world)
    assert res.passed, bad(res)
    order = [a.get("id") for a in world.app.called("radio.reconnect")]
    # relay, base, mobile put back in that order, then the phone on the mobile.
    assert order[-4:] == ["BLE-R", "BLE-B", "BLE-M", "BLE-M"]
    assert world.relay_device["role"] == "CLIENT" and world.relay_admin == []
    assert all(e["restored"] for e in world.putback.values())
    names = [c["name"] for c in res.checks]
    assert f"relay !{RELAY:08x}: device role as before" in names
    assert f"relay !{RELAY:08x}: mobile's key gone from admin_key" in names


def test_put_back_after_backups_cleared_the_mobile_role(world: World) -> None:
    assert run("relay-setup", world).passed
    world.mobile_cleared = True
    world.refresh()
    res = run("test-mesh-put-back", world)
    assert res.passed, bad(res)
    assert [a.get("id") for a in world.app.called("radio.reconnect")][-2:] == ["BLE-M", "BLE-M"]


def test_put_back_catches_a_relay_left_with_the_mobile_key(world: World) -> None:
    assert run("relay-setup", world).passed
    real = world.putback_node

    def leaky(a: dict[str, Any]) -> dict[str, Any]:
        keys = list(world.relay_admin)
        out = real(a)
        if world.connected == RELAY:
            world.relay_admin = keys
            out["revokedMobileKey"], out["adminKeys"] = False, 1
        return out
    world.app.handlers["testmesh.putBack"] = leaky
    res = run("test-mesh-put-back", world)
    assert any("admin access removed" in b for b in bad(res))
    assert any("mobile's key gone" in b for b in bad(res))


def test_put_back_skips_when_nothing_was_set_up(world: World) -> None:
    world.app.handlers["testmesh.list"] = lambda a: []
    res = run("test-mesh-put-back", world)
    assert res.skipped


# -- the scenario list ---------------------------------------------------------------


def test_new_scenarios_are_registered_with_their_needs() -> None:
    from bench import scenarios
    for n in ("relay-setup", "relay-session", "two-way", "base-logger", "base-log-import",
              "network-drive", "test-mesh-put-back"):
        assert n in scenarios.ALL and n not in scenarios.SEPARATE
    assert scenarios.REQUIRES["relay-session"] == ("radio-setup", "relay-setup")


def test_relay_radio_lookup() -> None:
    ctx = Context(cfg=cfg(relay=False), app=FakeApp(base_state()), log=lambda s: None)
    from bench.scenarios import Skip
    with pytest.raises(Skip):
        common.relay_radio(ctx)
    c = cfg(relay=False)
    c.radios["solar"] = config.RadioConfig("solar", "S1", "t1000-e", "meshtastic", "relay")
    ctx = Context(cfg=c, app=FakeApp(base_state()), log=lambda s: None)
    assert common.relay_radio(ctx).name == "solar"
    ctx.options["relay"] = "nope"
    with pytest.raises(Skip):
        common.relay_radio(ctx)
