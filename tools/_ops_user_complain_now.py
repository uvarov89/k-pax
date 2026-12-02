#!/usr/bin/env python3
import json
import socket
import sqlite3
import subprocess
import time

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())


def tcp(h, p, t=3):
    s = socket.socket()
    s.settimeout(t)
    try:
        s.connect((h, p))
        return "open"
    except Exception as e:
        return type(e).__name__
    finally:
        s.close()


print(
    "svc",
    subprocess.check_output(
        "systemctl is-active k-pax kpax-front-relay; curl -fsS http://127.0.0.1:8787/healthz",
        shell=True,
        text=True,
    ).strip(),
)
print(
    subprocess.check_output(
        "grep APP_VERSION /opt/k-pax/panel.py | head -6", shell=True, text=True
    )
)
print(
    "fi443",
    tcp("144.31.169.6", 443),
    "ru2444",
    tcp("195.133.45.167", 2444),
    "relayfi",
    tcp("127.0.0.1", 28444),
)
print("events90m")
for r in db.execute(
    "SELECT event,COUNT(*) FROM client_events WHERE created_at>? GROUP BY 1 ORDER BY 2 DESC",
    (now - 5400,),
):
    print(r[0], r[1])
print("versions90m")
for r in db.execute(
    "SELECT brand,app_version,COUNT(*) FROM client_events WHERE created_at>? GROUP BY 1,2 ORDER BY 3 DESC",
    (now - 5400,),
):
    print(r)
print("ok")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), brand, app_version,
           country_id, host, port, platform
    FROM client_events WHERE event='connect_ok' AND created_at>?
    ORDER BY created_at DESC LIMIT 10
    """,
    (now - 5400,),
):
    print(r)
print("bad")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), event, brand, app_version,
           country_id, host, port, substr(COALESCE(error,''),1,70)
    FROM client_events
    WHERE event IN ('connect_fail','connect_hang','probe_fail') AND created_at>?
    ORDER BY created_at DESC LIMIT 12
    """,
    (now - 5400,),
):
    print(r)
print("fi6h")
for r in db.execute(
    """
    SELECT event, COUNT(*) FROM client_events
    WHERE created_at>? AND country_id='fi' GROUP BY 1 ORDER BY 2 DESC
    """,
    (now - 21600,),
):
    print(r[0], r[1])
