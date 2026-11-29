# Wrappers-update ready pack (PR #77 / Roadmap 29)

**Do not run until owner posts `CONFIRM: WRAPPERS` and approves Environment `production`.**  
Panel `deploy` is a **separate** later stage.

## What changes on install

Only `tools/ci/wrappers` (`kpax-ci` + `scripts/`). Notable script deltas vs production:

- `scripts/analytics.py` — `update_fail_by_error_code`, `update_fail_by_code_and_error`, platform×brand×version (forensic slice of the historical 22 + future codes)
- `scripts/route_ops.py` — `REQUESTED_TARGET` fail-closed correlation (already used by workflow grep)

No panel.py / tariff / auth / subscription schema changes in this pack.

## Precomputed digest (branch tip; rebuild after every wrappers edit)

Local pack from this worktree (LF may differ on Windows vs Actions Linux tarball):

| Field | Value |
|-------|-------|
| Branch / intended `ref=` | `modernization/continue-29-failclosed` → prefer merge SHA on `main` or explicit `ref=<sha>` |
| Local Windows SHA-256 (informational) | `f7948417de4fba713e74c729f19148bf35c0e78bca89b8469f79e43fa12f264e` |
| **Authoritative digest** | Printed by Actions job as `WRAPPERS_DIGEST=…` (Linux `tar`+`sha256sum`). Pass that value as `expected_digest=` |

Always trust the Actions-printed digest, not the Windows local hash, when setting `expected_digest`.

## Install sequence (owner)

1. **Backup** (recommended same window): `/kpax backup` + `CONFIRM: BACKUP` (DB + configs). Wrappers-install also writes `/var/backups/k-pax-ci/wrappers-pre-*.tgz`.
2. Dispatch wrappers-update:
   - Issue: `/kpax wrappers-update ref=<sha> digest=<actions_digest> push_nodes=true` + `CONFIRM: WRAPPERS`
   - Or Actions → **Wrappers update** → `confirm=WRAPPERS`, `ref=`, `expected_digest=`, `push_nodes=true`
3. Phone-approve Environment **production**.
4. Verify job: digest match, `wrappers-install` OK, smoke `diag` tail in workflow.
5. Read-only proof: `/kpax analytics` (must show `update_fail_by_*` sections) and `/kpax route-audit target=de` (must show matching target).

## Rollback

- Prefer previous wrappers tarball under `/var/backups/k-pax-ci/wrappers-pre-*.tgz` re-staged + `wrappers-install --digest <old>`.
- Or re-run wrappers-update with `ref=` pointing at last known-good commit on `main`.
- Panel app rollback is **not** this workflow — use Deploy/Rollback separately if needed.

## Explicit non-goals

- No panel.py deploy in this step.
- No tariff / Family / auth changes.
- No node Reality key mutation.
