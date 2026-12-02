#!/usr/bin/env python3
"""KP-10020 deep diag: UUID presence, recent OK, live clients."""
import json
import sqlite3
import time

db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
db.row_factory = sqlite3.Row
now = int(time.time())
u = db.execute("SELECT * FROM users WHERE public_id='KP-10020'").fetchone()
print("uuid", u["uuid"])
print("token_prefix", (u["token"] or "")[:12])
print("active", u["active"], "exp", u["expires_at"], "left_d", (u["expires_at"] - now) // 86400)

print("=== connect_ok last 24h sample FI ===")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours') ts, brand, app_version, host, port
    FROM client_events
    WHERE event='connect_ok' AND country_id='fi' AND created_at>?
    ORDER BY created_at DESC LIMIT 8
    """,
    (now - 86400,),
):
    print(r["ts"], r["brand"], r["app_version"], r["host"], r["port"])

print("=== connect_ok last 24h sample BG ===")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours') ts, brand, app_version, host, port
    FROM client_events
    WHERE event='connect_ok' AND country_id='bg' AND created_at>?
    ORDER BY created_at DESC LIMIT 8
    """,
    (now - 86400,),
):
    print(r["ts"], r["brand"], r["app_version"], r["host"], r["port"])

print("=== connect_ok last 24h sample DE ===")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours') ts, brand, app_version, host, port
    FROM client_events
    WHERE event='connect_ok' AND country_id='de' AND created_at>?
    ORDER BY created_at DESC LIMIT 8
    """,
    (now - 86400,),
):
    print(r["ts"], r["brand"], r["app_version"], r["host"], r["port"])

print("=== KP-10020 last connect_ok ===")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours') ts, event, country_id, kind, host, port, app_version
    FROM client_events
    WHERE user_key=? AND event IN ('connect_ok','connect_fail','probe_fail')
    ORDER BY created_at DESC LIMIT 15
    """,
    ("kp-" + u["uuid"].replace("-", "")[:8],),
):
    print(r["ts"], r["event"], r["country_id"], r["kind"], r["host"], r["port"], r["app_version"])

# live clients table if any
for t in ("live_clients", "clients", "sessions", "online"):
    try:
        cols = [c[1] for c in db.execute(f"pragma table_info({t})")]
        if cols:
            print("table", t, cols[:10])
    except Exception:
        pass

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
# How users get pushed to nodes — check panel helper presence
import os

for path in ("/opt/k-pax/panel.py",):
    print("panel", path, "size", os.path.getsize(path))
