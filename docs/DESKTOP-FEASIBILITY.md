# macOS / Linux feasibility (roadmap P3.4 / #29)

**Buildable test version** — Flutter `macos/` and `linux/` shells were generated with `flutter create --platforms=macos,linux .` (2026-11-29). This is **not** a store-ready or SoftProbe-proven desktop release.

Windows remains shipped; iOS/Android are primary mobile paths.

## Buildable test version (current)

| Check | Command | Expect |
|-------|---------|--------|
| Scaffold files | `python tools/desktop/verify_desktop_scaffold.py` | exit 0 |
| Dart desktop module | `dart analyze lib/desktop` or `tools/desktop/smoke_analyze_desktop.ps1` | no issues |
| macOS compile (on Mac) | `flutter build macos --debug` | debug `.app` (owner Mac only) |
| Linux compile (on Linux) | `flutter build linux --debug` | debug bundle (owner Linux only) |

Feature flags and gates live in `lib/desktop/desktop_targets.dart` (`KPAX_*` compile-time flags).

## macOS

| Area | Status | Notes |
|------|--------|-------|
| Flutter shell | **Buildable test** | `macos/Runner` + Xcode project present |
| Tunnel | Feasible via Network Extension / system extension | App Store vs Developer ID paths differ |
| Updates | Must use signed packages + notarized stapling | Align with P1.6 manifest |
| SoftProbe | Same Dart gate as other platforms | **No device matrix on macOS** |
| Kill switch | NE packet tunnel semantics | Honest limitations like iOS |
| TUN | `DesktopTargets.macosTunCapable` — NE required | No in-process TUN in skeleton |

**Blockers:** Apple Developer Program access, notarization secrets in CI (Codemagic or Mac runner), NE entitlements review.

## Linux

| Area | Status | Notes |
|------|--------|-------|
| Flutter shell | **Buildable test** | `linux/runner` CMake scaffold present |
| Tunnel | sing-box / tun via capabilities or systemd | Root/polkit UX |
| Updates | Distro packages vs sideload hashes | Cosign optional later |
| SoftProbe | Same Dart gate | **Unproven on Linux desktop** |
| Kill switch | nftables/iptables — high risk if wrong | Default off until tested |
| TUN | `DesktopTargets.linuxTunCapable` — CAP_NET_ADMIN / helper | Not wired in skeleton |

**Blockers:** packaging choice, polkit policy, owner approval for support surface.

## Shared gates before any release

1. SoftProbe + Clash (or Linux equivalent) fail-closed Connected.
2. Signed update manifest (P1.6) + platform signature.
3. License/third_party notice pass.
4. Preserve `v1.0.70` mobile/Windows rollback story (desktop is additive).
5. No production mutate solely to “enable desktop.”

## Status

macOS/Linux: **buildable-test scaffolds only** — compile/analyze OK; VPN, TUN, and SoftProbe acceptance **not** claimed.