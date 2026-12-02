#!/usr/bin/env python3
import json
import socket
import sqlite3
import subprocess
import time

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())

print("config front_links_in_sub", cfg.get("front_links_in_sub"))
for n in cfg["nodes"]:
    print(
        "node",
        n.get("id"),
        n.get("host"),
        "enabled",
        n.get("enabled", True),
        "role",
        n.get("role"),
    )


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


print("=== TCP ===")
for h, ports in [
    ("31.77.116.51", [443, 2053]),
    ("144.31.169.6", [443, 2053]),
    ("79.124.7.111", [22, 443]),
    ("195.133.45.167", [443, 2443]),
    ("152.228.112.142", [443, 2443]),
]:
    for p in ports:
        print(h, p, tcp(h, p))

print("=== events 2h ===")
for r in db.execute(
    """
    SELECT event, COUNT(*) FROM client_events
    WHERE created_at>? GROUP BY 1 ORDER BY 2 DESC
    """,
    (now - 7200,),
):
    print(r[0], r[1])

print("=== connect_ok 2h ===")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), brand, app_version,
           country_id, host, port
    FROM client_events WHERE event='connect_ok' AND created_at>?
    ORDER BY created_at DESC LIMIT 15
    """,
    (now - 7200,),
):
    print(r)

print("=== probe_fail 2h sample ===")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), brand, app_version,
           country_id, host, port, substr(error,1,80)
    FROM client_events WHERE event='probe_fail' AND created_at>?
    ORDER BY created_at DESC LIMIT 12
    """,
    (now - 7200,),
):
    print(r)


def ssh(host, remote, timeout=25):
    cmd = [
        "ssh",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        "ConnectTimeout=8",
        "-o",
        f"UserKnownHostsFile={kh}",
        f"root@{host}",
        remote,
    ]
    try:
        return subprocess.check_output(
            cmd, stderr=subprocess.STDOUT, timeout=timeout, text=True
        )
    except Exception as e:
        return f"ERR {e}"


print("=== DE/FI sing-box ===")
for host, name in (("31.77.116.51", "de"), ("144.31.169.6", "fi")):
    print(
        name,
        ssh(
            host,
            "systemctl is-active sing-box; "
            "ss -lnt | awk '/:(443|2053|8443) /{print}' | head -5",
        ),
    )

print("=== front→EU still? ===")
print(
    ssh(
        "195.133.45.167",
        "python3 - <<'PY'\n"
        "import socket\n"
        "for h in ['31.77.116.51','144.31.169.6','1.1.1.1']:\n"
        " s=socket.socket();s.settimeout(3)\n"
        " try:\n"
        "  s.connect((h,443));print(h,'open')\n"
        " except Exception as e: print(h,type(e).__name__)\n"
        " finally: s.close()\n"
        "PY",
    )
)
