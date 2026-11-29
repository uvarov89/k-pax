"""Family/business subscription tier helpers (roadmap P3.3).

Stubs only — does not change live pricing or provisioning until owner enables.
Abuse/privacy: no browsing data; device limits are coarse counts.
"""
from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class Tier:
    id: str
    brand_scope: str  # kpax | xplm | both
    max_devices: int
    seats: int
    family: bool
    business: bool


TIERS: dict[str, Tier] = {
    "personal": Tier("personal", "both", max_devices=3, seats=1, family=False, business=False),
    "family": Tier("family", "both", max_devices=6, seats=5, family=True, business=False),
    "business": Tier("business", "both", max_devices=25, seats=25, family=False, business=True),
}


def tier_for(plan_id: str | None) -> Tier:
    key = (plan_id or "personal").strip().lower()
    return TIERS.get(key, TIERS["personal"])


def device_limit_for(plan_id: str | None) -> int:
    return tier_for(plan_id).max_devices


def allows_seat_invite(plan_id: str | None) -> bool:
    t = tier_for(plan_id)
    return t.family or t.business


def tiers_enabled(env: dict | None = None) -> bool:
    """Feature flag — keep personal DEVICE_LIMIT until owner enables pricing."""
    import os

    src = env if env is not None else os.environ
    return (src.get("KPAX_TIERS_ENABLED") or "").strip() == "1"


def effective_device_limit(plan_id: str | None, *, fallback: int = 2, env: dict | None = None) -> int:
    if not tiers_enabled(env):
        return fallback
    return device_limit_for(plan_id)
