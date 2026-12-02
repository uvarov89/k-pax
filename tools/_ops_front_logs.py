#!/usr/bin/env python3
import json
import subprocess
from pathlib import Path

cfg = json.loads(Path("/etc/k-pax/config.json").read_text(encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def ssh(host: str, remote: str) -> str:
    return subprocess.check_output(
        [
            "ssh",
            "-i",
            key,
            "-o",
            f"UserKnownHostsFile={kh}",
            "-o",
            "BatchMode=yes",
            "-o",
            "ConnectTimeout=12",
            f"root@{host}",
            remote,
        ],
        text=True,
        stderr=subprocess.STDOUT,
        timeout=40,
    )


for nid in ("ru", "ru2"):
    n = next(x for x in cfg["nodes"] if x["id"] == nid)
    host = n["host"]
    print("====", nid, host, "====")
    try:
        print(
            ssh(
                host,
                "journalctl -u sing-box --since '15 min ago' --no-pager | tail -50",
            )
        )
    except subprocess.CalledProcessError as e:
        print(e.output)
