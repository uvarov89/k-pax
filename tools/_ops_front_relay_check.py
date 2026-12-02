#!/usr/bin/env python3
"""Check RU front relay health and EU reachability from each front."""
import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
known = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def ssh(host: str, remote: str, timeout: int = 45) -> str:
    cmd = [
        "ssh",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        "ConnectTimeout=12",
        "-o",
        f"UserKnownHostsFile={known}",
        f"root@{host}",
        remote,
    ]
    try:
        return subprocess.check_output(
            cmd, stderr=subprocess.STDOUT, timeout=timeout, text=True
        )
    except subprocess.CalledProcessError as e:
        return f"ERR exit={e.returncode}\n{(e.output or '')[:1500]}"
    except Exception as e:
        return f"ERR {type(e).__name__}: {e}"


probe = r"""
python3 - <<'PY'
import socket
targets=[
 ('79.124.7.111',[22,443,2053]),
 ('144.31.169.6',[443,2053]),
 ('31.77.116.51',[443,2053]),
]
for host,ports in targets:
  for p in ports:
    s=socket.socket(); s.settimeout(4)
    try:
      s.connect((host,p)); print(host,p,'open')
    except Exception as e:
      print(host,p,'FAIL',type(e).__name__)
    finally:
      s.close()
PY
"""

status = r"""
hostname; uptime
systemctl is-active sing-box 2>/dev/null; systemctl is-active xray 2>/dev/null
ss -lnt | awk 'NR==1 || /:(443|2443|2444|2445) /'
# show outbound/relay hints
ls /etc/sing-box /usr/local/etc/xray /etc/xray 2>/dev/null
journalctl -u sing-box -n 30 --no-pager 2>/dev/null | tail -30
journalctl -u xray -n 20 --no-pager 2>/dev/null | tail -20
"""

for nid, host in (("ru", "195.133.45.167"), ("ru2", "152.228.112.142")):
    print("=" * 60)
    print("FRONT", nid, host)
    print("--- status ---")
    print(ssh(host, status)[:2500])
    print("--- tcp to EU from front ---")
    print(ssh(host, probe)[:1200])
