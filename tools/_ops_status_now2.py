#!/usr/bin/env python3
import base64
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
ru = next(n for n in cfg["nodes"] if n["id"] == "ru")
fi = next(n for n in cfg["nodes"] if n["id"] == "fi")
de = next(n for n in cfg["nodes"] if n["id"] == "de")
user = db.execute(
    "SELECT uuid FROM users WHERE active=1 AND expires_at>? ORDER BY id DESC LIMIT 1",
    (now,),
).fetchone()[0]


def reality(label, server, port, uuid, sni, pbk, sid):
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
    p = subprocess.Popen(
        ["sing-box", "run", "-c", str(path)],
        stdout=open(f"/tmp/st2-{label}.log", "w"),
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
        return code
    finally:
        p.terminate()
        try:
            p.wait(timeout=3)
        except Exception:
            p.kill()


domain = str(ru.get("self_domain") or ru["host"])
print(
    "retry front-fi",
    reality(
        "front-fi",
        domain,
        2444,
        user,
        ru.get("reality_sni") or ru.get("self_domain"),
        ru["pbk"],
        ru["sid"],
    ),
)
print(
    "retry front-de",
    reality(
        "front-de",
        domain,
        2443,
        user,
        ru.get("reality_sni") or ru.get("self_domain"),
        ru["pbk"],
        ru["sid"],
    ),
)

# upload tiny probe to ru
open("/tmp/ru_tcp.py", "w").write(
    "import socket\n"
    "for h,p,n in [('77.221.154.107',28443,'r-de'),('77.221.154.107',28444,'r-fi'),"
    "('31.77.116.51',443,'de'),('144.31.169.6',443,'fi')]:\n"
    " s=socket.socket(); s.settimeout(3)\n"
    " try:\n  s.connect((h,p)); print(n,'open')\n"
    " except Exception as e: print(n,type(e).__name__)\n"
    " finally: s.close()\n"
)
subprocess.check_call(
    [
        "scp",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        f"UserKnownHostsFile={kh}",
        "/tmp/ru_tcp.py",
        "root@195.133.45.167:/tmp/ru_tcp.py",
    ]
)
print(
    "from-ru",
    subprocess.check_output(
        [
            "ssh",
            "-i",
            key,
            "-o",
            "BatchMode=yes",
            "-o",
            f"UserKnownHostsFile={kh}",
            "root@195.133.45.167",
            "python3 /tmp/ru_tcp.py",
        ],
        text=True,
    ).replace("\n", " | ")
)

# hop SoftProbe on ru for to-fi/to-de
open("/tmp/ru_hop.py", "w").write(
    "import json,subprocess,time\n"
    "c=json.load(open('/etc/sing-box/config.json'))\n"
    "for tag in ('to-de','to-fi'):\n"
    " o=next(x for x in c['outbounds'] if x.get('tag')==tag)\n"
    " open('/tmp/hop.json','w').write(json.dumps({'log':{'level':'warn'},"
    "'inbounds':[{'type':'mixed','listen':'127.0.0.1','listen_port':19292}],"
    "'outbounds':[o]}))\n"
    " subprocess.call(['pkill','-f','hop.json'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)\n"
    " p=subprocess.Popen(['sing-box','run','-c','/tmp/hop.json'],stdout=open('/tmp/hop.log','w'),stderr=subprocess.STDOUT)\n"
    " time.sleep(1.1)\n"
    " code=subprocess.check_output(\"curl -s -o /dev/null -w '%{http_code}' -x http://127.0.0.1:19292 --connect-timeout 8 --max-time 12 https://www.gstatic.com/generate_204 || true\",shell=True,text=True).strip()\n"
    " print(tag,code)\n"
    " p.terminate(); p.wait(timeout=5)\n"
)
subprocess.check_call(
    [
        "scp",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        f"UserKnownHostsFile={kh}",
        "/tmp/ru_hop.py",
        "root@195.133.45.167:/tmp/ru_hop.py",
    ]
)
print(
    "hop",
    subprocess.check_output(
        [
            "ssh",
            "-i",
            key,
            "-o",
            "BatchMode=yes",
            "-o",
            f"UserKnownHostsFile={kh}",
            "root@195.133.45.167",
            "python3 /tmp/ru_hop.py",
        ],
        text=True,
    ).replace("\n", " | ")
)

token = db.execute(
    "SELECT token FROM users WHERE public_id='KP-10020' OR active=1 "
    "ORDER BY CASE WHEN public_id='KP-10020' THEN 0 ELSE 1 END LIMIT 1"
).fetchone()[0]
req = urllib.request.Request(
    f"http://127.0.0.1:8787/s/{token}",
    headers={"Host": "k-pax.space", "User-Agent": "HiddifyNext"},
)
body = urllib.request.urlopen(req, timeout=12).read()
text = base64.b64decode(body.strip()).decode()
links = [ln for ln in text.splitlines() if ln.startswith(("vless://", "ss://", "hysteria2://"))]
print("sub links", len(links))
for ln in links[:8]:
    if "@" in ln:
        print(" ", ln.split("@")[1].split("?")[0])
    else:
        print(" ", ln[:60])

print(
    "events2h ok",
    db.execute(
        "SELECT COUNT(*) FROM client_events WHERE event='connect_ok' AND created_at>?",
        (now - 7200,),
    ).fetchone()[0],
    "fail",
    db.execute(
        "SELECT COUNT(*) FROM client_events WHERE event='probe_fail' AND created_at>?",
        (now - 7200,),
    ).fetchone()[0],
)
for r in db.execute(
    """
    SELECT country_id, host, port, COUNT(*) FROM client_events
    WHERE event='connect_ok' AND created_at>? GROUP BY 1,2,3 ORDER BY 4 DESC LIMIT 6
    """,
    (now - 7200,),
):
    print("ok", r)
