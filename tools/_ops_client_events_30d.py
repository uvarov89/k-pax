#!/usr/bin/env python3
"""Run ON the panel host (has /var/lib/k-pax/k-pax.db). Paste stdout to the AI.

Summarises client_events for the last 30 days by event / app_version / os / host.
Does not modify the database.
"""
from __future__ import annotations

import sqlite3
import time
from collections import Counter
from pathlib import Path

DB = Path("/var/lib/k-pax/k-pax.db")
CUTOFF = int(time.time()) - 30 * 86400
FOCUS = (
    "connect_start",
    "connect_ok",
    "connect_fail",
    "connect_hang",
    "probe_fail",
    "failover_try",
)


def main() -> None:
    if not DB.is_file():
        raise SystemExit(f"missing db: {DB}")
    conn = sqlite3.connect(f"file:{DB}?mode=ro", uri=True)
    conn.row_factory = sqlite3.Row
    cols = {r[1] for r in conn.execute("PRAGMA table_info(client_events)")}
    version_col = "app_version" if "app_version" in cols else None
    os_col = "os" if "os" in cols else ("platform" if "platform" in cols else None)
    host_col = "host" if "host" in cols else None

    rows = conn.execute(
        """
        SELECT event, severity, created_at,
               COALESCE(%s, '') AS app_version,
               COALESCE(%s, '') AS os_name,
               COALESCE(%s, '') AS host
        FROM client_events
        WHERE created_at >= ?
        """
        % (
            version_col or "''",
            os_col or "''",
            host_col or "''",
        ),
        (CUTOFF,),
    ).fetchall()

    by_event = Counter()
    by_ver = Counter()
    by_os = Counter()
    by_host_fail = Counter()
    focus_ok = Counter()
    focus_fail = Counter()

    for r in rows:
        ev = str(r["event"] or "")
        by_event[ev] += 1
        ver = str(r["app_version"] or "").strip() or "?"
        os_name = str(r["os_name"] or "").strip() or "?"
        host = str(r["host"] or "").strip() or "?"
        by_ver[f"{ver}|{ev}"] += 1
        by_os[f"{os_name}|{ev}"] += 1
        if ev in ("connect_fail", "probe_fail", "connect_hang"):
            by_host_fail[f"{host}|{ev}"] += 1
            focus_fail[ev] += 1
        if ev in FOCUS:
            if ev == "connect_ok":
                focus_ok[ev] += 1
            elif ev != "connect_start":
                focus_fail[ev] += 1

    print("=== client_events last 30d ===")
    print(f"rows={len(rows)} cutoff={CUTOFF}")
    print("-- by event --")
    for k, v in by_event.most_common(40):
        print(f"{v:6d}  {k}")
    print("-- focus --")
    for ev in FOCUS:
        print(f"{by_event.get(ev, 0):6d}  {ev}")
    print("-- top version|event --")
    for k, v in by_ver.most_common(40):
        print(f"{v:6d}  {k}")
    print("-- top os|event --")
    for k, v in by_os.most_common(30):
        print(f"{v:6d}  {k}")
    print("-- top host|fail-event --")
    for k, v in by_host_fail.most_common(40):
        print(f"{v:6d}  {k}")

    expired = conn.execute(
        """
        SELECT COUNT(*) FROM users
        WHERE active=0 OR expires_at < ?
        """,
        (int(time.time()),),
    ).fetchone()[0]
    active = conn.execute(
        """
        SELECT COUNT(*) FROM users
        WHERE active=1 AND expires_at >= ?
        """,
        (int(time.time()),),
    ).fetchone()[0]
    print("-- users --")
    print(f"active={active} expired_or_inactive={expired}")
    conn.close()


if __name__ == "__main__":
    main()
