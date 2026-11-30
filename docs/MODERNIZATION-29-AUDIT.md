# Modernization #29 — local regression / security audit

**Branch / tip:** `main` @ **`528089f`** (PR #77 merged; Orbit #86 included)  
**Date:** 2026-11-30  
**Rollback:** client **v1.0.70** tags (`v1.0.70`, `v1.0.70-xplm`, `v1.0.70-windows`, `v1.0.70-xplm-windows`)

Status scale (honest): **1–2** = strong in-tree + automated tests · **3–4** = implemented, device/staging gated · **5–6** = partial · **7** = owner/device/money only.

## Continue-request items 1–10

| # | Item | Status | Evidence |
|---|------|--------|----------|
| 1 | WFP Kill Switch fail-closed | **4** | Persistent filters + `HKLM\SOFTWARE\K-Pax\KillSwitch` Armed; `windows/wfp_service/wfp_watchdog_main.cpp` (`KpaxWfpWatchdog`); OnDestroy **does not** clear; Inno `[UninstallRun]` `--uninstall-cleanup`; Dart default OFF; contract tests. Physical crash/sleep/roam matrix = **7**. |
| 2 | PR #72 integration testing | **2** | `test/pr72_integration_test.dart` — DNS Shield + ProSettings, reserve Ed25519 + UUID refusal, TrustRoots, WG gate, kill-switch defaults, SoftProbe/reconnect fakes. |
| 3 | sing-box candidate compat | **3** | `tools/singbox/compat_check.py` + `fixtures/minimal_reality.json` + `docs/SINGBOX-CANDIDATE.md` (1.0.70 semantics). **No** libbox binary bump; SoftProbe on device = **7**. |
| 4 | WireGuard / AmneziaWG | **4** | Client URI/JSON/Clash parse → `TunnelKind.wireguard`/`amneziaWg`; `server/wg_keys.py` + `wg_provision.py` (`KPAX_WG_ENABLED` default off); Dart + Python tests. Engine SoftProbe / live peers = **7**. |
| 5 | macOS / Linux test builds | **3** | `flutter create --platforms=macos,linux` trees present; `lib/desktop/desktop_targets.dart` flags; `tools/desktop/verify_desktop_scaffold.py` + analyze scripts. VPN engine SoftProbe not claimed. |
| 6 | OTel / Prometheus / Grafana | **2** | Compose stack **up locally** (`mock-ops-metrics`, otel-collector, prometheus, grafana, alertmanager on 127.0.0.1). Dashboards + alerts provisioned. `ops_metrics.prometheus_text()`. |
| 7 | k6 isolated load | **2** | `tools/load/k6_localhost.js` + Python fallback; **measured** in `docs/monitoring/k6-localhost-results.md` (5 VU / 15s, p95 ~25 ms, checks 1.0, ~46 RPS). Production/staging panel not targeted. |
| 8 | Backend decomposition | **3** | `privileged_ops.py`, `device_lifecycle.py`, payment `grant_invoice_outcome` double-grant test; prior captcha/payment/device/login modules. `panel.py` not big-bang rewired. Prod CONFIRM deploys = **7**. |
| 9 | Ed25519 key lifecycle | **2** | `docs/ED25519-KEY-LIFECYCLE.md`; leak scan clean; rotate dry-run (pub only); `Ed25519DualRootVerifier`; `.gitignore` `*-ed25519-secrets*.json`. GH Secrets load/rotate = **7**. |
| 10 | Final regression + security audit | **2** | Post-merge 2026-11-30: E2E+route-audit OK; SoftProbe soft-CC + K-Pax-only vault delete + WFP tunnel-exe verified in tree; commercial 14/2/110/299. External auditor = **7**. |

## Commands run

| Command | Result |
|---------|--------|
| `flutter test test/pr72_integration_test.dart test/wfp_kill_switch_contract_test.dart test/ed25519_lifecycle_test.dart` | PASS |
| `flutter test test/wireguard_subscription_parse_test.dart` | PASS (agent) |
| `python -m unittest` (`test_wg_*`, `test_privileged_ops`, `test_device_lifecycle`, `test_payment_security`, ops_metrics) | PASS |
| `python tools/singbox/compat_check.py` | PASS |
| `python tools/security/ed25519_leak_scan.py` | PASS |
| `python tools/security/ed25519_rotate_dry_run.py` | PASS |
| localhost load (`py_localhost_load` / k6 script) | Measured — see k6-localhost-results.md |

## Owner blockers (not closed in repo)

1. Physical WFP / mobile kill-switch leak matrix.
2. libbox bump on candidate + SoftProbe Clash on RU/EU devices.
3. Load Ed25519 SKs into GitHub Secrets; dual-root fleet rotation.
4. Docker Desktop up → `docker compose -f docs/monitoring/compose.otel-prometheus-grafana.yml up` live scrape proof.
5. Production `CONFIRM` (WRAPPERS / OTP / payment).
6. External security review hire.

## Safety

- No unverified client release published from this work.
- No production mutate without Issues `CONFIRM`.
- Working Reality/VLESS paths preserved; WG non-default.
- Rollback: reinstall **v1.0.70**.
