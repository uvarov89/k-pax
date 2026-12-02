#!/usr/bin/env python3
import json
import socket
import sqlite3
import time

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
nodes = cfg.get("nodes") or []
print("=== TCP nodes ===")
for n in nodes:
    host = n.get("host") or n.get("ip")
    print(n.get("id"), host, n.get("role", "exit"))
    if n.get("role") == "front":
        ports = [443] + [int(x) for x in (n.get("front_ports") or {}).values()]
    else:
        ports = [443, 2053]
    for p in ports:
        s = socket.socket()
        s.settimeout(3)
        try:
            s.connect((host, int(p)))
            print(f"  {p}: open")
        except Exception as e:
            print(f"  {p}: FAIL {type(e).__name__}")
        finally:
            s.close()

db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())
print("=== events last 2h ===")
for row in db.execute(
    """
    SELECT event, COUNT(*) c FROM client_events
    WHERE created_at > ?
    GROUP BY event ORDER BY c DESC LIMIT 20
    """,
    (now - 7200,),
):
    print(row[0], row[1])
print("=== connect/probe last 2h ===")
for row in db.execute(
    """
    SELECT event, COUNT(*) FROM client_events
    WHERE created_at > ? AND event IN (
      'connect_ok','probe_fail','connect_fail','connect_hang'
    )
    GROUP BY event
    """,
    (now - 7200,),
):
    print(row[0], row[1])
print("=== probe_fail last 30m ===")
for row in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), brand, platform,
           country_id, host, port, substr(error,1,90)
    FROM client_events
    WHERE event='probe_fail' AND created_at > ?
    ORDER BY created_at DESC LIMIT 15
    """,
    (now - 1800,),
):
    print(" | ".join("" if x is None else str(x) for x in row))
print("=== connect_ok last 30m by country ===")
for row in db.execute(
    """
    SELECT country_id, COUNT(*) FROM client_events
    WHERE event='connect_ok' AND created_at > ?
    GROUP BY country_id ORDER BY COUNT(*) DESC
    """,
    (now - 1800,),
):
    print(row[0], row[1])
