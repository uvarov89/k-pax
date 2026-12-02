#!/usr/bin/env python3
"""Check DE/FI/BG via panel SSH key; verify KP-10020 UUID on nodes; BG listen ports."""
import json
import subprocess
import sqlite3

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
known = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
uuid = "53dbf3b0-23aa-44c6-abde-399cca5641b9"


def ssh(host: str, remote: str, timeout: int = 25) -> str:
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
        "-o",
        "StrictHostKeyChecking=yes",
        f"root@{host}",
        remote,
    ]
    try:
        return subprocess.check_output(
            cmd, stderr=subprocess.STDOUT, timeout=timeout, text=True
        )
    except subprocess.CalledProcessError as e:
        return f"ERR exit={e.returncode}\n{(e.output or '')[:1200]}"
    except Exception as e:
        return f"ERR {type(e).__name__}: {e}"


for node in cfg["nodes"]:
    if node.get("role") == "front":
        continue
    host = node["host"]
    nid = node["id"]
    print("=" * 60)
    print(nid, host)
    print(
        ssh(
            host,
            "hostname; systemctl is-active sing-box; "
            "ss -lnt | awk 'NR==1 || /:(443|2053|8443) /' | head -15; "
            f"grep -c {uuid} /etc/sing-box/config.json /usr/local/etc/sing-box/config.json 2>/dev/null; "
            f"python3 /usr/local/sbin/k-pax-user.py list 2>/dev/null | grep -c {uuid} || true; "
            "uptime; free -m | head -2",
        )
    )

print("=" * 60)
print("BG deep")
print(
    ssh(
        "79.124.7.111",
        "systemctl status sing-box --no-pager -l | head -40; "
        "journalctl -u sing-box -n 40 --no-pager; "
        "iptables -L INPUT -n | head -20; "
        "nft list ruleset 2>/dev/null | head -5 || true",
        timeout=40,
    )
)
