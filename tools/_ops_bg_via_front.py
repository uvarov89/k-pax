#!/usr/bin/env python3
"""Probe BG reachability: direct + via RU fronts :2445; DE/FI via fronts; push KP-10020."""
import json
import socket
import subprocess
import sqlite3
import time

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
known = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
uuid = "53dbf3b0-23aa-44c6-abde-399cca5641b9"


def tcp(host, port, timeout=4):
    t0 = time.time()
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return f"open {int((time.time() - t0) * 1000)}ms"
    except OSError as e:
        return f"FAIL {type(e).__name__}"


print("=== direct TCP ===")
for host, ports in [
    ("79.124.7.111", [22, 443, 2053, 8443]),
    ("144.31.169.6", [443, 2053]),
    ("31.77.116.51", [443, 2053]),
    ("195.133.45.167", [2443, 2444, 2445]),
    ("152.228.112.142", [2443, 2444, 2445]),
]:
    for p in ports:
        print(host, p, tcp(host, p))

print("=== NODE_HEALTH via sqlite? skip; check limit reports ===")
# Recent host reports in DB?
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
for t in ("node_reports", "host_stats"):
    try:
        print(t, db.execute(f"select count(*) from {t}").fetchone())
    except Exception:
        pass

# Re-add user on DE/FI (BG unreachable)
hy = db.execute(
    "SELECT hy2_password FROM users WHERE uuid=?", (uuid,)
).fetchone()[0]
print("hy2_pw_len", len(hy or ""))


def ssh(host, remote, timeout=30):
    cmd = [
        "ssh",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        "ConnectTimeout=10",
        "-o",
        f"UserKnownHostsFile={known}",
        f"root@{host}",
        remote,
    ]
    try:
        return subprocess.check_output(
            cmd, stderr=subprocess.STDOUT, timeout=timeout, text=True
        )
    except subprocess.CalledProcessError as e:
        return f"ERR {(e.output or '')[:500]}"
    except Exception as e:
        return f"ERR {e}"


print("=== re-add user on DE/FI ===")
for host in ("31.77.116.51", "144.31.169.6"):
    print(
        host,
        ssh(
            host,
            f"python3 /usr/local/sbin/k-pax-user.py add {uuid} {hy}",
        )[:300],
    )

print("=== FI Reality inbound sniff (last 30 log lines with uuid) ===")
print(
    ssh(
        "144.31.169.6",
        f"journalctl -u sing-box --since '2 hours ago' --no-pager 2>/dev/null | "
        f"grep -i '{uuid[:8]}\\|inbound\\|error\\|reject' | tail -40",
    )[:2000]
)

print("=== DE same ===")
print(
    ssh(
        "31.77.116.51",
        f"journalctl -u sing-box --since '2 hours ago' --no-pager 2>/dev/null | "
        f"grep -i '{uuid[:8]}\\|error\\|reject' | tail -20",
    )[:1500]
)
