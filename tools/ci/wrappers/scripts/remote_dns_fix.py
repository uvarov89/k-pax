#!/usr/bin/env python3
"""Panel-only: jump root@exit with panel SSH key and set sing-box dns-local → 1.1.1.1.

Usage: kpax-ci remote-dns-fix <node_id>
Allowlisted exits only. Never prints secrets. Restarts sing-box after check.
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

ALLOW = {"de", "fi", "pl", "bg"}
DNS_OK = re.compile(
    r"^(udp://)?(1\.1\.1\.1|1\.0\.0\.1|8\.8\.8\.8|8\.8\.4\.4|9\.9\.9\.9|"
    r"149\.112\.112\.112|208\.67\.222\.222|208\.67\.220\.220|"
    r"127\.0\.0\.1|127\.0\.0\.53|127\.0\.0\.54)(:\d+)?$"
)
TARGET_ADDR = "1.1.1.1"
CFG_PATH = "/etc/sing-box/config.json"


def main() -> int:
    if len(sys.argv) != 2:
        print("STATUS=FAIL usage: remote-dns-fix <de|fi|pl|bg>")
        return 2
    nid = sys.argv[1].strip().lower()
    if nid not in ALLOW:
        print("STATUS=FAIL node not allowlisted", nid)
        return 2
    if not Path("/etc/k-pax/config.json").is_file():
        print("STATUS=FAIL not panel host")
        return 1

    cfg = json.loads(Path("/etc/k-pax/config.json").read_text(encoding="utf-8"))
    node = next((n for n in (cfg.get("nodes") or []) if n.get("id") == nid), None)
    if not node:
        print("STATUS=FAIL unknown node", nid)
        return 1
    host = str(node.get("host") or "")
    if not host:
        print("STATUS=FAIL missing host")
        return 1
    key = cfg["ssh_key"]
    kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"

    remote = r"""
import json, subprocess, sys
from pathlib import Path
path = Path("/etc/sing-box/config.json")
cfg = json.loads(path.read_text())
dns = cfg.setdefault("dns", {})
servers = dns.setdefault("servers", [])
tag = "dns-local"
addr = "1.1.1.1"
found = False
for s in servers:
    if isinstance(s, dict) and (s.get("tag") or "") == tag:
        old = s.get("address") or s.get("server")
        s["address"] = addr
        if "server" in s:
            s["server"] = addr
        print("patched tag=%s old=%s new=%s" % (tag, old, addr))
        found = True
        break
if not found:
    servers.append({"tag": tag, "address": addr})
    print("added tag=%s address=%s" % (tag, addr))
path.write_text(json.dumps(cfg, indent=2) + "\n")
subprocess.check_call(["sing-box", "check", "-c", str(path)])
subprocess.check_call(["systemctl", "restart", "sing-box"])
subprocess.check_call(["systemctl", "is-active", "sing-box"])
# egress smoke (best-effort)
import socket
try:
    socket.create_connection(("1.1.1.1", 53), timeout=3).close()
    print("tcp_1.1.1.1_53=OK")
except OSError as e:
    print("tcp_1.1.1.1_53=FAIL", type(e).__name__)
print("STATUS=OK")
"""
    if not DNS_OK.match(TARGET_ADDR):
        print("STATUS=FAIL bad target addr")
        return 2

    print("remote-dns-fix node=%s host=%s via panel→root" % (nid, host))
    try:
        out = subprocess.check_output(
            [
                "ssh",
                "-i",
                key,
                "-o",
                "BatchMode=yes",
                "-o",
                "UserKnownHostsFile=%s" % kh,
                "-o",
                "ConnectTimeout=15",
                "root@%s" % host,
                "python3",
                "-",
            ],
            input=remote,
            text=True,
            stderr=subprocess.STDOUT,
            timeout=120,
        )
    except subprocess.CalledProcessError as e:
        print((e.output or "")[-4000:])
        print("STATUS=FAIL ssh_or_remote")
        return 1
    except Exception as e:
        print("STATUS=FAIL", type(e).__name__)
        return 1
    print(out.strip()[-4000:])
    if "STATUS=OK" not in out:
        print("STATUS=FAIL remote missing OK")
        return 1
    print("STATUS=OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
