#!/usr/bin/env python3
"""Verify front inbound Reality params vs panel config + route front-fi→to-fi.
Also simulate phone→front Reality SoftProbe from panel using front pbk/sid.
"""
from __future__ import annotations

import json
import sqlite3
import subprocess
import tempfile
import time
from pathlib import Path

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
ru = next(n for n in cfg["nodes"] if n.get("id") == "ru")
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
user = db.execute(
    "SELECT uuid, token FROM users WHERE active=1 ORDER BY id DESC LIMIT 1"
).fetchone()
uuid = user[0]
print("test uuid", uuid)
print(
    "panel ru",
    "host",
    ru.get("host"),
    "domain",
    ru.get("self_domain"),
    "pbk",
    ru.get("pbk"),
    "sid",
    ru.get("sid"),
    "sni",
    ru.get("reality_sni") or ru.get("sni") or ru.get("self_domain"),
)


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
        timeout=60,
    )


print("==== RU front route + inbound detail ====")
print(
    ssh(
        "195.133.45.167",
        "python3 - <<'PY'\n"
        "import json\n"
        "c=json.load(open('/etc/sing-box/config.json'))\n"
        "for i in c['inbounds']:\n"
        " if i.get('tag')=='front-fi':\n"
        "  print(json.dumps({k:i.get(k) for k in ('tag','type','listen','listen_port','users','tls')}, ensure_ascii=False)[:2500])\n"
        "  u=i.get('users') or []\n"
        "  print('nusers',len(u))\n"
        "print('route final', (c.get('route') or {}).get('final'))\n"
        "for r in (c.get('route') or {}).get('rules') or []:\n"
        " print('rule', r)\n"
        "PY",
    )
)

# Client-like SoftProbe: Reality to media:2444 with FRONT params from panel config
domain = str(ru.get("self_domain") or "media.nastolkashop.store")
pbk = ru["pbk"]
sid = ru["sid"]
sni = ru.get("reality_sni") or ru.get("self_domain") or domain
probe = {
    "log": {"level": "warn"},
    "inbounds": [{"type": "mixed", "listen": "127.0.0.1", "listen_port": 18181}],
    "outbounds": [
        {
            "type": "vless",
            "tag": "front-fi",
            "server": domain,
            "server_port": 2444,
            "uuid": uuid,
            "flow": "xtls-rprx-vision",
            "tls": {
                "enabled": True,
                "server_name": sni,
                "utls": {"enabled": True, "fingerprint": "firefox"},
                "reality": {"enabled": True, "public_key": pbk, "short_id": sid},
            },
        }
    ],
}
path = Path(tempfile.mkdtemp()) / "client-front.json"
path.write_text(json.dumps(probe), encoding="utf-8")
print("==== client→front SoftProbe from panel ====")
print("target", domain, 2444, "sni", sni, "sid", sid, "pbk", pbk[:16])
cmd = f"""
sing-box run -c {path} > /tmp/client-front.log 2>&1 &
pid=$!
sleep 1.2
code=$(curl -s -o /dev/null -w '%{{http_code}}' -x http://127.0.0.1:18181 --connect-timeout 10 --max-time 15 https://www.gstatic.com/generate_204 || true)
echo http=$code
kill $pid 2>/dev/null || true
wait $pid 2>/dev/null || true
tail -50 /tmp/client-front.log
"""
print(subprocess.getoutput(cmd))
