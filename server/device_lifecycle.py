"""Device admit / revoke / list wrappers (roadmap #29).

Delegates to [device_security] pure helpers; keeps panel DB access out of tests.
"""
from __future__ import annotations

import device_security


def admit_device(
    slots: dict[str, dict],
    *,
    device_id: str,
    limit: int,
    kicked: set[str] | None,
    now: float,
) -> tuple[dict[str, dict], str | None]:
    return device_security.register_device_slot(
        slots,
        device_id=device_id,
        limit=limit,
        kicked=kicked,
        now=now,
    )


def revoke_device_slot(
    slots: dict[str, dict],
    kicked: set[str],
    device_id: str,
) -> tuple[dict[str, dict], set[str], str | None]:
    return device_security.revoke_device(slots, kicked, device_id)


def list_online_device_ids(slots: dict[str, dict]) -> list[str]:
    return sorted(slots.keys())


def is_device_blocked(kicked: set[str] | None, device_id: str) -> bool:
    return device_security.is_device_revoked(kicked, device_id)


def token_admits_devices(token: str | None) -> bool:
    return device_security.token_shape_ok(token)