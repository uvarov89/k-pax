# Emergency ops — phone / ChatGPT operations

Guarded remote admin via GitHub Issues → Actions → `gha` → fixed `kpax-ci` only. **No** public arbitrary-root endpoint. Sudoers stay: `gha ALL=(root) NOPASSWD: /usr/local/lib/kpax-ci/kpax-ci`.

Merging code does not install VPS tools by itself. After review, install/update wrappers with `/kpax wrappers-update` + `CONFIRM: WRAPPERS` (or one-time root `bootstrap_wrappers_on_panel.sh`).

## Commands

### Read-only

| Issue command | Effect |
|---------------|--------|
| `/kpax route-audit target=pl\|de\|fi` | SoftProbe direct + RU + RU2; AUTH UUID/flow vs exit `:443`; CI-E2E front user presence |
| `/kpax route-plan target=pl\|de\|fi` | Same probes + recovery plan when direct OK and a front fails; prints `PLAN_DIGEST` |
| `/kpax diagnose` / `dns-check` / `logs` / `health` / `diag` / `e2e` / `config-get` | Existing deep/read tools |

### Dangerous (CONFIRM + production Environment)

| Issue command | Confirm | Effect |
|---------------|---------|--------|
| `/kpax route-repair target=pl digest=<PLAN_DIGEST>` | `CONFIRM: ROUTEREPAIR` | Copy proven shared service UUID from healthy sibling exit onto target; exact backup + 10m local timer; commit only if direct preserved and ≥1 front recovers |
| `/kpax wrappers-update` | `CONFIRM: WRAPPERS` | Digest-bound install of repo wrappers; optional fleet push |
| `/kpax config …` | `CONFIRM: CONFIGOPS` | Allowlisted patch/apply/rollback/deadman-drill |
| backup / restore-drill / deploy / rollback / dns / node-ops / provider / e2e-maintain | matching `CONFIRM:` | Unchanged |

## Incident order

1. **Audit** (`route-audit` / `diagnose` / `e2e`). Preserve healthy paths. SoftProbe + egress IP — TCP alone is not success.
2. **Backup** before mutate (`backup` or automatic pre-* under `/var/backups/k-pax-ci/`).
3. **Plan** scoped change (`route-plan` / config dry-run). No blind key rotate / full user sync / fleet restart.
4. **Apply** with phone approval + digest binding. Validate; probe direct and each front. If SSH lost after change, rely on deadman / route-repair 10m timer — never treat canceled timer as proof of health.
5. **Verify** after timer window. Record remaining faults honestly (`DEGRADED` ≠ green).

## Verified failures & fixes (2026-11-29)

### PL via RU — missing shared service UUID

- **Symptom:** `AUTH ru-pl MISMATCH` / SoftProbe `ru-pl FAIL`; direct-pl OK (after DNS→1.1.1.1).
- **Cause:** Fronts’ `to-pl` UUID present on DE/FI inbounds, **absent** on PL `:443`.
- **Fix:** `route-ops apply` restored named shared identity from DE → PL (exact backup + timer). Post-fix: `ru-pl OK`.
- **Tooling note:** recovery accepts named identities not present in panel customer DB (historical `kp-*` name prefix alone is not a refuse).

### RU2 Reality — Caddy TLS1.2-only handshake dest

- **Symptom:** SoftProbe to RU2 `reality verification failed`; journals `REALITY: processed invalid connection`; openssl saw TLSv1.2 on front ports.
- **Cause:** `/etc/caddy/Caddyfile` on RU2 locked `tls { protocols tls1.2 tls1.2 }` on `:443` and `:8446`. Reality requires TLS 1.3. Same sing-box keys/binary as RU; nginx on RU allows TLS1.3.
- **Fix:** set `protocols tls1.2 tls1.3`, reload Caddy. Backup: `/var/backups/k-pax-ci/Caddyfile-ru2-pre-*`.
- **Verified:** SoftProbe `ru2-pl` / `ru2-de` / `ru2-fi` OK; DE/FI unchanged.

### PL DNS (prior)

- `dns-local` → `127.0.0.1` without `:53` listener on PL. Prefer patch to `1.1.1.1` via config-ops (see OPS-COMMANDS). Deadman cancel only after verified OK.

## Disaster scenarios (mechanism map)

| Scenario | Mechanism |
|----------|-----------|
| Single VPN exit down | `route-audit` / `diagnose`; provider inventory; manual hoster reboot if needed |
| Inter-node auth (unknown UUID) | `route-plan` → `route-repair` digest-bound |
| DNS / Reality | `dns-check` + config-patch allowlist; RU2 camouflage TLS via Caddyfile (document; no arbitrary root) |
| Bad config update | pre-* backup + deadman / route timer + `config-rollback` |
| SSH lost after change | deadman / route-repair local timer restores exact backup |
| Panel management host loss | encrypted off-box backups + restore-drill; rebuild panel then wrappers-update |
| DB damage | backup/restore-drill isolated; live DB restore needs owner |
| Key compromise | rotate deploy keys / Reality (owner); revoke GitHub env; no secrets in Issues |
| GitHub unavailable | laptop/root SSH fallback (OPS-RUNBOOK); hosting APIs optional |

## Pending / limits

- Hardware VPS reboot: manual (no unrestricted hosting API required).
- Live `singbox`/Reality/Caddy mutate still needs owner confirm except already-approved drills.
- Wrappers-update Actions path verified locally via `kpax-ci wrappers-install`; first phone-approved Actions run after merge confirms end-to-end gateway dispatch.
- Panel-loss full rebuild remains operator-assisted (backups exist; not fully unattended).
