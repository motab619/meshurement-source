# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""The trace-route scenario against the fake bench (conftest): a radio that
answers like `MeshtasticRadio.traceroute` (one per 30 s, MAX_RETRANSMIT at
the end of the wait when the base can't read us)."""

from __future__ import annotations

from typing import Any

import pytest

from bench.scenarios import Context, trace_route

from .conftest import BASE_NODE, BASE_PORT, PSK, FakeClock, Sim, failed


@pytest.fixture
def traced(sim: Sim, clock: FakeClock, monkeypatch: pytest.MonkeyPatch) -> list[dict[str, Any]]:
    monkeypatch.setattr(trace_route, "time", clock)
    calls: list[dict[str, Any]] = []
    last: list[float] = []

    def trace(a: dict[str, Any]) -> dict[str, Any]:
        calls.append(a)
        now = clock.now
        if last and now - last[-1] < 30:
            return {"ok": False, "failureReason": "RATE_LIMITED", "roundTripMs": 0}
        last.append(now)
        if a.get("nodeNum") == BASE_NODE and sim.reachable and a.get("hopLimit", 0) >= 1:
            return {"ok": True, "failureReason": None, "route": [], "routeBack": [],
                    "snrTowards": [9.5], "snrBack": [10.25], "roundTripMs": 2100}
        clock.now += a["timeoutSec"]
        return {"ok": False, "failureReason": "MAX_RETRANSMIT",
                "roundTripMs": a["timeoutSec"] * 1000}

    sim.app.handlers["radio.traceroute"] = trace
    return calls


def test_trace_route_passes(ctx: Context, sim: Sim, traced: list[dict[str, Any]]) -> None:
    trace_route.run(ctx)
    assert failed(ctx) == []
    assert len(traced) == 4
    assert all(c["hopLimit"] == 1 and c["nodeNum"] == BASE_NODE for c in traced)
    keys = [a[0] for k, p, a in sim.serial if k == "set_primary_psk" and p == BASE_PORT]
    assert keys[0] != PSK and keys[-1] == PSK  # deaf, then back


def test_trace_route_catches_an_unanswered_trace(ctx: Context, sim: Sim,
                                                 traced: list[dict[str, Any]]) -> None:
    sim.base_key = b"other"
    ctx.options["deaf_base"] = "false"
    trace_route.run(ctx)
    assert any("trace to the base: answered [MAX_RETRANSMIT]" in f for f in failed(ctx))


def test_trace_route_refuses_the_public_channel(ctx: Context, sim: Sim,
                                                traced: list[dict[str, Any]]) -> None:
    sim.app.state_data["radio"]["onPublicChannel"] = True
    trace_route.run(ctx)
    assert traced == []
    assert any("MeshTest" in f for f in failed(ctx))
