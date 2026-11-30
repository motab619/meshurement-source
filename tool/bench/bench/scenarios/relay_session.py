# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Test mesh T2: a recorded session with a relay in the mesh.

What a bench can stage. The three nodes sit within a metre, so the mobile
hears the base directly and the firmware drops a relay's copy of anything
it already heard: a true "only through the relay" path needs RF isolation
(an attenuator or the base in a metal tin, bench-rig §2). Without it this
scenario proves the parts that don't depend on the path:

  (a) base reachable: classic pings end `received` on the base's own
      receipt although the relay (CLIENT, rebroadcast ALL) also passes them
      on; the session records the relay in `session_relays`; the classic
      ping's hop limit counts the relay (`/state.probe.classicHopLimit`);
  (b) base deaf (the bench's stand-in for out of range: the base on another
      key over USB) while the relay still hears the mobile: the relay's
      rebroadcast gives our radio an implicit ACK, and the app must wait
      past it for the base's own receipt: each ping resolves `implicit`
      (counted as lost) at its reply timeout, not at once, and never
      `received`;
  (c) base back: `received` again;

then from the DB: relayed copies, if any were heard, carry `hop_start` and
`relay_node`, and Base Mode reads (`session.counts`) leave them out; the
path summary (`session.pathSummary`) counts direct / via relay / lost.

With `-o rf_isolated=true` (Andy has put the base out of the mobile's
direct reach, the relay in between) the scenario also requires the relay
path itself: at least one ping answered only through the relay, relayed
rows stored with `hop_start`/`relay_node`, and a nonzero "only through"
share. Without isolation those checks are reported as not provable here.

Options: ping_secs (10), n_pings (4), rf_isolated (false), lat/lon.
Needs radio-setup and relay-setup. Not yet run on hardware (2026-11-20).
"""

from __future__ import annotations

from typing import Any

from ..app import BenchCommandError
from ..radios import meshtastic as mt
from . import Context, Skip
from .common import (
    MARGIN_SEC, REPLY_TIMEOUT_SEC, base_write, create_map, end_session, events_after, other_key,
    relay_radio, seq, start_session, test_psk, wait_pings,
)

needs = ("radio-setup", "relay-setup")

#: A relay-only receipt resolves at the reply timeout: allow this much
#: early for clock and BLE jitter.
EARLY_SLACK_MS = 3000


def _ping_events(app: Any, since: int) -> list[dict[str, Any]]:
    return [e.data for e in events_after(app, since, "ping")]


def run(ctx: Context) -> None:
    app, log = ctx.app, ctx.log
    relay = relay_radio(ctx)
    base = ctx.cfg.radio("base")
    if base.protocol != "meshtastic" or relay.protocol != "meshtastic":
        raise Skip("Meshtastic test mesh only")
    if app.state()["session"] is not None:
        end_session(ctx)
    psk = test_psk(app)
    isolated = bool(ctx.option("rf_isolated", False))
    n_pings = int(ctx.option("n_pings", 4))
    roles = app.state()["roles"]
    relay_nodes = [r["nodeNum"] for r in roles.get("relays") or []]

    map_id = create_map(ctx, "Bench relay")
    since_a = seq(app)
    try:
        row = start_session(ctx, map_id, ping_sec=int(ctx.option("ping_secs", 10)),
                            name="bench relay")
    except BenchCommandError as e:
        ctx.check("session starts with a relay in the mesh", False, str(e))
        return
    sid, interval = int(row["id"]), int(row["ping_interval_sec"])
    log(f"session {sid}: pings every {interval}s (floor counts the relay), relays {relay_nodes}")
    try:
        _run(ctx, sid, interval, since_a, psk, relay_nodes, n_pings, isolated)
    finally:
        if app.state()["session"] is not None:
            end_session(ctx)


def _run(ctx: Context, sid: int, interval: int, since_a: int, psk: bytes,
         relay_nodes: list[int], n_pings: int, isolated: bool) -> None:
    app, log = ctx.app, ctx.log
    per_ping = interval + REPLY_TIMEOUT_SEC
    probe = app.state().get("probe") or {}
    ctx.check("classic ping hop limit counts the relay",
              probe.get("classicHopLimit") == min(max(len(relay_nodes), 1), 3), str(probe))

    # (a) The base answers; the relay passes the pings on too.
    wait_pings(app, since_a, n_pings, timeout=n_pings * per_ping + MARGIN_SEC)
    a = _ping_events(app, since_a)
    ctx.check("pings answered by the base's own receipt (received, fromBase)",
              any(p["status"] == "received" and p.get("fromBase") for p in a),
              str([(p["status"], p.get("fromBase")) for p in a]))
    if not isolated:
        ctx.check("no ping resolved implicit while the base answers",
                  not any(p["status"] == "implicit" for p in a), str([p["status"] for p in a]))
    rows = app.query(f"select node_num, name, first_heard_at from session_relays where session_id = {sid}")
    ctx.check("session_relays records the relay",
              {r["node_num"] for r in rows} >= set(relay_nodes) and bool(relay_nodes), str(rows))

    # (b) The base deaf, the relay still hearing the mobile.
    since_b = seq(app)
    base_write(ctx, "primary key -> a different key (deaf base; the relay still hears us)",
               lambda p: mt.set_primary_psk(p, other_key(psk)))
    since_b2 = seq(app)  # pings sent before the write finished may still be answered
    wait_pings(app, since_b2, n_pings, timeout=n_pings * per_ping + MARGIN_SEC)
    b = _ping_events(app, since_b2)
    ctx.check("no ping counted received while the base can't hear",
              not any(p["status"] == "received" for p in b), str([p["status"] for p in b]))
    implicit = [p for p in b if p["status"] == "implicit"]
    if implicit:
        early = [p["ms"] for p in implicit if p.get("ms") is not None
                 and p["ms"] < REPLY_TIMEOUT_SEC * 1000 - EARLY_SLACK_MS]
        ctx.check("a relay-only receipt resolves at the reply timeout, not at once",
                  not early, f"resolved after {[p.get('ms') for p in implicit]} ms")
    else:
        ctx.check("the relay passed pings on (implicit = heard by the relay only)", False,
                  f"{[p['status'] for p in b]}: no implicit ACK from the relay; is it on "
                  "MeshTest and powered? (timeouts alone don't prove the relay wait)")
    log(f"  deaf base: {[p['status'] for p in b]} (events since {since_b})")

    # (c) The base back.
    since_c = seq(app)
    base_write(ctx, "primary key -> MeshTest key (base back)", lambda p: mt.set_primary_psk(p, psk))
    since_c2 = seq(app)
    wait_pings(app, since_c2, 2, timeout=2 * per_ping + MARGIN_SEC, status="received")
    c = _ping_events(app, since_c2)
    ctx.check("received again once the base hears", any(p["status"] == "received" for p in c),
              f"{[p['status'] for p in c]} (since {since_c})")
    end_session(ctx)

    # The database.
    counts = app.cmd("session.counts", sessionId=sid)
    ctx.check("Base Mode reads leave relayed copies out",
              counts["relayedInBaseMode"] == 0 and counts["all"] - counts["baseMode"] == counts["relayed"],
              str(counts))
    relayed = app.query(
        "select hop_start, hop_limit, relay_node, hop_count from packet_events "
        f"where session_id = {sid} and direction = 'rx' and hop_count > 0")
    if relayed:
        ctx.check("relayed rows carry hop_start and relay_node",
                  all(r["hop_start"] is not None and r["relay_node"] is not None for r in relayed),
                  str(relayed[:5]))
    elif isolated:
        ctx.check("relayed rows stored (rf_isolated)", False, "no rx row with hop_count > 0")
    else:
        log("  no relayed copy heard (expected on an open bench: the mobile heard every "
            "original first); hop_start/relay_node on relayed rows not provable here")
    statuses = app.query(
        "select p.ack_status as s, count(*) as n from ping_correlations p join packet_events e "
        f"on e.id = p.tx_event_id where e.session_id = {sid} group by p.ack_status")
    by = {r["s"]: r["n"] for r in statuses}
    path = app.cmd("session.pathSummary", sessionId=sid)
    log(f"  path summary: {path}")
    ctx.check("path summary: every ping on air counted once",
              path["onAir"] == path["direct"] + path["viaRelay"] + path["lost"]
              and path["onAir"] >= by.get("received", 0) + by.get("implicit", 0), f"{path} {by}")
    ctx.check("path summary: relay-only receipts count as lost",
              path["lost"] >= by.get("implicit", 0), f"lost {path['lost']} implicit {by.get('implicit', 0)}")
    ctx.check("path summary sentence", bool(path.get("text")), str(path.get("text")))
    if isolated:
        ctx.check("some pings answered only through the relay (rf_isolated)",
                  path["viaRelay"] >= 1, str(path))
    elif path["viaRelay"] == 0:
        log("  'only through the relay' share 0: not provable without RF isolation")
