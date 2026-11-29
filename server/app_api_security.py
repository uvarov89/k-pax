"""App API request shaping helpers extracted from panel (roadmap E).

Keeps brand isolation and token shape checks testable without importing the
full panel monolith.
"""
from __future__ import annotations

import device_security


def brand_id_from_host(host: str, *, xplm_hosts: set[str], kpax_hosts: set[str]) -> str | None:
    h = (host or "").strip().lower().split(":")[0]
    if h in xplm_hosts:
        return "xplm"
    if h in kpax_hosts:
        return "kpax"
    return None


def refuse_cross_brand_token(token_brand: str, request_brand: str) -> str | None:
    if token_brand != request_brand:
        return "cross_brand"
    return None


def app_token_or_error(token: str | None) -> tuple[str | None, str | None]:
    if not device_security.token_shape_ok(token):
        return None, "bad_token"
    return (token or "").strip(), None
