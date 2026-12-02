#!/usr/bin/env python3
import json
import sqlite3
import subprocess
import time

db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())
print("=== last 30m events ===")
for r in db.execute(
    "SELECT event,COUNT(*) FROM client_events WHERE created_at>? GROUP BY 1 ORDER BY 2 DESC",
    (now - 1800,),
):
    print(r[0], r[1])
print("=== connect_ok 30m ===")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), brand, app_version,
           country_id, host, port
    FROM client_events WHERE event='connect_ok' AND created_at>?
    ORDER BY created_at DESC LIMIT 10
    """,
    (now - 1800,),
):
    print(r)
print(
    "relay",
    subprocess.check_output(
        "systemctl is-active kpax-front-relay; ss -lnt | grep 2844 || true",
        shell=True,
        text=True,
    ),
)
print(
    "front_links",
    json.load(open("/etc/k-pax/config.json")).get("front_links_in_sub"),
)
