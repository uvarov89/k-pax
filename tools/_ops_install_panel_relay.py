#!/usr/bin/env python3
"""Emergency TCP relay: RU fronts → panel → DE/FI Reality :443.

Fronts can reach panel (77.221.154.107) but not VPSPay exits.
socat relays restore front outbound without changing Reality params.
"""
import json
import os
import shutil
import subprocess
import time

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"

DE = "31.77.116.51"
FI = "144.31.169.6"
# High ports on panel; only fronts should reach them (iptables).
RELAY_DE = 28443
RELAY_FI = 28444
FRONTS = ["195.133.45.167", "152.228.112.142"]


def ssh(host, remote, timeout=45):
    cmd = [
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
    ]
    return subprocess.check_output(
        cmd, stderr=subprocess.STDOUT, timeout=timeout, text=True
    )


def run(cmd):
    print("+", " ".join(cmd) if isinstance(cmd, list) else cmd)
    subprocess.check_call(cmd if isinstance(cmd, list) else ["bash", "-lc", cmd])


# --- 1) install socat on panel ---
if not shutil.which("socat"):
    run(["apt-get", "update", "-qq"])
    run(["apt-get", "install", "-y", "-qq", "socat"])

unit = f"""[Unit]
Description=K-Pax emergency front→EU TCP relays
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=/bin/bash -c 'socat TCP-LISTEN:{RELAY_DE},bind=0.0.0.0,fork,reuseaddr TCP:{DE}:443 & socat TCP-LISTEN:{RELAY_FI},bind=0.0.0.0,fork,reuseaddr TCP:{FI}:443 & wait'
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
"""
open("/etc/systemd/system/kpax-front-relay.service", "w").write(unit)
run(["systemctl", "daemon-reload"])
run(["systemctl", "enable", "--now", "kpax-front-relay.service"])
time.sleep(1)
print("relay active", subprocess.check_output(["systemctl", "is-active", "kpax-front-relay"], text=True).strip())

# iptables: drop world, allow fronts only (idempotent comment markers)
def ipt(rule):
    # ignore if exists
    check = subprocess.run(
        ["iptables", "-C"] + rule,
        capture_output=True,
    )
    if check.returncode != 0:
        subprocess.check_call(["iptables", "-I"] + rule)
        print("iptables add", rule)
    else:
        print("iptables exists", rule)


for port in (RELAY_DE, RELAY_FI):
    for src in FRONTS:
        ipt(["INPUT", "-p", "tcp", "-s", src, "--dport", str(port), "-j", "ACCEPT"])
    # reject others to these ports (insert after accepts - use append to REJECT chain carefully)
    # Insert REJECT for these ports from !fronts at end of our rules - simpler: ACCEPT fronts first, then DROP dport
    check = subprocess.run(
        [
            "iptables",
            "-C",
            "INPUT",
            "-p",
            "tcp",
            "--dport",
            str(port),
            "-j",
            "DROP",
        ],
        capture_output=True,
    )
    if check.returncode != 0:
        # Insert DROP after our ACCEPTs -I puts at head, so add ACCEPT with -I then DROP with -A
        subprocess.check_call(
            ["iptables", "-A", "INPUT", "-p", "tcp", "--dport", str(port), "-j", "DROP"]
        )
        print("iptables DROP others", port)

# Fix order: ACCEPTs must be before DROP. -I ACCEPTs were inserted at head; DROP appended - OK.

# --- 2) patch front sing-box outbounds ---
patch = r"""
python3 - <<'PY'
import json, shutil, time, subprocess, os
path='/etc/sing-box/config.json'
bak=path+'.bak-relay-'+time.strftime('%Y%m%d%H%M%S')
shutil.copy2(path, bak)
c=json.load(open(path))
panel='77.221.154.107'
changed=False
for o in c.get('outbounds',[]):
  tag=o.get('tag')
  if tag=='to-de':
    if o.get('server')!=panel or int(o.get('server_port') or 0)!=28443:
      o['server']=panel; o['server_port']=28443; changed=True
      print('patched', tag, panel, 28443)
  if tag=='to-fi':
    if o.get('server')!=panel or int(o.get('server_port') or 0)!=28444:
      o['server']=panel; o['server_port']=28444; changed=True
      print('patched', tag, panel, 28444)
if not changed:
  print('already patched or tags missing')
else:
  json.dump(c, open(path,'w'), ensure_ascii=False, indent=2)
  open(path,'a').write('\n')
r=subprocess.run(['sing-box','check','-c',path], capture_output=True, text=True)
print('check', r.returncode, r.stderr or r.stdout)
if r.returncode!=0:
  shutil.copy2(bak, path)
  raise SystemExit('sing-box check failed, restored')
subprocess.check_call(['systemctl','restart','sing-box'])
print('sing-box restarted')
PY
"""

for front in FRONTS:
    print("=" * 40, "patch", front)
    print(ssh(front, patch))

# --- 3) test from front ---
test = r"""
python3 - <<'PY'
import socket
for h,p,name in [('77.221.154.107',28443,'relay-de'),('77.221.154.107',28444,'relay-fi'),('31.77.116.51',443,'direct-de')]:
 s=socket.socket(); s.settimeout(5)
 try:
  s.connect((h,p)); print(name, h, p, 'OPEN')
 except Exception as e:
  print(name, h, p, type(e).__name__)
 finally:
  s.close()
PY
"""
print("=" * 40, "test from ru")
print(ssh("195.133.45.167", test))

# --- 4) re-enable front links in sub ---
cfg_path = "/etc/k-pax/config.json"
shutil.copy2(cfg_path, cfg_path + ".bak-relay-enable")
cfg["front_links_in_sub"] = True
# keep bg disabled until C2G unsuspend
with open(cfg_path, "w", encoding="utf-8") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
    f.write("\n")
print("front_links_in_sub", True)

# restart panel to reload CFG
subprocess.check_call(["systemctl", "restart", "k-pax"])
time.sleep(2)
print("panel", subprocess.check_output(["systemctl", "is-active", "k-pax"], text=True).strip())

# verify sub has fronts again
import base64
import sqlite3
import urllib.request

db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
token = db.execute("SELECT token FROM users WHERE public_id='KP-10020'").fetchone()[0]
req = urllib.request.Request(
    f"http://127.0.0.1:8787/s/{token}",
    headers={"Host": "k-pax.space", "User-Agent": "v2rayNG"},
)
body = urllib.request.urlopen(req, timeout=10).read().decode()
text = base64.b64decode(body.strip()).decode()
hosts = []
for ln in text.splitlines():
    if not ln.startswith("vless://"):
        continue
    hosts.append(ln.split("@")[1].split("?")[0])
print("sub hosts sample:", hosts[:8])
assert any(":2443" in h or ":2444" in h for h in hosts), hosts
print("OK relay + fronts back in sub")
