#!/usr/bin/env python3
import json
import sqlite3
import subprocess
from pathlib import Path

cfg = json.loads(Path("/etc/k-pax/config.json").read_text())
conn = sqlite3.connect("/var/lib/k-pax/k-pax.db")
conn.row_factory = sqlite3.Row
uid = conn.execute("SELECT uuid FROM users WHERE public_id='CI-E2E'").fetchone()["uuid"]
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
host = "31.77.116.51"
for cmd in [
    "ls -la /usr/local/sbin/k-pax-user.py /opt/k-pax/k-pax-user.py 2>&1 | head",
    "python3 /usr/local/sbin/k-pax-user.py 2>&1 | head -8",
    "sed -n '1,80p' /usr/local/sbin/k-pax-user.py 2>/dev/null || sed -n '1,80p' /opt/k-pax/k-pax-user.py",
]:
    print("===", cmd[:70])
    try:
        out = subprocess.check_output(
            [
                "ssh",
                "-i",
                key,
                "-o",
                "BatchMode=yes",
                "-o",
                f"UserKnownHostsFile={kh}",
                f"root@{host}",
                cmd,
            ],
            text=True,
            stderr=subprocess.STDOUT,
            timeout=40,
        )
        print(out[:1200].replace(uid, "<uuid>"))
    except subprocess.CalledProcessError as e:
        print("ERR", (e.output or str(e))[:1200].replace(uid, "<uuid>"))
