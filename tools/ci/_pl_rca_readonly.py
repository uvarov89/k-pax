#!/usr/bin/env python3
"""Read-only PL SoftProbe RCA helpers. Never prints keys/uuids."""
from __future__ import annotations

import hashlib
import json
import re
import subprocess
from pathlib import Path

UUID_RE = re.compile(
    r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}",
    re.I,
)


def redact(s: str) -> str:
    s = UUID_RE.sub("<uuid>", s)
    s = re.sub(r'"public_key"\s*:\s*"[^"]+"', '"public_key":"<pbk>"', s)
    s = re.sub(r'"short_id"\s*:\s*"[^"]+"', '"short_id":"<sid>"', s)
    s = re.sub(r'"private_key"\s*:\s*"[^"]+"', '"private_key":"<sk>"', s)
    return s


print("=== fail logs ===")
for p in sorted(Path("/var/log/k-pax-ci/e2e").glob("fail-*-20261127T1626Z.log")):
    print("---", p.name, "---")
    print(redact(p.read_text(encoding="utf-8", errors="replace")[-1500:]))

cfg = json.loads(Path("/etc/k-pax/config.json").read_text(encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
by = {n["id"]: n for n in (cfg.get("nodes") or [])}

print("=== panel node meta ===")
for nid in ("de", "fi", "pl", "ru"):
    n = by.get(nid) or {}
    pbk = n.get("pbk") or ""
    print(
        nid,
        "host",
        n.get("host"),
        "sni",
        n.get("reality_sni") or n.get("self_domain"),
        "pbk_sha12",
        hashlib.sha256(pbk.encode()).hexdigest()[:12] if pbk else "missing",
        "sid",
        n.get("sid"),
        "enabled",
        n.get("enabled", True),
    )

REMOTE = r"""
import json, hashlib
from pathlib import Path
c=json.loads(Path('/etc/sing-box/config.json').read_text())
print('inbounds')
for i in c.get('inbounds') or []:
    tls=i.get('tls') or {}
    real=tls.get('reality') or {}
    # private key fingerprint only
    sk=str(real.get('private_key') or '')
    print(' ', i.get('type'), 'port', i.get('listen_port') or i.get('port'),
          'users', len(i.get('users') or []),
          'sni', tls.get('server_name'),
          'sid', real.get('short_id'),
          'sk_sha12', hashlib.sha256(sk.encode()).hexdigest()[:12] if sk else 'none')
print('outbounds_vless')
for o in c.get('outbounds') or []:
    if o.get('type')!='vless' and not str(o.get('tag','')).startswith('to-'):
        continue
    tls=o.get('tls') or {}
    real=tls.get('reality') or {}
    pbk=str(real.get('public_key') or '')
    print(' ', o.get('tag'), 'server', o.get('server'), o.get('server_port'),
          'sni', tls.get('server_name'),
          'sid', real.get('short_id'),
          'pbk_sha12', hashlib.sha256(pbk.encode()).hexdigest()[:12] if pbk else 'none')
"""

print("=== live sing-box shapes ===")
for nid in ("de", "fi", "pl", "ru"):
    n = by.get(nid) or {}
    host = n.get("host")
    if not host:
        continue
    print("##", nid, host)
    try:
        out = subprocess.check_output(
            [
                "ssh",
                "-i",
                key,
                "-o",
                "BatchMode=yes",
                "-o",
                "UserKnownHostsFile=%s" % kh,
                "root@%s" % host,
                "python3 -c %s" % json.dumps(REMOTE),
            ],
            text=True,
            stderr=subprocess.STDOUT,
            timeout=45,
        )
        print(redact(out))
    except subprocess.CalledProcessError as e:
        print("ERR", redact((e.output or str(e))[-500:]))

# Compare panel PL public key vs front to-pl outbound public key
print("=== key match panel-pl vs ru to-pl ===")
pl_pbk = (by.get("pl") or {}).get("pbk") or ""
pl_sid = str((by.get("pl") or {}).get("sid") or "")
print("panel_pl_pbk_sha12", hashlib.sha256(pl_pbk.encode()).hexdigest()[:12] if pl_pbk else "missing")
print("panel_pl_sid", pl_sid)
print("DONE")
