# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Test mesh T3/T4: the app as the base logger.

The phone connects to the BASE over Bluetooth and turns the base logger on
(`BaseLogger`, bench `logger.start`); the walker is played by the Mac:
`HopWalker` (`radios/hop_logger.py`) on the mobile's USB serial port sends
0x13 HOP_PINGs to the base and decodes the 0x14 pongs that come back.

  (a) refuses the public channel: the base put on the default key over USB
      (a Heltec reboots after the write, the app reconnects), `logger.start`
      must refuse; MeshTest key back;
  (b) answers: every ping gets a pong, seen and decoded on the mobile's
      serial side (run id, seq, hops 0, the base's SNR / RSSI for the ping,
      its tx power, receive time and processing time);
  (c) records a base log: `base_logs` row, `base_log_packets` and
      `base_log_probes` rows for the pings, and (after the firmware's
      15-minute LocalStats, `-o counter_secs`) `base_log_counters` rows;
  (d) `.meshlog` export: the file Share writes (bench `baselog.export`,
      base64 over the bench link, saved next to the report) is a readable
      zip with the manifest and the four CSVs in the shared spec's columns,
      its probe rows matching the pings.

Then the logger stops and the phone goes back to the mobile.

Serial trap: the walker holds the MOBILE's serial port while the phone is
on the base, so an ESP32 mobile loses Bluetooth until the reboot this
scenario does at the end; an nRF52 mobile (the T1000-E) just blips. The
base is written over USB only in (a), each write followed by its reboot.

Options: n_pings (4), gap_secs (8), counter_secs (960: wait for the first
LocalStats counter row; 0 skips that check), public_check (true).
Needs radio-setup. Not yet run on hardware (2026-11-20).
"""

from __future__ import annotations

import base64
import contextlib
import time
from pathlib import Path

from .. import meshlog
from ..app import BenchCommandError
from ..radios import hop_logger
from ..radios import meshtastic as mt
from . import Context, Skip
from .common import (
    MARGIN_SEC, base_write, end_session, reconnect_if_needed, seq, serial_reboot_if_esp32,
    test_psk, wait_count, wait_until,
)

needs = ("radio-setup",)

HopWalker = hop_logger.HopWalker  # tests swap in a scripted one
#: The app's recorder writes in batches about every 10 s.
FLUSH_SEC = 15


def run(ctx: Context) -> None:
    app, log = ctx.app, ctx.log
    base, mobile = ctx.cfg.radio("base"), ctx.cfg.radio("mobile")
    if base.protocol != "meshtastic" or mobile.protocol != "meshtastic":
        raise Skip("Meshtastic pair only (a MeshCore logger only listens)")
    if app.state()["session"] is not None:
        end_session(ctx)
    roles = app.state()["roles"]
    if not roles.get("baseDevice") or not roles.get("mobileDevice"):
        ctx.check("app knows both nodes' Bluetooth ids", False, str(roles))
        return
    walker_used: list[bool] = []
    with contextlib.ExitStack() as stack:
        stack.callback(lambda: _back_to_mobile(ctx, roles, walker_used))
        stack.callback(lambda: app.cmd("logger.stop"))
        log(f"phone -> the base ({roles['baseDevice']})")
        try:
            with ctx.pairing_watch():
                app.cmd("radio.reconnect", timeout=150, id=roles["baseDevice"], protocol="meshtastic",
                        timeoutSec=120)
        except BenchCommandError as e:
            ctx.check("phone connects to the base", False, str(e))
            return
        st = app.state()["radio"]
        if not ctx.check("phone connected to the base", st["ready"] and st["nodeId"] == roles["base"],
                         f"{st['nodeId']} vs base {roles['base']}"):
            return
        if ctx.option("public_check", True):
            _public_refusal(ctx)
        _logger(ctx, stack, roles, walker_used)


def _public_refusal(ctx: Context) -> None:
    app = ctx.app
    psk = test_psk(app)
    since = seq(app)
    base_write(ctx, "primary key -> the default (public) key", lambda p: mt.set_primary_psk(
        p, mt.DEFAULT_PSK, name=""))
    reconnect_if_needed(ctx, since)
    st = app.state()["radio"]
    ctx.check("app sees the base on the public channel", st["onPublicChannel"] is True, str(st))
    r = app.cmd("logger.start")
    ctx.check("logger refuses the public channel", bool(r.get("refused")) and not r.get("on")
              and "public channel" in str(r.get("refused")), str(r))
    since = seq(app)
    base_write(ctx, "primary key -> MeshTest key", lambda p: mt.set_primary_psk(p, psk, name="MeshTest"))
    reconnect_if_needed(ctx, since)
    st = app.state()["radio"]
    ctx.check("base back on MeshTest", st["onPublicChannel"] is False, str(st))


def _logger(ctx: Context, stack: contextlib.ExitStack, roles: dict, walker_used: list[bool]) -> None:
    app, log = ctx.app, ctx.log
    n = int(ctx.option("n_pings", 4))
    gap = float(ctx.option("gap_secs", 8))
    r = app.cmd("logger.start")
    if not ctx.check("logger starts on the test channel", r.get("refused") is None and r.get("on"),
                     str(r)):
        return
    ctx.check("logger answering", bool(r.get("answering")), str(r))

    mobile = ctx.cfg.radio("mobile")
    walker = HopWalker(mobile.port(), roles["base"], log=log)
    stack.enter_context(walker)
    walker_used.append(True)
    for i in range(1, n + 1):
        walker.send(i, hop_limit=1)
        time.sleep(gap)
    wait_until(app, lambda: len(walker.pongs) >= n, timeout=30 + MARGIN_SEC, what="pongs")
    got = sorted(walker.pongs)
    ctx.check(f"{n} pings answered with pongs (decoded on the mobile's serial side)",
              got == list(range(1, n + 1)), f"pongs for {got}")
    pongs = [p.pong for p in walker.pongs.values()]
    ctx.check("pongs carry our run id and the base's view of each ping",
              bool(pongs) and all(p.run_id == walker.run_id and p.hops == 0 and p.snr_db is not None
                                  and p.rssi_dbm is not None for p in pongs),
              str(pongs[:2]))
    ctx.check("pongs carry the base's receive time and processing time",
              bool(pongs) and all(p.base_rx_ms_of_day is not None and p.base_proc_ms is not None
                                  for p in pongs), str(pongs[:2]))
    st = app.cmd("logger.state")
    ctx.check("logger counted the answers", st.get("answered", 0) >= n, str(st))
    log_id = st.get("logId")
    if not ctx.check("a base log is recording", log_id is not None, str(st)):
        return

    # The base log rows (the recorder flushes in batches).
    probes = wait_count(app, f"select count(*) from base_log_probes where log_id = {log_id}", n,
                        timeout=FLUSH_SEC + MARGIN_SEC, what="probe rows")
    ctx.check("base_log_probes rows for the pings", probes >= n, str(probes))
    packets = app.count(f"select count(*) from base_log_packets where log_id = {log_id}")
    ctx.check("base_log_packets rows", packets >= n, str(packets))
    rows = app.query(f"select node_num, imported, ended_at from base_logs where id = {log_id}")
    ctx.check("base_logs row for the base, not imported, open",
              bool(rows) and rows[0]["node_num"] == roles["base"] and not rows[0]["imported"]
              and rows[0]["ended_at"] is None, str(rows))
    counter_secs = int(ctx.option("counter_secs", 960))
    if counter_secs > 0:
        log(f"waiting up to {counter_secs}s for the base's LocalStats (every 15 min)")
        c = wait_count(app, f"select count(*) from base_log_counters where log_id = {log_id}", 1,
                       timeout=counter_secs, what="counter rows")
        ctx.check("base_log_counters rows (LocalStats)", c >= 1, str(c))
    else:
        log("  counter rows not waited for (-o counter_secs=0)")

    # The .meshlog file.
    ex = app.cmd("baselog.export", logId=log_id, timeout=60)
    data = base64.b64decode(ex["data"])
    out = Path(ctx.option("meshlog_dir", str(ctx.cfg.reports_dir))) / ex["fileName"]
    try:
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_bytes(data)
        log(f"  .meshlog saved: {out} ({len(data)} bytes)")
    except OSError as e:
        log(f"  .meshlog not saved ({e}); checking it in memory")
    ctx.check(".meshlog named <node>-<date>.meshlog", ex["fileName"].endswith(".meshlog"),
              ex["fileName"])
    try:
        ml = meshlog.read(data)
    except ValueError as e:
        ctx.check(".meshlog is a readable zip with a manifest", False, str(e))
        return
    ctx.check(".meshlog is readable (manifest, four CSVs, row counts)", ml.problems() == [],
              str(ml.problems()))
    ctx.check(".meshlog is the base's log", ml.log.get("node_num") == roles["base"], str(ml.log))
    seqs = {int(r["seq"]) for r in ml.tables.get("probes.csv", [])
            if r.get("run_id") == str(walker.run_id)}
    ctx.check(".meshlog probe rows are the pings sent", seqs >= set(range(1, n + 1)), str(sorted(seqs)))

    stopped = app.cmd("logger.stop")
    ctx.check("logger stops", not stopped.get("on"), str(stopped))


def _back_to_mobile(ctx: Context, roles: dict, walker_used: list[bool]) -> None:
    """Close the walker's port (ExitStack order), reboot an ESP32 mobile,
    and put the phone back on the mobile for the next scenario."""
    app = ctx.app
    if walker_used:
        serial_reboot_if_esp32(ctx, ctx.cfg.radio("mobile"))
    try:
        app.cmd("radio.reconnect", timeout=150, id=roles["mobileDevice"], protocol="meshtastic",
                timeoutSec=120)
    except BenchCommandError as e:
        ctx.check("phone back on the mobile", False, str(e))
        return
    st = app.state()["radio"]
    ctx.check("phone back on the mobile", st["ready"] and st["nodeId"] == roles["mobile"],
              f"{st['nodeId']} vs mobile {roles['mobile']}")
