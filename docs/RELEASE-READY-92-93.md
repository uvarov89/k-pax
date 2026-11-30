# Release / panel deploy readiness — #92 (client) + #93 (panel)

**Do not publish or deploy until owner posts the CONFIRM lines below.**  
Rollback clients: **v1.0.70** tags. Rollback panel: previous `pre-deploy-*` stamp.

## What ships

| Change | Surface | Why |
|--------|---------|-----|
| #92 | Android + Windows clients (both brands) | Trust GitHub release CDN **only after** brand-specific release URL (no CDN-as-initial-URL) |
| #93 | Panel `app_login_security.py` + `panel.py` | Hashed per-IP OTP issue/attempt caps; atomic `consumed_at=0` consume |
| Version pins | Panel updater JSON | Offer **1.0.85** Android / **2.0.2** Windows (both brands) **after** assets exist |

## Compatibility (old clients)

- Numeric versions only increase → old updaters that understand `/app/windows|android` still work.
- Clients already ≥ offered version get `current` (not a fail).
- Auth tokens / subscriptions / `DEVICE_LIMIT=2` / trial 14 / prices **unchanged**.
- #93 only adds IP caps; login proof model unchanged. Empty `ip_hash` skips IP caps (backward compatible).

## Security of CDN redirects

- Initial URL must be brand host `/download/*` **or** `github.com/uvarov89/k-pax/releases/download/…` with brand filename prefix.
- CDN hosts allowed only after that hop: `release-assets.githubusercontent.com` / `objects.githubusercontent.com` under `/github-production-release-asset…`.
- Cross-brand EXE/APK rejected (K-Pax ↔ X-Plm). Covered by unit tests.
- Live proof (2026-11-30): current `v1.0.81` EXE / `v1.0.84` APK (K-Pax + X-Plm) all `302 → release-assets.githubusercontent.com/github-production-release-asset… → 200`. CDN is never a trusted *initial* URL.

## Verification evidence (prep, no public publish)

| Gate | Result |
|------|--------|
| Unsigned `client-build` [46367319086](https://github.com/uvarov89/k-pax/actions/runs/46367319086) | success — kpax+xplm Windows test zips + debug APKs |
| `flutter test` update CDN (both brands) + SoftProbe/Reconnect/Reserve/brand vault | PASS |
| `python tools/singbox/compat_check.py` | OK (no libbox bump) |
| `unittest` `test_app_login_*` (#93) | PASS (K-Pax + X-Plm) |
| Live updater JSON | still **1.0.81** Win / **1.0.84** Android (do not retarget until assets HEAD 200) |
| New asset tags `v1.0.85*` / `v2.0.2*` | HEAD **404** until owner publish |

## Independent brand gates

| Brand | Android artifact | Windows artifact | Update JSON |
|-------|------------------|------------------|-------------|
| K-Pax | `K-Pax-1.0.85.apk` | `K-Pax-Setup-2.0.2.exe` | `k-pax.space/app/*` |
| X-Plm | `X-Plm-1.0.85.apk` | `X-Plm-Setup-2.0.2.exe` | `x-plm.online/app/*` |

Cert check: Android signing SHA-256 must match previous 1.0.84 APKs before upload.

## sing-box

- **No libbox bump** in this package. `python tools/singbox/compat_check.py` OK on 1.0.50/1.0.70 semantics.
- CVE triage: `docs/SINGBOX-CVE-TRIAGE.md` (candidate branch only for binary bumps).

## Ordered execution (owner)

### A — Client builds (no panel retarget yet)

```text
# Android (both brands), local signing:
powershell -File scripts/publish-android-1.0.85.ps1
# After review:
powershell -File scripts/publish-android-1.0.85.ps1 -Publish

# Windows: bump already in pubspec 2.0.2+202; build/sign installers via existing Inno flow
# Tags: v2.0.2-windows , v2.0.2-xplm-windows (pubspec 2.0.2+202)
```


Or CI: `client-build` `targets=android-and-windows` `signed_android=true` (Environment production) → manual release upload.

### B — Panel deploy #93 + version pins (only after A assets HEAD 200)

```text
/kpax backup
CONFIRM: BACKUP

/kpax deploy paths=panel.py,kpax_templates.py,xplm_templates.py,captcha_security.py,device_security.py,payment_security.py,app_login_security.py,ops_metrics.py restart=true
CONFIRM: DEPLOY
```

### C — Post-checks

1. `curl -sS https://k-pax.space/healthz` and `https://x-plm.online/healthz` → 200  
2. `curl -sS https://k-pax.space/app/windows` → `"version": "2.0.2"` + existing asset URL  
3. Same for android `1.0.85` and X-Plm hosts  
4. `/kpax health` · `/kpax e2e` · route-audit de/fi/pl  
5. Brand smoke: K-Pax login + sub; X-Plm login + sub; cross-brand token refuse  
6. Analytics label **post-1.0.85** (do not reuse pre-fix 7d slice)

### Rollback

- Panel: `/kpax rollback` to pre-deploy stamp  
- Clients: retarget updater to previous assets / sideload **v1.0.70**

## CONFIRM cards (copy when ready)

```text
CONFIRM: BACKUP
```

```text
/kpax deploy paths=panel.py,kpax_templates.py,xplm_templates.py,captcha_security.py,device_security.py,payment_security.py,app_login_security.py,ops_metrics.py restart=true
CONFIRM: DEPLOY
```

Public GitHub Release / Play / App Store submit remain separate owner decisions after Internal/sideload proof.
