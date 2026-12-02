# sing-box candidate branch (`modernization/singbox-candidate`)

Use this **before** any device SoftProbe on a bumped libbox. Rollback remains **v1.0.70** tags.

## Compat check (offline)

From repo root:

```text
python tools/singbox/compat_check.py
python tools/singbox/compat_check.py path\to\exported-tunnel.json
```

Validates 1.0.50/1.0.70 tunnel semantics:

- Outbound tags `proxy` + `direct`
- `route.default_domain_resolver` = `dns-direct`
- Route core: `sniff` → `hijack-dns` → private direct → proxy-host/update **direct** → IPv6 `reject`
- DNS: `dns-direct` (local/detour direct) + `dns-remote` (udp 1.1.1.1/detour proxy) for SoftProbe gate
- TUN: `172.19.0.1/30`, MTU 1400 (fixture sample)
- `experimental.clash_api` loopback-only when present

Exit **non-zero** on breakage — do not ship candidate builds green only on unit tests.

## Fixture

`tools/singbox/fixtures/minimal_reality.json` — minimal VLESS+REALITY-shaped JSON aligned with `tunnel_config.dart`.

## Process

1. Branch `modernization/singbox-candidate` from main; touch `third_party/sing_box` only there.
2. Run `compat_check.py` after every tunnel JSON change.
3. SoftProbe + Clash proxy-traffic gate on RU + EU physical devices.
4. Keep panel `links_for` / front order unless proven required (see known-good client rules).
5. No production mutate without CONFIRM + Environment approval.

See also `docs/SINGBOX-UPGRADE-EVAL.md` and `docs/SINGBOX-CVE-TRIAGE.md`.