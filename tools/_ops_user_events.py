#!/usr/bin/env python3
"""Dump recent client events for specific public_ids."""
import sqlite3
import sys
import time

pids = sys.argv[1:] or ["XP-10054", "KP-10020", "KP-10095"]
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
db.row_factory = sqlite3.Row
now = int(time.time())

for pid in pids:
    user = db.execute(
        "SELECT id, uuid, public_id, contact, brand, active, expires_at FROM users WHERE public_id=?",
        (pid,),
    ).fetchone()
    print("=" * 72)
    if not user:
        print(pid, "NOT FOUND")
        continue
    print(
        f"{user['public_id']} brand={user['brand']} contact={user['contact']} "
        f"active={user['active']} exp={user['expires_at']}"
    )
    key = "kp-" + user["uuid"].replace("-", "")[:8]
    print("user_key", key)
    rows = db.execute(
        """
        SELECT datetime(created_at,'unixepoch','+3 hours') ts, event, severity,
               country_id, kind, host, port, platform, app_version,
               substr(error,1,120) err, error_code, attempt
        FROM client_events
        WHERE user_key=? AND created_at>?
        ORDER BY created_at DESC
        LIMIT 40
        """,
        (key, now - 3 * 86400),
    ).fetchall()
    print(f"events last 3d: {len(rows)}")
    for r in rows:
        print(
            f"{r['ts']} | {r['event']:14} | {r['country_id'] or '-':4} "
            f"{r['kind'] or '-':8} :{r['port'] or 0:<5} | "
            f"{r['host'] or '-':28} | v{r['app_version']} | "
            f"{(r['err'] or r['error_code'] or '')}"
        )
    print("--- counts 3d ---")
    for r in db.execute(
        """
        SELECT event, COUNT(*) c FROM client_events
        WHERE user_key=? AND created_at>?
        GROUP BY event ORDER BY c DESC
        """,
        (key, now - 3 * 86400),
    ):
        print(r[0], r[1])
    print("--- connect_ok by node 3d ---")
    for r in db.execute(
        """
        SELECT country_id, kind, port, host, COUNT(*) c FROM client_events
        WHERE user_key=? AND created_at>? AND event='connect_ok'
        GROUP BY country_id, kind, port, host ORDER BY c DESC
        """,
        (key, now - 3 * 86400),
    ):
        print(r[0], r[1], r[2], r[3], r[4])

print("=" * 72)
print("=== global probe_fail / connect_ok last 24h ===")
for r in db.execute(
    """
    SELECT event, COUNT(*) FROM client_events
    WHERE created_at>? AND event IN (
      'probe_fail','connect_ok','connect_hang','connect_fail','connect_start'
    )
    GROUP BY event
    """,
    (now - 86400,),
):
    print(r[0], r[1])
print("=== probe_fail by country last 24h ===")
for r in db.execute(
    """
    SELECT country_id, kind, port, COUNT(*) c FROM client_events
    WHERE created_at>? AND event='probe_fail'
    GROUP BY country_id, kind, port ORDER BY c DESC LIMIT 20
    """,
    (now - 86400,),
):
    print(r[0], r[1], r[2], r[3])
