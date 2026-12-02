#!/usr/bin/env python3
"""From RU front: does to-fi Reality via panel relay actually fetch generate_204?"""
from __future__ import annotations

import json
import subprocess
import textwrap

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"


def ssh(host: str, remote: str, timeout: int = 90) -> str:
    return subprocess.check_output(
        [
            "ssh",
            "-i",
            key,
            "-o",
            "BatchMode=yes",
            "-o",
            "ConnectTimeout=12",
            "-o",
            f"UserKnownHostsFile={kh}",
            f"root@{host}",
            remote,
        ],
        text=True,
        stderr=subprocess.STDOUT,
        timeout=timeout,
    )


remote = textwrap.dedent(
    r"""
    set -e
    python3 - <<'PY'
    import json
    c=json.load(open('/etc/sing-box/config.json'))
    # Find clash/mixed API or use temporary outbound probe via existing core
    # Dump to-fi + inbound 2444 routing snippet
    for o in c.get('outbounds',[]):
      if o.get('tag') in ('to-fi','to-de','direct'):
        print('OUT', o.get('tag'), o.get('type'), o.get('server'), o.get('server_port'))
        t=o.get('tls') or {}
        print('  sni', t.get('server_name'), 'pbk', (t.get('reality') or {}).get('public_key','')[:16], 'sid', (t.get('reality') or {}).get('short_id'))
    for i in c.get('inbounds',[]):
      if int(i.get('listen_port') or 0) in (2443,2444,2445,443):
        print('IN', i.get('tag'), i.get('type'), i.get('listen_port'), 'users', len(i.get('users') or []))
        tls=i.get('tls') or {}
        r=tls.get('reality') or {}
        print('  sni', tls.get('server_name'), 'sid', r.get('short_id'), 'priv', bool(r.get('private_key')))
    # route rules mentioning fi / 2444
    for rule in (c.get('route') or {}).get('rules') or []:
      s=str(rule)
      if 'fi' in s.lower() or '2444' in s or 'to-fi' in s:
        print('RULE', rule)
    PY

    # Live probe using a one-shot sing-box mirroring to-fi outbound
    python3 - <<'PY'
    import json,subprocess,tempfile,os,time,urllib.request
    c=json.load(open('/etc/sing-box/config.json'))
    tofi=next(o for o in c['outbounds'] if o.get('tag')=='to-fi')
    probe={
      "log":{"level":"warn"},
      "inbounds":[{"type":"mixed","listen":"127.0.0.1","listen_port":19090}],
      "outbounds":[tofi],
    }
    path='/tmp/fi-front-probe.json'
    open(path,'w').write(json.dumps(probe))
    # kill previous
    subprocess.call(['pkill','-f','fi-front-probe.json'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    p=subprocess.Popen(['sing-box','run','-c',path], stdout=open('/tmp/fi-front-probe.log','w'), stderr=subprocess.STDOUT)
    time.sleep(1.2)
    try:
      req=urllib.request.Request('https://www.gstatic.com/generate_204')
      # use curl for proxy ease
      out=subprocess.check_output(
        "curl -s -o /dev/null -w '%{http_code}' -x http://127.0.0.1:19090 --connect-timeout 8 --max-time 12 https://www.gstatic.com/generate_204 || true",
        shell=True, text=True)
      print('PROXY_HTTP', out.strip())
    finally:
      p.terminate(); p.wait(timeout=5)
    print('LOG', open('/tmp/fi-front-probe.log').read()[-1500:])
    PY
    """
)

for host, name in (("195.133.45.167", "ru"), ("152.228.112.142", "ru2")):
    print("=" * 20, name, host)
    try:
        print(ssh(host, remote))
    except Exception as e:
        print("FAIL", e)
