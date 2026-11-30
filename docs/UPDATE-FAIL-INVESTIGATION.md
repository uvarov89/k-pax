# update_check / update_download investigation (2026-11-30)

Evidence from live endpoints + panel analytics (7d). No panel deploy performed.

## Live endpoints (production)

| Endpoint | Result |
|----------|--------|
| `https://k-pax.space/app/windows` | 200 JSON `version=1.0.81` → `…/v1.0.81-windows/K-Pax-Setup-1.0.81.exe` |
| `https://k-pax.space/app/android` | 200 JSON `version=1.0.84` → `…/v1.0.84/K-Pax-1.0.84.apk` |
| `https://x-plm.online/app/windows` | 200 JSON `1.0.81` X-Plm setup |
| `https://x-plm.online/app/android` | 200 JSON `1.0.84` X-Plm APK |
| `/download/windows` / `/download/android` | 302 to matching GitHub assets |
| TLS (`ssl_verify_result=0`) | OK for k-pax.space and github.com |
| Asset range GET (1 KiB) | 206 OK for APK 1.0.84 and Win setup 1.0.81 |

**Note:** repo `panel.py` tip pins Windows **2.0.1**, but **live panel still serves 1.0.81**. Aligning requires approved panel deploy (not done here).

## Analytics (7d, post-wrappers)

- `update_fail` ×22: `update_download` 12 · `update_check` 10
- `error` field empty on historical rows (coarse codes from older clients / generic catch)
- Platforms: mostly Android 1.0.73–1.0.84; some Windows

## Root causes

1. **Windows CDN redirect trust gap (code bug, fixed in-tree):** Android already accepts `release-assets.githubusercontent.com` / `objects.githubusercontent.com` after a trusted GitHub release URL. Windows checked only the *final* URI via `isTrustedWindowsSetupBinaryUrl`, which rejects the CDN host → `update_download_untrusted` / failed install path. Live curl shows GitHub EXE redirects to `release-assets.githubusercontent.com`.
2. **Coarse telemetry:** older builds logged only `update_check` / `update_download`. Finer codes exist in current tree; generic `catch` now records `update_*_${runtimeType}` and TLS handshake distinctly (no secrets).
3. **Not missing assets:** live-pinned release files exist and are readable (206 range). DNS/TLS to panel update JSON OK from this probe host.
4. **Old clients vs offered version:** clients already on ≥ offered version correctly get “current” (not a fail). Fails are unavailable check or failed download among clients that still need an update (or transient network / Always-on VPN edge cases covered by `withUpdateNetworkRetry`).

## Actions

- Client fix: Windows redirect-chain parity with Android (#92 on main).
- Release prep: Android **1.0.85** / Windows K-Pax **2.0.2** / X-Plm Win **1.0.82** — see `docs/RELEASE-READY-92-93.md` (assets + CONFIRM before panel retarget).
- Panel #93 (IP OTP caps) ships with same deploy after assets exist.
- Public client release needed before finer `error_code` dominates analytics.
