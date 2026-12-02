#!/usr/bin/env python3
"""Inspect front outbound + whether wireguard exists on nodes."""
import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def ssh(host, remote, timeout=30):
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
    try:
        return subprocess.check_output(
            cmd, stderr=subprocess.STDOUT, timeout=timeout, text=True
        )
    except subprocess.CalledProcessError as e:
        return (e.output or "")[:3000]
    except Exception as e:
        return str(e)


remote = r"""
which wg wg-quick 2>/dev/null; dpkg -l wireguard 2>/dev/null | tail -1
python3 - <<'PY'
import json
c=json.load(open('/etc/sing-box/config.json'))
for o in c.get('outbounds',[]):
  tag=o.get('tag','')
  if tag.startswith('to-') or o.get('type')=='vless':
    print(tag, o.get('type'), o.get('server'), o.get('server_port'))
print('inbounds',[i.get('tag') for i in c.get('inbounds',[])])
PY
"""

for host, name in (
    ("195.133.45.167", "ru"),
    ("31.77.116.51", "de"),
    ("144.31.169.6", "fi"),
):
    print("=" * 50, name)
    print(ssh(host, remote)[:2000])
