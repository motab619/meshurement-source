# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Test mesh T2: Node Setup → Relay nodes → Add a relay, verified over USB.

After radio-setup (mobile and base on MeshTest, roles set, phone on the
mobile) a third Meshtastic node joins as a relay through the app's own
`RadioProfileService.applyToRelay` (bench command `relay.setup`: a second
Bluetooth link while the phone stays on the mobile). Then the Mac reads
the relay back over its USB port and checks what the firmware holds:

- `role = CLIENT` and `rebroadcast_mode = ALL` (not ROUTER since
  2026-11-23: on ESP32 a router sleeps with Bluetooth off 1 s after boot),
- MeshTest as its only channel with the phone's 32-byte key, the base's
  preset, the mobile's public key in `security.admin_key`;

and reads the mobile: `role = CLIENT_MUTE` (it never relays).

Serial trap ordering: the relay is read over USB BEFORE the phone connects
(node id for the BLE match, the before-snapshot test-mesh-put-back
compares against) and AFTER the app is done with it, each read followed by
a reboot on ESP32 (`read_then_reboot`), so its Bluetooth is on whenever the
phone needs it. Works for an nRF52 relay (T1000-E, Solar Node) and an ESP32
relay (Heltec V3, Muzi H1).

Options: relay (bench.toml radio name; default [radios.relay]), allow_remote
(true: the mobile's key becomes the relay's admin key).

Needs radio-setup and a third Meshtastic node in bench.toml. Not yet run
on hardware (written 2026-11-20).
"""

from __future__ import annotations

import base64
import time

from ..app import BenchCommandError
from ..radios import meshtastic as mt
from . import Context, Skip
from .common import (channel_key_b64, end_session, ensure_connected, reconnect_if_needed,
                     relay_radio, seq)
from .radio_setup import _cache, _find, _with_bond_retry, cached

needs = ("radio-setup",)


def run(ctx: Context) -> None:
    app, log = ctx.app, ctx.log
    relay = relay_radio(ctx)
    if relay.protocol != "meshtastic":
        raise Skip("Meshtastic relay only (MeshCore repeaters are set up in the MeshCore app)")
    if app.state()["session"] is not None:
        end_session(ctx)
    allow_remote = bool(ctx.option("allow_remote", True))
    psk_b64 = channel_key_b64(app)
    psk_hex = base64.b64decode(psk_b64).hex() if psk_b64 else None

    # 1. Before: who the relay is (and what put-back must restore).
    log(f"reading the relay ({relay.name}, {relay.board}) over USB (before)")
    before = mt.read_then_reboot(relay, log)
    # Put-back compares against this: keep an earlier snapshot when the
    # relay is already set up (a second run would otherwise cache the test
    # settings as "before").
    already = (before.device.get("role", "CLIENT") in ("CLIENT", "ROUTER")
               and before.device.get("rebroadcast_mode", "ALL") == "ALL"
               and before.primary is not None
               and before.primary["name"] == "MeshTest")
    if not already or cached(relay.serial) is None:
        _cache(relay.serial, before)
    log(f"  relay {before.node_id} fw {before.firmware_version} role {before.device.get('role')}")
    # radio-setup's last USB read restarted the mobile: let the link come back.
    ensure_connected(ctx, grace=90)
    st = app.state()
    roles = st["roles"]
    if not ctx.check("phone is on the mobile", st["radio"]["ready"]
                     and st["radio"]["nodeId"] == roles["mobile"],
                     f"connected {st['radio']['nodeId']} mobile {roles['mobile']}"):
        return

    # 2. The app finds it over BLE.
    known = next((r for r in roles.get("relays") or [] if r["nodeNum"] == before.node_num), None)
    devices = app.cmd("radio.scan", seconds=12, timeout=40)
    taken = tuple(d for d in devices if d["id"] in (roles.get("baseDevice"), roles.get("mobileDevice")))
    d_relay = _find(devices, before, known["deviceId"] if known else None, taken=taken)
    if not ctx.check("relay node seen over BLE", d_relay is not None, str(devices)):
        return

    # 3. Add a relay, as Node Setup does.
    android = st["app"].get("platform") == "android"
    since = seq(app)
    log(f"Add a relay: {d_relay['name']}")
    try:
        with ctx.pairing_watch():
            _with_bond_retry(ctx, android, d_relay, "relay", lambda: app.cmd(
                "relay.setup", timeout=300, id=d_relay["id"], name=d_relay["name"],
                protocol="meshtastic", rename=True, allowRemoteChanges=allow_remote))
    except BenchCommandError as e:
        ctx.check("relay.setup ran", False, str(e))
        return
    app.drain()
    steps = [e.data["step"] for e in app.events
             if e.seq > since and e.type == "setup" and e.data.get("role") == "relay"]
    ctx.check("relay setup reported steps", len(steps) >= 3, str(steps))
    st = app.state()
    relays = st["roles"].get("relays") or []
    mine = next((r for r in relays if r["nodeNum"] == before.node_num), None)
    ctx.check("app remembers the relay (Relay N, its Bluetooth id)",
              mine is not None and mine.get("deviceId") == d_relay["id"], str(relays))
    if allow_remote:
        ctx.check("app records the mobile's grant on the relay",
                  mine is not None and mine.get("remoteAdminNode") == st["roles"]["mobile"],
                  str(mine))
    ctx.check("phone still on the mobile after the second link",
              st["radio"]["ready"] and st["radio"]["nodeId"] == st["roles"]["mobile"],
              f"connected {st['radio']['nodeId']}")

    # 4. The truth over USB: the relay (after its reboot), then the mobile.
    log("waiting 20 s for the relay to restart, then reading it over USB")
    time.sleep(20)
    snap = mt.read_then_reboot(relay, log)
    since = seq(app)
    mobile_snap = mt.read_then_reboot(ctx.cfg.radio("mobile"), log)
    reconnect_if_needed(ctx, since)
    preset = st["roles"].get("basePreset")
    for c in mt.check_relay_setup(snap, psk_hex=psk_hex, preset=preset,
                                  mobile_public_key=mobile_snap.security.get("public_key"),
                                  admin_expected=allow_remote):
        ctx.check(f"relay: {c.name}", c.ok, c.detail)
    ctx.check("mobile: role CLIENT_MUTE (never relays)",
              mobile_snap.device.get("role") == "CLIENT_MUTE", str(mobile_snap.device.get("role")))
    ctx.check("mobile: rebroadcast LOCAL_ONLY",
              mobile_snap.device.get("rebroadcast_mode") == "LOCAL_ONLY",
              str(mobile_snap.device.get("rebroadcast_mode")))

    # 5. On the put-back checklist, with its original backup.
    entries = app.cmd("testmesh.list")
    entry = next((e for e in entries if e["nodeNum"] == before.node_num), None)
    ctx.check("relay on the put-back checklist with an original backup",
              entry is not None and entry["role"] == "relay" and entry["hasOriginal"]
              and not entry["restored"], str(entries))
