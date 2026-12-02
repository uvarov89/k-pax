#!/usr/bin/env python3
import json
import socket
import sqlite3
import subprocess
import time

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())

print("DNS", subprocess.getoutput("getent hosts media.nastolkashop.store || true"))
s = socket.socket()
s.settimeout(3)
try:
    s.connect(("media.nastolkashop.store", 2444))
    print("TCP media:2444 open")
except Exception as e:
    print("TCP media:2444", type(e).__name__)
finally:
    s.close()

print("fi connect_ok hosts 6h")
for r in db.execute(
    """
    SELECT host, port, COUNT(*) FROM client_events
    WHERE event='connect_ok' AND country_id='fi' AND created_at>?
    GROUP BY 1,2 ORDER BY 3 DESC
    """,
    (now - 21600,),
):
    print(r)

print("fi probe_fail hosts 6h")
for r in db.execute(
    """
    SELECT host, port, COUNT(*) FROM client_events
    WHERE event='probe_fail' AND country_id='fi' AND created_at>?
    GROUP BY 1,2 ORDER BY 3 DESC
    """,
    (now - 21600,),
):
    print(r)

print("de connect_ok 6h")
for r in db.execute(
    """
    SELECT host, port, COUNT(*) FROM client_events
    WHERE event='connect_ok' AND country_id='de' AND created_at>?
    GROUP BY 1,2 ORDER BY 3 DESC
    """,
    (now - 21600,),
):
    print(r)

active = {
    u[0]
    for u in db.execute(
        "SELECT uuid FROM users WHERE active=1 AND expires_at>?", (now,)
    )
}
remote = (
    "python3 -c \"import json;c=json.load(open('/etc/sing-box/config.json'));"
    "u=set();\n"
    "[u.update(x.get('uuid') for x in (i.get('users') or []) if x.get('uuid'))"
    " for i in c.get('inbounds',[])];\n"
    "print(len(u));\n"
    "print('\\n'.join(sorted(u)))\""
)
out = subprocess.check_output(
    [
        "ssh",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        f"UserKnownHostsFile={kh}",
        "root@195.133.45.167",
        remote,
    ],
    text=True,
    stderr=subprocess.STDOUT,
    timeout=40,
)
lines = out.strip().splitlines()
print("front uuids", lines[0])
front = set(lines[1:])
missing = sorted(active - front)
print("active", len(active), "missing_on_front", len(missing))
print("missing sample", missing[:10])
