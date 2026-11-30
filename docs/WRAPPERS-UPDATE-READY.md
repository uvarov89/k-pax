# Wrappers-update ready pack (Roadmap 29 / post PR #77)

**Status 2026-11-30:** tip wrappers installed (`6dce21f`, digest-bound + `sha256` sidecar + `wrappers-pre-*` backup). Post-checks: health OK, E2E `RU_RU2_DISTINGUISHED=OK`, analytics OK. Panel `deploy` remains a **separate** later stage.

## What changes on install

Only `tools/ci/wrappers` (`kpax-ci` + `scripts/`). Deltas vs older production wrappers:

- `scripts/analytics.py` — `update_fail_by_error_code`, `update_fail_by_code_and_error`, platform×brand×version
- `scripts/route_ops.py` — `REQUESTED_TARGET` fail-closed correlation

No `panel.py` / tariff / auth / subscription schema changes in this pack.

## Digest + signature + backup + rollback

| Control | Mechanism |
|---------|-----------|
| **Digest** | Actions builds `wrappers.tgz`, prints `WRAPPERS_DIGEST=…`, optional `expected_digest=` must match. Install refuses mismatch. |
| **Layout** | Offline `tools/ci/wrappers_pack_validate.sh` + on-panel refuse unexpected top-level entries. |
| **Signature** | Sidecar `${tarball}.sig` supported by `server/wrappers_sign.py` (`require_signature_or_env`). Live `wrappers_install.sh` is **digest-bound** today; unsigned escape hatch `KPAX_WRAPPERS_ALLOW_UNSIGNED=1` is for drills only. Prefer attaching `.sig` when Cosign/SK available; do not block digest-confirmed install if panel does not yet enforce `.sig`. |
| **Backup** | Install writes `/var/backups/k-pax-ci/wrappers-pre-<UTC>.tgz` before replacing `/usr/local/lib/kpax-ci`. Recommended same window: `/kpax backup` + `CONFIRM: BACKUP`. |
| **Rollback** | Re-stage previous `wrappers-pre-*.tgz` + `wrappers-install --digest <old>`; or re-run wrappers-update with `ref=` last-known-good. Does **not** roll back `panel.py`. |
| **Sudoers** | Rewrites fixed `gha NOPASSWD: /usr/local/lib/kpax-ci/kpax-ci` only — never widens. |

### Precomputed digest (informational — Actions is authoritative)

| Field | Value |
|-------|-------|
| Intended `ref=` | `main` tip (wrappers tree unchanged since `528089f`; use `ref=main` or explicit SHA) |
| Local Git-Bash pack SHA-256 | `ed41f1d0571b5c1652b835c5d8a8c8021e38bf1745997d23b446cb5b25164dbe` |
| Validate | `bash tools/ci/_pack_wrappers_digest.sh` → `STATUS=OK` |
| **Use at install** | Digest printed by the Wrappers update Actions job (`WRAPPERS_DIGEST=…`) |

mtime/uid in `tar` can differ across machines — always prefer the Actions digest for `expected_digest=` / Issue `digest=`.

## Owner confirm card (copy/paste)

```text
/kpax wrappers-update ref=528089f push_nodes=true
CONFIRM: WRAPPERS
```

Optional after Actions prints digest:

```text
/kpax wrappers-update ref=528089f digest=<WRAPPERS_DIGEST from job log> push_nodes=true
CONFIRM: WRAPPERS
```

Then phone-approve Environment **production**.

### After success (read-only proof)

1. `/kpax analytics` — must print `update_fail_by_error_code` / `update_fail_by_code_and_error` (historical 22 slice + platforms). Label artifact **post-wrappers**, not “post-client-release”.
2. `/kpax route-audit target=de` — matching target SoftProbe OK.
3. `/kpax health` / `/kpax e2e` as needed.

## Explicit non-goals

- No panel.py deploy in this step.
- No tariff / Family / auth changes.
- No node Reality key mutation.
- No public client release.
