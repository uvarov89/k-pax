#!/usr/bin/env python3
import json
import sqlite3
import time
from pathlib import Path

# Mirror panel live_people if possible by reading recent session reports from DB/files
# Fallback: count active users and recent invoices; print NODE from config

now = int(time.time())
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
db.row_factory = sqlite3.Row
print("=== users active now ===")
print(
    db.execute(
        "SELECT COUNT(*) FROM users WHERE active=1 AND expires_at > ?",
        (now,),
    ).fetchone()[0]
)
print("=== client_events last 24h by hour (count) ===")
for row in db.execute(
    """
    SELECT datetime((created_at/3600)*3600,'unixepoch','+3 hours') hour, COUNT(*)
    FROM client_events
    WHERE created_at > ?
    GROUP BY hour
    ORDER BY hour DESC
    LIMIT 24
    """,
    (now - 86400,),
):
    print(row[0], row[1])
print("=== last 10 client_events any ===")
for row in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), event, brand, platform,
           country_id, host, port, substr(error,1,70)
    FROM client_events
    ORDER BY created_at DESC LIMIT 10
    """
):
    print(" | ".join("" if x is None else str(x) for x in row))
# Check if internal sessions endpoint is receiving - from journal we know yes
print("=== FLOW / LIVE files? ===")
for p in (
    "/var/lib/k-pax/live.json",
    "/tmp/k-pax-live.json",
    "/var/lib/k-pax/sessions.json",
):
    path = Path(p)
    print(p, "exists" if path.exists() else "missing")
