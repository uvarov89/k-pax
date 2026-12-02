#!/usr/bin/env python3
import json
import sqlite3
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
uid = "50fda49c-a16a-4055-b2f8-18ab33d11ed6"


def ssh(host: str, remote: str) -> str:
    return subprocess.check_output(
        [
            "ssh",
            "-i",
            key,
            "-o",
            "BatchMode=yes",
            "-o",
            "ConnectTimeout=12",
            "-o",
            f"UserKnownHostsFile={kh}",
            f"root@{host}",
            remote,
        ],
        text=True,
        stderr=subprocess.STDOUT,
        timeout=40,
    )


db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
print("panel users with front uuid", db.execute(
    "SELECT public_id, uuid FROM users WHERE uuid=?", (uid,)
).fetchall())
print(
    "uuid mentions",
    db.execute(
        "SELECT COUNT(*) FROM users WHERE uuid LIKE '50fda49c%'"
    ).fetchone(),
)

print(
    "==== FI ====",
    ssh(
        "144.31.169.6",
        "python3 -c \"import socket,json,subprocess;\n"
        "uid='50fda49c-a16a-4055-b2f8-18ab33d11ed6';\n"
        "print('grep', subprocess.getoutput('grep -R '+uid+' /etc/sing-box 2>/dev/null | head -3'));\n"
        "c=json.load(open('/etc/sing-box/config.json'));\n"
        "for i in c.get('inbounds',[]):\n"
        " u=i.get('users') or [];\n"
        " print(i.get('tag'), 'nusers', len(u) if isinstance(u,list) else u);\n"
        " print(' has_front_uuid', any(str(x.get('uuid'))==uid for x in u if isinstance(x,dict)));\n"
        "for p in (8446,443,2053):\n"
        " s=socket.socket(); s.settimeout(2);\n"
        "\n"
        " try:\n"
        "  s.connect(('127.0.0.1',p)); print(p,'open');\n"
        " except Exception as e:\n"
        "  print(p,type(e).__name__);\n"
        " finally:\n"
        "  s.close()\n"
        "\"",
    ),
)
