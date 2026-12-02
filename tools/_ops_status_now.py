#!/usr/bin/env python3
import base64
import json
import socket
import sqlite3
import subprocess
import time
import urllib.request

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())


def tcp(h, p, t=3):
    s = socket.socket()
    s.settimeout(t)
    try:
        s.connect((h, p))
        return "open"
    except Exception as e:
        return type(e).__name__
    finally:
        s.close()


def ssh(host, remote, timeout=40):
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


def reality(label, server, port, uuid, sni, pbk, sid):
    import tempfile
    from pathlib import Path

    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    listen = s.getsockname()[1]
    s.close()
    probe = {
        "log": {"level": "warn"},
        "inbounds": [{"type": "mixed", "listen": "127.0.0.1", "listen_port": listen}],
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
    path = Path(tempfile.mkdtemp()) / "p.json"
    path.write_text(json.dumps(probe), encoding="utf-8")
    log = f"/tmp/st-{label}.log"
    p = subprocess.Popen(
        ["sing-box", "run", "-c", str(path)],
        stdout=open(log, "w"),
        stderr=subprocess.STDOUT,
    )
    time.sleep(0.9)
    try:
        code = subprocess.check_output(
            f"curl -s -o /dev/null -w '%{{http_code}}' -x http://127.0.0.1:{listen} "
            f"--connect-timeout 7 --max-time 10 https://www.gstatic.com/generate_204 || true",
            shell=True,
            text=True,
        ).strip()
        return f"{label}={code}"
    finally:
        p.terminate()
        try:
            p.wait(timeout=3)
        except Exception:
            p.kill()


print(
    "svc",
    subprocess.check_output(
        "systemctl is-active k-pax kpax-front-relay; curl -fsS http://127.0.0.1:8787/healthz",
        shell=True,
        text=True,
    ).replace("\n", " "),
)
print("front_links", cfg.get("front_links_in_sub"))
for n in cfg["nodes"]:
    print(
        "node",
        n.get("id"),
        "en=",
        n.get("enabled", True),
        "role=",
        n.get("role"),
        "ports=",
        n.get("front_ports"),
    )

de = next(n for n in cfg["nodes"] if n["id"] == "de")
fi = next(n for n in cfg["nodes"] if n["id"] == "fi")
ru = next(n for n in cfg["nodes"] if n["id"] == "ru")
uid = "50fda49c-a16a-4055-b2f8-18ab33d11ed6"
user = db.execute(
    "SELECT uuid FROM users WHERE active=1 AND expires_at>? ORDER BY id DESC LIMIT 1",
    (now,),
).fetchone()[0]

print(
    "tcp",
    "de443",
    tcp(de["host"], 443),
    "fi443",
    tcp(fi["host"], 443),
    "ru2443",
    tcp(ru["host"], 2443),
    "ru2444",
    tcp(ru["host"], 2444),
    "r28443",
    tcp("127.0.0.1", 28443),
    "r28444",
    tcp("127.0.0.1", 28444),
)

print(
    "softprobe",
    reality(
        "de",
        de["host"],
        443,
        uid,
        de.get("reality_sni") or de.get("self_domain"),
        de["pbk"],
        de["sid"],
    ),
    reality(
        "fi",
        fi["host"],
        443,
        uid,
        fi.get("reality_sni") or fi.get("self_domain"),
        fi["pbk"],
        fi["sid"],
    ),
    reality(
        "relay-de",
        "127.0.0.1",
        28443,
        uid,
        de.get("reality_sni") or de.get("self_domain"),
        de["pbk"],
        de["sid"],
    ),
    reality(
        "relay-fi",
        "127.0.0.1",
        28444,
        uid,
        fi.get("reality_sni") or fi.get("self_domain"),
        fi["pbk"],
        fi["sid"],
    ),
    reality(
        "front-de",
        str(ru.get("self_domain") or ru["host"]),
        2443,
        user,
        ru.get("reality_sni") or ru.get("self_domain"),
        ru["pbk"],
        ru["sid"],
    ),
    reality(
        "front-fi",
        str(ru.get("self_domain") or ru["host"]),
        2444,
        user,
        ru.get("reality_sni") or ru.get("self_domain"),
        ru["pbk"],
        ru["sid"],
    ),
)

# from RU: only relay must work
print(
    "from-ru",
    ssh(
        ru["host"],
        "python3 -c \"import socket\\n"
        "for h,p,n in [('77.221.154.107',28443,'r-de'),('77.221.154.107',28444,'r-fi'),"
        "('31.77.116.51',443,'de'),('144.31.169.6',443,'fi')]:\\n"
        " s=socket.socket();s.settimeout(3)\\n"
        "\\n"
        " try:\\n  s.connect((h,p));print(n,'open')\\n"
        " except Exception as e: print(n,type(e).__name__)\\n"
        " finally: s.close()\"",
    ).replace("\n", " | "),
)

token = db.execute(
    "SELECT token FROM users WHERE public_id='KP-10020' OR active=1 "
    "ORDER BY CASE WHEN public_id='KP-10020' THEN 0 ELSE 1 END LIMIT 1"
).fetchone()[0]
req = urllib.request.Request(
    f"http://127.0.0.1:8787/s/{token}",
    headers={"Host": "k-pax.space", "User-Agent": "v2rayNG"},
)
with urllib.request.urlopen(req, timeout=12) as resp:
    hdr = {k.lower(): v for k, v in resp.headers.items()}
    body = resp.read()
text = base64.b64decode(body.strip()).decode()
links = [ln for ln in text.splitlines() if ln.startswith("vless://")]
print(
    "sub",
    "links",
    len(links),
    "autoconnect",
    hdr.get("subscription-autoconnect"),
    hdr.get("subscription-autoconnect-type"),
)
for ln in links[:6]:
    print(" ", ln.split("@")[1].split("?")[0])

print("ok2h")
for r in db.execute(
    """
    SELECT country_id, host, port, COUNT(*) FROM client_events
    WHERE event='connect_ok' AND created_at>? GROUP BY 1,2,3 ORDER BY 4 DESC LIMIT 8
    """,
    (now - 7200,),
):
    print(r)
print(
    "fail2h",
    db.execute(
        "SELECT COUNT(*) FROM client_events WHERE event='probe_fail' AND created_at>?",
        (now - 7200,),
    ).fetchone()[0],
    "ok",
    db.execute(
        "SELECT COUNT(*) FROM client_events WHERE event='connect_ok' AND created_at>?",
        (now - 7200,),
    ).fetchone()[0],
)
