"""Reserve control-plane helpers (roadmap P2.5) — no infra purchase.

Provides allowlists and drill state enums for a future authenticated failover
API. Does not open network sockets or create cloud resources.
"""
from __future__ import annotations

from enum import Enum


class ReserveDrillState(str, Enum):
    idle = "idle"
    staging_manifest = "staging_manifest"
    canary = "canary"
    aborted = "aborted"
    completed = "completed"


ALLOWED_MANIFEST_HOST_SUFFIXES = (
    ".staging.k-pax.invalid",
    ".ci-drill.invalid",
    "localhost",
)


def host_allowed_for_scaffold(hostname: str) -> bool:
    h = (hostname or "").strip().lower().rstrip(".")
    if not h:
        return False
    if h == "localhost" or h.endswith(".localhost"):
        return True
    return any(h.endswith(suf) or h == suf.lstrip(".") for suf in ALLOWED_MANIFEST_HOST_SUFFIXES)


def next_state(current: ReserveDrillState, action: str) -> ReserveDrillState:
    action = (action or "").strip().lower()
    if action == "abort":
        return ReserveDrillState.aborted
    transitions = {
        (ReserveDrillState.idle, "stage"): ReserveDrillState.staging_manifest,
        (ReserveDrillState.staging_manifest, "canary"): ReserveDrillState.canary,
        (ReserveDrillState.canary, "complete"): ReserveDrillState.completed,
    }
    return transitions.get((current, action), current)
