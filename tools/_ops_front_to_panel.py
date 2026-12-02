#!/usr/bin/env python3
import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
remote = r"""
python3 - <<'PY'
import socket
for h,p in [
 ('77.221.154.107',443),
 ('77.221.154.107',22),
 ('77.221.154.107',8443),
 ('8.8.8.8',443),
 ('9.9.9.9',443),
]:
 s=socket.socket(); s.settimeout(3)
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
    "ConnectTimeout=10",
    "-o",
    f"UserKnownHostsFile={kh}",
    "root@195.133.45.167",
    remote,
]
print(subprocess.check_output(cmd, stderr=subprocess.STDOUT, text=True, timeout=40))
