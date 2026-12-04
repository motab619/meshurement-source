# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Meshtastic trace route, end to end (2026-11-29).

Survey drives on the public mesh got 2 answers in 13 automatic trace routes
(both on 2026-11-25), so this proves
the request and the answer on two of our own nodes side by side, on
MeshTest (never the public channel), with the app's own
`MeshtasticRadio.traceroute` (`radio.traceroute`, bench builds only):

  (a) one trace from the mobile to the base, hop limit 1, channel 0: it is
      answered, directly (no relay in the route either way), with one SNR
      each way, well inside the 60 s wait;
  (b) a second at once: `RATE_LIMITED`, nothing sent (the firmware takes
      one trace route from the phone per 30 s, PhoneAPI.cpp:1872);
  (c) with `-o deaf_base=true` (default): the base on another key over USB
      (the rig's out-of-range stand-in), a trace after the 30 s gap fails as
      `MAX_RETRANSMIT` (our node sent it 3 times, nobody answered, and the
      app kept listening to the end of the wait); the key back, and a last
      trace is answered again.

What each failure of (a) means (`failureReason`):
  - `MAX_RETRANSMIT`: our node sent it 3 times and heard no answer: the
    base can't read our channel (check both are on MeshTest, `--info`), or
    is off the air / on another frequency slot.
  - `TIMEOUT`: our node heard something pass it on (an implicit receipt)
    but no answer came; with no relay on the bench, look for a third node.
  - `NO_CHANNEL` / `PKI_*`: a NAK; the channel index or keys differ.
  - `RATE_LIMITED`: another trace route left this node in the last 30 s.
  - answered but `route` not empty: it went through a relay.

Options: hop_limit (1), wait_secs (60), deaf_base (true).
Needs radio-setup. Not yet run on hardware (written 2026-11-29).
"""

from __future__ import annotations

import time
from typing import Any

from ..app import BenchCommandError
from ..radios import meshtastic as mt
from . import Context, Skip
from .common import base_write, end_session, other_key, test_psk

needs = ("radio-setup",)

#: The firmware's gap between two trace routes from the phone, plus slack.
RATE_GAP_SEC = 31
#: An answered trace between two nodes side by side comes back within this
#: (request + answer on LONG_FAST are about 1.5 s of airtime together).
DIRECT_ANSWER_SEC = 15


def _trace(ctx: Context, what: str, **args: Any) -> dict[str, Any]:
    wait = int(ctx.option("wait_secs", 60))
    try:
        r = ctx.app.cmd("radio.traceroute", hopLimit=int(ctx.option("hop_limit", 1)),
                        timeoutSec=wait, timeout=wait + 30, **args)
    except BenchCommandError as e:
        return {"ok": False, "failureReason": f"command failed: {e}"}
    ctx.log(f"{what}: ok={r.get('ok')} reason={r.get('failureReason')} "
            f"route={r.get('route')} back={r.get('routeBack')} "
            f"snr {r.get('snrTowards')} / {r.get('snrBack')} in {r.get('roundTripMs')} ms")
    return r


def _answered_directly(ctx: Context, label: str, r: dict[str, Any]) -> None:
    ctx.check(f"{label}: answered", r.get("ok") is True, str(r.get("failureReason")))
    if not r.get("ok"):
        return
    ctx.check(f"{label}: direct both ways (no relay)",
              not r.get("route") and not r.get("routeBack"),
              f"route {r.get('route')} back {r.get('routeBack')}")
    ctx.check(f"{label}: one SNR each way",
              len(r.get("snrTowards") or []) == 1 and len(r.get("snrBack") or []) == 1,
              f"{r.get('snrTowards')} / {r.get('snrBack')}")
    ms = int(r.get("roundTripMs") or 0)
    ctx.check(f"{label}: answer within {DIRECT_ANSWER_SEC} s", ms < DIRECT_ANSWER_SEC * 1000,
              f"{ms} ms")


def _gap(since: float) -> None:
    """Sleep until the phone may send the next trace route."""
    time.sleep(max(0.0, RATE_GAP_SEC - (time.time() - since)))


def run(ctx: Context) -> None:
    app = ctx.app
    mobile = ctx.cfg.radio("mobile")
    if mobile.protocol != "meshtastic":
        raise Skip("Meshtastic only (MeshCore has no trace route to a node)")
    st = app.state()
    if not ctx.check("the mobile is on the private MeshTest channel (never trace the public mesh)",
                     st["radio"]["onPublicChannel"] is False,
                     str(st["radio"].get("primaryChannel"))):
        return
    if st["session"] is not None:
        end_session(ctx)
    base = st["roles"]["base"]

    # (a) One trace, answered directly.
    r = _trace(ctx, "trace 1", nodeNum=base)
    _answered_directly(ctx, "trace to the base", r)
    t_last = time.time()

    # (b) The phone's 30 s limit, enforced before anything goes out.
    r = _trace(ctx, "trace 2 (at once)", nodeNum=base)
    ctx.check("a second trace within 30 s is RATE_LIMITED",
              r.get("failureReason") == "RATE_LIMITED", str(r.get("failureReason")))

    if not ctx.option("deaf_base", True):
        return
    # (c) A base that can't read us: our node's own MAX_RETRANSMIT.
    psk = test_psk(app)
    base_write(ctx, "primary key -> a different key (deaf base)",
               lambda p: mt.set_primary_psk(p, other_key(psk)))
    try:
        _gap(t_last)
        r = _trace(ctx, "trace 3 (deaf base)", nodeNum=base)
        t_last = time.time()
        # A relay on MeshTest passes it on: our node takes that as a receipt
        # and stops resending, so the wait ends TIMEOUT instead.
        expected = ("MAX_RETRANSMIT", "TIMEOUT") if st["roles"].get("relays") \
            else ("MAX_RETRANSMIT",)
        ctx.check(f"a deaf base: {' or '.join(expected)} (no answer)",
                  r.get("failureReason") in expected, str(r.get("failureReason")))
        wait_ms = int(ctx.option("wait_secs", 60)) * 1000
        ctx.check("the app listened to the end of the wait after our node gave up",
                  int(r.get("roundTripMs") or 0) >= wait_ms - 1000, str(r.get("roundTripMs")))
    finally:
        base_write(ctx, "primary key -> MeshTest key (base back)",
                   lambda p: mt.set_primary_psk(p, psk))
    _gap(t_last)
    r = _trace(ctx, "trace 4 (base back)", nodeNum=base)
    _answered_directly(ctx, "trace after the key is back", r)
