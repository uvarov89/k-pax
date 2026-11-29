"""Pure replay/correlation helpers mirroring ops-gateway.yml fingerprint rules.

Keep semantics in sync with the Actions script:
  fingerprint = f"{cmd}|{rest}"[:180]
  marker = "<!-- kpax-ops-dispatch: "
  correlation = f"issue-{n}|gw-{run_id}|fp-{fingerprint}"
  duplicate window = 15 minutes
"""
from __future__ import annotations

from datetime import datetime, timezone

MARKER = "<!-- kpax-ops-dispatch: "
CORRELATION_PREFIX = "<!-- kpax-ops-correlation:"
REPLAY_WINDOW_SEC = 15 * 60


def fingerprint(cmd: str, rest: str = "") -> str:
    cmd_n = (cmd or "").strip().lower()
    rest_n = (rest or "").strip()
    return f"{cmd_n}|{rest_n}"[:180]


def correlation_token(issue_number: int, gateway_run_id: int | str, fp: str) -> str:
    return f"issue-{int(issue_number)}|gw-{gateway_run_id}|fp-{fp}"


def dispatch_marker_line(fp: str) -> str:
    return f"{MARKER}{fp} -->"


def correlation_html_comment(token: str, run_id: str | None) -> str:
    if run_id:
        return f"{CORRELATION_PREFIX}{token}|run-{run_id} -->"
    return f"{CORRELATION_PREFIX}{token}|uncorrelated -->"


def comment_matches_fingerprint(body: str, fp: str) -> bool:
    body = body or ""
    return dispatch_marker_line(fp) in body or f"fp-{fp}" in body


def is_recent_duplicate(
    comments: list[dict],
    fp: str,
    *,
    now: datetime | None = None,
    window_sec: int = REPLAY_WINDOW_SEC,
) -> bool:
    """comments: newest-last or mixed; each dict needs body + created_at (ISO)."""
    now = now or datetime.now(timezone.utc)
    if now.tzinfo is None:
        now = now.replace(tzinfo=timezone.utc)
    # Mirror gateway: reverse then find first match within window
    for c in reversed(list(comments)):
        body = c.get("body") or ""
        if not comment_matches_fingerprint(body, fp):
            continue
        created = c.get("created_at") or ""
        try:
            ts = datetime.fromisoformat(created.replace("Z", "+00:00"))
        except ValueError:
            continue
        if ts.tzinfo is None:
            ts = ts.replace(tzinfo=timezone.utc)
        if (now - ts).total_seconds() < window_sec:
            return True
    return False
