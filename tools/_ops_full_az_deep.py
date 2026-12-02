#!/usr/bin/env python3
"""Deep A→Z follow-ups: public HTTPS, front→relay, watch, BG telemetry."""
from __future__ import annotations

import json
import socket
import sqlite3
import subprocess
import time
import urllib.request


def sh(cmd: str, timeout: int = 40) -> str:
    try:
        return subprocess.check_output(
            cmd, shell=True, text=True, stderr=subprocess.STDOUT, timeout=timeout
        )
    except subprocess.CalledProcessError as e:
        return e.output or str(e)
    except Exception as e:
        return f"ERR {type(e).__name__}: {e}"


cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def ssh(host: str, remote: str, timeout: int = 30) -> str:
    cmd = [
        "ssh",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        "ConnectTimeout=10",
        "-o",
        f"UserKnownHostsFile={kh}",
        f"root@{host}",
        remote,
    ]
    try:
        return subprocess.check_output(
            cmd, text=True, stderr=subprocess.STDOUT, timeout=timeout
        )
    except subprocess.CalledProcessError as e:
        return e.output or str(e)
    except Exception as e:
        return f"ERR {type(e).__name__}: {e}"


print("==== PUBLIC HTTPS ====")
for url in (
    "https://k-pax.space/",
    "https://k-pax.space/healthz",
    "https://cdn.k-pax.space/",
):
    try:
        with urllib.request.urlopen(url, timeout=12) as r:
            print(url, r.status, (r.headers.get("content-type") or "")[:48])
    except Exception as e:
        print(url, "FAIL", type(e).__name__, e)

print("==== FRONT→PANEL RELAY FROM RU ====")
remote = r"""python3 -c "
import socket
pairs=[('77.221.154.107',28443,'relay-de'),('77.221.154.107',28444,'relay-fi'),('31.77.116.51',443,'direct-de'),('144.31.169.6',443,'direct-fi')]
for h,p,n in pairs:
 s=socket.socket(); s.settimeout(4)
 try:
  s.connect((h,p)); print(n,h,p,'open')
 except Exception as e:
  print(n,h,p,type(e).__name__)
 finally:
  s.close()
"
"""
print(ssh("195.133.45.167", remote))

print("==== FRONT SING-BOX RELAY TARGETS ====")
print(
    ssh(
        "195.133.45.167",
        "grep -E '28443|28444|31.77|144.31' /etc/sing-box/config.json | head -30",
    )
)
print(
    ssh(
        "152.228.112.142",
        "grep -E '28443|28444|31.77|144.31' /etc/sing-box/config.json | head -30",
    )
)

print("==== WATCH ====")
print(sh("systemctl status k-pax-watch.timer --no-pager -l 2>&1 | head -30"))
print(sh("ls -la /etc/systemd/system/k-pax-watch* /opt/k-pax/k-pax-watch* 2>&1 | head -20"))

print("==== JOURNAL k-pax 2h (err) ====")
print(sh("journalctl -u k-pax --since '2 hours ago' --no-pager -p err..alert 2>&1 | tail -50"))

print("==== JOURNAL alerts / probe 2h ====")
print(
    sh(
        "journalctl -u k-pax --since '2 hours ago' --no-pager 2>&1 | "
        "grep -Ei 'alert|probe|fail|relay|front|timeout' | tail -40"
    )
)

db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())
print("==== BG EVENTS 24h ====")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), event, brand, app_version,
           host, port, substr(COALESCE(error,''),1,70)
    FROM client_events
    WHERE country_id='bg' AND created_at>?
    ORDER BY created_at DESC LIMIT 20
    """,
    (now - 86400,),
):
    print(r)

print("==== EVENTS 24h ====")
for r in db.execute(
    """
    SELECT event, COUNT(*) FROM client_events
    WHERE created_at>? GROUP BY 1 ORDER BY 2 DESC
    """,
    (now - 86400,),
):
    print(r[0], r[1])

print("==== CONNECT_OK BY COUNTRY 24h ====")
for r in db.execute(
    """
    SELECT country_id, COUNT(*) FROM client_events
    WHERE event='connect_ok' AND created_at>?
    GROUP BY 1 ORDER BY 2 DESC
    """,
    (now - 86400,),
):
    print(r[0], r[1])

print("==== PAY/INVOICES recent ====")
try:
    for r in db.execute(
        """
        SELECT datetime(created_at,'unixepoch','+3 hours'), status, amount, brand
        FROM invoices ORDER BY created_at DESC LIMIT 8
        """
    ):
        print(r)
except Exception as e:
    print("invoices", type(e).__name__, e)
    # try alternate schema
    cols = db.execute("SELECT name FROM sqlite_master WHERE type='table'").fetchall()
    print("tables", [c[0] for c in cols][:30])

print("DONE")
