# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Stand-ins for Apple's App Attest and StoreKit signing, built with test
CAs generated here (the handler's trusted roots are swapped for these)."""
from __future__ import annotations

import base64
import hashlib
import json
from datetime import datetime, timedelta, timezone

import cbor2
from cryptography import x509
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat
from cryptography.x509.oid import NameOID

TEAM = "P68H74992L"
BUNDLE = "com.andybrunker.meshAnalyzer"
APP_ID = TEAM + "." + BUNDLE
YEARLY = BUNDLE + ".pro.yearly"
LIFETIME = BUNDLE + ".pro.lifetime"
NOW = datetime(2026, 11, 20, 12, 0, tzinfo=timezone.utc)

NONCE_OID = "1.2.840.113635.100.8.2"
AAGUID_PRODUCTION = b"appattest" + b"\x00" * 7
AAGUID_DEVELOPMENT = b"appattestdevelop"


def sha256(b: bytes) -> bytes:
    return hashlib.sha256(b).digest()


def new_key():
    return ec.generate_private_key(ec.SECP256R1())


def cert(subject, key, issuer=None, issuer_key=None, ca=False, extensions=(),
         not_before=NOW - timedelta(days=30), not_after=NOW + timedelta(days=365)):
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, subject)])
    b = (
        x509.CertificateBuilder()
        .subject_name(name)
        .issuer_name(issuer.subject if issuer is not None else name)
        .public_key(key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(not_before)
        .not_valid_after(not_after)
        .add_extension(x509.BasicConstraints(ca=ca, path_length=None), critical=True)
    )
    for oid, value in extensions:
        b = b.add_extension(x509.UnrecognizedExtension(x509.ObjectIdentifier(oid), value), critical=False)
    return b.sign(issuer_key or key, hashes.SHA256())


class Ca:
    """A root and an intermediate."""

    def __init__(self, name="Test Root", intermediate_ext=()):
        self.root_key = new_key()
        self.root = cert(name, self.root_key, ca=True)
        self.int_key = new_key()
        self.intermediate = cert(name + " Intermediate", self.int_key, self.root,
                                 self.root_key, ca=True, extensions=intermediate_ext)


def der(c) -> bytes:
    return c.public_bytes(Encoding.DER)


def point(key) -> bytes:
    return key.public_key().public_bytes(Encoding.X962, PublicFormat.UncompressedPoint)


def nonce_extension(nonce: bytes) -> bytes:
    octets = b"\x04" + bytes([len(nonce)]) + nonce
    tagged = b"\xa1" + bytes([len(octets)]) + octets
    return b"\x30" + bytes([len(tagged)]) + tagged


class Device:
    """An app install with an App Attest key."""

    def __init__(self, ca: Ca):
        self.ca = ca
        self.key = new_key()
        self.key_hash = sha256(point(self.key))
        self.key_id = base64.b64encode(self.key_hash).decode()
        self.counter = 0

    def attestation(self, client_data_hash: bytes, app_id=APP_ID,
                    aaguid=AAGUID_PRODUCTION, nonce_for=None, ca: Ca | None = None,
                    cred_id=None) -> str:
        ca = ca or self.ca
        auth = (
            sha256(app_id.encode()) + b"\x40" + (0).to_bytes(4, "big") + aaguid
            + len(cred_id or self.key_hash).to_bytes(2, "big") + (cred_id or self.key_hash)
            + b"\xa5cose-key"
        )
        nonce = sha256(auth + (nonce_for if nonce_for is not None else client_data_hash))
        leaf = cert("cred", self.key, ca.intermediate, ca.int_key,
                    extensions=[(NONCE_OID, nonce_extension(nonce))])
        obj = {"fmt": "apple-appattest",
               "attStmt": {"x5c": [der(leaf), der(ca.intermediate)], "receipt": b"receipt"},
               "authData": auth}
        return base64.b64encode(cbor2.dumps(obj)).decode()

    def assertion(self, client_data_hash: bytes, app_id=APP_ID, counter=None, key=None,
                  prehashed=False) -> str:
        if counter is None:
            self.counter += 1
            counter = self.counter
        auth = sha256(app_id.encode()) + b"\x00" + counter.to_bytes(4, "big")
        nonce = sha256(auth + client_data_hash)
        if prehashed:
            from cryptography.hazmat.primitives.asymmetric.utils import Prehashed

            sig = (key or self.key).sign(nonce, ec.ECDSA(Prehashed(hashes.SHA256())))
        else:
            sig = (key or self.key).sign(nonce, ec.ECDSA(hashes.SHA256()))
        return base64.b64encode(cbor2.dumps({"signature": sig, "authenticatorData": auth})).decode()


JWS_LEAF_OID = "1.2.840.113635.100.6.11.1"
JWS_INTERMEDIATE_OID = "1.2.840.113635.100.6.2.1"


class StoreKit:
    """Signs transactions the way the App Store does (ES256, x5c)."""

    def __init__(self, name="Test Apple Root G3", marker_oids=True):
        ext_int = [(JWS_INTERMEDIATE_OID, b"\x05\x00")] if marker_oids else []
        ext_leaf = [(JWS_LEAF_OID, b"\x05\x00")] if marker_oids else []
        self.ca = Ca(name, intermediate_ext=ext_int)
        self.leaf_key = new_key()
        self.leaf = cert("StoreKit signing", self.leaf_key, self.ca.intermediate,
                         self.ca.int_key, extensions=ext_leaf)

    def jws(self, **over) -> str:
        payload = {
            "transactionId": "2000000123",
            "originalTransactionId": "2000000100",
            "bundleId": BUNDLE,
            "productId": YEARLY,
            "purchaseDate": int((NOW - timedelta(days=10)).timestamp() * 1000),
            "expiresDate": int((NOW + timedelta(days=355)).timestamp() * 1000),
            "signedDate": int((NOW - timedelta(days=1)).timestamp() * 1000),
            "environment": "Production",
            "type": "Auto-Renewable Subscription",
        }
        payload.update(over)
        payload = {k: v for k, v in payload.items() if v is not None}
        header = {"alg": "ES256", "x5c": [base64.b64encode(der(c)).decode()
                                          for c in (self.leaf, self.ca.intermediate, self.ca.root)]}

        def b64u(b: bytes) -> str:
            return base64.urlsafe_b64encode(b).rstrip(b"=").decode()

        signing = b64u(json.dumps(header).encode()) + "." + b64u(json.dumps(payload).encode())
        r, s = decode_dss_signature(self.leaf_key.sign(signing.encode(), ec.ECDSA(hashes.SHA256())))
        return signing + "." + b64u(r.to_bytes(32, "big") + s.to_bytes(32, "big"))
