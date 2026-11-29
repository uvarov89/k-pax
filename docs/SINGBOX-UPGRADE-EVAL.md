# sing-box upgrade evaluation (roadmap P1.1)

Candidate planning only. **Do not bump vendored sing-box / libbox without CVE review + SoftProbe proof.**

## Constraints

- Preserve known-good client `v1.0.70` as rollback (tags published).
- Tunnel JSON must remain compatible with 1.0.50/1.0.70 semantics unless a live device proves otherwise (see `.cursor/rules/known-good-client.mdc`).
- Native Android/iOS/Windows binaries and both brands’ subscriptions must be verified.
- External clients (Hiddify) remain a compatibility bar.

## Process

1. Record upstream release notes + CVE IDs under consideration (private triage if sensitive).
2. Open `modernization/singbox-candidate` from main; update `third_party/sing_box` only on that branch.
3. Migrate config in candidate; keep dual-path build flags if needed.
4. SoftProbe + Clash gate on RU device + EU device before any release retarget.
5. Panel `links_for` / front order unchanged unless proven required.

## Status

No sing-box version bump is shipped by this document. Owner must approve candidate testing window.

## Vendored pin (record — do not bump casually)

- Rollback client: **v1.0.70** (operator-confirmed).
- Tunnel JSON semantics: **1.0.50 / 1.0.70** (`tunnel_config.dart`).
- Candidate branch name: `modernization/singbox-candidate` (created from main after CVE notes review).
- WireGuard / AmneziaWG: **non-default** settings only after license/CVE OK; must not break Happ/Hiddify/v2rayN Reality export links.

## Public summary (no exploit detail)

Track upstream sing-box / libbox release notes + CVE IDs in private triage. Public updates on #29 stay high-level (version considered, SoftProbe/Clash gate result, rollback tag).
