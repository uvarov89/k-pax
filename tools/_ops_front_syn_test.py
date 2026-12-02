#!/usr/bin/env python3
import json
import socket
import subprocess
import threading
import time

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def ssh(host: str, remote: str, timeout: int = 40) -> str:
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


print("=== panel TCP BG ===")
for p in (22, 443, 2053):
    s = socket.socket()
    s.settimeout(3)
    try:
        s.connect(("79.124.7.111", p))
        print("bg", p, "open")
    except Exception as e:
        print("bg", p, type(e).__name__)
    finally:
        s.close()

print("=== FI tcpdump while front dials ===")
result = {"out": ""}


def listen():
    result["out"] = ssh(
        "144.31.169.6",
        "timeout 10 tcpdump -ni any "
        "'(src host 195.133.45.167 or src host 152.228.112.142) and port 443' "
        "-c 8 2>&1 | head -30",
        timeout=25,
    )


t = threading.Thread(target=listen)
t.start()
time.sleep(1.5)
print(
    "front dial:",
    ssh(
        "195.133.45.167",
        "python3 -c \"import socket; socket.create_connection(('144.31.169.6',443),timeout=5)\"; echo exit:$?",
        timeout=20,
    ),
)
t.join(15)
print("tcpdump:", result["out"] or "(empty)")

print("=== DE -> BG ===")
print(
    ssh(
        "31.77.116.51",
        "python3 -c \"import socket\\n"
        "for p in (22,443,2053):\\n"
        " s=socket.socket(); s.settimeout(4)\\n"
        " try:\\n"
        "  s.connect(('79.124.7.111',p)); print(p,'open')\\n"
        " except Exception as e:\\n"
        "  print(p,type(e).__name__)\\n"
        " finally: s.close()\"",
    )
)

print("=== FI -> BG ===")
print(
    ssh(
        "144.31.169.6",
        "python3 -c \"import socket\\n"
        "for p in (22,443,2053):\\n"
        " s=socket.socket(); s.settimeout(4)\\n"
        " try:\\n"
        "  s.connect(('79.124.7.111',p)); print(p,'open')\\n"
        " except Exception as e:\\n"
        "  print(p,type(e).__name__)\\n"
        " finally: s.close()\"",
    )
)
