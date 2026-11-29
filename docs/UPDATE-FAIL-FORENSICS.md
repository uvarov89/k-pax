# update_fail forensics (22 events, 7d window ending 2026-11-29)

**Source:** Actions analytics run [46268440537](https://github.com/uvarov89/k-pax/actions/runs/46268440537) (`lookback=7d`, `STATUS=OK`).  
**Not post-fix data.** Do not re-label this table as results after PR #77.

## What the 22 rows can and cannot prove

At the time those events were emitted, field clients (main / ≤1.0.84) only logged three `error_code` values:

| Code (stored) | Call site | What actually failed | Extra `error` column |
|---------------|-----------|----------------------|----------------------|
| `update_check` | Android/Windows update prompt on `unavailable` | Manifest fetch / parse / trust / HTTP / timeout / wrong platform — **collapsed** | empty |
| `update_download` | Download returned null file | HTTP non-2xx, untrusted host, too-small body, network, timeout, (Android) non-APK — **collapsed** | empty |
| `update_install` | Apply step | Android: installer channel `outcome` (e.g. `need_permission`); Windows: setup launch failed | Android: **outcome string**; Windows: empty |

The analytics wrapper on production at that run did **not** print `error_code` or `error` breakdowns — only the aggregate `update_fail 22`. Therefore the 22 cannot be split from the published artifact alone.

The SQLite rows still exist on the panel DB (`client_events`). After an approved `wrappers-update` that ships the PR analytics script, a read-only `/kpax analytics` will print:

- `update_fail_by_error_code`
- `update_fail_by_code_and_error` ← recovers Android install outcomes from historical `error`
- `update_fail_by_platform_brand_version`

That is the only honest way to attribute the existing 22 without inventing HTTP statuses that were never stored.

## Code-path root causes (instrumentation fix in PR #77)

PR tip emits specific codes instead of collapsing:

- Check: `update_check_http_<status>`, `update_check_network`, `update_check_timeout`, `update_check_parse`, `update_check_untrusted_or_malformed`, `update_check_unsupported_platform`
- Download: `update_download_http_<status>`, `update_download_untrusted`, `update_download_too_small`, `update_download_not_apk`, `update_download_network`, `update_download_timeout`
- Install: `update_install_need_permission`, `update_install_channel_error`, `update_install_<outcome>`, `update_install_launch_failed`

**Elimination** of a class requires a post-sideload analytics window showing that class trending down — not renaming the old 22.

## Operational hypotheses (unproven until DB slice)

1. **Android install permission** — most likely recoverable subset: historical `update_install` + `error=need_permission`.
2. **Check/download network or CDN/GitHub asset reachability from RU** — possible for `update_check`/`update_download`, but HTTP status was not stored; do not claim 403 vs timeout without the new codes.
3. **Windows setup launch** — `update_install` with empty error on Windows path.

## Required next ops (owner-approved)

1. `wrappers-update` for `tools/ci/wrappers/scripts/analytics.py` (CONFIRM).
2. `/kpax analytics` → archive artifact as **pre-client-sideload forensic**.
3. Sideload PR tip test builds → wait ≥24h field window → second analytics as **post** (new codes only).
