# Handoff for next AI agent (K-Pax / X-Plm)

**Date:** 2026-11-29  
**Operator language:** Russian  
**Repo:** [uvarov89/k-pax](https://github.com/uvarov89/k-pax)  
**Site frontend:** not in this repo.

## Doc map

| Doc | Purpose |
|-----|---------|
| [INFRASTRUCTURE.md](INFRASTRUCTURE.md) | Inventory + diagram |
| [OPS-COMMANDS.md](OPS-COMMANDS.md) | `/kpax` + `kpax-ci` |
| [EMERGENCY-OPS.md](EMERGENCY-OPS.md) | Route repair + DR map + verified PL/RU2 fixes |
| [DIAGNOSTICS.md](DIAGNOSTICS.md) | Outage order + E2E layers |
| [DISASTER-RECOVERY.md](DISASTER-RECOVERY.md) | Backup / rebuild / phone approve |
| [OPS-PROVIDER-APIS.md](OPS-PROVIDER-APIS.md) | Cloudflare / RuVDS / phone fallbacks |
| [KNOWN-ISSUES.md](KNOWN-ISSUES.md) | Open defects |
| [ACCEPTANCE-TESTS.md](ACCEPTANCE-TESTS.md) | VERIFIED matrix + run links |
| [OPS-RUNBOOK.md](OPS-RUNBOOK.md) | Human SSH detail |

## Access

| Access | You |
|--------|-----|
| GitHub code / Actions logs / Issues gateway | Yes |
| Direct SSH / Cursor laptop | Do not rely on it for routine ops |
| Secrets in chat | **Never** |
| Live VPN config | Only with owner CONFIRM + production approval |
| Mutate workflows | Need `CONFIRM:` + phone Environment **production** approve |
| Tooling self-update | `/kpax wrappers-update` + `CONFIRM: WRAPPERS` |

## ChatGPT phone path

Read-only:

```text
/kpax health
/kpax diag panel,de,fi,pl,ru,ru2
/kpax diagnose targets=pl
/kpax e2e
/kpax config-get kind=singbox targets=panel,de,fi,pl,ru,ru2
/kpax route-audit target=pl
/kpax route-plan target=pl
```

Mutate (same message includes CONFIRM; then approve in GitHub mobile):

```text
/kpax route-repair target=pl digest=<PLAN_DIGEST>
CONFIRM: ROUTEREPAIR

/kpax wrappers-update
CONFIRM: WRAPPERS

/kpax backup
CONFIRM: BACKUP

/kpax restore-drill
CONFIRM: RESTOREDRILL

/kpax config action=deadman-drill kind=ci-drill targets=panel
CONFIRM: CONFIGOPS
```

**Config fix loop:** `config-get` → dry-run patch/apply → digest-bound real apply + deadman → e2e → rollback if bad.

**Route fix loop:** `route-audit` → `route-plan` → owner approves `route-repair` with exact `PLAN_DIGEST`.

## Fleet (2026-11-29 SoftProbe)

| ID | IP | Role | Status |
|----|-----|------|--------|
| panel | 77.221.154.107 | panel + relay + Caddy | OK |
| de / fi / pl | 31.77.116.51 / 144.31.169.6 / 2.26.225.213 | exits | SoftProbe OK direct + RU + RU2 |
| ru / ru2 | 195.133.45.167 / 152.228.112.142 | fronts | OK (RU2 Caddy TLS1.3 fixed) |
| bg | 79.124.7.111 | SoftProbe direct OK (2026-12-02); no RU front; `gha@` SSH denied | panel→root |
| xplm | 45.133.209.80 | brand edge | — |

## Architecture short

Service bugs → `server/` / fronts / relay. Client bugs → `lib/`.  
`gha` sudo → **only** `/usr/local/lib/kpax-ci/kpax-ci` (never widen).

## Operator secrets

| Secret | Purpose |
|--------|---------|
| `CLOUDFLARE_API_TOKEN` + `CLOUDFLARE_ZONE_ID_KPAX` | DNS ops |
| `RUVDS_API_TOKEN` + optional `RUVDS_SERVER_IDS` | Optional; hardware reboot is manual |
| Already present | `KPAX_DEPLOY_*`, `KPAX_BACKUP_PASSPHRASE`, `KPAX_OPS_ALLOWLIST` |

## Immediate priorities

1. Merge/push this emergency-ops + wrappers-update branch; phone-approve one `wrappers-update` + one `route-audit` via Issues to lock Actions evidence links.
2. Prefer `kind=ci-drill` for config-ops acceptance; live VPN kinds only with explicit agree.
3. Keep acceptance matrix in ACCEPTANCE-TESTS.md current.
