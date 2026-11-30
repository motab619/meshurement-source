# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Test mesh T4: import a `.meshlog` into a session's map and check the
merge splits the lost pings into "the base heard it" / "never heard it".

The app refuses to import a log its own install recorded (it is already
there), so the base-logger scenario's export can't be fed back on the same
phone; the import here is a fixture the Mac builds (`meshlog.py`) as
"another device at the base" would have written it, from the walker's own
rows:

  1. a short Base Mode session with lost pings: pings answered, then the
     base deaf (another key over USB, the bench's out-of-range stand-in)
     for a few pings, then back (`-o session=<id>` uses an ended session
     instead);
  2. the fixture says the base heard every other lost ping (hop probes by
     run id + seq, classic pings by sender + packet id, the merge's join
     keys) and covers the whole session;
  3. `baselog.import` (the service behind Settings → Data → Base logs →
     Import; the Pro gate is the screen's), `baselog.list` shows it
     imported, `baselog.merge` must split the lost pings exactly as the
     fixture says, per ping; importing it again replaces it; this phone's
     own log (if base-logger left one) is refused.

What it can't prove: that a real second device's log joins (the fixture
uses the same columns and join keys, but not another phone's clock or
firmware); the T4 hardware check with two devices stays manual.

Options: ping_secs (10), n_lost (4), session (an ended session id).
Needs radio-setup. Not yet run on hardware (2026-11-20).
"""

from __future__ import annotations

import base64
from datetime import timedelta
from typing import Any

from .. import meshlog
from ..app import BenchCommandError
from ..radios import meshtastic as mt
from . import Context, Skip
from .common import (
    LOST_STATUSES, MARGIN_SEC, REPLY_TIMEOUT_SEC, base_write, create_map, end_session, other_key,
    seq, start_session, test_psk, wait_pings,
)

needs = ("radio-setup",)


def run(ctx: Context) -> None:
    app, log = ctx.app, ctx.log
    if ctx.cfg.radio("base").protocol != "meshtastic":
        raise Skip("Meshtastic only (MeshCore link checks can't be matched to a base log)")
    if app.state()["session"] is not None:
        end_session(ctx)
    sid = ctx.option("session", 0)
    sid = int(sid) if sid else _record(ctx)
    if sid is None:
        return
    srows = app.query(f"select id, run_id, probe_kind, started_at, ended_at from sessions where id = {sid}")
    if not ctx.check("the session exists and has ended", bool(srows) and srows[0]["ended_at"] is not None,
                     str(srows)):
        return
    s = srows[0]
    pings = app.query(
        "select e.id, e.timestamp, e.seq, e.mesh_packet_id, e.from_node_num, p.ack_status "
        "from packet_events e join ping_correlations p on p.tx_event_id = e.id "
        f"where e.session_id = {sid} and e.direction = 'tx'")
    lost = [p for p in pings if p["ack_status"] in LOST_STATUSES]
    log(f"session {sid}: {len(pings)} pings, {len(lost)} lost, run id {s['run_id']}")
    if not ctx.check("the session has lost pings to explain", len(lost) >= 2, str(len(lost))):
        return
    walker = next((p["from_node_num"] for p in pings if p["from_node_num"]), None)
    heard = lost[::2]
    probes, packets = [], []
    for p in heard:
        at = meshlog.parse_db_time(p["timestamp"]) + timedelta(seconds=1)
        if s["run_id"] is not None and p["seq"] is not None:
            probes.append(meshlog.HeardProbe(at=at, seq=int(p["seq"])))
        elif p["mesh_packet_id"] is not None:
            packets.append(meshlog.HeardPacket(at=at, mesh_packet_id=int(p["mesh_packet_id"])))
    start = meshlog.parse_db_time(s["started_at"]) - timedelta(minutes=1)
    end = meshlog.parse_db_time(s["ended_at"]) + timedelta(minutes=1)
    roles = app.state()["roles"]
    data = meshlog.build_fixture(node_num=roles["base"], node_name="Bench fixture base",
                                 started=start, ended=end, walker=int(walker or roles["mobile"]),
                                 run_id=s["run_id"], probes=probes, packets=packets)
    ctx.check("fixture is a readable .meshlog", meshlog.read(data).problems() == [],
              str(meshlog.read(data).problems()))
    b64 = base64.b64encode(data).decode()
    try:
        r = app.cmd("baselog.import", data=b64, timeout=60)
    except BenchCommandError as e:
        ctx.check("baselog.import takes the fixture", False, str(e))
        return
    ctx.check("import says whose log it is", r.get("nodeName") == "Bench fixture base"
              and r.get("replaced") is False, str(r))
    logs = app.cmd("baselog.list")
    ctx.check("the log is listed as imported",
              any(l["id"] == r["logId"] and l["imported"] for l in logs), str(logs))

    m: dict[str, Any] | None = app.cmd("baselog.merge", sessionId=sid)
    if not ctx.check("the merge finds the imported log", m is not None, str(m)):
        return
    log(f"  merge: {m['sentence']}")
    ctx.check("every lost ping is inside the log", m["lostTotal"] == len(lost)
              and m["lostOutside"] == 0 and m["lostUnmatched"] == 0, str(m))
    ctx.check(f"the base heard {len(heard)}", m["baseHeard"] == len(heard), str(m))
    ctx.check(f"the base never heard {len(lost) - len(heard)}",
              m["baseNeverHeard"] == len(lost) - len(heard), str(m))
    kinds = {l["txEventId"]: l["kind"] for l in m["lost"]}
    want = {p["id"]: "baseHeard" if p in heard else "baseNeverHeard" for p in lost}
    ctx.check("each lost ping split as the log says", kinds == want,
              f"{len([k for k in want if kinds.get(k) != want[k]])} differ")

    again = app.cmd("baselog.import", data=b64, timeout=60)
    ctx.check("the same log imported again replaces it", again.get("replaced") is True, str(again))
    own = next((l for l in app.cmd("baselog.list") if not l["imported"]), None)
    if own is not None:
        ex = app.cmd("baselog.export", logId=own["id"], timeout=60)
        try:
            app.cmd("baselog.import", data=ex["data"], timeout=60)
            ctx.check("this phone's own base log is refused on import", False, "imported")
        except BenchCommandError as e:
            ctx.check("this phone's own base log is refused on import",
                      "recorded on this device" in str(e), str(e))


def _record(ctx: Context) -> int | None:
    """A short session with lost pings: answered, deaf base, answered."""
    app, log = ctx.app, ctx.log
    psk = test_psk(app)
    n_lost = int(ctx.option("n_lost", 4))
    map_id = create_map(ctx, "Bench base log import")
    since = seq(app)
    try:
        row = start_session(ctx, map_id, ping_sec=int(ctx.option("ping_secs", 10)),
                            name="bench base log import")
    except BenchCommandError as e:
        ctx.check("session starts", False, str(e))
        return None
    sid, interval = int(row["id"]), int(row["ping_interval_sec"])
    per = interval + REPLY_TIMEOUT_SEC
    try:
        wait_pings(app, since, 2, timeout=2 * per + MARGIN_SEC, status="received")
        base_write(ctx, "primary key -> a different key (deaf base)",
                   lambda p: mt.set_primary_psk(p, other_key(psk)))
        since = seq(app)
        got = wait_pings(app, since, n_lost, timeout=n_lost * per + MARGIN_SEC)
        log(f"  while deaf: {got}")
        base_write(ctx, "primary key -> MeshTest key", lambda p: mt.set_primary_psk(p, psk))
        since = seq(app)
        wait_pings(app, since, 1, timeout=2 * per + MARGIN_SEC, status="received")
    finally:
        end_session(ctx)
    return sid
