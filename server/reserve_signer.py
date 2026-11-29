"""Ed25519 reserve manifest signer (roadmap B5 / E).

Private key stays on the server (env KPAX_RESERVE_ED25519_SK_HEX). The app
embeds only the matching public key. No purchase of a second VPS is required —
endpoints may point at the same panel secondary host / staging hostname.
"""
from __future__ import annotations

import base64
import hashlib
import json
import os
from datetime import datetime, timedelta, timezone
from typing import Any

from reserve_control import host_allowed_for_scaffold

try:
    from nacl.signing import SigningKey
    from nacl.exceptions import BadSignatureError
except ImportError:  # pragma: no cover - CI may use cryptography fallback
    SigningKey = None  # type: ignore
    BadSignatureError = Exception  # type: ignore


def _sk_from_env() -> Any:
    raw = (os.environ.get("KPAX_RESERVE_ED25519_SK_HEX") or "").strip()
    if not raw:
        raise RuntimeError("KPAX_RESERVE_ED25519_SK_HEX not set")
    if SigningKey is None:
        raise RuntimeError("PyNaCl required for reserve signing")
    return SigningKey(bytes.fromhex(raw))


def build_payload(
    *,
    brand: str,
    endpoints: list[str],
    version: int = 1,
    ttl_hours: int = 24,
    now: datetime | None = None,
) -> str:
    now = now or datetime.now(timezone.utc)
    for ep in endpoints:
        host = (ep.split("://", 1)[-1].split("/", 1)[0]).split(":")[0]
        # Production hosts are allowed; scaffold helper still gates drill hosts.
        if host.endswith(".invalid") and not host_allowed_for_scaffold(host):
            raise ValueError(f"endpoint host not allowed: {host}")
    body = {
        "version": int(version),
        "brand": brand,
        "issued_at": now.replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "expires_at": (now + timedelta(hours=ttl_hours))
        .replace(microsecond=0)
        .isoformat()
        .replace("+00:00", "Z"),
        "endpoints": list(endpoints),
    }
    return json.dumps(body, separators=(",", ":"), sort_keys=True)


def sign_payload(canonical: str, sk: Any | None = None) -> str:
    key = sk or _sk_from_env()
    sig = key.sign(canonical.encode("utf-8")).signature
    return sig.hex()


def verify_payload(canonical: str, signature_hex: str, public_key_hex: str) -> bool:
    if SigningKey is None:
        return False
    try:
        from nacl.signing import VerifyKey

        vk = VerifyKey(bytes.fromhex(public_key_hex))
        vk.verify(canonical.encode("utf-8"), bytes.fromhex(signature_hex))
        return True
    except (BadSignatureError, ValueError, Exception):
        return False


def public_key_hex_from_sk(sk: Any | None = None) -> str:
    key = sk or _sk_from_env()
    return bytes(key.verify_key).hex()


def envelope(canonical: str, signature_hex: str) -> dict[str, str]:
    return {"payload": canonical, "signature": signature_hex}


def fingerprint_pub(public_key_hex: str) -> str:
    return hashlib.sha256(bytes.fromhex(public_key_hex)).hexdigest()[:16]
