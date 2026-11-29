"""Independent ops metrics scaffold (roadmap P2.2).

Defaults to in-process counters. Optional OTLP/Prometheus export is gated on
explicit configuration and must never include browsing destinations, UUIDs,
subscription tokens, or raw customer identifiers.
"""
from __future__ import annotations

import re
import threading
from collections import Counter
from urllib.parse import urlparse

_LOCK = threading.Lock()
_COUNTERS: Counter[str] = Counter()

# Metric names must be allowlisted — refuse free-form labels that could carry PII.
_ALLOWED = frozenset(
    {
        "softprobe_ok",
        "softprobe_fail",
        "connect_ok",
        "connect_fail",
        "route_audit_ok",
        "route_audit_fail",
        "payment_granted",
        "payment_duplicate",
        "wrappers_install_ok",
        "wrappers_install_fail",
    }
)

_SECRETISH = re.compile(
    r"(?i)(uuid|token|sub(?:scription)?|https?://|@"
    r"|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})"
)


def redact_label(value: str) -> str:
    """Strip anything that looks like a destination, account, or secret."""
    text = (value or "").strip()
    if not text:
        return "unknown"
    if _SECRETISH.search(text):
        return "redacted"
    if len(text) > 48:
        return "redacted"
    # Only coarse node/role tags.
    if not re.fullmatch(r"[a-z0-9_-]{1,32}", text):
        return "redacted"
    return text


def incr(name: str, *, node: str = "panel", amount: int = 1) -> None:
    if name not in _ALLOWED:
        raise ValueError(f"metric not allowlisted: {name}")
    if amount < 1:
        raise ValueError("amount must be >= 1")
    key = f"{name}|node={redact_label(node)}"
    with _LOCK:
        _COUNTERS[key] += amount


def snapshot() -> dict[str, int]:
    with _LOCK:
        return dict(_COUNTERS)


def reset_for_tests() -> None:
    with _LOCK:
        _COUNTERS.clear()


def otlp_configured(endpoint: str | None) -> bool:
    """Paid/remote collectors require an explicit https endpoint — never default on."""
    ep = (endpoint or "").strip()
    if not ep:
        return False
    parsed = urlparse(ep)
    return parsed.scheme == "https" and bool(parsed.hostname)


def prometheus_text() -> str:
    """Prometheus exposition format for allowlisted counters (no PII labels)."""
    lines = [
        "# HELP kpax_ops_counter Allowlisted ops counters (no PII).",
        "# TYPE kpax_ops_counter counter",
    ]
    for key, value in sorted(snapshot().items()):
        name, _, rest = key.partition("|")
        node = "unknown"
        if rest.startswith("node="):
            node = rest[5:]
        safe_name = "".join(ch if ch.isalnum() or ch == "_" else "_" for ch in name)
        safe_node = "".join(ch if ch.isalnum() or ch in "-_" else "_" for ch in node)
        lines.append(
            f'kpax_ops_counter{{name="{safe_name}",node="{safe_node}"}} {int(value)}'
        )
    return "\n".join(lines) + "\n"
