#!/usr/bin/env python3
"""Clarify: ru front up vs ru→EU relay."""
import json
import socket
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def tcp(host, port, t=3):
    s = socket.socket()
    s.settimeout(t)
    try:
        s.connect((host, port))
        return "open"
    except Exception as e:
        return type(e).__name__
    finally:
        s.close()


def ssh(host, remote, timeout=40):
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
        return (e.output or "")[:2000]
    except Exception as e:
        return str(e)


ru = "195.133.45.167"
print("panel→ru listen", {p: tcp(ru, p) for p in (443, 2443, 2444, 2445)})
print("panel→EU", {h: tcp(h, 443) for h in ("31.77.116.51", "144.31.169.6", "79.124.7.111")})
print("=== from ru: egress ===")
print(
    ssh(
        ru,
        r"""
python3 - <<'PY'
import socket
targets=[
 ('1.1.1.1',443),
 ('31.77.116.51',443),
 ('144.31.169.6',443),
 ('79.124.7.111',443),
]
for h,p in targets:
 s=socket.socket(); s.settimeout(4)
 try:
  s.connect((h,p)); print(h,p,'open')
 except Exception as e:
  print(h,p,type(e).__name__)
 finally:
  s.close()
PY
systemctl is-active sing-box
journalctl -u sing-box --since '10 min ago' --no-pager 2>/dev/null | grep -E 'to-fi|to-de|to-bg|ERROR|outbound' | tail -25
""",
    )
)
