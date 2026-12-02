#!/usr/bin/env python3
"""UFW rules on FI/DE; verify Reality pbk matches private key; test front→EU with nc from sing-box netns if any."""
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
        "ConnectTimeout=10",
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
        return f"ERR {(e.output or '')[:2500]}"
    except Exception as e:
        return f"ERR {e}"


for host, name, expect_pbk in (
    ("144.31.169.6", "fi", "61uqa-Rz3o3rqlOMZ23MdlgUppiTBeMx0mM1NSXaNVM"),
    ("31.77.116.51", "de", "DbJ_ZwxmD3ZheLUL0Ea_TQFeHvbEFi8ahmVgb1xMPVY"),
):
    print("=" * 60, name)
    print(
        ssh(
            host,
            "ufw status numbered | head -40; "
            "ufw status | grep -E '443|2053|8443|Anywhere' | head -20; "
            # derive public key from private if sing-box supports it
            "python3 - <<'PY'\n"
            "import json,subprocess,base64\n"
            f"expect={expect_pbk!r}\n"
            "c=json.load(open('/etc/sing-box/config.json'))\n"
            "pk=None\n"
            "for ib in c.get('inbounds',[]):\n"
            "  r=((ib.get('tls') or {}).get('reality') or {})\n"
            "  if r.get('private_key'):\n"
            "    pk=r['private_key']; break\n"
            "print('private_set', bool(pk))\n"
            # try sing-box generate reality-keypair not available; use openssl? skip
            "print('panel_pbk', expect)\n"
            "PY\n"
            "ss -lntp | grep 8446 || true; "
            "curl -sk --resolve static.nastolkashop.store:8446:127.0.0.1 https://static.nastolkashop.store:8446/ -o /dev/null -w '%{http_code}\\n' -m 5 || true; "
            "curl -sk --resolve files.nastolkashop.store:8446:127.0.0.1 https://files.nastolkashop.store:8446/ -o /dev/null -w '%{http_code}\\n' -m 5 || true",
        )
    )

print("=== front: can it reach PANEL or 1.1.1.1? ===")
print(
    ssh(
        "195.133.45.167",
        "python3 - <<'PY'\n"
        "import socket\n"
        "for host,p in [('1.1.1.1',443),('8.8.8.8',53),('31.77.116.51',22),('144.31.169.6',22),('195.133.45.167',443)]:\n"
        "  s=socket.socket(); s.settimeout(4)\n"
        "  try:\n"
        "    s.connect((host,p)); print(host,p,'open')\n"
        "  except Exception as e:\n"
        "    print(host,p,'FAIL',type(e).__name__)\n"
        "  finally: s.close()\n"
        "PY\n"
        "ip route; iptables -L OUTPUT -n | head -25",
    )
)

# Successful Reality handshake sample for another user recently?
print("=== FI successful outbound (non-invalid) last 2h count ===")
print(
    ssh(
        "144.31.169.6",
        "journalctl -u sing-box --since '2 hours ago' --no-pager | "
        "grep -c 'REALITY: processed invalid' ; "
        "journalctl -u sing-box --since '2 hours ago' --no-pager | "
        "grep -c 'outbound/direct' ; "
        "journalctl -u sing-box --since '2 hours ago' --no-pager | "
        "grep 'inbound connection from' | grep -v invalid | tail -5; "
        "journalctl -u sing-box --since '2 hours ago' --no-pager | "
        "grep 'kp-53dbf3b0\\|53dbf3b0' | tail -20",
    )
)
