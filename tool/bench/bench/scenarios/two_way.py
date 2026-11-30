# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Test mesh T3: the two-way probe, with a base logger at the base.

The rig has one phone, and it walks (connected to the mobile). The base
logger is therefore played by the Mac: `HopResponder`
(`radios/hop_logger.py`) on the base's USB serial port answers each 0x13
HOP_PING with a 0x14 HOP_PONG built byte for byte like the app's
`BaseLogger` (`hop_wire.py`, checked against the Dart vectors). What it
proves is the walker side: detection, the pong's numbers landing in the
DB, the fallback; the app as the logger is `base-logger`.

  (a) no logger: the session's opening 0x13 goes unanswered, the session
      stays classic (`/state.probe.mode`, `sessions.probe_kind`);
  (b) logger started late: the responder opens; classic mode's retry
      HOP_PING (shortened for the bench with `probe.hopRetrySec`, a
      bench-build-only knob; 5 min in the app) gets a pong and the session
      switches to `probe_kind = 'hop'`;
  (c) pongs: reply rows carry `uplink_snr` / `uplink_hop_count` (the out
      leg as the base heard it), and `uplink_snr` equals what the base
      radio reported for that seq (quarter-dB steps);
  (d) logger stopped mid-session (`pause()`, port still open): after three
      lost pongs a classic ping gets the base's receipt, the "base logger
      stopped answering" banner state is set and the session is classic;
  (e) "Direct only" (only with a relay in the mesh, else the app ignores
      it): a new session's hop probes leave with hop limit 0, as stored
      (`hop_start = 0`) and as the base radio heard them (hop_start 0,
      hop_limit 0), and the pong comes back on hop limit 0.

Boards: any Meshtastic base with a USB serial API (nRF52 T1000-E / L1 /
Solar Node, ESP32 Heltec V3 / H1). On ESP32 the open serial client turns
the base's Bluetooth off; that's fine here (the phone is on the mobile) and
the base is rebooted afterwards. Opening a Heltec's port resets it (~10 s).

Options: ping_secs (10), retry_secs (60: the bench's HOP_PING retry),
n_pongs (3), direct_only (true when relays exist).
Needs radio-setup (relay-setup for (e)). Not yet run on hardware (2026-11-20).
"""

from __future__ import annotations

import contextlib
from typing import Any

from ..app import BenchCommandError
from ..radios import hop_logger
from . import Context, Skip
from .common import (
    MARGIN_SEC, REPLY_TIMEOUT_SEC, create_map, end_session, seq, serial_reboot_if_esp32,
    start_session, wait_count, wait_probe, wait_until,
)

needs = ("radio-setup",)

#: Lost pongs in a row before the classic check (`ProbeModeDetector.lossesBeforeCheck`).
LOSSES_BEFORE_CHECK = 3
#: Heltec reset on port open plus the boot.
PORT_OPEN_SEC = 15
DIRECT_ONLY_PREF = "probe_direct_only"

HopResponder = hop_logger.HopResponder  # tests swap in a scripted one


def run(ctx: Context) -> None:
    app = ctx.app
    base = ctx.cfg.radio("base")
    if base.protocol != "meshtastic":
        raise Skip("Meshtastic base only (a MeshCore logger only listens)")
    if app.state()["session"] is not None:
        end_session(ctx)
    retry = int(ctx.option("retry_secs", 60))
    try:
        app.cmd("probe.hopRetrySec", sec=retry)
    except BenchCommandError as e:
        ctx.check("bench build accepts probe.hopRetrySec", False,
                  f"{e} (install a build made with --dart-define=BENCH=true)")
        return
    old_direct = app.cmd("prefs.get", key=DIRECT_ONLY_PREF)
    with contextlib.ExitStack() as stack:
        responder = HopResponder(base.port(), answering=False, log=ctx.log)
        opened: list[bool] = []

        def open_responder() -> None:
            stack.enter_context(responder)
            opened.append(True)

        stack.callback(lambda: serial_reboot_if_esp32(ctx, base) if opened else None)
        stack.callback(lambda: app.cmd("prefs.set", key=DIRECT_ONLY_PREF, value=old_direct))
        stack.callback(lambda: app.cmd("probe.hopRetrySec", sec=None))
        stack.callback(lambda: end_session(ctx) if app.state()["session"] is not None else None)
        _run(ctx, responder, open_responder, retry)


def _run(ctx: Context, responder: Any, open_responder: Any, retry: int) -> None:
    app, log = ctx.app, ctx.log
    ping_secs = int(ctx.option("ping_secs", 10))
    n_pongs = int(ctx.option("n_pongs", 3))
    app.cmd("prefs.set", key=DIRECT_ONLY_PREF, value=False)

    # (a) No logger yet.
    map_id = create_map(ctx, "Bench two-way")
    since = seq(app)
    try:
        row = start_session(ctx, map_id, ping_sec=ping_secs, name="bench two-way")
    except BenchCommandError as e:
        ctx.check("session starts", False, str(e))
        return
    sid, interval = int(row["id"]), int(row["ping_interval_sec"])
    per = interval + REPLY_TIMEOUT_SEC
    ctx.check("session has a run id for the hop probe", row.get("run_id") is not None, str(row.get("run_id")))
    ev = wait_probe(app, since, lambda d: d.get("mode") == "classic", timeout=per + MARGIN_SEC)
    ctx.check("no logger: the opening 0x13 goes unanswered, classic pings", ev is not None,
              str(app.state().get("probe")))
    ctx.check("sessions.probe_kind = classic",
              app.count(f"select count(*) from sessions where id = {sid} and probe_kind = 'classic'") == 1)

    # (b) The logger starts late.
    since = seq(app)
    log("starting the stand-in logger on the base's serial port (late)")
    open_responder()
    responder.resume()
    ev = wait_probe(app, since, lambda d: d.get("mode") == "hop",
                    timeout=retry + per + PORT_OPEN_SEC + MARGIN_SEC)
    ctx.check(f"logger started late is picked up within the retry ({retry}s here, 5 min in the app)",
              ev is not None, f"{app.state().get('probe')}; responder heard "
              f"{[h.ping.seq for h in responder.heard]}")
    ctx.check("sessions.probe_kind = hop",
              app.count(f"select count(*) from sessions where id = {sid} and probe_kind = 'hop'") == 1)

    # (c) Pongs land as reply rows with the out leg.
    n = wait_count(app, f"select count(*) from packet_events where session_id = {sid} "
                   "and direction = 'ack' and uplink_snr is not null and uplink_hop_count is not null",
                   n_pongs, timeout=n_pongs * per + MARGIN_SEC, what="pong rows")
    ctx.check(f"{n_pongs} reply rows carry uplink_snr and uplink_hop_count", n >= n_pongs,
              f"{n} rows; responder answered {len(responder.answered)}")
    _check_uplink_matches(ctx, sid, responder)

    # (d) The logger stops.
    since = seq(app)
    log("stand-in logger stops answering (port stays open)")
    responder.pause()
    ev = wait_probe(app, since, lambda d: d.get("loggerStoppedAt") is not None,
                    timeout=(LOSSES_BEFORE_CHECK + 1) * per + MARGIN_SEC)
    ctx.check("logger stopped: banner state set after the classic check", ev is not None,
              str(app.state().get("probe")))
    st = app.state().get("probe") or {}
    ctx.check("logger stopped: back to classic pings", st.get("mode") == "classic", str(st))
    received = app.count(
        "select count(*) from ping_correlations p join packet_events e on e.id = p.tx_event_id "
        f"where e.session_id = {sid} and p.ack_status = 'received'")
    ctx.check("the classic check got the base's receipt", received >= 1, str(received))
    end_session(ctx)

    # (e) Direct only.
    relays = app.state()["roles"].get("relays") or []
    if not relays or not ctx.option("direct_only", True):
        log("  no relay in the mesh: Direct only is not in force (hop limit 1 anyway); skipped")
        return
    app.cmd("prefs.set", key=DIRECT_ONLY_PREF, value=True)
    responder.resume()
    heard_before = len(responder.heard)
    since = seq(app)
    try:
        row = start_session(ctx, map_id, ping_sec=ping_secs, name="bench direct only")
    except BenchCommandError as e:
        ctx.check("Direct only session starts", False, str(e))
        return
    sid2 = int(row["id"])
    st = app.state().get("probe") or {}
    ctx.check("Direct only: hop probe hop limit 0", st.get("hopProbeHopLimit") == 0 and st.get("directOnly"),
              str(st))
    wait_until(app, lambda: len(responder.heard) > heard_before, timeout=per + MARGIN_SEC,
               what="a direct-only probe at the base")
    new = responder.heard[heard_before:]
    ctx.check("Direct only: the base radio heard the probe with hop_start 0, hop_limit 0",
              bool(new) and all(h.hop_start == 0 and h.hop_limit == 0 for h in new),
              str([(h.ping.seq, h.hop_start, h.hop_limit) for h in new]))
    ctx.check("Direct only: the pong went back with hop limit 0",
              bool(new) and all(h.pong_hop_limit == 0 for h in new if h.answered),
              str([(h.ping.seq, h.pong_hop_limit) for h in new]))
    ev = wait_probe(app, since, lambda d: d.get("mode") == "hop", timeout=per + MARGIN_SEC)
    ctx.check("Direct only: the logger's pong answers it (hop mode)", ev is not None,
              str(app.state().get("probe")))
    tx = app.query(f"select hop_start, hop_limit from packet_events where session_id = {sid2} "
                   "and direction = 'tx' and seq is not null")
    ctx.check("Direct only: stored hop probes have hop_start 0",
              bool(tx) and all(r["hop_start"] == 0 for r in tx), str(tx[:5]))
    end_session(ctx)


def _check_uplink_matches(ctx: Context, sid: int, responder: Any) -> None:
    """The pong's SNR for a seq is what the base radio reported for that
    ping (quarter-dB steps), so the out leg in the DB is the base's view."""
    rows = ctx.app.query(
        "select e.seq, e.uplink_snr from packet_events e "
        f"where e.session_id = {sid} and e.direction = 'ack' and e.uplink_snr is not null "
        "and e.seq is not null")
    heard = {h.ping.seq: h for h in responder.answered}
    pairs = [(r["seq"], r["uplink_snr"], heard[r["seq"]].snr) for r in rows
             if r["seq"] in heard and heard[r["seq"]].snr is not None]
    if not pairs:
        ctx.log(f"  no reply row joined to a responder seq ({rows[:3]}); uplink value check skipped")
        return
    ok = all(abs(u - s) <= 0.25 for _, u, s in pairs)
    ctx.check("uplink_snr is the base radio's SNR for that probe", ok, str(pairs[:5]))
