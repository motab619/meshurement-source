# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Network Mode N1–N4: a drive on a private stand-in mesh.

A bench must not send traceroutes on the real public mesh, so the drive
runs on MeshTest (the test mesh's private channel, already on the mobile
and the base after radio-setup) as the stand-in for "the mesh's own
channel". The app's start-sheet action "Public default (Long Fast)"
(`applyPublicDefault`) is NOT used: it would put the mobile on the public
mesh with automatic traceroutes on. The public channel is touched only in
the last step, with automatic traces off, and only to show Base Mode still
refuses it while a Network session may listen there (D1).

  (a) `network.start` (a new network map): the session is `mode = network`,
      automatic traces run (`network.state`), with the quiet window set
      short for the bench through the app's own setting
      (`network_quiet_window_sec`, floored at 30 s by the planner);
  (b) a scripted drive (`gps.set` every few seconds, 20 m apart) while
      another node (the base by default, `-o sender=<radio>`) broadcasts
      device telemetry over its USB port: network rows for the sender,
      `track_points` for the drive;
  (c) the paint rule (`network.paint`): a direct packet paints for its
      sender, our own node never paints, a relayed packet paints only for
      a relay heard directly (never its originator);
  (d) after the sender goes quiet, an automatic traceroute to it, stored as
      a `traceroute` row (route or `trace_error`);
  (e) a Bluetooth drop (the rig's mobile-reboot stand-in): a
      `session_link_gaps` row, closed when the link is back;
  (f) the mobile on the default (public) key over USB, auto traces off:
      Base Mode `session.start` refuses, a Network session starts (and is
      ended at once); MeshTest key back.

What it can't prove without RF isolation: a relayed packet painted for
the relay (the mobile hears every original directly at bench distance and
drops the relay's copy). With `-o rf_isolated=true` (the sender out of the
mobile's direct reach, a relay in between) that is required.

Options: quiet_secs (30), n_packets (4), gap_secs (5), n_fixes (6),
sender (base), link_gap (true), public_check (true), rf_isolated (false).
Needs radio-setup. Not yet run on hardware (2026-11-20).
"""

from __future__ import annotations

import time
from typing import Any

from ..app import BenchCommandError
from ..radios import hop_logger
from ..radios import meshtastic as mt
from . import Context, Skip
from .common import (
    DEFAULT_LAT, DEFAULT_LON, HELTEC_REBOOT_SEC, MARGIN_SEC, end_session, events_after,
    mobile_port, reconnect_if_needed, seq, serial_reboot_if_esp32, test_psk, wait_count,
    wait_link, wait_until,
)

needs = ("radio-setup",)

AUTO_TRACE = "network_auto_trace"
QUIET = "network_quiet_window_sec"
#: A traceroute's own wait (the app calls it a timeout after 60 s of silence).
TRACE_WAIT_SEC = 60
#: 20 m north per fix (more than the recorder's 10 m).
STEP_DEG = 0.00018

send_telemetry = hop_logger.send_telemetry  # tests swap in a scripted one


def run(ctx: Context) -> None:
    app = ctx.app
    sender = ctx.cfg.radio(str(ctx.option("sender", "base")))
    mobile = ctx.cfg.radio("mobile")
    if sender.protocol != "meshtastic" or mobile.protocol != "meshtastic":
        raise Skip("Meshtastic only (automatic trace routes are for Meshtastic nodes)")
    if app.state()["session"] is not None:
        end_session(ctx)
    old = {k: app.cmd("prefs.get", key=k) for k in (AUTO_TRACE, QUIET)}
    try:
        _run(ctx, sender)
    finally:
        if app.state()["session"] is not None:
            end_session(ctx)
        for k, v in old.items():
            app.cmd("prefs.set", key=k, value=v)


def _drive(ctx: Context, n: int, start: int = 0) -> None:
    lat, lon = ctx.option("lat", DEFAULT_LAT), ctx.option("lon", DEFAULT_LON)
    for i in range(start, start + n):
        ctx.app.cmd("gps.set", lat=lat + i * STEP_DEG, lon=lon, alt=0)
        time.sleep(2)


def _run(ctx: Context, sender: Any) -> None:
    app, log = ctx.app, ctx.log
    quiet = int(ctx.option("quiet_secs", 30))
    n_packets, gap = int(ctx.option("n_packets", 4)), float(ctx.option("gap_secs", 5))
    n_fixes = int(ctx.option("n_fixes", 6))
    isolated = bool(ctx.option("rf_isolated", False))
    st = app.state()
    roles = st["roles"]
    ctx.check("stand-in mesh: the mobile is on the private MeshTest channel",
              st["radio"]["onPublicChannel"] is False, str(st["radio"].get("primaryChannel")))
    app.cmd("prefs.set", key=AUTO_TRACE, value=True)
    app.cmd("prefs.set", key=QUIET, value=quiet)

    # (a) Start.
    try:
        sid = int(app.cmd("network.start", newMapName="Bench drive", name="bench drive", timeout=60))
    except BenchCommandError as e:
        ctx.check("network session starts", False, str(e))
        return
    s = app.state()["session"] or {}
    ctx.check("session mode network", s.get("mode") == "network", str(s))
    ns = app.cmd("network.state")
    ctx.check("automatic trace routes running", ns.get("running") is True and ns.get("blocked") is None,
              str(ns))
    ctx.check(f"quiet window from the setting (>= 30 s floor, asked {quiet})",
              ns.get("quietWindowSec") == max(30, quiet), str(ns))

    # (b) Drive while the sender talks.
    _drive(ctx, n_fixes // 2)
    sender_port = sender.port()
    log(f"{sender.name} over USB: {n_packets} telemetry broadcasts on MeshTest")
    send_telemetry(sender_port, n_packets, gap_s=gap, log=log)
    serial_reboot_if_esp32(ctx, sender)
    t_quiet = time.time()
    _drive(ctx, n_fixes - n_fixes // 2, start=n_fixes // 2)
    node = roles["base"] if sender.name == "base" else None
    from_clause = f"and from_node_num = {node}" if node else "and from_node_num is not null"
    got = wait_count(app, f"select count(*) from packet_events where session_id = {sid} "
                     f"and direction = 'rx' {from_clause}", 1, timeout=MARGIN_SEC,
                     what="network rows")
    ctx.check("network rows for the sender's packets", got >= 1, str(got))
    tp = wait_count(app, f"select count(*) from track_points where session_id = {sid}",
                    n_fixes - 1, timeout=MARGIN_SEC, what="track points")
    ctx.check(f"track_points for the drive (>= {n_fixes - 1})", tp >= n_fixes - 1, str(tp))

    # (c) The paint rule.
    paint = app.cmd("network.paint", sessionId=sid)
    mobile_node = roles["mobile"]
    direct = [p for p in paint if p["hops"] == 0]
    relayed = [p for p in paint if p["hops"] > 0]
    ctx.check("direct packets paint for their sender",
              bool(direct) and all(p["paintsFor"] == p["from"] for p in direct), str(direct[:5]))
    ctx.check("our own node never paints",
              all(p["from"] != mobile_node and p["paintsFor"] != mobile_node for p in paint))
    ctx.check("a relayed packet never paints for its originator",
              all(p["paintsFor"] != p["from"] for p in relayed), str(relayed[:5]))
    if isolated:
        ctx.check("a relayed packet paints for the relay (rf_isolated)",
                  any(p["paintsFor"] is not None and p["viaRelay"] for p in relayed), str(relayed[:5]))
    elif not relayed:
        log("  no relayed packet heard (open bench): 'paints for the relay' not provable here")

    # (d) The quiet window, then a traceroute.
    wait = quiet + TRACE_WAIT_SEC + HELTEC_REBOOT_SEC + MARGIN_SEC - (time.time() - t_quiet)
    tr = wait_count(app, f"select count(*) from packet_events where session_id = {sid} "
                    "and source_kind = 'traceroute'", 1, timeout=max(wait, MARGIN_SEC),
                    what="traceroute row")
    ctx.check("automatic traceroute after the quiet window, stored as a trace row", tr >= 1,
              f"{tr}; runner: {app.cmd('network.state')}")
    if tr:
        rows = app.query("select from_node_num, route_out, route_back, trace_error from packet_events "
                         f"where session_id = {sid} and source_kind = 'traceroute'")
        ctx.check("trace row has a route or a trace_error",
                  all(r["route_out"] is not None or r["trace_error"] is not None for r in rows),
                  str(rows[:3]))

    # (e) A Bluetooth drop.
    if ctx.option("link_gap", True):
        since = seq(app)
        log("mobile over USB: reboot (the phone's Bluetooth link drops)")
        mt.reboot(mobile_port(ctx), wait_s=0)
        dropped = wait_until(app, lambda: any(e.data.get("state") != "ready"
                                              for e in events_after(app, since, "link")),
                             timeout=60, what="link drop")
        back = wait_link(app, since, "ready", timeout=180)
        ctx.check("link dropped and came back", dropped and back is not None)
        _drive(ctx, 2, start=n_fixes)
        gaps = app.query(f"select start, \"end\" from session_link_gaps where session_id = {sid}")
        ctx.check("session_link_gaps row for the drop, closed", bool(gaps)
                  and all(g["end"] is not None for g in gaps), str(gaps))

    end_session(ctx)
    rows = app.query(f"select mode, ended_at, channel_name from sessions where id = {sid}")
    ctx.check("session row: network, ended, channel recorded",
              bool(rows) and rows[0]["mode"] == "network" and rows[0]["ended_at"] is not None
              and rows[0]["channel_name"] == "MeshTest", str(rows))

    # (f) Base Mode vs the public channel.
    if ctx.option("public_check", True):
        _public(ctx)


def _public(ctx: Context) -> None:
    app, log = ctx.app, ctx.log
    psk = test_psk(app)
    port = mobile_port(ctx)
    app.cmd("prefs.set", key=AUTO_TRACE, value=False)  # nothing transmits on the public mesh
    since = seq(app)
    log("mobile over USB: primary channel -> the default (public) key; auto traces off")
    mt.set_primary_psk(port, mt.DEFAULT_PSK, name="")
    try:
        reconnect_if_needed(ctx, since)
        ctx.check("app sees the mobile on the public channel",
                  app.state()["radio"]["onPublicChannel"] is True, str(app.state()["radio"]))
        map_id = int(app.cmd("map.create", name="Bench public"))
        try:
            app.cmd("session.start", mapId=map_id, pingIntervalSec=10, name="bench public", timeout=60)
            ctx.check("Base Mode still refuses the public channel", False, "a session started")
            end_session(ctx)
        except BenchCommandError as e:
            ctx.check("Base Mode still refuses the public channel", "public channel" in str(e), str(e))
        try:
            nid = app.cmd("network.start", newMapName="Bench public drive", timeout=60)
            ns = app.cmd("network.state")
            ctx.check("Network Mode may listen on the public channel (traces off)",
                      nid is not None and ns.get("blocked") == "off", str(ns))
        except BenchCommandError as e:
            ctx.check("Network Mode may listen on the public channel (traces off)", False, str(e))
        end_session(ctx)
    finally:
        since = seq(app)
        log("mobile over USB: primary channel -> MeshTest key")
        mt.set_primary_psk(port, psk, name="MeshTest")
        reconnect_if_needed(ctx, since)
    ctx.check("mobile back on MeshTest", app.state()["radio"]["onPublicChannel"] is False,
              str(app.state()["radio"]))
