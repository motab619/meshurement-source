# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Verified access: App Attest + StoreKit 2 proof, and the two quota lanes.
Apple's roots are replaced by test CAs (tests/apple_fakes.py)."""
import base64
import json
import os
import sys
import types
from datetime import timedelta

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, os.path.dirname(__file__))
pytest.importorskip("cryptography")
pytest.importorskip("cbor2")

import attest  # noqa: E402
import handler  # noqa: E402
from apple_fakes import (  # noqa: E402
    AAGUID_DEVELOPMENT, APP_ID, LIFETIME, NOW, Ca, Device, StoreKit, sha256,
)
from test_handler import (  # noqa: E402
    DEVICE, GOOD_MODEL_TEXT, TOKEN, FakeAnthropic, FakeTable, good_digest, plan_request,
)

IP = "203.0.113.7"


@pytest.fixture
def env(monkeypatch):
    pytest.importorskip("botocore")
    table = FakeTable()
    ai = FakeAnthropic(GOOD_MODEL_TEXT)
    attest_ca = Ca("Test App Attestation Root")
    store = StoreKit()
    monkeypatch.setattr(handler, "get_table", lambda: table)
    monkeypatch.setattr(handler, "get_client", lambda: ai)
    monkeypatch.setattr(handler, "_now", lambda: NOW)
    monkeypatch.setattr(handler, "attest_roots", lambda: [attest_ca.root])
    monkeypatch.setattr(handler, "storekit_roots", lambda: [store.ca.root])
    monkeypatch.setenv("APP_TOKEN", TOKEN)
    for k in ("DEVICE_DAILY_LIMIT", "DEVICE_MONTHLY_LIMIT", "GLOBAL_DAILY_LIMIT",
              "LEGACY_GLOBAL_DAILY_LIMIT", "LEGACY_IP_DAILY_LIMIT", "LEGACY_ENABLED",
              "PURCHASE_DAILY_LIMIT", "ALLOW_DEVELOPMENT_ATTEST", "ALLOW_SANDBOX_PURCHASES",
              "PURCHASE_GRACE_HOURS", "APPLE_TEAM_ID", "BUNDLE_ID"):
        monkeypatch.delenv(k, raising=False)
    return types.SimpleNamespace(table=table, ai=ai, ca=attest_ca, store=store,
                                 device=Device(attest_ca))


def post(body, token=TOKEN, device=DEVICE, ip=IP):
    headers = {"X-App-Token": token} if token else {}
    if device:
        headers["X-Device-Id"] = device
    ev = {"requestContext": {"http": {"method": "POST", "sourceIp": ip}},
          "headers": headers,
          "body": body if isinstance(body, str) else json.dumps(body),
          "isBase64Encoded": False}
    r = handler.lambda_handler(ev)
    return r["statusCode"], json.loads(r["body"])


def challenge():
    status, body = post({"kind": "attest_challenge"}, device=None)
    assert status == 200, body
    return body["challenge"]


def attest_device(env, device=None, **kw):
    device = device or env.device
    ch = challenge()
    att = device.attestation(sha256(handler.attest_client_data(ch)), **kw)
    return post({"kind": "attest", "keyId": device.key_id, "challenge": ch, "attestation": att})


def verified(env, request=None, device=None, purchase=None, sign_request=None, ch=None,
             **assertion_kw):
    device = device or env.device
    request = request if request is not None else json.dumps(good_digest())
    purchase = purchase if purchase is not None else env.store.jws()
    ch = ch or challenge()
    signed = sign_request if sign_request is not None else request
    a = device.assertion(sha256(handler.request_client_data(ch, purchase, signed)), **assertion_kw)
    return post({"kind": "verified", "keyId": device.key_id, "challenge": ch, "assertion": a,
                 "purchase": purchase, "request": request})


# --- challenge ------------------------------------------------------------


def test_challenge_needs_the_app_token_but_no_device_id(env):
    assert post({"kind": "attest_challenge"}, token=None, device=None)[0] == 401
    status, body = post({"kind": "attest_challenge"}, device=None)
    assert status == 200 and len(body["challenge"]) == 43 and body["expiresIn"] == 300
    assert "chal#" + body["challenge"] in env.table.docs
    assert env.ai.calls == []


def test_challenge_has_a_per_ip_cap(env, monkeypatch):
    monkeypatch.setenv("CHALLENGE_IP_DAILY_LIMIT", "2")
    assert [post({"kind": "attest_challenge"})[0] for _ in range(3)] == [200, 200, 429]


# --- attestation ------------------------------------------------------------


def test_attestation_happy_path_stores_key(env):
    status, body = attest_device(env)
    assert status == 200 and body == {"ok": True, "environment": "production"}
    doc = env.table.docs["akey#" + env.device.key_hash.hex()]
    assert doc["sign_count"] == 0 and doc["env"] == "production"
    assert base64.b64decode(doc["pub"])[0] == 4  # uncompressed P-256 point
    assert doc["expires"] == doc["first_seen"] + 90 * 24 * 3600
    assert not any(k.startswith("chal#") for k in env.table.docs)  # consumed


def test_attestation_rejects_another_root(env):
    status, body = attest_device(env, ca=Ca("Someone else"))
    assert status == 403 and body["reason"] == "attest_invalid"
    assert not any(k.startswith("akey#") for k in env.table.docs)


def test_attestation_rejects_wrong_rp_id(env):
    status, body = attest_device(env, app_id="P68H74992L.com.example.other")
    assert status == 403 and body["reason"] == "attest_invalid"


def test_attestation_rejects_nonce_mismatch(env):
    status, body = attest_device(env, nonce_for=sha256(b"another challenge"))
    assert status == 403 and body["reason"] == "attest_invalid"


def test_attestation_rejects_key_id_mismatch(env):
    other = Device(env.ca)
    ch = challenge()
    att = env.device.attestation(sha256(handler.attest_client_data(ch)))
    status, body = post({"kind": "attest", "keyId": other.key_id, "challenge": ch,
                         "attestation": att})
    assert status == 403 and body["reason"] == "attest_invalid"


def test_attestation_rejects_replayed_challenge(env):
    ch = challenge()
    att = env.device.attestation(sha256(handler.attest_client_data(ch)))
    body = {"kind": "attest", "keyId": env.device.key_id, "challenge": ch, "attestation": att}
    assert post(body)[0] == 200
    status, reply = post(body)
    assert status == 403 and reply["reason"] == "attest_challenge"


def test_attestation_rejects_unknown_or_expired_challenge(env, monkeypatch):
    ch = challenge()
    monkeypatch.setattr(handler, "_now", lambda: NOW + timedelta(minutes=6))
    att = env.device.attestation(sha256(handler.attest_client_data(ch)))
    status, body = post({"kind": "attest", "keyId": env.device.key_id, "challenge": ch,
                         "attestation": att})
    assert status == 403 and body["reason"] == "attest_challenge"
    status, body = post({"kind": "attest", "keyId": env.device.key_id,
                         "challenge": "x" * 43, "attestation": att})
    assert status == 403 and body["reason"] == "attest_challenge"


def test_development_environment_only_when_allowed(env, monkeypatch):
    status, body = attest_device(env, aaguid=AAGUID_DEVELOPMENT)
    assert status == 403 and body["reason"] == "attest_invalid"
    monkeypatch.setenv("ALLOW_DEVELOPMENT_ATTEST", "true")
    status, body = attest_device(env, aaguid=AAGUID_DEVELOPMENT)
    assert status == 200 and body["environment"] == "development"
    assert verified(env)[0] == 200
    # Turning the flag off again locks development keys out.
    monkeypatch.setenv("ALLOW_DEVELOPMENT_ATTEST", "false")
    status, body = verified(env)
    assert status == 403 and body["reason"] == "attest_invalid"


def test_attesting_the_same_key_twice_is_409(env):
    assert attest_device(env)[0] == 200
    status, body = attest_device(env)
    assert status == 409 and body["reason"] == "attest_exists"


def test_attest_request_shape_is_checked(env):
    assert post({"kind": "attest", "keyId": env.device.key_id})[0] == 400
    assert post({"kind": "attest", "keyId": "bad", "challenge": "c" * 43,
                 "attestation": "AAAA", "extra": 1})[0] == 400


# --- verified requests ------------------------------------------------------


def test_verified_request_happy_path_uses_the_main_lane(env):
    assert attest_device(env)[0] == 200
    status, body = verified(env)
    assert status == 200 and body["headline"] == "B was stronger."
    kid = env.device.key_hash.hex()
    day = NOW.strftime("%Y-%m-%d")
    assert env.table.items["key#%s#%s" % (kid, day)] == 1
    assert env.table.items["global#%s" % day] == 1
    assert "legacy#%s" % day not in env.table.items
    assert not any(k.startswith(("dev#", "ip#")) for k in env.table.items)
    assert env.table.docs["akey#" + kid]["sign_count"] == 1
    # The model got the inner digest only.
    assert json.loads(env.ai.calls[0]["messages"][0]["content"]) == good_digest()


def test_verified_plan_request(env):
    assert attest_device(env)[0] == 200
    env.ai.text = json.dumps({
        "intent": {"template": "antennas", "side": "mobile",
                   "variants": ["Stock whip", "5.8 dBi fiberglass"], "repeat": False,
                   "route": {"kind": "walk", "minutes": 12}},
        "confidence": 0.9, "clarification": None})
    status, body = verified(env, request=json.dumps(plan_request()))
    assert status == 200 and body["intent"]["template"] == "antennas"


def test_inner_request_is_validated_as_before(env):
    assert attest_device(env)[0] == 200
    d = good_digest()
    d["sideA"]["lat"] = 1
    assert verified(env, request=json.dumps(d))[0] == 400


def test_unknown_key_asks_for_reattestation(env):
    status, body = verified(env)
    assert status == 403 and body["reason"] == "attest_unknown_key"
    assert env.ai.calls == []


def test_assertion_with_bad_signature(env):
    assert attest_device(env)[0] == 200
    status, body = verified(env, key=Device(env.ca).key)
    assert status == 403 and body["reason"] == "attest_invalid"
    assert env.ai.calls == []


def test_assertion_counter_replay(env):
    assert attest_device(env)[0] == 200
    assert verified(env, counter=5)[0] == 200
    status, body = verified(env, counter=5)
    assert status == 403 and body["reason"] == "attest_invalid"
    status, body = verified(env, counter=4)
    assert status == 403
    assert verified(env, counter=6)[0] == 200


def test_assertion_bound_to_the_request_body(env):
    assert attest_device(env)[0] == 200
    other = good_digest()
    other["sideB"]["rxCount"] = 999
    status, body = verified(env, sign_request=json.dumps(other))
    assert status == 403 and body["reason"] == "attest_invalid"


def test_assertion_bound_to_the_purchase(env):
    assert attest_device(env)[0] == 200
    ch = challenge()
    request = json.dumps(good_digest())
    a = env.device.assertion(sha256(handler.request_client_data(ch, env.store.jws(), request)))
    status, body = post({"kind": "verified", "keyId": env.device.key_id, "challenge": ch,
                         "assertion": a, "purchase": env.store.jws(productId=LIFETIME),
                         "request": request})
    assert status == 403 and body["reason"] == "attest_invalid"


def test_verified_request_challenge_is_single_use(env):
    assert attest_device(env)[0] == 200
    ch = challenge()
    assert verified(env, ch=ch)[0] == 200
    status, body = verified(env, ch=ch)
    assert status == 403 and body["reason"] == "attest_challenge"


def test_prehashed_assertion_form_is_accepted():
    ca = Ca()
    d = Device(ca)
    cdh = sha256(b"data")
    for prehashed, form in ((False, "message"), (True, "prehashed")):
        a = base64.b64decode(d.assertion(cdh, prehashed=prehashed))
        from apple_fakes import point

        assert attest.verify_assertion(a, cdh, point(d.key), APP_ID, 0)[1] == form


# --- purchase (StoreKit JWS) --------------------------------------------------


def _purchase_rejected(status, body):
    assert status == 403
    assert body["reason"] == "purchase"
    assert body["message"].startswith("Couldn't confirm your Pro purchase.")


def test_purchase_with_bad_chain(env):
    assert attest_device(env)[0] == 200
    _purchase_rejected(*verified(env, purchase=StoreKit("Fake Apple").jws()))


def test_purchase_without_apple_marker_oids(env, monkeypatch):
    store = StoreKit(marker_oids=False)
    monkeypatch.setattr(handler, "storekit_roots", lambda: [store.ca.root])
    assert attest_device(env)[0] == 200
    _purchase_rejected(*verified(env, purchase=store.jws()))


def test_purchase_with_tampered_payload(env):
    assert attest_device(env)[0] == 200
    h, p, s = env.store.jws().split(".")
    other = env.store.jws(productId=LIFETIME).split(".")[1]
    _purchase_rejected(*verified(env, purchase=".".join([h, other, s])))


def test_purchase_for_another_bundle(env):
    assert attest_device(env)[0] == 200
    _purchase_rejected(*verified(env, purchase=env.store.jws(bundleId="com.example.app")))


def test_purchase_for_another_product(env):
    assert attest_device(env)[0] == 200
    _purchase_rejected(*verified(env, purchase=env.store.jws(productId="com.x.pro")))


def test_expired_subscription_and_grace(env):
    assert attest_device(env)[0] == 200
    two_days_ago = int((NOW - timedelta(days=2)).timestamp() * 1000)
    _purchase_rejected(*verified(env, purchase=env.store.jws(expiresDate=two_days_ago)))
    an_hour_ago = int((NOW - timedelta(hours=1)).timestamp() * 1000)
    assert verified(env, purchase=env.store.jws(expiresDate=an_hour_ago))[0] == 200


def test_revoked_purchase(env):
    assert attest_device(env)[0] == 200
    revoked = int((NOW - timedelta(days=1)).timestamp() * 1000)
    _purchase_rejected(*verified(env, purchase=env.store.jws(revocationDate=revoked)))


def test_lifetime_has_no_expiry(env):
    assert attest_device(env)[0] == 200
    jws = env.store.jws(productId=LIFETIME, expiresDate=None, type="Non-Consumable")
    assert verified(env, purchase=jws)[0] == 200


def test_sandbox_accepted_unless_switched_off(env, monkeypatch):
    assert attest_device(env)[0] == 200
    assert verified(env, purchase=env.store.jws(environment="Sandbox"))[0] == 200
    _purchase_rejected(*verified(env, purchase=env.store.jws(environment="Xcode")))
    monkeypatch.setenv("ALLOW_SANDBOX_PURCHASES", "false")
    _purchase_rejected(*verified(env, purchase=env.store.jws(environment="Sandbox")))


def test_purchase_cap_is_off_by_default(env):
    assert attest_device(env)[0] == 200
    assert verified(env)[0] == 200
    assert not any(k.startswith("pur#") for k in env.table.items)


def test_jws_is_not_stored(env):
    assert attest_device(env)[0] == 200
    jws = env.store.jws()
    assert verified(env, purchase=jws)[0] == 200
    dump = json.dumps({"i": list(env.table.items), "d": env.table.docs}, default=str)
    assert jws not in dump and "2000000100" not in dump


# --- lanes and caps -------------------------------------------------------------


def test_legacy_lane_cannot_consume_the_main_cap(env, monkeypatch):
    monkeypatch.setenv("LEGACY_GLOBAL_DAILY_LIMIT", "2")
    monkeypatch.setenv("GLOBAL_DAILY_LIMIT", "2")
    devices = ["%d23e4567-e89b-42d3-a456-426614174000" % i for i in range(1, 5)]
    codes = [post(good_digest(), device=d, ip="198.51.100.%d" % i)[0]
             for i, d in enumerate(devices)]
    assert codes == [200, 200, 429, 429]
    day = NOW.strftime("%Y-%m-%d")
    assert env.table.items["legacy#%s" % day] == 2
    assert "global#%s" % day not in env.table.items
    # The main budget is untouched: verified requests still run.
    assert attest_device(env)[0] == 200
    assert verified(env)[0] == 200
    assert verified(env)[0] == 200
    status, body = verified(env)
    assert status == 429 and body["reason"] == "global"
    assert env.table.items["legacy#%s" % day] == 2


def test_legacy_ip_limit_defaults_to_10(env):
    devices = ["%02d3e4567-e89b-42d3-a456-426614174000" % i for i in range(1, 13)]
    codes = [post(good_digest(), device=d)[0] for d in devices[:11]]
    assert codes == [200] * 10 + [429]


def test_verified_quota_is_per_key_not_install_id(env, monkeypatch):
    monkeypatch.setenv("DEVICE_DAILY_LIMIT", "2")
    assert attest_device(env)[0] == 200
    assert [verified(env)[0] for _ in range(2)] == [200, 200]
    status, body = verified(env)
    assert status == 429 and body["reason"] == "daily"
    # A second attested install (same purchase) has its own count.
    other = Device(env.ca)
    assert attest_device(env, device=other)[0] == 200
    assert verified(env, device=other)[0] == 200


def test_purchase_daily_cap_across_keys(env, monkeypatch):
    monkeypatch.setenv("PURCHASE_DAILY_LIMIT", "1")
    a, b = env.device, Device(env.ca)
    assert attest_device(env, device=a)[0] == 200
    assert attest_device(env, device=b)[0] == 200
    assert verified(env, device=a)[0] == 200
    status, body = verified(env, device=b)
    assert status == 429 and body["reason"] == "purchase"
    # The rejected key's own counters were refunded.
    day = NOW.strftime("%Y-%m-%d")
    assert env.table.items["key#%s#%s" % (b.key_hash.hex(), day)] == 0


def test_legacy_lane_can_be_switched_off(env, monkeypatch):
    monkeypatch.setenv("LEGACY_ENABLED", "false")
    status, body = post(good_digest())
    assert status == 403 and body["reason"] == "legacy_off"
    assert env.ai.calls == []
    assert attest_device(env)[0] == 200
    assert verified(env)[0] == 200


def test_failed_verified_analysis_refunds(env):
    assert attest_device(env)[0] == 200
    env.ai.error = RuntimeError("boom")
    assert verified(env)[0] == 502
    day = NOW.strftime("%Y-%m-%d")
    assert env.table.items["global#%s" % day] == 0
    assert env.table.items["key#%s#%s" % (env.device.key_hash.hex(), day)] == 0


def test_budget_metric_is_emitted(env, capsys, monkeypatch):
    monkeypatch.setenv("LEGACY_GLOBAL_DAILY_LIMIT", "4")
    assert post(good_digest())[0] == 200
    lines = [json.loads(x) for x in capsys.readouterr().out.splitlines() if x.startswith("{")]
    metric = [x for x in lines if "GlobalDailyUsedPct" in x][-1]
    assert metric["Lane"] == "legacy" and metric["GlobalDailyUsedPct"] == 25.0
    assert metric["_aws"]["CloudWatchMetrics"][0]["Namespace"] == "Meshurement/AI"


def test_envelope_size_limits(env):
    assert attest_device(env)[0] == 200
    big = json.dumps({"pad": "x" * (33 * 1024)})
    assert verified(env, request=big)[0] == 413


def test_logs_carry_no_proofs(env, caplog):
    import logging

    caplog.set_level(logging.INFO)
    assert attest_device(env)[0] == 200
    jws = env.store.jws()
    assert verified(env, purchase=jws)[0] == 200
    text = caplog.text
    assert env.device.key_id not in text and jws[:40] not in text and "2000000100" not in text
