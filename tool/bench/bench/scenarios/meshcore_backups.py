# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Scenario 12d: a MeshCore backup round trip on the connected mobile.

Unlike backups.py (Meshtastic, which restores the *original* and so undoes
Radio Setup), this keeps the pair set up: it backs up the mobile as it is,
changes its name and TX power (`radio.meshcoreSet`, written with the restore
path), checks that a backup of another node is refused, restores the backup
it took (`backups.restore`) and reads the radio back: name, TX power,
frequency / bandwidth / SF / CR, client repeat and every channel slot must
match what was saved. Then a second save must find nothing changed (it
only bumps `lastConfirmedAt`), and the Bluetooth link must have stayed up
throughout (a MeshCore restore needs no reboot).

If the run stops between the change and the restore, the `finally` restores
the backup again so the mobile is not left renamed.

Options: tx_delta (2, dB below the current power; above it when the power
is 2 dBm or less). Needs radio-setup-meshcore and the phone on the mobile.
Under a minute.
"""

from __future__ import annotations

from typing import Any

from ..app import BenchCommandError
from . import Context, Skip
from .common import end_session, ensure_connected, events_after, seq

needs = ("radio-setup-meshcore",)

TEST_NAME = "Bench restore test"

#: What a restore writes back (`MeshCoreRadio.applySettings`).
COMPARED = ("name", "txPowerDbm", "frequencyKHz", "bandwidthHz", "spreadingFactor",
            "codingRate", "clientRepeat")


def settings_diff(want: dict[str, Any], got: dict[str, Any]) -> list[str]:
    """Where `got` (radio.settings) differs from `want`, as readable lines."""
    out = [f"{k}: {got.get(k)!r} != {want.get(k)!r}" for k in COMPARED if got.get(k) != want.get(k)]

    def slots(s: dict[str, Any]) -> dict[int, tuple[str, str]]:
        return {c["index"]: (c["name"], c["secret"]) for c in s.get("channels", [])}
    w, g = slots(want), slots(got)
    for i in sorted(set(w) | set(g)):
        if w.get(i) != g.get(i):
            out.append(f"channel {i}: {g.get(i)!r} != {w.get(i)!r}")
    return out


def changed_power(tx: int, delta: int = 2) -> int:
    """A TX power that differs from `tx` and the radio will accept."""
    return tx - delta if tx > delta else tx + 1


def run(ctx: Context) -> None:
    app, log = ctx.app, ctx.log
    if app.state()["session"] is not None:
        end_session(ctx)
    ensure_connected(ctx)
    st = app.state()
    radio, roles = st["radio"], st["roles"]
    if radio["protocol"] != "meshcore":
        raise Skip("the app is not connected to a MeshCore radio (run radio-setup-meshcore first)")
    if radio["nodeId"] != roles.get("mobile"):
        raise Skip("the connected radio is not the mobile; connect it first")
    node = int(radio["nodeId"])

    s0 = app.cmd("radio.settings")
    log(f"mobile now: {s0['name']!r}, {s0['txPowerDbm']} dBm, {s0['paramsLabel']}")
    b = app.cmd("backups.save", reason="manual")
    ctx.check("backup saved for the mobile",
              b.get("nodeNum") == node and b.get("protocol") == "meshcore" and bool(b.get("path")),
              f"{b.get('nodeNum')} {b.get('protocol')} {b.get('path')}")
    log(f"backup {b['path']} ({'same as the newest' if b.get('unchanged') else 'new'})")
    since = seq(app)

    restored = False
    try:
        tx1 = changed_power(int(s0["txPowerDbm"]), int(ctx.option("tx_delta", 2)))
        s1 = app.cmd("radio.meshcoreSet", name=TEST_NAME, txPower=tx1, timeout=60)
        ctx.check("name and TX power changed on the radio",
                  s1["name"] == TEST_NAME and s1["txPowerDbm"] == tx1,
                  f"{s1['name']!r} {s1['txPowerDbm']} dBm")

        others = [x for x in app.cmd("backups.list")
                  if x.get("nodeNum") != node and x.get("protocol") == "meshcore"]
        if others:
            try:
                app.cmd("backups.restore", path=others[0]["path"], timeout=60)
                refused, why = False, "restore went through"
            except BenchCommandError as e:
                refused, why = True, str(e)
            ctx.check("a backup of another node is refused", refused, why)
        else:
            log("NOTE: no other node's MeshCore backup on this phone; refusal not tested")

        r = app.cmd("backups.restore", path=b["path"], timeout=90)
        restored = True
        log(f"restore steps: {r.get('steps')}")
        s2 = app.cmd("radio.settings")
        diff = settings_diff(s0, s2)
        ctx.check("radio reads back exactly what was backed up", not diff, "; ".join(diff))
    finally:
        if not restored:
            log("restoring the backup after a failed run")
            try:
                # A failed write can be a dropped link: the app reconnects
                # by itself, and a restore needs the node (2026-11-22).
                ensure_connected(ctx)
                app.cmd("backups.restore", path=b["path"], timeout=90)
            except Exception as e:  # noqa: BLE001 - report, don't hide the first error
                log(f"restore failed: {e}")

    again = app.cmd("backups.save", reason="manual")
    ctx.check("a second save finds nothing changed", again.get("unchanged") is True,
              f"unchanged={again.get('unchanged')} path={again.get('path')}")
    drops = [e.data.get("state") for e in events_after(app, since, "link")
             if e.data.get("state") != "ready"]
    ctx.check("Bluetooth link stayed up (no reboot)", not drops and app.state()["radio"]["ready"],
              str(drops))
