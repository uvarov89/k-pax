#!/usr/bin/env python3
import json
import sqlite3
import subprocess
import time


def sh(cmd: str) -> str:
    try:
        return subprocess.check_output(
            cmd, shell=True, text=True, stderr=subprocess.STDOUT, timeout=40
        )
    except Exception as e:
        return str(e)


cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())

print("==== PAYMENTS 30d ====")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), user_id, days, source
    FROM payments WHERE created_at>? ORDER BY created_at DESC LIMIT 12
    """,
    (now - 30 * 86400,),
):
    print(r)

print("==== PLATEGA 30d ====")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), public_id, amount, status
    FROM platega_invoices WHERE created_at>? ORDER BY created_at DESC LIMIT 10
    """,
    (now - 30 * 86400,),
):
    print(r)

print("==== SITE via Caddy ====")
print(sh("curl -sI -H 'Host: k-pax.space' http://127.0.0.1/ | head -15"))
print("healthz", sh("curl -fsS -m 5 http://127.0.0.1:8787/healthz"))

token_row = db.execute(
    "SELECT token FROM users WHERE public_id='KP-10020'"
).fetchone()
if token_row:
    token = token_row[0]
    print("==== SUB HEADERS ====")
    print(
        sh(
            "curl -sI -H 'Host: k-pax.space' -A 'Happ/1.0' "
            f"http://127.0.0.1:8787/s/{token} | head -25"
        )
    )

print("==== APP VERSIONS 24h ====")
for r in db.execute(
    """
    SELECT brand, app_version, COUNT(*) FROM client_events
    WHERE created_at>? GROUP BY 1,2 ORDER BY 3 DESC LIMIT 20
    """,
    (now - 86400,),
):
    print(r)

print("==== UPDATER IN PANEL ====")
print(
    sh(
        "grep -E '^(ANDROID_APP_VERSION|XPLM_ANDROID_APP_VERSION|WINDOWS_APP_VERSION)' "
        "/opt/k-pax/panel.py"
    )
)

print("==== FRONT→RELAY E2E TLS bytes ====")
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
remote = (
    "python3 -c \""
    "import socket\n"
    "for port,name in [(28444,'fi'),(28443,'de')]:\n"
    " s=socket.create_connection(('77.221.154.107',port),timeout=6)\n"
    " s.send(b'\\x16\\x03\\x01\\x00\\x01\\x01'); s.settimeout(4)\n"
    " try:\n"
    "  d=s.recv(32); print(name,'bytes',len(d),d[:8].hex() if d else 'empty')\n"
    " except Exception as e:\n"
    "  print(name,'recv',type(e).__name__)\n"
    " finally:\n"
    "  s.close()\n"
    "\""
)
print(
    subprocess.check_output(
        [
            "ssh",
            "-i",
            key,
            "-o",
            "BatchMode=yes",
            "-o",
            "ConnectTimeout=10",
            "-o",
            f"UserKnownHostsFile={kh}",
            "root@195.133.45.167",
            remote,
        ],
        text=True,
        stderr=subprocess.STDOUT,
        timeout=35,
    )
)
print("DONE")
