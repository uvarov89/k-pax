#!/usr/bin/env python3
"""Why FI SoftProbe fails: front→relay→FI vs direct."""
from __future__ import annotations

import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def ssh(host: str, remote: str, timeout: int = 45) -> str:
    return subprocess.check_output(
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
            f"root@{host}",
            remote,
        ],
        text=True,
        stderr=subprocess.STDOUT,
        timeout=timeout,
    )


print("==== RU front FI outbound in sing-box ====")
print(
    ssh(
        "195.133.45.167",
        "python3 - <<'PY'\n"
        "import json\n"
        "c=json.load(open('/etc/sing-box/config.json'))\n"
        "for o in c.get('outbounds',[]):\n"
        " t=o.get('tag') or ''\n"
        " if 'fi' in t.lower() or '2444' in str(o) or str(o.get('server_port')) in ('2444','28444','443'):\n"
        "  print(t, o.get('type'), o.get('server'), o.get('server_port'), o.get('tls',{}).get('server_name') if isinstance(o.get('tls'),dict) else None)\n"
        "PY",
    )
)

print("==== From RU: TCP + short TLS to relay-fi / direct-fi / panel ====")
print(
    ssh(
        "195.133.45.167",
        "python3 - <<'PY'\n"
        "import socket,ssl,time\n"
        "def try_tcp(h,p):\n"
        " s=socket.socket(); s.settimeout(4)\n"
        " try:\n"
        "  t=time.time(); s.connect((h,p)); return 'open',int((time.time()-t)*1000)\n"
        " except Exception as e:\n"
        "  return type(e).__name__, None\n"
        " finally:\n"
        "  s.close()\n"
        "for h,p,n in [('77.221.154.107',28444,'relay-fi'),('144.31.169.6',443,'direct-fi'),('77.221.154.107',443,'panel443')]:\n"
        " print(n, try_tcp(h,p))\n"
        "PY",
    )
)

print("==== FI sing-box + recent errors ====")
print(
    ssh(
        "144.31.169.6",
        "systemctl is-active sing-box; journalctl -u sing-box --since '20 min ago' --no-pager 2>&1 | "
        "grep -Ei 'error|reject|fail|reality|inbound' | tail -25 || true",
    )
)

print("==== panel relay journal ====")
print(
    subprocess.check_output(
        "journalctl -u kpax-front-relay --since '30 min ago' --no-pager 2>&1 | tail -20",
        shell=True,
        text=True,
    )
)
