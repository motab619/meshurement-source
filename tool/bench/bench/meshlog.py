# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""`.meshlog` files (the base log export, `lib/services/base_log/
meshlog_file.dart`) on the Mac: read one the phone exported and check it
is what another app could import, and build a fixture log for the import
scenario.

A `.meshlog` is a zip: `manifest.json` (`format: "meshurement-base-log"`,
`version: 1`, `base_log` with uuid / install_id / times / node, `files`
with each CSV's row count) and `packets.csv`, `probes.csv`,
`counters.csv`, `minutes.csv` in the shared spec's column names.

The app refuses to import a log its own install recorded, so the import
scenario cannot feed the phone's own export back: it builds a log "from
another device" here, from the walker's own ping rows.
"""

from __future__ import annotations

import csv
import io
import json
import uuid as uuid_mod
import zipfile
from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Any, Iterable

FORMAT = "meshurement-base-log"
VERSION = 1
FILES = ("packets.csv", "probes.csv", "counters.csv", "minutes.csv")

_SETTINGS = ["base_log_id", "base_node_num", "protocol", "lora_preset", "region", "frequency_mhz",
             "session_tx_power_dbm", "device_role", "session_hop_limit", "firmware", "hw_model"]
PACKET_COLUMNS = ["timestamp_utc", "from_node_num", "from_id", "to_node_num", "packet_type",
                  "channel_index", "hop_count", "hop_start", "hop_limit", "relay", "rx_snr",
                  "rx_rssi", "payload_bytes", "mesh_packet_id", "want_ack", "via_mqtt",
                  "stranger", *_SETTINGS]
PROBE_COLUMNS = ["timestamp_utc", "run_id", "seq", "from_node_num", "from_id", "hop_count",
                 "relay", "rx_snr", "rx_rssi", "from_tx_power_dbm", "from_device_role",
                 "base_processing_ms", "answered", "error", "pong_packet_id", *_SETTINGS]
#: Columns every reader keys on (a shorter check than the full lists, so a
#: later app version may add columns without breaking the bench).
REQUIRED = {
    "packets.csv": {"timestamp_utc", "from_node_num", "hop_count", "rx_snr", "mesh_packet_id"},
    "probes.csv": {"timestamp_utc", "run_id", "seq", "from_node_num", "rx_snr", "answered"},
    "counters.csv": {"timestamp_utc", "num_packets_rx", "radio_channel_util_pct"},
    "minutes.csv": {"minute_utc", "packets", "distinct_senders"},
}


def _t(d: datetime) -> str:
    return d.astimezone(timezone.utc).isoformat().replace("+00:00", "Z")


@dataclass
class Meshlog:
    manifest: dict[str, Any]
    tables: dict[str, list[dict[str, str]]]
    headers: dict[str, list[str]]

    @property
    def log(self) -> dict[str, Any]:
        return self.manifest.get("base_log", {})

    def problems(self) -> list[str]:
        """Why another app could not read this file ([] = readable)."""
        out: list[str] = []
        if self.manifest.get("format") != FORMAT:
            out.append(f"format {self.manifest.get('format')!r}")
        if self.manifest.get("version") != VERSION:
            out.append(f"version {self.manifest.get('version')!r}")
        if not self.log.get("uuid") or not self.log.get("install_id"):
            out.append("no uuid / install_id")
        counts = self.manifest.get("files", {})
        for f in FILES:
            if f not in self.headers:
                out.append(f"{f} missing")
                continue
            missing = REQUIRED[f] - set(self.headers[f])
            if missing:
                out.append(f"{f} lacks {sorted(missing)}")
            if counts.get(f) != len(self.tables[f]):
                out.append(f"{f}: manifest says {counts.get(f)} rows, file has {len(self.tables[f])}")
        return out


def read(data: bytes) -> Meshlog:
    """Parse a `.meshlog`; raises ValueError when it isn't a zip with a manifest."""
    try:
        z = zipfile.ZipFile(io.BytesIO(data))
    except zipfile.BadZipFile as e:
        raise ValueError("not a zip") from e
    names = set(z.namelist())
    if "manifest.json" not in names:
        raise ValueError("no manifest.json")
    manifest = json.loads(z.read("manifest.json"))
    tables: dict[str, list[dict[str, str]]] = {}
    headers: dict[str, list[str]] = {}
    for f in FILES:
        if f not in names:
            continue
        rows = list(csv.reader(io.StringIO(z.read(f).decode())))
        headers[f] = rows[0] if rows else []
        tables[f] = [dict(zip(headers[f], r)) for r in rows[1:] if r and any(r)]
    return Meshlog(manifest, tables, headers)


def _csv(columns: list[str], rows: Iterable[dict[str, Any]]) -> str:
    buf = io.StringIO()
    w = csv.writer(buf, lineterminator="\n")
    w.writerow(columns)
    for r in rows:
        w.writerow(["" if r.get(c) is None else str(r.get(c)).lower() if isinstance(r.get(c), bool)
                    else r.get(c) for c in columns])
    return buf.getvalue()


@dataclass
class HeardProbe:
    """A walker's hop probe the fixture's base heard (joined by run id + seq)."""
    at: datetime
    seq: int
    snr: float = -8.0
    rssi: int = -110


@dataclass
class HeardPacket:
    """A walker's classic ping the fixture's base heard (joined by sender +
    mesh packet id)."""
    at: datetime
    mesh_packet_id: int
    snr: float = -8.0
    rssi: int = -110


def build_fixture(*, node_num: int, node_name: str, started: datetime, ended: datetime,
                  walker: int, run_id: int | None, probes: list[HeardProbe] = (),  # type: ignore[assignment]
                  packets: list[HeardPacket] = (),  # type: ignore[assignment]
                  install_id: str = "bench-fixture", log_uuid: str | None = None) -> bytes:
    """A `.meshlog` from "another device" at the base that heard `probes`
    and `packets` from `walker` between `started` and `ended`."""
    if probes and run_id is None:
        raise ValueError("hop probes need the session's run id")
    uid = log_uuid or str(uuid_mod.uuid4())
    settings = {"base_log_id": uid, "base_node_num": node_num, "protocol": "meshtastic"}
    probe_rows = [{"timestamp_utc": _t(p.at), "run_id": run_id, "seq": p.seq,
                   "from_node_num": walker, "from_id": f"!{walker:08x}", "hop_count": 0,
                   "rx_snr": p.snr, "rx_rssi": p.rssi, "answered": False,
                   "error": "bench fixture", **settings} for p in probes]
    packet_rows = [{"timestamp_utc": _t(p.at), "from_node_num": walker, "from_id": f"!{walker:08x}",
                    "to_node_num": node_num, "packet_type": "ping", "channel_index": 0,
                    "hop_count": 0, "rx_snr": p.snr, "rx_rssi": p.rssi,
                    "mesh_packet_id": p.mesh_packet_id, "want_ack": True, "via_mqtt": False,
                    "stranger": False, **settings} for p in packets]
    manifest = {
        "format": FORMAT, "version": VERSION, "app": "Meshurement bench", "app_version": None,
        "exported_at": _t(ended),
        "base_log": {"uuid": uid, "started_at": _t(started), "ended_at": _t(ended),
                     "still_recording": False, "stop_reason": None, "node_num": node_num,
                     "node_id": f"!{node_num:08x}", "node_name": node_name, "protocol": "meshtastic",
                     "install_id": install_id},
        "files": {"packets.csv": len(packet_rows), "probes.csv": len(probe_rows),
                  "counters.csv": 0, "minutes.csv": 0},
    }
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("manifest.json", json.dumps(manifest, indent=2))
        z.writestr("packets.csv", _csv(PACKET_COLUMNS, packet_rows))
        z.writestr("probes.csv", _csv(PROBE_COLUMNS, probe_rows))
        z.writestr("counters.csv", "timestamp_utc,num_packets_rx,radio_channel_util_pct\n")
        z.writestr("minutes.csv", "minute_utc,packets,distinct_senders\n")
    return buf.getvalue()


def parse_db_time(v: Any) -> datetime:
    """A drift timestamp from `db.query` (Unix seconds) as UTC."""
    if isinstance(v, (int, float)):
        return datetime.fromtimestamp(v, timezone.utc)
    return datetime.fromisoformat(str(v).replace("Z", "+00:00")).astimezone(timezone.utc)
