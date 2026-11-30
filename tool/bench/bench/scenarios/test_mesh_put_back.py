# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Test mesh T2: "Put the test mesh back", every node from the checklist.

Runs last (after `backups`, which already put the mobile back): for each
node on the app's checklist (`testmesh.list`) not yet ticked, relays
first, then the base, then the mobile, the phone connects to it over
Bluetooth and puts it back (`testmesh.putBack`: its original backup, the
mobile's admin key taken out of a relay or base that holds the grant, the
role forgotten, the entry ticked), then the Mac reads it over USB:

- a relay: role and relay mode as before relay-setup (the snapshot
  relay-setup cached; a ROUTER original needs the double device write the
  restore does), channels as before, and the mobile's public key no longer
  in `security.admin_key`;
- the base: no admin key from the mobile (its settings are the original
  backup's; `backups` already compares a restore field by field);
- every entry ticked; the phone ends on the mobile.

Serial trap: each USB read-back is followed by a reboot on ESP32
(`read_then_reboot`), and the phone only connects to a node after its
last serial session ended.

**This undoes the test mesh**: run `bench run radio-setup relay-setup`
before any other scenario. Options: relay (bench.toml name), verify_usb
(true). Needs a test mesh set up on this phone (the checklist), not the
roles: `backups` before it clears the mobile's. Not yet run on hardware
(2026-11-20).
"""

from __future__ import annotations

import time
from typing import Any

from ..app import BenchCommandError
from ..radios import meshtastic as mt
from . import Context, Skip
from .backups import compare_snapshot
from .common import end_session
from .radio_setup import cached

#: None: it runs after `backups`, which clears the mobile's role, and it
#: works from the app's checklist (skipped when that is empty).
needs: tuple[str, ...] = ()

ORDER = {"relay": 0, "base": 1, "mobile": 2}


def _radio_for(ctx: Context, role: str, node: int, relay_nodes: dict[int, Any]) -> Any:
    """The bench.toml radio for a checklist entry (None when not on the bench)."""
    if role == "relay":
        return relay_nodes.get(node)
    return ctx.cfg.radios.get(role)


def run(ctx: Context) -> None:
    app, log = ctx.app, ctx.log
    if ctx.cfg.radio("mobile").protocol != "meshtastic":
        raise Skip("Meshtastic test mesh only")
    if app.state()["session"] is not None:
        end_session(ctx)
    st = app.state()
    roles = st["roles"]
    devices = {roles.get("base"): roles.get("baseDevice"), roles.get("mobile"): roles.get("mobileDevice")}
    for r in roles.get("relays") or []:
        devices[r["nodeNum"]] = r.get("deviceId")
    # `backups` (just before) put the mobile back and cleared its role, so
    # its Bluetooth id may be gone from the roles: the phone is still on it.
    here = st["radio"]
    here_id = (here.get("descriptor") or {}).get("id")
    if here.get("nodeId") and here_id and not devices.get(here["nodeId"]):
        devices[here["nodeId"]] = here_id
    mobile_device = roles.get("mobileDevice") or (
        here_id if roles.get("mobile") in (None, here.get("nodeId")) else None)
    entries = sorted(app.cmd("testmesh.list"), key=lambda e: ORDER.get(e["role"], 9))
    log(f"  checklist: {[(e['role'], e['nodeNum'], e['restored']) for e in entries]}")
    if not entries:
        raise Skip("the put-back checklist is empty (no test mesh set up on this phone)")

    # Which bench.toml radio is which relay node: by the cached before-snapshot.
    relay_nodes: dict[int, Any] = {}
    for r in ctx.cfg.radios.values():
        snap = cached(r.serial)
        if snap is not None:
            relay_nodes[snap.node_num] = r
    mob = cached(ctx.cfg.radio("mobile").serial)
    mobile_key = mob.security.get("public_key") if mob else None

    def on_bench(e: dict[str, Any]) -> bool:
        # An entry for a node no bench radio is (an old mobile from an
        # earlier setup on this phone, 2026-11-22) can't be reached: say so
        # and leave it out of the "every node ticked" check.
        n = e["nodeNum"]
        return (n in relay_nodes or n in (roles.get("base"), roles.get("mobile"), here.get("nodeId"))
                or any(r["nodeNum"] == n for r in roles.get("relays") or []))

    for e in entries:
        if not on_bench(e):
            log(f"  {e['role']} !{e['nodeNum']:08x}: not on this bench, left as is")
            continue
        if e["restored"]:
            log(f"  {e['role']} {e['nodeNum']}: already put back")
            continue
        if not e["hasOriginal"]:
            ctx.check(f"{e['role']} !{e['nodeNum']:08x}: has an original backup", False,
                      "no original on this phone: put it back by hand")
            continue
        _put_back(ctx, e, devices.get(e["nodeNum"]), _radio_for(ctx, e["role"], e["nodeNum"], relay_nodes),
                  mobile_key)

    final = [e for e in app.cmd("testmesh.list") if on_bench(e)]
    ctx.check("every node on the checklist ticked", all(e["restored"] for e in final),
              str([(e["role"], e["restored"]) for e in final]))
    ctx.check("no relay left in the app's roles", not (app.state()["roles"].get("relays") or []),
              str(app.state()["roles"].get("relays")))
    # The phone ends on the mobile (no role now, but its Bluetooth id is known).
    if mobile_device:
        try:
            app.cmd("radio.reconnect", timeout=150, id=mobile_device, protocol="meshtastic",
                    timeoutSec=120)
        except BenchCommandError as e:
            ctx.check("phone back on the mobile", False, str(e))
    log("NOTE: the test mesh is put back; run `bench run radio-setup relay-setup` before "
        "any other scenario.")


def _put_back(ctx: Context, e: dict[str, Any], device: str | None, radio_cfg: Any,
              mobile_key: str | None) -> None:
    app, log = ctx.app, ctx.log
    label = f"{e['role']} !{e['nodeNum']:08x}"
    if not device:
        ctx.check(f"{label}: Bluetooth id known", False, "the app never connected to it")
        return
    if radio_cfg is not None:
        # Earlier scenarios' USB sessions leave an nRF52 refusing new
        # pairings and an ESP32's Bluetooth off; a restore can also cost the
        # phone its bond. A fresh boot takes both away.
        try:
            port = radio_cfg.port()
        except FileNotFoundError:
            port = None
        if port:
            log(f"rebooting {radio_cfg.name} ({radio_cfg.board}) before the phone connects")
            mt.reboot(port)
    try:
        for attempt in (1, 2):
            try:
                with ctx.pairing_watch():
                    app.cmd("radio.reconnect", timeout=150, id=device, protocol="meshtastic",
                            timeoutSec=120)
                break
            except BenchCommandError as err:
                if attempt == 2:
                    raise
                log(f"  {label}: connect failed ({err}); trying again in 10 s")
                time.sleep(10)
        r = app.cmd("testmesh.putBack", nodeNum=e["nodeNum"], timeout=240)
    except BenchCommandError as err:
        ctx.check(f"{label}: put back", False, str(err))
        return
    ctx.check(f"{label}: put back from its original", bool(r.get("steps"))
              and r.get("backup", {}).get("original") is True, str(r.get("steps")))
    if e["role"] in ("relay", "base"):
        ctx.check(f"{label}: the mobile's admin access removed",
                  r.get("revokedMobileKey") is True or not r.get("adminKeys"), str(r))
    if not ctx.option("verify_usb", True) or radio_cfg is None:
        if radio_cfg is None:
            log(f"  {label}: not in bench.toml, no USB read-back")
        return
    log(f"  {label}: waiting 20 s for the restart, then reading it over USB")
    time.sleep(20)
    after = mt.read_then_reboot(radio_cfg, log)
    before = cached(radio_cfg.serial)
    if e["role"] == "relay" and before is not None:
        for c in compare_snapshot(before, after):
            ctx.check(f"{label}: {c.name}", c.ok, c.detail)
    admin = after.security.get("admin_key", [])
    if e["role"] == "relay" and before is not None:
        # Whatever key the test mesh added is gone: only the relay's own
        # admin keys from before relay-setup remain.
        extra = [k for k in admin if k and k not in before.security.get("admin_key", [])]
        ctx.check(f"{label}: mobile's key gone from admin_key",
                  not extra and (mobile_key is None or mobile_key not in admin), str(admin))
    elif mobile_key and e["role"] in ("relay", "base"):
        ctx.check(f"{label}: mobile's key gone from admin_key", mobile_key not in admin, str(admin))
