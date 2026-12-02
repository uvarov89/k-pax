#!/usr/bin/env python3
"""Validate tunnel JSON against v1.0.70 / 1.0.50 semantics (roadmap #29).

Exit 0 when shapes match known-good client rules; non-zero on breakage.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any


def _err(msg: str) -> None:
    print(f"compat_check: FAIL: {msg}", file=sys.stderr)


def _tags(outbounds: list[dict[str, Any]]) -> set[str]:
    return {str(o.get("tag")) for o in outbounds if isinstance(o, dict) and o.get("tag")}


def validate_tunnel(doc: dict[str, Any], *, proxy_host: str = "") -> list[str]:
    errors: list[str] = []

    outbounds = doc.get("outbounds")
    if not isinstance(outbounds, list) or len(outbounds) < 2:
        errors.append("outbounds must list proxy + direct")
    else:
        tags = _tags(outbounds)
        if "proxy" not in tags:
            errors.append("missing outbound tag proxy")
        if "direct" not in tags:
            errors.append("missing outbound tag direct")

    dns = doc.get("dns")
    if not isinstance(dns, dict):
        errors.append("dns object required")
    else:
        servers = dns.get("servers")
        if not isinstance(servers, list):
            errors.append("dns.servers required")
        else:
            has_direct = any(
                isinstance(s, dict)
                and s.get("tag") == "dns-direct"
                and s.get("type") == "local"
                and s.get("detour") == "direct"
                for s in servers
            )
            has_remote = any(
                isinstance(s, dict)
                and s.get("tag") == "dns-remote"
                and s.get("type") == "udp"
                and s.get("server") == "1.1.1.1"
                and s.get("detour") == "proxy"
                for s in servers
            )
            if not has_direct:
                errors.append("dns-direct local/detour direct missing (SoftProbe path)")
            if not has_remote:
                errors.append("dns-remote udp/1.1.1.1/detour proxy missing")

    route = doc.get("route")
    if not isinstance(route, dict):
        errors.append("route object required")
    else:
        if route.get("default_domain_resolver") != "dns-direct":
            errors.append("route.default_domain_resolver must be dns-direct")
        rules = route.get("rules")
        if not isinstance(rules, list) or not rules:
            errors.append("route.rules required")
        else:
            if rules[0].get("action") != "sniff":
                errors.append("first route rule must be sniff (1.0.50)")
            has_hijack = any(
                isinstance(r, dict) and r.get("protocol") == "dns" and r.get("action") == "hijack-dns"
                for r in rules
            )
            if not has_hijack:
                errors.append("hijack-dns rule missing (SoftProbe DNS)")
            has_v6_reject = any(
                isinstance(r, dict) and r.get("ip_version") == 6 and r.get("action") == "reject"
                for r in rules
            )
            if not has_v6_reject:
                errors.append("ipv6 reject rule missing")
            host = (proxy_host or "").strip()
            direct_rules = [
                r
                for r in rules
                if isinstance(r, dict)
                and r.get("action") == "route"
                and r.get("outbound") == "direct"
                and ("domain" in r or "ip_cidr" in r)
            ]
            if not direct_rules:
                errors.append("proxy-host / update direct route missing")
            elif host and not host.replace(".", "").isdigit():
                domain_lists = []
                for r in direct_rules:
                    domain_lists.extend(r.get("domain") or [])
                if host not in domain_lists:
                    errors.append(f"proxy host {host!r} not routed direct")

    inbounds = doc.get("inbounds")
    if isinstance(inbounds, list) and inbounds:
        tun = inbounds[0]
        if isinstance(tun, dict):
            if tun.get("type") != "tun":
                errors.append("primary inbound must be tun")
            addrs = tun.get("address") or []
            if "172.19.0.1/30" not in addrs:
                errors.append("tun address must stay 172.19.0.1/30 (known-good)")

    exp = doc.get("experimental")
    if exp is not None:
        clash = exp.get("clash_api") if isinstance(exp, dict) else None
        if clash is None or not str(clash.get("external_controller", "")).startswith("127.0.0.1"):
            errors.append("experimental.clash_api must be loopback-only when present")

    return errors


def main(argv: list[str]) -> int:
    root = Path(__file__).resolve().parent
    paths = [Path(p) for p in argv[1:]] if len(argv) > 1 else [root / "fixtures" / "minimal_reality.json"]
    failed = False
    for path in paths:
        try:
            doc = json.loads(path.read_text(encoding="utf-8"))
        except OSError as e:
            _err(f"{path}: {e}")
            failed = True
            continue
        except json.JSONDecodeError as e:
            _err(f"{path}: invalid json: {e}")
            failed = True
            continue
        if not isinstance(doc, dict):
            _err(f"{path}: root must be object")
            failed = True
            continue
        host = "front.example"
        for ob in doc.get("outbounds") or []:
            if isinstance(ob, dict) and ob.get("tag") == "proxy":
                host = str(ob.get("server") or host)
        errs = validate_tunnel(doc, proxy_host=host)
        if errs:
            failed = True
            for e in errs:
                _err(f"{path.name}: {e}")
        else:
            print(f"compat_check: OK {path}")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))