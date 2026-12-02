#!/usr/bin/env python3
"""Retire BG from front_ports; install k-pax-watch on enabled exits; verify FI relay."""
from __future__ import annotations

import json
import shutil
import subprocess
import time
from pathlib import Path

CFG_PATH = Path("/etc/k-pax/config.json")
cfg = json.load(CFG_PATH.open(encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def sh(cmd: str, timeout: int = 60) -> str:
    return subprocess.check_output(
        cmd, shell=True, text=True, stderr=subprocess.STDOUT, timeout=timeout
    )


def ssh(host: str, remote: str, timeout: int = 40, stdin: bytes | None = None) -> str:
    cmd = [
        "ssh",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        "IdentitiesOnly=yes",
        "-o",
        "ConnectTimeout=12",
        "-o",
        f"UserKnownHostsFile={kh}",
        f"root@{host}",
        remote,
    ]
    out = subprocess.check_output(
        cmd,
        input=stdin if stdin is not None else None,
        stderr=subprocess.STDOUT,
        timeout=timeout,
    )
    return out.decode("utf-8", "replace")


print("==== RETIRE BG IN CONFIG ====")
bak = CFG_PATH.with_name(
    CFG_PATH.name + ".bak-bg-retire-" + time.strftime("%Y%m%d%H%M%S")
)
shutil.copy2(CFG_PATH, bak)
print("backup", bak)
changed = False
for node in cfg.get("nodes") or []:
    nid = str(node.get("id") or "")
    if nid == "bg":
        if node.get("enabled", True) is not False:
            node["enabled"] = False
            changed = True
            print("bg enabled=false")
        else:
            print("bg already disabled")
    if node.get("role") == "front":
        ports = dict(node.get("front_ports") or {})
        if "bg" in ports:
            ports.pop("bg")
            node["front_ports"] = ports
            changed = True
            print(nid, "removed front_ports.bg ->", ports)
if changed:
    CFG_PATH.write_text(
        json.dumps(cfg, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print("config written; restart k-pax")
    sh("systemctl restart k-pax")
    time.sleep(2)
    print("k-pax", sh("systemctl is-active k-pax").strip())
    print("healthz", sh("curl -fsS http://127.0.0.1:8787/healthz").strip())
else:
    print("no config changes")

print("==== INSTALL WATCH ON ENABLED EXITS ====")
# Prefer packaged install script; skip fronts and disabled.
FILES = {
    "/usr/local/bin/k-pax-watch.py": "/opt/k-pax/k-pax-watch.py",
    "/etc/systemd/system/k-pax-watch.service": "/opt/k-pax/k-pax-watch.service",
    "/etc/systemd/system/k-pax-watch.timer": "/opt/k-pax/k-pax-watch.timer",
}
TITLES = {"de": "Германия", "fi": "Финляндия", "bg": "Болгария"}
for node in cfg.get("nodes") or []:
    if node.get("role") == "front":
        continue
    nid = str(node.get("id") or "")
    if node.get("enabled", True) is False:
        print(nid, "SKIP disabled")
        continue
    host = node["host"]
    name = TITLES.get(nid, nid)
    try:
        print(nid, "python", ssh(host, "python3 -c 'import sys; print(sys.version.split()[0])'").strip())
        for remote, local in FILES.items():
            data = Path(local).read_bytes().replace(b"\r\n", b"\n")
            ssh(host, "cat > %s && chmod 644 %s" % (remote, remote), stdin=data)
        smtp_out = ssh(
            host,
            "timeout 8 bash -c '</dev/tcp/gmail-smtp-in.l.google.com/25' 2>/dev/null && echo yes || echo no",
        ).strip()
        watch_cfg = json.dumps(
            {
                "token": cfg["telegram_bot_token"],
                "chat": str(cfg["telegram_chat_id"]),
                "name": name,
                "smtp": smtp_out == "yes",
            },
            ensure_ascii=False,
        ).encode("utf-8")
        print(nid, "smtp", "on" if smtp_out == "yes" else "off")
        ssh(
            host,
            "umask 077 && cat > /etc/k-pax-watch.json && chmod 600 /etc/k-pax-watch.json",
            stdin=watch_cfg,
        )
        ssh(
            host,
            "chmod 755 /usr/local/bin/k-pax-watch.py && systemctl daemon-reload "
            "&& systemctl enable --now k-pax-watch.timer >/dev/null 2>&1 "
            "&& systemctl start k-pax-watch.service",
        )
        state = ssh(
            host,
            "systemctl is-active k-pax-watch.timer; systemctl is-active k-pax-watch.service; "
            "head -c 200 /var/lib/k-pax-watch/state.json 2>/dev/null || true",
        )
        print(nid, "watch", state.replace("\n", " | "))
    except Exception as exc:  # noqa: BLE001
        print(nid, "FAILED", exc)

print("==== FI RELAY CHECK ====")
print(
    sh(
        "systemctl is-active kpax-front-relay; "
        "ss -lnt | grep -E '28443|28444' || true"
    )
)
# TCP from panel to FI + from RU front to relay
import socket


def tcp(h, p, t=4):
    s = socket.socket()
    s.settimeout(t)
    try:
        s.connect((h, p))
        return "open"
    except Exception as e:
        return type(e).__name__
    finally:
        s.close()


print("panel→fi:443", tcp("144.31.169.6", 443))
print("panel→relay-fi", tcp("127.0.0.1", 28444))
try:
    print(
        "ru→relay-fi",
        ssh(
            "195.133.45.167",
            "python3 -c \"import socket;s=socket.create_connection(('77.221.154.107',28444),4);print('open');s.close()\"",
        ).strip(),
    )
except Exception as e:
    print("ru→relay-fi FAIL", e)

print("DONE")
