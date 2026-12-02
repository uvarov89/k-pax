#!/usr/bin/env python3
"""Run mtr from RuVDS front to DE/FI for support ticket."""
import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
front = "195.133.45.167"

remote = r"""
export DEBIAN_FRONTEND=noninteractive
command -v mtr >/dev/null || apt-get install -y -qq mtr-tiny
echo '=== host ==='
hostname; curl -s -m 5 ifconfig.me; echo; date -u
echo '=== mtr TCP 443 → 31.77.116.51 (DE) ==='
mtr -n -z -rwc 30 -T -P 443 31.77.116.51 || mtr -n -rwc 30 31.77.116.51
echo '=== mtr TCP 443 → 144.31.169.6 (FI) ==='
mtr -n -z -rwc 30 -T -P 443 144.31.169.6 || mtr -n -rwc 30 144.31.169.6
echo '=== mtr TCP 443 → 1.1.1.1 (control) ==='
mtr -n -z -rwc 15 -T -P 443 1.1.1.1 || mtr -n -rwc 15 1.1.1.1
echo '=== quick TCP checks ==='
python3 - <<'PY'
import socket
for h,p in [('31.77.116.51',443),('144.31.169.6',443),('1.1.1.1',443)]:
 s=socket.socket(); s.settimeout(4)
 try:
  s.connect((h,p)); print(h,p,'OPEN')
 except Exception as e:
  print(h,p,type(e).__name__)
 finally:
  s.close()
PY
"""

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
    f"root@{front}",
    remote,
]
print(subprocess.check_output(cmd, stderr=subprocess.STDOUT, text=True, timeout=300))
