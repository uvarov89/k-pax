#!/usr/bin/env python3
"""From panel: SSH to ru2 and TCP-probe BG/DE/FI from there."""
import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
known = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
remote = r"""
python3 - <<'PY'
import socket
targets = [
    ("79.124.7.111", [22, 443, 2053, 8443]),
    ("144.31.169.6", [443, 2053]),
    ("31.77.116.51", [443]),
]
for host, ports in targets:
    for p in ports:
        s = socket.socket()
        s.settimeout(4)
        try:
            s.connect((host, p))
            print(host, p, "open")
        except Exception as e:
            print(host, p, "FAIL", type(e).__name__)
        finally:
            s.close()
PY
"""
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
    "root@152.228.112.142",
    remote,
]
print(subprocess.check_output(cmd, stderr=subprocess.STDOUT, text=True, timeout=60))
