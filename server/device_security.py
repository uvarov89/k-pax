"""Device-scoped credential helpers (roadmap P1.7).

Subscription tokens stay brand-bound. Device slots are revoked via an explicit
kick set so a kicked device id cannot silently reappear as "online" without
re-registration. Pure helpers keep the policy testable offline.
"""
from __future__ import annotations


def token_shape_ok(token: str | None) -> bool:
    t = (token or "").strip()
    return len(t) >= 16 and "/" not in t


def device_id_ok(device_id: str | None) -> bool:
    d = (device_id or "").strip()
    if not d or len(d) > 128:
        return False
    # Refuse path traversal / header injection style ids.
    if any(ch in d for ch in ("/", "\\", "\n", "\r", "\0")):
        return False
    return True


def is_device_revoked(kicked: set[str] | None, device_id: str) -> bool:
    return device_id in (kicked or set())


def register_device_slot(
    slots: dict[str, dict],
    *,
    device_id: str,
    limit: int,
    kicked: set[str] | None,
    now: float,
) -> tuple[dict[str, dict], str | None]:
    """Return (new_slots, error). Refuses revoked ids and over-limit inserts."""
    if not device_id_ok(device_id):
        return slots, "bad_device"
    if is_device_revoked(kicked, device_id):
        return slots, "revoked"
    out = dict(slots)
    if device_id in out:
        slot = dict(out[device_id])
        slot["last"] = now
        out[device_id] = slot
        return out, None
    if len(out) >= limit:
        return slots, "limit"
    out[device_id] = {"first": now, "last": now}
    return out, None


def revoke_device(
    slots: dict[str, dict],
    kicked: set[str],
    device_id: str,
) -> tuple[dict[str, dict], set[str], str | None]:
    if not device_id_ok(device_id):
        return slots, kicked, "bad_device"
    if device_id not in slots:
        return slots, kicked, "missing"
    out_slots = dict(slots)
    out_slots.pop(device_id, None)
    out_kicked = set(kicked)
    out_kicked.add(device_id)
    return out_slots, out_kicked, None
