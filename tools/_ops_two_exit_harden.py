#!/usr/bin/env python3
"""End-to-end health for the only two exits (DE/FI) + RU fronts + panel relay."""
from __future__ import annotations

import json
import socket
import sqlite3
import subprocess
import tempfile
import time
import urllib.request
from pathlib import Path

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())


def tcp(h: str, p: int, t: float = 4.0) -> str:
    s = socket.socket()
    s.settimeout(t)
    try:
        s.connect((h, p))
        return "open"
    except Exception as e:
        return type(e).__name__
    finally:
        s.close()


def ssh(host: str, remote: str, timeout: int = 50) -> str:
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
        timeout=timeout,
    )


def reality_probe(label: str, server: str, port: int, uuid: str, sni: str, pbk: str, sid: str) -> str:
    probe = {
        "log": {"level": "warn"},
        "inbounds": [{"type": "mixed", "listen": "127.0.0.1", "listen_port": 0}],
        "outbounds": [
            {
                "type": "vless",
                "tag": "x",
                "server": server,
                "server_port": port,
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
    # assign free port
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    listen = s.getsockname()[1]
    s.close()
    probe["inbounds"][0]["listen_port"] = listen
    path = Path(tempfile.mkdtemp()) / "p.json"
    path.write_text(json.dumps(probe), encoding="utf-8")
    log = Path("/tmp") / f"reality-{label}.log"
    p = subprocess.Popen(
        ["sing-box", "run", "-c", str(path)],
        stdout=open(log, "w"),
        stderr=subprocess.STDOUT,
    )
    time.sleep(1.0)
    try:
        code = subprocess.check_output(
            f"curl -s -o /dev/null -w '%{{http_code}}' -x http://127.0.0.1:{listen} "
            f"--connect-timeout 8 --max-time 12 https://www.gstatic.com/generate_204 || true",
            shell=True,
            text=True,
        ).strip()
        return f"{label} http={code}"
    finally:
        p.terminate()
        try:
            p.wait(timeout=4)
        except Exception:
            p.kill()


print("==== SERVICES ====")
print(
    subprocess.check_output(
        "systemctl is-active k-pax kpax-front-relay; curl -fsS http://127.0.0.1:8787/healthz; "
        "ss -lnt | grep -E '28443|28444' || true",
        shell=True,
        text=True,
    )
)

print("==== NODES ====")
for n in cfg["nodes"]:
    print(
        n.get("id"),
        "en=",
        n.get("enabled", True),
        "role=",
        n.get("role"),
        n.get("host"),
        "front_ports=",
        n.get("front_ports"),
    )

de = next(n for n in cfg["nodes"] if n["id"] == "de")
fi = next(n for n in cfg["nodes"] if n["id"] == "fi")
ru = next(n for n in cfg["nodes"] if n["id"] == "ru")
# shared front uuid used by relay hop
front_uuid = "50fda49c-a16a-4055-b2f8-18ab33d11ed6"
user_uuid = db.execute(
    "SELECT uuid FROM users WHERE active=1 AND expires_at>? ORDER BY id DESC LIMIT 1",
    (now,),
).fetchone()[0]

print("==== TCP panel→exits/fronts ====")
for h, p, name in [
    (de["host"], 443, "de443"),
    (de["host"], 2053, "de2053"),
    (fi["host"], 443, "fi443"),
    (fi["host"], 2053, "fi2053"),
    (ru["host"], 2443, "ru2443"),
    (ru["host"], 2444, "ru2444"),
    ("127.0.0.1", 28443, "relay-de"),
    ("127.0.0.1", 28444, "relay-fi"),
]:
    print(name, h, p, tcp(h, p))

print("==== REALITY from panel ====")
print(
    reality_probe(
        "de-direct",
        de["host"],
        443,
        front_uuid,
        de.get("reality_sni") or de.get("self_domain"),
        de["pbk"],
        de["sid"],
    )
)
print(
    reality_probe(
        "de-relay",
        "127.0.0.1",
        28443,
        front_uuid,
        de.get("reality_sni") or de.get("self_domain"),
        de["pbk"],
        de["sid"],
    )
)
print(
    reality_probe(
        "fi-direct",
        fi["host"],
        443,
        front_uuid,
        fi.get("reality_sni") or fi.get("self_domain"),
        fi["pbk"],
        fi["sid"],
    )
)
print(
    reality_probe(
        "fi-relay",
        "127.0.0.1",
        28444,
        front_uuid,
        fi.get("reality_sni") or fi.get("self_domain"),
        fi["pbk"],
        fi["sid"],
    )
)
print(
    reality_probe(
        "fi-2053",
        fi["host"],
        2053,
        front_uuid,
        fi.get("self_domain") or fi.get("reality_sni"),
        fi["pbk"],
        fi["sid"],
    )
)
# client→front with user uuid
print(
    reality_probe(
        "front-de",
        str(ru.get("self_domain") or ru["host"]),
        2443,
        user_uuid,
        ru.get("reality_sni") or ru.get("self_domain"),
        ru["pbk"],
        ru["sid"],
    )
)
print(
    reality_probe(
        "front-fi",
        str(ru.get("self_domain") or ru["host"]),
        2444,
        user_uuid,
        ru.get("reality_sni") or ru.get("self_domain"),
        ru["pbk"],
        ru["sid"],
    )
)

print("==== FROM RU front TCP ====")
print(
    ssh(
        ru["host"],
        "python3 -c \"import socket\\n"
        "for h,p,n in [("
        "('77.221.154.107',28443,'relay-de'),"
        "('77.221.154.107',28444,'relay-fi'),"
        "('31.77.116.51',443,'de'),"
        "('144.31.169.6',443,'fi'),"
        "('144.31.169.6',2053,'fi2053')"
        ")]:\\n"
        " s=socket.socket(); s.settimeout(4)\\n"
        " try:\\n  s.connect((h,p)); print(n,'open')\\n"
        " except Exception as e: print(n,type(e).__name__)\\n"
        " finally: s.close()\"",
    )
)

print("==== SUB sample order ====")
token = db.execute(
    "SELECT token FROM users WHERE public_id='KP-10020' OR active=1 "
    "ORDER BY CASE WHEN public_id='KP-10020' THEN 0 ELSE 1 END LIMIT 1"
).fetchone()[0]
req = urllib.request.Request(
    f"http://127.0.0.1:8787/s/{token}",
    headers={"Host": "k-pax.space", "User-Agent": "K-Pax/1.0.82"},
)
body = urllib.request.urlopen(req, timeout=15).read().decode()
import base64

text = base64.b64decode(body.strip()).decode()
links = [ln for ln in text.splitlines() if ln.startswith("vless://")]
print("vless", len(links))
for ln in links[:10]:
    ep = ln.split("@")[1].split("?")[0]
    print(" ", ep)

print("==== events 2h ====")
for r in db.execute(
    "SELECT event, COUNT(*) FROM client_events WHERE created_at>? GROUP BY 1 ORDER BY 2 DESC",
    (now - 7200,),
):
    print(r[0], r[1])
print("ok by country")
for r in db.execute(
    """
    SELECT country_id, host, port, COUNT(*) FROM client_events
    WHERE event='connect_ok' AND created_at>? GROUP BY 1,2,3 ORDER BY 4 DESC LIMIT 12
    """,
    (now - 7200,),
):
    print(r)
print("DONE")
