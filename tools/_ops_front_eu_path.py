#!/usr/bin/env python3
"""Why RU fronts cannot TCP to EU exits; FI firewall; KP-10020 IP trail."""
import json
import subprocess

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
known = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
fronts = ["195.133.45.167", "152.228.112.142"]


def ssh(host: str, remote: str, timeout: int = 40) -> str:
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
        return f"ERR {(e.output or '')[:2000]}"
    except Exception as e:
        return f"ERR {e}"


print("=== FI firewall / recent drops for front IPs ===")
print(
    ssh(
        "144.31.169.6",
        "iptables -L INPUT -n -v | head -40; "
        "iptables -L INPUT -n | grep -E '195\\.133|152\\.228|DROP|REJECT' || true; "
        "nft list ruleset 2>/dev/null | grep -E '195\\.133|152\\.228|drop' | head -20 || true; "
        "ss -s; "
        "curl -s -m 5 ifconfig.me || curl -s -m 5 icanhazip.com; echo; "
        "journalctl -u sing-box --since '2026-11-26 09:13:50' --until '2026-11-26 09:15:00' "
        "--no-pager | grep -E '5\\.190\\.36\\.115' | head -40",
    )
)

print("=== DE firewall front IPs ===")
print(
    ssh(
        "31.77.116.51",
        "iptables -L INPUT -n | grep -E '195\\.133|152\\.228|DROP|REJECT' || echo no-match; "
        "curl -s -m 5 ifconfig.me; echo",
    )
)

print("=== from RU front: traceroute + curl to FI/DE ===")
for front in fronts:
    print("---", front, "---")
    print(
        ssh(
            front,
            "curl -s -m 5 ifconfig.me; echo; "
            "python3 - <<'PY'\n"
            "import socket,time\n"
            "for host in ['144.31.169.6','31.77.116.51']:\n"
            "  for p in [443,2053]:\n"
            "    t=time.time()\n"
            "    try:\n"
            "      s=socket.create_connection((host,p),timeout=5)\n"
            "      print(host,p,'open',int((time.time()-t)*1000),'ms'); s.close()\n"
            "    except Exception as e:\n"
            "      print(host,p,'FAIL',e)\n"
            "PY\n"
            "timeout 8 traceroute -n -w 1 -q 1 144.31.169.6 2>/dev/null | head -15 || "
            "timeout 8 tracepath -n 144.31.169.6 2>/dev/null | head -15 || true; "
            # Does sing-box dial work? show to-fi server addr from config
            "python3 - <<'PY'\n"
            "import json\n"
            "c=json.load(open('/etc/sing-box/config.json'))\n"
            "for o in c.get('outbounds',[]):\n"
            "  if 'fi' in str(o.get('tag','')).lower() or 'de' in str(o.get('tag','')).lower() or 'bg' in str(o.get('tag','')).lower():\n"
            "    print(o.get('tag'), o.get('type'), o.get('server'), o.get('server_port'))\n"
            "PY",
            timeout=60,
        )
    )
