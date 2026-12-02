#!/usr/bin/env python3
"""Audit RU front Reality inbounds vs active users. Run on kpax."""
from __future__ import annotations

import json
import sqlite3
import subprocess
import time
from pathlib import Path

CFG = Path("/etc/k-pax/config.json")
DB = Path("/var/lib/k-pax/k-pax.db")


def ssh_cmd(host: str, key: str, kh: str, remote: str) -> str:
    cmd = [
        "ssh",
        "-i",
        key,
        "-o",
        f"UserKnownHostsFile={kh}",
        "-o",
        "StrictHostKeyChecking=yes",
        "-o",
        "BatchMode=yes",
        "-o",
        "ConnectTimeout=12",
        f"root@{host}",
        remote,
    ]
    try:
        return subprocess.check_output(cmd, text=True, stderr=subprocess.STDOUT, timeout=40)
    except subprocess.CalledProcessError as e:
        return f"ERR {e.returncode}: {e.output}"
    except Exception as e:
        return f"ERR {type(e).__name__}: {e}"


def main() -> None:
    cfg = json.loads(CFG.read_text(encoding="utf-8"))
    key = cfg["ssh_key"]
    kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
    now = int(time.time())
    conn = sqlite3.connect(f"file:{DB}?mode=ro", uri=True)
    active = [
        r[0]
        for r in conn.execute(
            "SELECT uuid FROM users WHERE active=1 AND expires_at>? ORDER BY id",
            (now,),
        )
    ]
    print(f"active_users={len(active)} front_links_in_sub={cfg.get('front_links_in_sub')}")
    fronts = [n for n in cfg["nodes"] if n.get("id") in ("ru", "ru2") or n.get("role") == "front"]
    if not fronts:
        fronts = [n for n in cfg["nodes"] if str(n.get("id", "")).startswith("ru")]
    for n in cfg["nodes"]:
        if n.get("id") in ("de", "fi", "bg", "ru", "ru2"):
            print(
                "node",
                n.get("id"),
                "enabled=",
                n.get("enabled"),
                "host=",
                n.get("host"),
                "domain=",
                n.get("self_domain"),
                "front_ports=",
                n.get("front_ports"),
                "sni=",
                n.get("reality_sni") or n.get("sni"),
                "pbk=",
                (n.get("pbk") or "")[:20],
            )

    for front in fronts:
        host = front.get("host")
        fid = front.get("id")
        print(f"\n=== front {fid} {host} ===")
        print(
            ssh_cmd(
                host,
                key,
                kh,
                "systemctl is-active sing-box 2>/dev/null; "
                "ss -lnt | grep -E ':2443|:2444|:2445' || true; "
                "python3 - <<'PY'\n"
                "import json\n"
                "from pathlib import Path\n"
                "for p in ('/etc/sing-box/config.json','/usr/local/etc/sing-box/config.json','/opt/sing-box/config.json'):\n"
                "  path=Path(p)\n"
                "  if path.is_file():\n"
                "    cfg=json.loads(path.read_text())\n"
                "    print('cfg', p)\n"
                "    for ib in cfg.get('inbounds', []):\n"
                "      if ib.get('type') in ('vless','shadowsocks','hysteria2') or 'listen_port' in ib:\n"
                "        users=ib.get('users') or []\n"
                "        print(ib.get('tag'), ib.get('type'), 'listen', ib.get('listen_port'), 'users', len(users))\n"
                "        if ib.get('tls',{}).get('reality'):\n"
                "          r=ib['tls']['reality']\n"
                "          print('  reality short_id', r.get('short_id'), 'handshake', (ib.get('tls') or {}).get('server_name'))\n"
                "    break\n"
                "else:\n"
                "  print('no sing-box config found')\n"
                "PY",
            )
        )
        # UUID coverage: count how many active uuids appear in remote config
        remote = ssh_cmd(
            host,
            key,
            kh,
            "python3 - <<'PY'\n"
            "import json\n"
            "from pathlib import Path\n"
            "text=''\n"
            "for p in ('/etc/sing-box/config.json','/usr/local/etc/sing-box/config.json','/opt/sing-box/config.json'):\n"
            "  path=Path(p)\n"
            "  if path.is_file():\n"
            "    text=path.read_text(); break\n"
            "print(text)\n"
            "PY",
        )
        if remote.startswith("ERR") or not remote.strip().startswith("{"):
            print("uuid_scan skipped:", remote[:200])
            continue
        missing = [u for u in active if u not in remote]
        print(f"uuid_in_config missing={len(missing)}/{len(active)}")
        if missing[:5]:
            print("missing sample", missing[:5])

    print("\n=== panel relay ===")
    print(
        subprocess.check_output(
            "systemctl is-active kpax-front-relay; ss -lnt | grep -E '28443|28444' || true",
            shell=True,
            text=True,
        )
    )


if __name__ == "__main__":
    main()
