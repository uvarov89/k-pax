# Protocol evaluation — pilot criteria (roadmap P3.1)

Owner-approved evaluation only. **No custom cryptography.** Pilots must use maintained upstream implementations (sing-box / platform VPN stacks).

## Current production path

- Primary: VLESS + REALITY (and related transports already shipped).
- Known-good client rollback: `v1.0.70` (do not casually change tunnel JSON semantics).
- External clients (e.g. Hiddify) are a compatibility bar for subscription links.

## Candidates under evaluation (not enabled by default)

| Candidate | Upstream | Fit notes | Pilot gate |
|-----------|----------|-----------|------------|
| WireGuard | Linux/kernel / sing-box | Simple, audited; fingerprintable on hostile networks | Staging only; SoftProbe + leak matrix |
| AmneziaWG | AmneziaWG / compatible stacks | Obfuscation vs plain WG; track CVE/process | Same as WG + maintainership review |
| Existing Reality fronts | Current fleet | Proven for RU path when fronts healthy | Prefer ops health over protocol churn |

## Explicit non-goals

- Homegrown crypto or “custom TLS” forks without upstream.
- Replacing Reality fleet-wide without SoftProbe proof on DE/FI/PL and RU fronts.
- Shipping a pilot as default Auto path without owner sign-off.

## Pilot checklist (when owner authorizes)

1. Candidate branch with config migration; keep `v1.0.70` rollback.
2. Native binaries verified; subscription link parity for both brands + external client.
3. SoftProbe + Clash gate green on at least one physical RU device and one EU device.
4. Document fingerprint/ops risk honestly in release notes.
5. No production mutate without CONFIRM + Environment approval.

## Status (2026-11-30, Roadmap #29 shortened)

**P3.1 WireGuard / AmneziaWG is out of modernization scope.** Staging helpers
`server/wg_keys.py` / `wg_provision.py` and the UI gate stub were removed.
Client subscription parsers may still recognize WG/AWG lines so external-client
exports do not break ingest; they remain **experimental**, hidden from Pro UI
(`isExperimentalUdpTunnel`), and are **not** Auto/connect defaults.

Production path remains **VLESS + REALITY** (and Hysteria2 where already shipped).
