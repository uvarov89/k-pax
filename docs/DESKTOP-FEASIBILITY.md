# macOS / Linux feasibility (roadmap P3.4)

Feasibility notes only — **no release claimed**. Windows is already shipped; iOS/Android are primary mobile paths.

## macOS

| Area | Status | Notes |
|------|--------|-------|
| Flutter shell | Feasible | Need signed Developer ID / notarization |
| Tunnel | Feasible via Network Extension / system extension | App Store vs Developer ID paths differ |
| Updates | Must use signed packages + notarized stapling | Align with P1.6 manifest |
| SoftProbe | Same Dart gate as other platforms | Device matrix required |
| Kill switch | NE packet tunnel semantics | Honest limitations like iOS |

**Blockers:** Apple Developer Program access, notarization secrets in CI (Codemagic or Mac runner), NE entitlements review.

## Linux

| Area | Status | Notes |
|------|--------|-------|
| Flutter shell | Feasible (deb/AppImage/flatpak TBD) | Distro matrix is the cost |
| Tunnel | sing-box / tun via capabilities or systemd | Root/polkit UX |
| Updates | Distro packages vs sideload hashes | Cosign optional later |
| SoftProbe | Same Dart gate | |
| Kill switch | nftables/iptables — high risk if wrong | Default off until tested |

**Blockers:** packaging choice, polkit policy, owner approval for support surface.

## Shared gates before any release

1. SoftProbe + Clash (or Linux equivalent) fail-closed Connected.
2. Signed update manifest (P1.6) + platform signature.
3. License/third_party notice pass.
4. Preserve `v1.0.70` mobile/Windows rollback story (desktop is additive).
5. No production mutate solely to “enable desktop.”

## Status

Document only. macOS/Linux builds are not acceptance-complete.
