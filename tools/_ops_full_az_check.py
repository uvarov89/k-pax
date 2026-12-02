#!/usr/bin/env python3
"""A→Z service health on the panel host. No Telegram side effects."""
from __future__ import annotations

import base64
import json
import socket
import sqlite3
import subprocess
import time
import urllib.request
from pathlib import Path


def sh(cmd: str, timeout: int = 30) -> str:
    try:
        return subprocess.check_output(
            cmd, shell=True, text=True, stderr=subprocess.STDOUT, timeout=timeout
        ).strip()
    except subprocess.CalledProcessError as e:
        return (e.output or "").strip() or f"exit {e.returncode}"
    except Exception as e:
        return f"ERR {type(e).__name__}: {e}"


def tcp(host: str, port: int, t: float = 3.0) -> str:
    s = socket.socket()
    s.settimeout(t)
    try:
        s.connect((host, port))
        return "open"
    except Exception as e:
        return type(e).__name__
    finally:
        s.close()


def section(title: str) -> None:
    print(f"\n==== {title} ====")


cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())

section("SERVICES")
for unit in ("k-pax", "caddy", "kpax-front-relay"):
    print(unit, sh(f"systemctl is-active {unit}"))
print("watch.timer", sh("systemctl is-active k-pax-watch.timer 2>/dev/null || true"))
print("healthz", sh("curl -fsS -m 5 http://127.0.0.1:8787/healthz || echo FAIL"))
print("listen", sh("ss -lnt | grep -E ':80|:443|:8787|:28443|:28444' || true"))

section("HOST")
print(sh("df -h / /var | tail -n +1"))
print(sh("free -m | head -2"))
print("load", sh("cat /proc/loadavg"))

section("CONFIG NODES")
print("front_links_in_sub", cfg.get("front_links_in_sub"))
print("mute_alerts", cfg.get("mute_alerts") or cfg.get("alerts_muted"))
for n in cfg.get("nodes") or []:
    print(
        n.get("id"),
        n.get("host"),
        "enabled=",
        n.get("enabled", True),
        "role=",
        n.get("role", "exit"),
        "front_ports=",
        n.get("front_ports"),
    )

section("TCP FROM PANEL")
checks = []
for n in cfg.get("nodes") or []:
    host = n.get("host") or n.get("ip")
    if not host:
        continue
    if n.get("role") == "front":
        ports = [443] + [int(x) for x in (n.get("front_ports") or {}).values()]
    else:
        ports = [443, 2053]
    for p in sorted(set(ports)):
        st = tcp(str(host), int(p))
        print(n.get("id"), host, p, st)
        checks.append((n.get("id"), host, p, st))
# panel relays
for p in (28443, 28444):
    st = tcp("127.0.0.1", p)
    print("panel-relay", "127.0.0.1", p, st)
    checks.append(("relay", "127.0.0.1", p, st))

section("RELAY PATH front→panel→EU")
# From panel: can we reach DE/FI :443 (relay target)
for host, port, name in (
    ("31.77.116.51", 443, "de"),
    ("144.31.169.6", 443, "fi"),
):
    print("panel→", name, host, port, tcp(host, port))
print("relay unit", sh("systemctl is-active kpax-front-relay"))
print("relay listen", sh("ss -lntp | grep -E '28443|28444' || true"))

section("NODE SSH + sing-box")
key = cfg.get("ssh_key")
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
for n in cfg.get("nodes") or []:
    if n.get("enabled") is False:
        print(n.get("id"), "SKIP disabled")
        continue
    host = n.get("host") or n.get("ip")
    if not host or not key:
        continue
    cmd = (
        f"ssh -i {key} -o BatchMode=yes -o ConnectTimeout=8 "
        f"-o UserKnownHostsFile={kh} root@{host} "
        f"'hostname; systemctl is-active sing-box 2>/dev/null || systemctl is-active xray 2>/dev/null || echo no-tunnel; "
        f"ss -lnt | grep -E \":443|:2053|:2443|:2444|:2445\" | head -8'"
    )
    print(n.get("id"), host)
    print(sh(cmd, timeout=25)[:800])

section("SUB ORDER + HEADERS")
row = db.execute(
    "SELECT token FROM users WHERE public_id='KP-10020' OR active=1 ORDER BY CASE WHEN public_id='KP-10020' THEN 0 ELSE 1 END LIMIT 1"
).fetchone()
if not row:
    print("NO USER TOKEN")
else:
    token = row[0]
    req = urllib.request.Request(
        f"http://127.0.0.1:8787/s/{token}",
        headers={"Host": "k-pax.space", "User-Agent": "v2rayNG/1.8"},
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            headers = {k.lower(): v for k, v in resp.headers.items()}
            body = resp.read().decode("utf-8", "replace")
        text = base64.b64decode(body.strip()).decode("utf-8", "replace")
        links = [ln for ln in text.splitlines() if ln.startswith(("vless://", "hysteria2://", "ss://", "tuic://"))]
        print("links", len(links))
        print(
            "happ autoconnect",
            headers.get("subscription-autoconnect"),
            headers.get("subscription-autoconnect-type"),
            headers.get("ping-type"),
        )
        for ln in links[:8]:
            ep = ln.split("@")[1].split("?")[0] if "@" in ln else ln[:60]
            name = ln.split("#")[-1][:48] if "#" in ln else ""
            print(" ", ep, name)
        src = Path("/opt/k-pax/panel.py").read_text(encoding="utf-8")
        if "return front_vless + vless + messages" in src:
            print("panel order: front_vless + vless (OK)")
        elif "return vless + messages + front_vless" in src:
            print("panel order: vless first (OLD)")
        else:
            print("panel order: UNKNOWN")
    except Exception as e:
        print("SUB FAIL", type(e).__name__, e)

section("CLIENT EVENTS 2h")
for r in db.execute(
    """
    SELECT event, COUNT(*) c FROM client_events
    WHERE created_at>? GROUP BY 1 ORDER BY 2 DESC LIMIT 25
    """,
    (now - 7200,),
):
    print(r[0], r[1])
print("-- connect_ok sample --")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), brand, app_version,
           country_id, host, port
    FROM client_events WHERE event='connect_ok' AND created_at>?
    ORDER BY created_at DESC LIMIT 8
    """,
    (now - 7200,),
):
    print(r)
print("-- connect_fail sample --")
for r in db.execute(
    """
    SELECT datetime(created_at,'unixepoch','+3 hours'), brand, app_version,
           country_id, host, port, substr(COALESCE(error,''),1,80)
    FROM client_events WHERE event IN ('connect_fail','probe_fail','connect_hang')
      AND created_at>?
    ORDER BY created_at DESC LIMIT 8
    """,
    (now - 7200,),
):
    print(r)

section("USERS")
print(
    "active paid/trial",
    db.execute(
        "SELECT COUNT(*) FROM users WHERE active=1 AND expires_at>?", (now,)
    ).fetchone()[0],
)
print(
    "expired still active flag",
    db.execute(
        "SELECT COUNT(*) FROM users WHERE active=1 AND expires_at<=?", (now,)
    ).fetchone()[0],
)

section("VERDICT HINTS")
bad_tcp = [c for c in checks if c[3] != "open"]
# ignore disabled bg expectations
for n in cfg.get("nodes") or []:
    if n.get("enabled") is False:
        bad_tcp = [c for c in bad_tcp if c[0] != n.get("id")]
print("tcp_failures", len(bad_tcp))
for c in bad_tcp:
    print(" FAIL", c)
print("DONE")
