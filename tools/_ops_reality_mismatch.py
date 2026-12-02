#!/usr/bin/env python3
"""Compare FI/DE Reality server params vs KP-10020 subscription link fields."""
import json
import re
import sqlite3
import subprocess
import urllib.parse

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
known = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
db.row_factory = sqlite3.Row
u = db.execute("SELECT * FROM users WHERE public_id='KP-10020'").fetchone()
uuid = u["uuid"]
token = u["token"]


def ssh(host: str, remote: str, timeout: int = 30) -> str:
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
        return f"ERR {(e.output or '')[:2000]}"
    except Exception as e:
        return f"ERR {e}"


dump = r"""
python3 - <<'PY'
import json
c=json.load(open('/etc/sing-box/config.json'))
for ib in c.get('inbounds',[]):
  tag=ib.get('tag','')
  if 'reality' not in tag.lower() and ib.get('type')!='vless':
    continue
  tls=ib.get('tls') or {}
  reality=tls.get('reality') or {}
  print('IN', tag, 'listen', ib.get('listen_port'))
  print('  server_names', tls.get('server_name') or tls.get('server_names'))
  print('  handshake', (reality.get('handshake') or {}))
  print('  short_id', reality.get('short_id'))
  # public key is derived; show private present
  print('  private_key_set', bool(reality.get('private_key')))
  users=ib.get('users') or []
  hit=[x for x in users if '53dbf3b0' in str(x.get('uuid',''))]
  print('  users', len(users), 'kp10020', bool(hit))
  if hit: print('  user', hit[0])
PY
"""

for host, name in (("144.31.169.6", "fi"), ("31.77.116.51", "de")):
    print("=" * 60, name)
    print(ssh(host, dump))

# Panel-side Reality public params from config nodes
print("=== panel node reality fields ===")
for n in cfg["nodes"]:
    if n.get("role") == "front":
        print(
            "front",
            n["id"],
            "host",
            n["host"],
            "sni",
            n.get("sni"),
            "pbk",
            (n.get("pbk") or n.get("public_key") or "")[:20],
            "sid",
            n.get("sid") or n.get("short_id"),
            "front_ports",
            n.get("front_ports"),
        )
    else:
        keys = sorted(n.keys())
        interesting = {
            k: n.get(k)
            for k in keys
            if k
            in (
                "id",
                "host",
                "sni",
                "pbk",
                "public_key",
                "sid",
                "short_id",
                "reality_public_key",
                "server_name",
                "dest",
            )
        }
        print("exit", interesting)

# Fetch subscription body as external clients would
base = "https://k-pax.space"
# try common paths
candidates = [
    f"{base}/sub/{token}",
    f"{base}/s/{token}",
    f"{base}/api/sub/{token}",
]
import urllib.request

print("=== subscription fetch ===")
for url in candidates:
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "v2rayNG/1.0"})
        with urllib.request.urlopen(req, timeout=15) as resp:
            body = resp.read()
            print(url, "status", resp.status, "len", len(body), "ct", resp.headers.get("content-type"))
            text = body.decode("utf-8", "replace")
            # maybe base64
            import base64

            try:
                dec = base64.b64decode(text.strip()).decode("utf-8", "replace")
                if "vless://" in dec:
                    text = dec
            except Exception:
                pass
            links = [ln for ln in text.splitlines() if ln.startswith("vless://")]
            print("vless links", len(links))
            for ln in links[:12]:
                # parse query
                try:
                    rest = ln[len("vless://") :]
                    userhost, _, q = rest.partition("?")
                    uuid_part = userhost.split("@")[0]
                    hostport = userhost.split("@")[1]
                    qs = urllib.parse.parse_qs(urllib.parse.urlparse("x?" + q.split("#")[0]).query)
                    flat = {k: v[0] for k, v in qs.items()}
                    name = urllib.parse.unquote(q.split("#")[-1]) if "#" in q else ""
                    print(
                        "-",
                        name[:40],
                        "|",
                        hostport,
                        "| pbk",
                        (flat.get("pbk") or "")[:16],
                        "| sid",
                        flat.get("sid"),
                        "| sni",
                        flat.get("sni"),
                        "| spx",
                        flat.get("spx"),
                        "| fp",
                        flat.get("fp"),
                        "| uuid_ok",
                        uuid_part.startswith(uuid[:8]),
                    )
                except Exception as e:
                    print("parse fail", e, ln[:80])
            break
    except Exception as e:
        print(url, "FAIL", type(e).__name__, e)
