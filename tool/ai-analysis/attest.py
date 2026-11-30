# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
"""Verification of Apple App Attest objects and StoreKit 2 signed transactions.

Pure functions: no AWS, no network, no clock of their own (callers pass
``now``) and the trusted roots are parameters, so tests run against their
own generated CAs. The handler passes the pinned Apple roots from
``certs/`` (sources and fingerprints in README.md, "Verified access").

* App Attest, per Apple's "Validating apps that connect to your server":
  :func:`verify_attestation` (once per key) and :func:`verify_assertion`
  (every request).
* StoreKit 2: :func:`verify_transaction` checks a ``Transaction``'s
  ``jwsRepresentation`` (x5c chain to Apple Root CA - G3, ES256, then the
  payload: bundle, product, expiry, revocation, environment).

Every failure raises :class:`VerifyError` with a short machine ``reason``
(never input data), which the handler logs and maps to a reply.
"""
from __future__ import annotations

import base64
import hashlib
import json
import os
from datetime import datetime, timezone

CERT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "certs")
APP_ATTEST_ROOT_FILE = "Apple_App_Attestation_Root_CA.crt"
APPLE_ROOT_G3_FILE = "AppleRootCA-G3.crt"

# Extension of the App Attest credential certificate holding the nonce.
NONCE_OID = "1.2.840.113635.100.8.2"
AAGUID_PRODUCTION = b"appattest" + b"\x00" * 7
AAGUID_DEVELOPMENT = b"appattestdevelop"
# Marker extensions Apple puts on the StoreKit signing leaf and intermediate.
JWS_LEAF_OID = "1.2.840.113635.100.6.11.1"
JWS_INTERMEDIATE_OID = "1.2.840.113635.100.6.2.1"

MAX_ATTESTATION_BYTES = 8 * 1024
MAX_ASSERTION_BYTES = 1024
MAX_JWS_CHARS = 16 * 1024


class VerifyError(Exception):
    """A proof did not verify. ``reason`` is a short code for logs."""

    def __init__(self, reason: str):
        super().__init__(reason)
        self.reason = reason


# ---------------------------------------------------------------------------
# Roots and chains

_root_cache: dict = {}


def load_roots(filename: str) -> list:
    """The pinned root certificate(s) in ``certs/<filename>`` (cached)."""
    if filename not in _root_cache:
        from cryptography import x509

        with open(os.path.join(CERT_DIR, filename), "rb") as f:
            _root_cache[filename] = x509.load_pem_x509_certificates(f.read())
    return _root_cache[filename]


def app_attest_roots() -> list:
    return load_roots(APP_ATTEST_ROOT_FILE)


def apple_root_g3() -> list:
    return load_roots(APPLE_ROOT_G3_FILE)


def _der(cert) -> bytes:
    from cryptography.hazmat.primitives.serialization import Encoding

    return cert.public_bytes(Encoding.DER)


def _valid_at(cert, at: datetime) -> bool:
    return cert.not_valid_before_utc <= at <= cert.not_valid_after_utc


def _is_ca(cert) -> bool:
    from cryptography import x509

    try:
        return bool(cert.extensions.get_extension_for_class(x509.BasicConstraints).value.ca)
    except x509.ExtensionNotFound:
        return False


def verify_chain(chain: list, roots: list, at: datetime) -> None:
    """``chain`` is leaf first; it must lead, signature by signature, to one
    of ``roots``. A trailing copy of a trusted root is allowed (StoreKit
    sends one). Every certificate must be valid at ``at`` and every issuer
    a CA. Raises VerifyError("chain")."""
    if not chain or not roots:
        raise VerifyError("chain")
    root_ders = {_der(r) for r in roots}
    certs = list(chain)
    if len(certs) > 1 and _der(certs[-1]) in root_ders:
        certs = certs[:-1]
    try:
        for c in certs:
            if not _valid_at(c, at):
                raise VerifyError("chain")
        for child, parent in zip(certs, certs[1:]):
            if not _is_ca(parent):
                raise VerifyError("chain")
            child.verify_directly_issued_by(parent)
        last = certs[-1]
        for root in roots:
            if not _valid_at(root, at):
                continue
            try:
                last.verify_directly_issued_by(root)
                return
            except Exception:
                continue
    except VerifyError:
        raise
    except Exception:
        raise VerifyError("chain")
    raise VerifyError("chain")


# ---------------------------------------------------------------------------
# Small helpers


def sha256(data: bytes) -> bytes:
    return hashlib.sha256(data).digest()


def b64decode_any(text: str, limit: int) -> bytes:
    """Standard or URL-safe base64, padding optional; VerifyError("encoding")."""
    if not isinstance(text, str) or not text or len(text) > limit * 2:
        raise VerifyError("encoding")
    t = text.strip().replace("-", "+").replace("_", "/")
    t += "=" * (-len(t) % 4)
    try:
        out = base64.b64decode(t, validate=True)
    except Exception:
        raise VerifyError("encoding")
    if len(out) > limit:
        raise VerifyError("encoding")
    return out


def _cbor(data: bytes) -> dict:
    import cbor2

    try:
        obj = cbor2.loads(data)
    except Exception:
        raise VerifyError("cbor")
    if not isinstance(obj, dict):
        raise VerifyError("cbor")
    return obj


def _der_tlv(buf: bytes, pos: int = 0):
    """(tag, content, next position) of one DER element."""
    if pos + 2 > len(buf):
        raise VerifyError("nonce")
    tag, length = buf[pos], buf[pos + 1]
    pos += 2
    if length & 0x80:
        n = length & 0x7F
        if n == 0 or n > 2 or pos + n > len(buf):
            raise VerifyError("nonce")
        length = int.from_bytes(buf[pos : pos + n], "big")
        pos += n
    if pos + length > len(buf):
        raise VerifyError("nonce")
    return tag, buf[pos : pos + length], pos + length


def attest_nonce_from_extension(value: bytes) -> bytes:
    """The octet string in ``SEQUENCE { [1] EXPLICIT OCTET STRING }``."""
    tag, seq, _ = _der_tlv(value)
    if tag != 0x30:
        raise VerifyError("nonce")
    tag, tagged, _ = _der_tlv(seq)
    if tag != 0xA1:
        raise VerifyError("nonce")
    tag, octets, _ = _der_tlv(tagged)
    if tag != 0x04:
        raise VerifyError("nonce")
    return octets


def _uncompressed_point(public_key) -> bytes:
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat

    if not isinstance(public_key, ec.EllipticCurvePublicKey) or not isinstance(
        public_key.curve, ec.SECP256R1
    ):
        raise VerifyError("key_type")
    return public_key.public_bytes(Encoding.X962, PublicFormat.UncompressedPoint)


# ---------------------------------------------------------------------------
# App Attest


def verify_attestation(
    attestation: bytes,
    client_data_hash: bytes,
    key_id: str,
    app_id: str,
    roots: list,
    now: datetime,
    allow_development: bool = False,
) -> dict:
    """Checks an attestation object (Apple's nine steps). Returns
    ``{"public_key": <65-byte X9.62 point>, "environment": "production" |
    "development", "receipt": bytes}``."""
    from cryptography import x509

    if len(attestation) > MAX_ATTESTATION_BYTES:
        raise VerifyError("size")
    obj = _cbor(attestation)
    if obj.get("fmt") != "apple-appattest":
        raise VerifyError("format")
    stmt = obj.get("attStmt")
    auth_data = obj.get("authData")
    if not isinstance(stmt, dict) or not isinstance(auth_data, bytes):
        raise VerifyError("format")
    x5c = stmt.get("x5c")
    if not isinstance(x5c, list) or not 2 <= len(x5c) <= 4:
        raise VerifyError("format")
    try:
        certs = [x509.load_der_x509_certificate(bytes(c)) for c in x5c]
    except Exception:
        raise VerifyError("format")
    # 1. Chain to the App Attest root.
    verify_chain(certs, roots, now)
    cred = certs[0]
    # 2-4. nonce = SHA256(authData || clientDataHash) is in the extension.
    nonce = sha256(auth_data + client_data_hash)
    try:
        ext = cred.extensions.get_extension_for_oid(x509.ObjectIdentifier(NONCE_OID)).value
    except x509.ExtensionNotFound:
        raise VerifyError("nonce")
    if attest_nonce_from_extension(ext.value) != nonce:
        raise VerifyError("nonce")
    # 5. The key id is SHA256 of the credential's public key.
    point = _uncompressed_point(cred.public_key())
    key_hash = sha256(point)
    if b64decode_any(key_id, 64) != key_hash:
        raise VerifyError("key_id")
    # 6-9. Authenticator data.
    if len(auth_data) < 55:
        raise VerifyError("auth_data")
    if auth_data[:32] != sha256(app_id.encode()):
        raise VerifyError("rp_id")
    if int.from_bytes(auth_data[33:37], "big") != 0:
        raise VerifyError("counter")
    aaguid = auth_data[37:53]
    if aaguid == AAGUID_PRODUCTION:
        environment = "production"
    elif aaguid == AAGUID_DEVELOPMENT and allow_development:
        environment = "development"
    else:
        raise VerifyError("environment")
    cred_len = int.from_bytes(auth_data[53:55], "big")
    if auth_data[55 : 55 + cred_len] != key_hash:
        raise VerifyError("credential_id")
    receipt = stmt.get("receipt")
    return {
        "public_key": point,
        "environment": environment,
        "receipt": receipt if isinstance(receipt, bytes) else b"",
    }


def verify_assertion(
    assertion: bytes,
    client_data_hash: bytes,
    public_key: bytes,
    app_id: str,
    previous_counter: int,
) -> tuple:
    """Checks an assertion against the stored key. Returns ``(counter,
    form)``: the new sign counter (strictly greater than
    ``previous_counter``) and which signature form matched (see below)."""
    from cryptography.exceptions import InvalidSignature
    from cryptography.hazmat.primitives import hashes
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.hazmat.primitives.asymmetric.utils import Prehashed

    if len(assertion) > MAX_ASSERTION_BYTES:
        raise VerifyError("size")
    obj = _cbor(assertion)
    sig = obj.get("signature")
    auth_data = obj.get("authenticatorData")
    if not isinstance(sig, bytes) or not isinstance(auth_data, bytes) or len(auth_data) < 37:
        raise VerifyError("format")
    if auth_data[:32] != sha256(app_id.encode()):
        raise VerifyError("rp_id")
    counter = int.from_bytes(auth_data[33:37], "big")
    if counter <= previous_counter:
        raise VerifyError("counter")
    nonce = sha256(auth_data + client_data_hash)
    try:
        key = ec.EllipticCurvePublicKey.from_encoded_point(ec.SECP256R1(), public_key)
    except Exception:
        raise VerifyError("stored_key")
    # Apple: "verify that the assertion's signature is valid for nonce",
    # i.e. an ECDSA-SHA256 signature whose message is the nonce (what the
    # common server libraries check). The prehashed form (nonce taken as
    # the digest itself) is also accepted until a real device has shown
    # which one it produces; both need the attested private key and bind
    # authData and clientDataHash. The handler logs the form.
    try:
        key.verify(sig, nonce, ec.ECDSA(hashes.SHA256()))
        return counter, "message"
    except InvalidSignature:
        pass
    try:
        key.verify(sig, nonce, ec.ECDSA(Prehashed(hashes.SHA256())))
        return counter, "prehashed"
    except InvalidSignature:
        raise VerifyError("signature")


# ---------------------------------------------------------------------------
# StoreKit 2 signed transaction (JWS)


def _b64url_json(part: str) -> dict:
    try:
        obj = json.loads(b64decode_any(part, MAX_JWS_CHARS))
    except VerifyError:
        raise
    except Exception:
        raise VerifyError("jws_format")
    if not isinstance(obj, dict):
        raise VerifyError("jws_format")
    return obj


def _has_oid(cert, oid: str) -> bool:
    from cryptography import x509

    try:
        cert.extensions.get_extension_for_oid(x509.ObjectIdentifier(oid))
        return True
    except x509.ExtensionNotFound:
        return False


def _ms_time(value):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    return datetime.fromtimestamp(value / 1000.0, tz=timezone.utc)


def verify_transaction(
    jws: str,
    roots: list,
    now: datetime,
    bundle_id: str,
    product_ids: dict,
    grace_seconds: int = 0,
    environments: tuple = ("Production", "Sandbox"),
    check_marker_oids: bool = True,
) -> dict:
    """Checks a StoreKit 2 transaction JWS. ``product_ids`` maps each
    accepted product id to "subscription" or "lifetime". Returns
    ``{"product_id", "environment", "original_transaction_id",
    "expires" (datetime or None)}``."""
    from cryptography import x509
    from cryptography.exceptions import InvalidSignature
    from cryptography.hazmat.primitives import hashes
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.hazmat.primitives.asymmetric.utils import encode_dss_signature

    if not isinstance(jws, str) or len(jws) > MAX_JWS_CHARS:
        raise VerifyError("jws_format")
    parts = jws.split(".")
    if len(parts) != 3 or not all(parts):
        raise VerifyError("jws_format")
    header = _b64url_json(parts[0])
    payload = _b64url_json(parts[1])
    if header.get("alg") != "ES256":
        raise VerifyError("jws_alg")
    x5c = header.get("x5c")
    if not isinstance(x5c, list) or not 2 <= len(x5c) <= 4:
        raise VerifyError("jws_format")
    try:
        certs = [x509.load_der_x509_certificate(b64decode_any(c, 8192)) for c in x5c]
    except VerifyError:
        raise
    except Exception:
        raise VerifyError("jws_format")
    # Apple's own library checks the chain at the time the App Store signed
    # the transaction (a lifetime purchase's JWS can outlive its leaf).
    signed = _ms_time(payload.get("signedDate")) or now
    verify_chain(certs, roots, signed)
    if check_marker_oids and not (
        _has_oid(certs[0], JWS_LEAF_OID) and _has_oid(certs[1], JWS_INTERMEDIATE_OID)
    ):
        raise VerifyError("chain")
    raw = b64decode_any(parts[2], 256)
    if len(raw) != 64:
        raise VerifyError("jws_signature")
    der = encode_dss_signature(int.from_bytes(raw[:32], "big"), int.from_bytes(raw[32:], "big"))
    leaf_key = certs[0].public_key()
    if not isinstance(leaf_key, ec.EllipticCurvePublicKey):
        raise VerifyError("jws_signature")
    try:
        leaf_key.verify(der, (parts[0] + "." + parts[1]).encode("ascii"), ec.ECDSA(hashes.SHA256()))
    except InvalidSignature:
        raise VerifyError("jws_signature")

    if payload.get("bundleId") != bundle_id:
        raise VerifyError("bundle")
    product = payload.get("productId")
    kind = product_ids.get(product) if isinstance(product, str) else None
    if kind is None:
        raise VerifyError("product")
    if payload.get("revocationDate") is not None:
        raise VerifyError("revoked")
    environment = payload.get("environment")
    if environment not in environments:
        raise VerifyError("purchase_environment")
    expires = _ms_time(payload.get("expiresDate"))
    if kind == "subscription":
        if expires is None or expires.timestamp() + grace_seconds < now.timestamp():
            raise VerifyError("expired")
    original = payload.get("originalTransactionId")
    if not isinstance(original, str) or not original or len(original) > 64:
        raise VerifyError("jws_format")
    return {
        "product_id": product,
        "environment": environment,
        "original_transaction_id": original,
        "expires": expires,
    }
