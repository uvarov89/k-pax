"""Signup captcha helpers extracted from panel (roadmap P2.1 incremental modularize)."""
from __future__ import annotations

import hashlib
import hmac
import secrets
from collections.abc import Callable


def secret_from_config(cfg: dict) -> bytes:
    raw = str(cfg.get("admin_password_hash") or cfg.get("limit_secret") or "k-pax")
    return hashlib.sha256(raw.encode("utf-8")).digest()


def issue(
    secret: bytes,
    *,
    now: int,
    randbelow: Callable[[int], int] | None = None,
) -> tuple[str, str]:
    pick = randbelow or secrets.randbelow
    a = pick(8) + 2
    b = pick(8) + 2
    payload = "%d:%d:%d" % (a, b, now)
    sig = hmac.new(secret, payload.encode(), hashlib.sha256).hexdigest()[:20]
    return "%d + %d =" % (a, b), "%s:%s" % (payload, sig)


def verify(secret: bytes, token: str, answer: str, *, now: int, ttl: int = 900) -> bool:
    parts = (token or "").split(":")
    if len(parts) != 4:
        return False
    a_s, b_s, stamp_s, sig = parts
    payload = "%s:%s:%s" % (a_s, b_s, stamp_s)
    expect = hmac.new(secret, payload.encode(), hashlib.sha256).hexdigest()[:20]
    if not hmac.compare_digest(expect, sig):
        return False
    try:
        stamp = int(stamp_s)
        a = int(a_s)
        b = int(b_s)
        value = int((answer or "").strip())
    except ValueError:
        return False
    if now - stamp > ttl:
        return False
    return value == a + b
