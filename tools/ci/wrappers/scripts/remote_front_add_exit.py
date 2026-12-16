#!/usr/bin/env python3
"""Panel-only: add RU front path for exit bg (:2446 via local hop :39446).

Clones front-pl / to-pl shape. Never prints UUID/keys.

Usage: kpax-ci front-add-exit [bg] [--dry-run]
"""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ALLOW_EXIT = {"bg"}
TEMPLATE_EXIT = "pl"
FRONT_PORT = 2446
RELAY_PORT = 28446
FRONTS = ("ru",)
RELAY_UNIT = Path("/etc/systemd/system/kpax-front-relay.service")
PANEL_CFG = Path("/etc/k-pax/config.json")


def sh(cmd: list[str], *, timeout: int = 120) -> str:
    return subprocess.check_output(cmd, text=True, stderr=subprocess.STDOUT, timeout=timeout)


def ssh_py(key: str, kh: str, host: str, code: str, *, timeout: int = 180) -> str:
    return subprocess.check_output(
        [
            "ssh",
            "-i",
            key,
            "-o",
            "BatchMode=yes",
            "-o",
            "UserKnownHostsFile=%s" % kh,
            "-o",
            "ConnectTimeout=15",
            "root@%s" % host,
            "python3",
            "-",
        ],
        input=code,
        text=True,
        stderr=subprocess.STDOUT,
        timeout=timeout,
    )


def main() -> int:
    args = [a for a in sys.argv[1:] if a]
    dry = "--dry-run" in args
    args = [a for a in args if a != "--dry-run"]
    nid = (args[0] if args else "bg").strip().lower()
    if nid not in ALLOW_EXIT:
        print("STATUS=FAIL allowlisted:", ",".join(sorted(ALLOW_EXIT)))
        return 2
    if not PANEL_CFG.is_file():
        print("STATUS=FAIL not panel host")
        return 1

    cfg = json.loads(PANEL_CFG.read_text(encoding="utf-8"))
    by = {str(n.get("id") or "").lower(): n for n in (cfg.get("nodes") or [])}
    exit_n, tmpl = by.get(nid), by.get(TEMPLATE_EXIT)
    if not exit_n or not tmpl:
        print("STATUS=FAIL missing exit/template in panel config")
        return 1
    if exit_n.get("enabled", True) is False:
        print("STATUS=FAIL exit disabled", nid)
        return 1
    exit_host = str(exit_n.get("host") or "")
    exit_pbk = str(exit_n.get("pbk") or "")
    exit_sid = str(exit_n.get("sid") or "")
    exit_sni = str(exit_n.get("reality_sni") or exit_n.get("self_domain") or "").strip()
    if not all([exit_host, exit_pbk, exit_sid, exit_sni]):
        print("STATUS=FAIL exit missing host/pbk/sid/sni")
        return 1
    key = cfg["ssh_key"]
    kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
    ru_host = str((by.get("ru") or {}).get("host") or "")
    if not ru_host:
        print("STATUS=FAIL missing ru host")
        return 1

    panel_ip = "127.0.0.1"
    try:
        probe = ssh_py(
            key,
            kh,
            ru_host,
            "import json\nfrom pathlib import Path\n"
            "c=json.loads(Path('/etc/sing-box/config.json').read_text())\n"
            "print(next(o['server'] for o in c.get('outbounds') or [] if o.get('tag')=='to-pl' and o.get('server')))\n",
        ).strip()
        if re.fullmatch(r"\d+\.\d+\.\d+\.\d+", probe):
            panel_ip = probe
    except Exception as e:
        print("WARN panel_ip probe", type(e).__name__)

    print(
        "front-add-exit exit=%s tmpl=%s front=%s relay=%s panel_ip=%s dry=%s"
        % (nid, TEMPLATE_EXIT, FRONT_PORT, RELAY_PORT, panel_ip, dry)
    )

    # 1) panel relay
    if not RELAY_UNIT.is_file():
        print("STATUS=FAIL missing relay unit")
        return 1
    unit = RELAY_UNIT.read_text(encoding="utf-8")
    listen_frag = "TCP-LISTEN:%d," % RELAY_PORT
    if listen_frag in unit:
        print("relay already listens", RELAY_PORT)
    else:
        if " & wait'" not in unit:
            print("STATUS=FAIL unexpected relay ExecStart")
            return 1
        new_unit = unit.replace(
            " & wait'",
            " & socat TCP-LISTEN:%d,bind=0.0.0.0,fork,reuseaddr TCP:%s:443 & wait'"
            % (RELAY_PORT, exit_host),
            1,
        )
        if dry:
            print("DRY relay add", RELAY_PORT, "→", exit_host)
        else:
            shutil.copy2(RELAY_UNIT, RELAY_UNIT.with_suffix(".service.kpax-pre-" + nid))
            RELAY_UNIT.write_text(new_unit, encoding="utf-8")
            sh(["systemctl", "daemon-reload"])
            sh(["systemctl", "restart", "kpax-front-relay"])
            time.sleep(1)
            sh(["systemctl", "is-active", "kpax-front-relay"])
            print("relay STATUS=OK")
            try:
                sh(
                    [
                        "ufw",
                        "allow",
                        "%d/tcp" % RELAY_PORT,
                        "comment",
                        "kpax-relay-" + nid,
                    ]
                )
            except Exception:
                print("WARN ufw relay skipped")

    # 2) panel front_ports
    changed_ports = False
    for fid in FRONTS:
        node = by.get(fid)
        if not node:
            print("WARN missing front node", fid)
            continue
        ports = dict(node.get("front_ports") or {})
        if int(ports.get(nid) or 0) == FRONT_PORT:
            print("front_ports", fid, nid, "ok")
            continue
        ports[nid] = FRONT_PORT
        node["front_ports"] = ports
        changed_ports = True
        print("front_ports", fid, nid, "=", FRONT_PORT)
    if changed_ports:
        if dry:
            print("DRY panel front_ports update")
        else:
            shutil.copy2(PANEL_CFG, PANEL_CFG.with_suffix(".json.kpax-pre-front-" + nid))
            PANEL_CFG.write_text(json.dumps(cfg, indent=2) + "\n", encoding="utf-8")
            sh(["systemctl", "restart", "k-pax"])
            time.sleep(1)
            sh(["systemctl", "is-active", "k-pax"])
            print("panel front_ports STATUS=OK")

    # 3) clone on each front (no %-format on remote body — embeds only via repr)
    front_remote = "\n".join(
        [
            "import copy, json, shutil, subprocess, sys, time",
            "from pathlib import Path",
            "nid, tmpl = %s, %s" % (repr(nid), repr(TEMPLATE_EXIT)),
            "front_port, relay_port, panel_ip = %d, %d, %s"
            % (FRONT_PORT, RELAY_PORT, repr(panel_ip)),
            "exit_pbk, exit_sid, exit_sni = %s, %s, %s"
            % (repr(exit_pbk), repr(exit_sid), repr(exit_sni)),
            "dry = %s" % repr(dry),
            "path = Path('/etc/sing-box/config.json')",
            "bak = Path('/etc/sing-box/config.json.kpax-pre-front-' + nid)",
            "cfg = json.loads(path.read_text())",
            "inbounds = cfg.setdefault('inbounds', [])",
            "outbounds = cfg.setdefault('outbounds', [])",
            "rules = cfg.setdefault('route', {}).setdefault('rules', [])",
            "def find_in(tag):",
            "    return next((i for i in inbounds if isinstance(i, dict) and i.get('tag')==tag), None)",
            "def find_out(tag):",
            "    return next((o for o in outbounds if isinstance(o, dict) and o.get('tag')==tag), None)",
            "src_in, src_out = find_in('front-'+tmpl), find_out('to-'+tmpl)",
            "if not src_in or not src_out:",
            "    print('STATUS=FAIL missing template'); sys.exit(1)",
            "dst_in, dst_out = 'front-'+nid, 'to-'+nid",
            "if find_in(dst_in) and find_out(dst_out):",
            "    print('already', dst_in, dst_out)",
            "elif dry:",
            "    print('DRY clone', dst_in, dst_out)",
            "else:",
            "    shutil.copy2(path, bak)",
            "    if not find_in(dst_in):",
            "        ni = copy.deepcopy(src_in)",
            "        ni['tag'] = dst_in",
            "        ni['listen_port'] = front_port",
            "        inbounds.append(ni)",
            "        print('added', dst_in, front_port)",
            "    if not find_out(dst_out):",
            "        no = copy.deepcopy(src_out)",
            "        no['tag'] = dst_out",
            "        if str(src_out.get('server') or '') in ('127.0.0.1', '::1'):",
            "            no['server'] = '127.0.0.1'",
            "            no['server_port'] = 37000 + int(front_port)",
            "        else:",
            "            no['server'] = panel_ip",
            "            no['server_port'] = relay_port",
            "        tls = no.setdefault('tls', {})",
            "        tls['enabled'] = True",
            "        tls['server_name'] = exit_sni",
            "        real = tls.setdefault('reality', {})",
            "        real['enabled'] = True",
            "        real['public_key'] = exit_pbk",
            "        real['short_id'] = exit_sid",
            "        outbounds.append(no)",
            "        print('added', dst_out, panel_ip, relay_port)",
            "    have = False",
            "    for r in rules:",
            "        if not isinstance(r, dict):",
            "            continue",
            "        inbound = r.get('inbound')",
            "        if inbound == dst_in or (isinstance(inbound, list) and dst_in in inbound):",
            "            r['outbound'] = dst_out",
            "            have = True",
            "            break",
            "    if not have:",
            "        rules.insert(0, {'inbound': dst_in, 'outbound': dst_out})",
            "        print('route', dst_in, '->', dst_out)",
            "    path.write_text(json.dumps(cfg, indent=2)+'\\n')",
            "    try:",
            "        subprocess.check_call(['sing-box','check','-c',str(path)])",
            "    except subprocess.CalledProcessError:",
            "        shutil.copy2(bak, path)",
            "        print('STATUS=FAIL check restored'); sys.exit(1)",
            "    subprocess.check_call(['systemctl','restart','sing-box'])",
            "    time.sleep(1)",
            "    subprocess.check_call(['systemctl','is-active','sing-box'])",
            "    print('sing-box OK')",
            "if not dry:",
            "    try:",
            "        subprocess.check_call(['ufw','allow', str(front_port)+'/tcp', 'comment', 'kpax-front-'+nid])",
            "    except Exception:",
            "        print('WARN ufw skipped')",
            "print('STATUS=OK front')",
        ]
    )

    for fid in FRONTS:
        fn = by.get(fid)
        if not fn or not fn.get("host"):
            continue
        print("==", fid, "==")
        try:
            out = ssh_py(key, kh, str(fn["host"]), front_remote)
            # Strip any accidental secrets (should not be present).
            safe = "\n".join(
                ln
                for ln in out.splitlines()
                if not re.search(r"uuid|private_key|password", ln, re.I)
            )
            print(safe[-1500:])
            if "STATUS=OK" not in out:
                print("STATUS=FAIL front", fid)
                return 1
        except subprocess.CalledProcessError as e:
            print(((e.output or "")[-1500:]))
            print("STATUS=FAIL ssh", fid)
            return 1

    if dry:
        print("STATUS=OK dry-run")
        return 0

    # 4) ensure outbound UUID on exit (no UUID printed)
    fetch = (
        "import json\nfrom pathlib import Path\n"
        "c=json.loads(Path('/etc/sing-box/config.json').read_text())\n"
        "o=next(x for x in c.get('outbounds') or [] if x.get('tag')=='to-%s')\n"
        "print(o.get('uuid') or '')\n"
        "print(o.get('flow') or '')\n" % nid
    )
    try:
        meta = ssh_py(key, kh, ru_host, fetch).splitlines()
    except subprocess.CalledProcessError as e:
        print(((e.output or "")[-800:]))
        print("STATUS=FAIL fetch outbound id")
        return 1
    uuid = (meta[0] if meta else "").strip()
    flow = (meta[1] if len(meta) > 1 else "").strip()
    if not re.fullmatch(
        r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}",
        uuid,
        flags=re.I,
    ):
        print("STATUS=FAIL bad outbound uuid")
        return 1
    print("ensuring service uuid on exit (redacted)")
    ensure = "\n".join(
        [
            "import json, shutil, subprocess, sys, time",
            "from pathlib import Path",
            "uuid, flow, name = %s, %s, %s"
            % (repr(uuid), repr(flow), repr("front-" + nid)),
            "path = Path('/etc/sing-box/config.json')",
            "bak = Path('/etc/sing-box/config.json.kpax-pre-front-uuid')",
            "cfg = json.loads(path.read_text())",
            "changed = False",
            "for i in cfg.get('inbounds') or []:",
            "    if i.get('type') != 'vless':",
            "        continue",
            "    real = ((i.get('tls') or {}).get('reality') or {})",
            "    if not real.get('enabled'):",
            "        continue",
            "    if int(i.get('listen_port') or 0) not in (443, 2053):",
            "        continue",
            "    users = i.setdefault('users', [])",
            "    if any(u.get('uuid') == uuid for u in users):",
            "        print('present', i.get('tag'), i.get('listen_port'))",
            "        continue",
            "    entry = {'uuid': uuid, 'flow': flow}",
            "    if name:",
            "        entry['name'] = name",
            "    users.append(entry)",
            "    changed = True",
            "    print('added', i.get('tag'), i.get('listen_port'))",
            "if not changed:",
            "    print('STATUS=OK exit uuid present'); sys.exit(0)",
            "shutil.copy2(path, bak)",
            "path.write_text(json.dumps(cfg, indent=2)+'\\n')",
            "try:",
            "    subprocess.check_call(['sing-box','check','-c',str(path)])",
            "except subprocess.CalledProcessError:",
            "    shutil.copy2(bak, path)",
            "    print('STATUS=FAIL check restored'); sys.exit(1)",
            "subprocess.check_call(['systemctl','restart','sing-box'])",
            "time.sleep(1)",
            "subprocess.check_call(['systemctl','is-active','sing-box'])",
            "print('STATUS=OK exit uuid ensured')",
        ]
    )
    try:
        out = ssh_py(key, kh, exit_host, ensure)
        print(
            "\n".join(
                ln
                for ln in out.splitlines()
                if not re.search(r"[0-9a-f]{8}-[0-9a-f]{4}-", ln, re.I)
            )[-1200:]
        )
        if "STATUS=OK" not in out:
            print("STATUS=FAIL exit ensure")
            return 1
    except subprocess.CalledProcessError as e:
        print(((e.output or "")[-800:]))
        print("STATUS=FAIL ssh exit")
        return 1

    print("STATUS=OK front-add-exit", nid)
    print("NEXT sync-users then deep-diag SoftProbe front-%s" % nid)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
