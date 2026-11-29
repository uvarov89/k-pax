# Safe production update plan (stabilization / PR #77)

**Do not execute without owner production approval.** Rollback point: client `v1.0.70`.

## Preconditions

1. PR #77 CI green (Flutter, Android, Windows, CodeQL, server security).
2. Family/Business absent from the merge commit (`subscription_tiers.py` gone; no `KPAX_TIERS_ENABLED`).
3. Commercial invariants unchanged: K-Pax `110` ₽, X-Plm `299` ₽, `TRIAL_DAYS=14`, `DEVICE_LIMIT=2`, referral unchanged.
4. Fresh offline backup of `/var/lib/k-pax/k-pax.db` + `/etc/k-pax/` + sing-box configs on exits/fronts.

## Deployment package (panel)

Default Deploy allowlist companions (must ship together with `panel.py`):

- `panel.py`
- `kpax_templates.py`
- `xplm_templates.py`
- `captcha_security.py`
- `device_security.py`
- `payment_security.py`
- `app_login_security.py`
- `ops_metrics.py`

Also push `tools/ci/wrappers` only via approved `wrappers-update` if route-ops/analytics scripts changed.

## Steps (approved run)

1. **Backup** — `kpax-ci` backup / approved backup workflow; record stamp.
2. **Deploy panel** — workflow `Deploy` with `CONFIRM: DEPLOY`, paths = full companion list, `restart=true`.
3. **Health** — `https://k-pax.space/healthz` and `https://x-plm.online/healthz` → 200.
4. **Brand smoke** — test accounts only:
   - K-Pax: login code, subscription fetch, devices list.
   - X-Plm: email login, subscription fetch (no Telegram).
   - Cross-brand: K-Pax token rejected on X-Plm host and vice versa.
5. **Route matrix** — `/kpax route-audit target=de|fi|pl` (read-only). Record `REQUESTED_TARGET` lines.
6. **BG** — observe only (subscription presence + user `connect_ok` for `bg`); no config change without separate approval.
7. **Telemetry baseline** — run analytics **after** clients with `traffic_confirmed` are in the field; never label pre-fix 7d counters as “after”.

## Automatic rollback triggers

Abort / roll back panel to previous stamp if any of:

- healthz non-200 for either brand for >2 minutes after restart
- auth/subscription smoke fails for either brand
- HTTP 5xx burst on `/app/*` or `/s/*`
- route-audit FAIL for previously OK DE/FI/PL direct

Client rollback: retarget updater / sideload to **`v1.0.70`** assets (tags `v1.0.70*`).

## Explicit non-goals

- No user App Store / Play / public Windows release until acceptance.
- No tariff/price/trial/referral changes.
- No WFP kill switch default-ON until physical leak matrix passes.

---

## E2E route matrix (post-merge / approved run)

Read-only only. Record timestamps; **never** paste pre-fix 7d analytics as “after”.

| Path | Command | Expect |
|------|---------|--------|
| DE direct + RU + RU2 | `/kpax route-audit target=de` | SoftProbe OK; `REQUESTED_TARGET=de` |
| FI direct + RU + RU2 | `/kpax route-audit target=fi` | SoftProbe OK; `REQUESTED_TARGET=fi` |
| PL direct + RU + RU2 | `/kpax route-audit target=pl` | SoftProbe OK; `REQUESTED_TARGET=pl` |
| Fronts+exits SoftProbe | `/kpax e2e` | STATUS=OK for DE/FI/PL (+ fronts) |
| BG | observe only | Docs: `enabled: false`; users still report `connect_ok` bg — **no mutate** |

Baseline telemetry (label **pre**, run id + UTC): analytics before client sideload of PR tip.  
After telemetry (label **post**, separate run id): only after field clients emit new `error_code`s + `traffic_confirmed`. Compare ratios, not absolute historical 22.

## Test builds (no user release)

| Platform | Source | Publish |
|----------|--------|---------|
| Android K-Pax + X-Plm | PR `vpn-build-smoke` artifacts (debug) or `client-build` signed APK | No Play |
| Windows K-Pax + X-Plm | PR smoke unsigned zips | No public Release |
| iOS both brands | Codemagic Internal TestFlight only after explicit approve | No App Store submit |

Rollback client: **`v1.0.70`**.

## update_fail forensics (22 historical)

See `docs/UPDATE-FAIL-FORENSICS.md`. Coarse codes alone are not a fix; finer client codes land with this PR; DB `error` may still recover Android install outcomes after approved `wrappers-update` + analytics.
