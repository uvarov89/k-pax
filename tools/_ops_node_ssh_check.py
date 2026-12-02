#!/usr/bin/env python3
"""SSH to configured nodes and report sing-box / listen ports."""
import json
import subprocess
import sys

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
# Prefer panel SSH aliases if present in config; else host IP via ssh root@ip
aliases = {
    "de": "de",
    "fi": "fi",
    "bg": "bg",
    "ru": "ru",
    "ru2": "ru2",
}


def run(host_alias: str, cmd: str, timeout: int = 20) -> str:
    try:
        out = subprocess.check_output(
            [
                "ssh",
                "-o",
                "BatchMode=yes",
                "-o",
                "ConnectTimeout=8",
                host_alias,
                cmd,
            ],
            stderr=subprocess.STDOUT,
            timeout=timeout,
            text=True,
        )
        return out.strip()
    except subprocess.CalledProcessError as e:
        return f"ERR exit={e.returncode}\n{(e.output or '')[:800]}"
    except Exception as e:
        return f"ERR {type(e).__name__}: {e}"


for node in cfg.get("nodes") or []:
    nid = str(node.get("id") or "")
    host = str(node.get("host") or "")
    role = node.get("role") or "exit"
    alias = aliases.get(nid, host)
    print("=" * 60)
    print(nid, host, role, "via", alias)
    print(
        run(
            alias,
            "hostname; "
            "systemctl is-active sing-box 2>/dev/null || systemctl is-active xray 2>/dev/null; "
            "ss -lnt | awk 'NR==1 || /:(443|2053|8443|2443|2444|2445) /' | head -20; "
            "uptime",
        )
    )
