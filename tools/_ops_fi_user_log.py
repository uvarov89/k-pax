#!/usr/bin/env python3
import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
known = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
remote = (
    "journalctl -u sing-box --since '2026-11-26 09:07:00' "
    "--until '2026-11-26 09:16:00' --no-pager | "
    "grep -E '5\\.190\\.36\\.115|53dbf3b0|ERROR|accepted|outbound' | tail -100"
)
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
    "root@144.31.169.6",
    remote,
]
print(subprocess.check_output(cmd, stderr=subprocess.STDOUT, text=True, timeout=40)[:6000])
