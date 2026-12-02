# Known issues

| ID | Severity | Status | Notes |
|----|----------|--------|-------|
| PL SoftProbe via fronts + direct | High | **Fixed 2026-11-29** | DNS: `dns-local`→`1.1.1.1` (no `:53` on PL). Front UUID: shared service identity missing on PL `:443` — restored from DE via `route-ops apply`. SoftProbe direct/RU/RU2 → PL OK. |
| RU2 front Reality | High | **Fixed 2026-11-29** | Same Reality keys as RU; Caddy `/etc/caddy/Caddyfile` forced `protocols tls1.2 tls1.2` on `:443`/`:8446` → Reality dest could not TLS1.3. Set `tls1.2 tls1.3`, reload. SoftProbe RU2→DE/FI/PL OK. |
| Issues gateway #8–#11 no feedback | High | Fixed in code | Cause: `ops-gateway.yml` redeclared `const core` inside `github-script` → SyntaxError. Rewrite avoids redeclare; adds run URL + dedupe. **Needs fresh Issue verification after push.** |
| E2E used last-active customer UUID | High | Fixed in code | Now dedicated `CI-E2E` + `ensure-e2e-env`. |
| E2E borrowed front PBK/SID for exits | High | Fixed in code | Missing keys → `SKIP_NO_KEYS`. |
| FI individual PBK/SID omitted in env writer | Med | Fixed in code | Writer emits `E2E_FI_PBK/SID` from node config. |
| E2E deleted sing-box fail logs | Med | Fixed in code | Persist under `/var/log/k-pax-ci/e2e/`. |
| HTTP 000 opaque | Med | Fixed in code | HINT + fail log. |
| Egress IP not always checked | Med | Fixed in code | Compare to `E2E_EXPECT_*` when set. |
| PL failure still greened workflow | High | Fixed in code | `PL_PATH=FAIL` ⇒ `STATUS=FAIL`. |
| `deploy.yml`/`rollback.yml` raw sudo | High | Fixed in code | Use `kpax-ci deploy-install` / `rollback`. |
| BG exit SoftProbe/DNS | High | **Fixed 2026-12-02** | Panel→root: `dns-local`→`1.1.1.1` (`server`/`server_port`, not `address`); CI-E2E sync; SoftProbe direct OK. `enabled: true`. |
| BG `gha@` SSH | Med | Open | Health/node-ops direct SSH Permission denied; use panel jump / deep-diag / `remote-dns-fix`. |
| BG RU/RU2 front | Med | In progress | `front-add-exit bg` → `:2446` + relay `28446`; verify SoftProbe front-bg after apply. |
| Cloudflare scoped token | Med | Optional | Until secret set, DNS ops limited. |
| Multi-region E2E vantage | Low | Open | Single panel vantage today. |

## Client

| Item | Notes |
|------|-------|
| Live Android updater | **1.0.84** |
| Known-good rollback | **1.0.70** |
| This task | **No client code / release changes** |
