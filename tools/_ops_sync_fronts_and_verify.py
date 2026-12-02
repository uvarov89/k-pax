#!/usr/bin/env python3
"""Push all active users to DE/FI + RU fronts; verify CDN + front SoftProbe; RU TCP matrix."""
from __future__ import annotations

import json
import sqlite3
import subprocess
import time

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
db.row_factory = sqlite3.Row
now = int(time.time())


def ssh(host: str, remote: str, timeout: int = 60) -> str:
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


# Upload probe helper to fronts
probe_py = r'''
import json,socket,subprocess,time
c=json.load(open("/etc/sing-box/config.json"))
print("tcp")
for h,p,n in [
 ("77.221.154.107",28443,"relay-de"),
 ("77.221.154.107",28444,"relay-fi"),
 ("31.77.116.51",443,"de443"),
 ("31.77.116.51",2053,"de2053"),
 ("144.31.169.6",443,"fi443"),
 ("144.31.169.6",2053,"fi2053"),
]:
 s=socket.socket(); s.settimeout(4)
 try:
  s.connect((h,p)); print(n,"open")
 except Exception as e:
  print(n,type(e).__name__)
 finally:
  s.close()
for tag in ("to-de","to-fi"):
 o=next(x for x in c["outbounds"] if x.get("tag")==tag)
 probe={"log":{"level":"warn"},"inbounds":[{"type":"mixed","listen":"127.0.0.1","listen_port":19191}],"outbounds":[o]}
 open("/tmp/hop.json","w").write(json.dumps(probe))
 subprocess.call(["pkill","-f","hop.json"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
 log=open("/tmp/hop.log","w")
 p=subprocess.Popen(["sing-box","run","-c","/tmp/hop.json"],stdout=log,stderr=subprocess.STDOUT)
 time.sleep(1.2)
 code=subprocess.check_output("curl -s -o /dev/null -w '%{http_code}' -x http://127.0.0.1:19191 --connect-timeout 8 --max-time 12 https://www.gstatic.com/generate_204 || true",shell=True,text=True).strip()
 print(tag,"http",code)
 p.terminate(); p.wait(timeout=5)
'''
open("/tmp/front_hop_probe.py", "w", encoding="utf-8").write(probe_py)

for host, name in (
    ("195.133.45.167", "ru"),
    ("152.228.112.142", "ru2"),
):
    print("=" * 12, name)
    subprocess.check_call(
        [
            "scp",
            "-i",
            key,
            "-o",
            "BatchMode=yes",
            "-o",
            f"UserKnownHostsFile={kh}",
            "/tmp/front_hop_probe.py",
            f"root@{host}:/tmp/front_hop_probe.py",
        ]
    )
    print(ssh(host, "python3 /tmp/front_hop_probe.py"))

# Sync users: add on every enabled non-disabled node
users = db.execute(
    "SELECT uuid, hy2_password FROM users WHERE active=1 AND expires_at>?",
    (now,),
).fetchall()
print("active users", len(users))
targets = []
for n in cfg["nodes"]:
    if n.get("enabled", True) is False:
        continue
    targets.append((n.get("id"), n["host"]))
print("targets", targets)

ok = 0
fail = 0
for u in users:
    uuid, password = u["uuid"], u["hy2_password"]
    remote = f"python3 /usr/local/sbin/k-pax-user.py add {uuid} {password}"
    for nid, host in targets:
        try:
            ssh(host, remote, timeout=40)
            ok += 1
        except Exception as e:
            fail += 1
            print("FAIL", nid, host, uuid[:8], type(e).__name__, str(e)[:120])
print("push ops ok", ok, "fail", fail)

# Count uuids on ru front vs active
out = ssh(
    "195.133.45.167",
    "python3 -c \"import json;c=json.load(open('/etc/sing-box/config.json'));"
    "u=set(x.get('uuid') for i in c.get('inbounds',[]) for x in (i.get('users') or []) if x.get('uuid'));"
    "print(len(u))\"",
)
print("ru front uuid count", out.strip())
print("active", len(users))

# CDN / message SoftProbe from panel via local curl to cdn host
print("cdn https", subprocess.getoutput(
    "curl -s -o /dev/null -w '%{http_code}' --connect-timeout 8 --max-time 12 "
    "https://cdn.k-pax.space/ || true"
))
print("DONE")
