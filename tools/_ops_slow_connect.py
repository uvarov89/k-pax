#!/usr/bin/env python3
import sqlite3
import time

db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())
print("=== last 24h connect stats ===")
for r in db.execute(
    """
    SELECT event, COUNT(*) FROM client_events
    WHERE created_at>? AND event IN (
      'connect_start','connect_ok','probe_fail','connect_hang','connect_fail','failover_try'
    ) GROUP BY event
    """,
    (now - 86400,),
):
    print(r[0], r[1])

print("=== hang / slow sample last 24h ===")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), event, brand, platform,
           app_version, country_id, kind, port, substr(error,1,100)
    FROM client_events
    WHERE created_at>? AND event IN ('connect_hang','probe_fail')
    ORDER BY created_at DESC LIMIT 25
    """,
    (now - 86400,),
):
    print(" | ".join("" if x is None else str(x) for x in r))

print("=== connect_ok connected_ms if stored in error/attempt fields? ===")
# connected_ms column
cols = [c[1] for c in db.execute("PRAGMA table_info(client_events)")]
print("cols has connected_ms", "connected_ms" in cols)
if "connected_ms" in cols:
    for r in db.execute(
        """
        SELECT datetime(created_at,'unixepoch','+3 hours'), brand, app_version,
               country_id, kind, port, connected_ms
        FROM client_events
        WHERE created_at>? AND event='connect_ok' AND connected_ms IS NOT NULL
        ORDER BY created_at DESC LIMIT 20
        """,
        (now - 86400,),
    ):
        print(r)
