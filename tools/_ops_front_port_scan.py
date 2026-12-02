#!/usr/bin/env python3
"""Which ports from RU front reach DE/FI? If all blocked, WG won't help."""
import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def ssh(host, remote, timeout=60):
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
        f"root@{host}",
        remote,
    ]
    return subprocess.check_output(
        cmd, stderr=subprocess.STDOUT, timeout=timeout, text=True
    )


remote = r"""
python3 - <<'PY'
import socket
targets=[]
for h in ['31.77.116.51','144.31.169.6']:
  for p in [22,80,443,8443,2053,51820,10086,8446]:
    targets.append((h,p))
for h,p in targets:
  s=socket.socket(); s.settimeout(2.5)
  try:
    s.connect((h,p)); print(h,p,'OPEN')
  except Exception as e:
    print(h,p,type(e).__name__)
  finally:
    s.close()
# UDP probe rough: send and see ICMP? skip
print('--- ping ---')
import subprocess
for h in ['31.77.116.51','144.31.169.6','1.1.1.1']:
  r=subprocess.run(['ping','-c','2','-W','2',h],capture_output=True,text=True)
  print(h, 'ok' if r.returncode==0 else 'fail', r.stdout.splitlines()[-2:] if r.stdout else r.stderr[:80])
PY
"""
print(ssh("195.133.45.167", remote))
