#!/usr/bin/env python3
"""Compare FI Reality params: panel config vs FI sing-box vs RU front outbound."""
from __future__ import annotations

import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
fi = next(n for n in cfg["nodes"] if n.get("id") == "fi")


def ssh(host: str, remote: str, timeout: int = 40) -> str:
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


print("==== PANEL config fi ====")
for k in (
    "host",
    "pbk",
    "sid",
    "sni",
    "reality_sni",
    "self_domain",
    "self_sni",
    "public_key",
    "short_id",
):
    if k in fi:
        print(k, fi.get(k))
print("keys", sorted(fi.keys()))

print("==== FI inbound Reality ====")
print(
    ssh(
        "144.31.169.6",
        "python3 - <<'PY'\n"
        "import json\n"
        "c=json.load(open('/etc/sing-box/config.json'))\n"
        "for i in c.get('inbounds',[]):\n"
        " if i.get('type')=='vless' or 'reality' in str(i).lower():\n"
        "  t=i.get('tls') or {}\n"
        "  r=(t.get('reality') or {}) if isinstance(t,dict) else {}\n"
        "  print('tag',i.get('tag'),'listen',i.get('listen_port') or i.get('port'))\n"
        "  print(' server_names', (t.get('server_name'), r.get('handshake',{}).get('server') if isinstance(r.get('handshake'),dict) else None))\n"
        "  print(' short_id', r.get('short_id'))\n"
        "  print(' private_key_set', bool(r.get('private_key')))\n"
        "  # public key derived not stored; print sid/sni only\n"
        "  hs=r.get('handshake') if isinstance(r,dict) else None\n"
        "  print(' handshake', hs)\n"
        "  print(' ---')\n"
        "PY",
    )
)

print("==== RU front to-fi outbound ====")
print(
    ssh(
        "195.133.45.167",
        "python3 - <<'PY'\n"
        "import json\n"
        "c=json.load(open('/etc/sing-box/config.json'))\n"
        "for o in c.get('outbounds',[]):\n"
        " if o.get('tag')=='to-fi' or (o.get('server_port') in (28444,2444) and 'fi' in str(o.get('tag','')).lower()):\n"
        "  print(json.dumps({k:o.get(k) for k in ('tag','type','server','server_port','uuid','flow','tls','transport')}, ensure_ascii=False, indent=2)[:2000])\n"
        "PY",
    )
)

print("==== RU2 to-fi ====")
print(
    ssh(
        "152.228.112.142",
        "python3 - <<'PY'\n"
        "import json\n"
        "c=json.load(open('/etc/sing-box/config.json'))\n"
        "for o in c.get('outbounds',[]):\n"
        " if o.get('tag')=='to-fi':\n"
        "  t=o.get('tls') or {}\n"
        "  print('server',o.get('server'),o.get('server_port'))\n"
        "  print('sni',t.get('server_name'))\n"
        "  print('reality',t.get('reality'))\n"
        "  print('uuid',o.get('uuid'))\n"
        "PY",
    )
)
