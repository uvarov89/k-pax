"""CONFIRM-gated / admin-only helpers (roadmap #29 decomposition).

Pure functions — no panel import. Mirrors GitHub Issues `/kpax … CONFIRM: TOKEN`
and ops workflow `needsConfirm` strings.
"""
from __future__ import annotations

import re
from typing import Any, Mapping

_CONFIRM_RE = re.compile(r"CONFIRM:\s*([A-Z][A-Z0-9_]*)", re.IGNORECASE)
_SECRET_KEYS = frozenset(
    {
        "password",
        "passwd",
        "token",
        "secret",
        "private_key",
        "api_key",
        "authorization",
        "cookie",
        "session",
    }
)


def extract_confirm_token(body: str | None) -> str | None:
    m = _CONFIRM_RE.search(body or "")
    return m.group(1).upper() if m else None


def require_confirm_token(body: str | None, expected: str) -> str | None:
    """Return None if token matches *expected* (e.g. ``WRAPPERS``), else error code."""
    token = extract_confirm_token(body)
    if token is None:
        return "confirm_missing"
    if token != (expected or "").strip().upper():
        return "confirm_mismatch"
    return None


def admin_action_allowed(
    *,
    is_admin: bool,
    confirm_body: str | None,
    expected_confirm: str,
) -> str | None:
    if not is_admin:
        return "forbidden"
    return require_confirm_token(confirm_body, expected_confirm)


def redact_secret_value(value: str) -> str:
    text = (value or "").strip()
    if not text:
        return ""
    if len(text) <= 4:
        return "<redacted>"
    if "://" in text or "@" in text:
        return "<redacted>"
    if re.fullmatch(r"[0-9a-fA-F-]{32,}", text):
        return "<redacted>"
    return "<redacted>"


def redact_mapping(data: Mapping[str, Any]) -> dict[str, Any]:
    out: dict[str, Any] = {}
    for key, val in data.items():
        lk = key.lower()
        if any(s in lk for s in _SECRET_KEYS):
            out[key] = redact_secret_value(str(val))
        elif isinstance(val, Mapping):
            out[key] = redact_mapping(val)
        else:
            out[key] = val
    return out