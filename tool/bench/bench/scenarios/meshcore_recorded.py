# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Scenario 12c: out of range and radio lost on the MeshCore pair, the
MeshCore counterpart of recorded_session.py.

A MeshCore companion build has no USB console, so the stand-ins differ:

  (a) base held in reset         = out of range: the ESP32 base (Heltec V3)
      over its USB-UART              is off while the bench holds RTS
                                     (`radios/esp32.py`); link checks time
                                     out, `range` goes outOfRange after three
                                     misses + the reply time, and the trace
                                     beacon goes absent after three misses
  (b) reset released             = the base boots; back in range after two
                                     answers, beacon back
  (c) `radio.reboot` (CMD_REBOOT) = radio lost: the mobile restarts, `link`
      on the mobile                  drops, `range` is radioLost, the app
                                     reconnects by itself and the base is
                                     back in range

then `session.end` and DB counts (timeouts as `timeout`, received checks
with an uplink SNR).

MeshCore timing (`lib/services`): the reply time of a link check is the
interval clamped to 5..30 s (`ActiveProbeService.pingTimeoutSecFor`), so the
out-of-range window is max(setting, 3 × interval + reply). A trace timeout
is one beacon miss; three in a row = absent (no timing-synthesized misses).

Options: ping_secs (10), n_checks (3), oor_pref (30), out_of_range (true;
skipped with a note when the base isn't an ESP32 on USB), radio_lost
(true), lat / lon. Needs radio-setup-meshcore and the phone on the mobile.
About 5 minutes.
"""

from __future__ import annotations

import time
from typing import Any

from ..app import BenchCommandError
from ..radios import esp32
from ..radios import meshtastic as mt
from . import Context, Skip
from .common import (
    MARGIN_SEC, create_map, end_session, ensure_connected, events_after, pings_after, seq,
    start_session, wait_beacon, wait_link, wait_pings, wait_range, wait_until,
)
from .radio_setup_meshcore import meshcore_pair

needs = ("radio-setup-meshcore",)

OOR_PREF_KEY = "out_of_range_timeout_sec"
#: A MeshCore companion on an ESP32 is answering again this long after reset.
BASE_BOOT_SEC = 15
ABSENT_MISSES = 3


def reply_sec(interval: int) -> int:
    """`ActiveProbeService.pingTimeoutSecFor` on MeshCore."""
    return max(5, min(30, interval))


def oor_window_sec(interval: int, pref_sec: int = 0) -> int:
    """`SessionManager.outOfRangeTimeoutSecFor` with pings on."""
    return max(pref_sec, 3 * interval + reply_sec(interval))


def reentry_sec(interval: int) -> int:
    """Two answers after the base is back, plus its boot."""
    return BASE_BOOT_SEC + 2 * interval + reply_sec(interval)


def missed_before(statuses: list[str]) -> int:
    return sum(s == "timeout" for s in statuses)


def run(ctx: Context) -> None:
    app = ctx.app
    base_cfg, _ = meshcore_pair(ctx.cfg)
    if app.state()["session"] is not None:
        end_session(ctx)
    ensure_connected(ctx)
    st = app.state()
    radio, roles = st["radio"], st["roles"]
    if radio["protocol"] != "meshcore":
        raise Skip("the app is not connected to a MeshCore radio (run radio-setup-meshcore first)")
    if radio["nodeId"] != roles.get("mobile"):
        raise Skip("the connected radio is not the mobile; connect it first")
    oor_pref = int(ctx.option("oor_pref", 30))
    old_pref = app.cmd("prefs.get", key=OOR_PREF_KEY)
    app.cmd("prefs.set", key=OOR_PREF_KEY, value=oor_pref)
    holds: list[esp32.ResetHold] = []   # released here whatever happens
    try:
        _run(ctx, base_cfg, oor_pref, holds)
    finally:
        for h in holds:
            if h.held:
                ctx.log("releasing the base from reset")
                h.release()
        app.cmd("prefs.set", key=OOR_PREF_KEY, value=old_pref)
        if app.state()["session"] is not None:
            end_session(ctx)


def _run(ctx: Context, base_cfg: Any, oor_pref: int, holds: list[esp32.ResetHold]) -> None:
    app, log = ctx.app, ctx.log
    ping_opt = int(ctx.option("ping_secs", 10))
    n_checks = int(ctx.option("n_checks", 3))

    # The trace beacon, as meshcore_session sets it when Radio Setup didn't.
    if app.cmd("prefs.get", key="base_beacon_kind") != "trace" \
            or (app.cmd("prefs.get", key="base_beacon_interval_sec") or 0) <= 0:
        log(f"no trace beacon recorded; setting one every {ping_opt} s")
        app.cmd("prefs.set", key="base_beacon_kind", value="trace")
        app.cmd("prefs.set", key="base_beacon_interval_sec", value=ping_opt)

    # -- A. start, link checks --------------------------------------------
    map_id = create_map(ctx, "Bench MeshCore recorded")
    since0 = seq(app)
    try:
        row = start_session(ctx, map_id, ping_sec=ping_opt, name="bench meshcore recorded")
    except BenchCommandError as e:
        ctx.check("session starts", False, str(e))
        return
    sid = int(row["id"])
    interval = int(row["ping_interval_sec"])
    ctx.check("session is MeshCore with the trace beacon",
              row["protocol"] == "meshcore" and row["beacon_kind"] == "trace",
              f"{row['protocol']!r} {row['beacon_kind']!r}")
    oor = oor_window_sec(interval, oor_pref)
    log(f"session {sid}: link checks every {interval}s, reply {reply_sec(interval)}s, "
        f"out-of-range window {oor}s")
    outcomes = wait_pings(app, since0, n_checks,
                          timeout=n_checks * interval + reply_sec(interval) + MARGIN_SEC)
    ctx.check(f"{n_checks} link checks had outcomes", len(outcomes) >= n_checks, str(outcomes))
    ctx.check("the base answered", "received" in outcomes, str(outcomes))
    ctx.check("base reported in range",
              wait_range(app, since0, "inRange", timeout=reply_sec(interval) + MARGIN_SEC)
              is not None,
              f"range events: {[e.data['state'] for e in events_after(app, since0, 'range')]}")

    # -- B. out of range: the base held in reset ---------------------------
    hold: esp32.ResetHold | None = None
    if not ctx.option("out_of_range", True):
        log("out_of_range=false: skipping the base reset")
    elif not mt.bluetooth_off_after_serial(base_cfg):   # True = an ESP32 board
        log(f"NOTE: the base ({base_cfg.board}) is not an ESP32 on USB; "
            "out of range is not tested")
    else:
        since_b = seq(app)
        log(f"base over USB: held in reset ({base_cfg.board})")
        hold = esp32.ResetHold(base_cfg.port())
        holds.append(hold)
        hold.start()
        ev = wait_range(app, since_b, "outOfRange", timeout=oor + MARGIN_SEC)
        ctx.check(f"out of range reported (window {oor}s)", ev is not None,
                  f"checks: {pings_after(app, since_b)}")
        if ev is not None:
            before = [e.data["status"] for e in events_after(app, since_b, "ping")
                      if e.seq < ev.seq]
            ctx.check("three link checks timed out before the alert (not two)",
                      missed_before(before) >= 3, str(before))
        ab = wait_beacon(app, since_b, True,
                         timeout=(ABSENT_MISSES + 1) * interval + reply_sec(interval) + MARGIN_SEC)
        ctx.check(f"trace beacon absent after {ABSENT_MISSES} misses", ab is not None,
                  str(app.state()["beacon"]))

        # -- C. re-entry: the base boots again -----------------------------
        since_c = seq(app)
        log("releasing the base: it boots")
        hold.release()
        ev = wait_range(app, since_c, "inRange", timeout=reentry_sec(interval) + MARGIN_SEC)
        ctx.check("back in range once the base is up", ev is not None,
                  f"checks: {pings_after(app, since_c)}")
        ok = wait_beacon(app, since_c, False, timeout=reentry_sec(interval) + MARGIN_SEC)
        ctx.check("trace beacon back", ok is not None, str(app.state()["beacon"]))

    # -- D. radio lost: the mobile reboots -----------------------------------
    if ctx.option("radio_lost", True):
        since_d = seq(app)
        log("mobile over Bluetooth: CMD_REBOOT (radio lost)")
        app.cmd("radio.reboot")
        dropped = wait_until(
            app, lambda: any(e.data.get("state") != "ready"
                             for e in events_after(app, since_d, "link")),
            timeout=60, what="link drop")
        ctx.check("link dropped when the mobile rebooted", dropped,
                  str([e.data.get("state") for e in events_after(app, since_d, "link")]))
        ctx.check("range state radioLost while the link is down",
                  wait_range(app, since_d, "radioLost", timeout=60) is not None,
                  str([e.data["state"] for e in events_after(app, since_d, "range")]))
        back = wait_link(app, since_d, "ready", timeout=180)
        ctx.check("app reconnected to the mobile by itself", back is not None)
        if back is not None:
            ctx.check("back in range after the radio returned",
                      wait_range(app, back.seq, "inRange",
                                 timeout=2 * interval + reply_sec(interval) + MARGIN_SEC)
                      is not None,
                      f"checks: {pings_after(app, back.seq)}")

    # -- end + database ----------------------------------------------------
    log(f"range states this run: {[e.data['state'] for e in events_after(app, since0, 'range')]}")
    end_session(ctx)
    ctx.check("session ended", app.state()["session"] is None)
    rows: list[dict[str, Any]] = app.query(f"select ended_at from sessions where id = {sid}")
    ctx.check("session row has ended_at", bool(rows) and rows[0]["ended_at"] is not None)

    def count(where: str) -> int:
        return app.count("select count(*) from packet_events e "
                         "left join ping_correlations p on p.tx_event_id = e.id "
                         f"where e.session_id = {sid} and {where}")
    received = count("p.ack_status = 'received'")
    ctx.check("received link checks recorded", received >= n_checks, str(received))
    if hold is not None:
        timeouts = count("p.ack_status = 'timeout'")
        ctx.check("timeouts recorded as such", timeouts >= 3, str(timeouts))
    uplinks = count("e.uplink_snr is not null")
    ctx.check("answers carry the base's uplink SNR", uplinks >= 1, str(uplinks))
