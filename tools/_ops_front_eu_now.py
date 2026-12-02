#!/usr/bin/env python3
"""Recheck front→EU and BG from panel + from fronts."""
import json
import socket
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def tcp(host, port, timeout=3):
    s = socket.socket()
    s.settimeout(timeout)
    try:
        s.connect((host, port))
        return "open"
    except Exception as e:
        return type(e).__name__
    finally:
        s.close()


def ssh(host, remote, timeout=35):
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
    except Exception as e:
        return f"ERR {e}"


print("panel→BG", tcp("79.124.7.111", 443), tcp("79.124.7.111", 22))
probe = (
    "python3 -c \"import socket\\n"
    "for h,p in [('31.77.116.51',443),('144.31.169.6',443),('79.124.7.111',443),('1.1.1.1',443)]:\\n"
    " s=socket.socket();s.settimeout(4)\\n"
    " try:\\n"
    "  s.connect((h,p));print(h,p,'open')\\n"
    " except Exception as e: print(h,p,type(e).__name__)\\n"
    " finally: s.close()\""
)
# simpler remote script via heredoc-ish
remote = r"""
python3 - <<'PY'
import socket
for h,p in [('31.77.116.51',443),('144.31.169.6',443),('79.124.7.111',443),('1.1.1.1',443)]:
 s=socket.socket(); s.settimeout(4)
 try:
  s.connect((h,p)); print(h,p,'open')
 except Exception as e:
  print(h,p,type(e).__name__)
 finally:
  s.close()
PY
"""
for front in ("195.133.45.167", "152.228.112.142"):
    print("=== from", front, "===")
    print(ssh(front, remote))
