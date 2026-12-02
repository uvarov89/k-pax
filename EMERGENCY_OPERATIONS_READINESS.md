# Emergency Operations Readiness — K-Pax / X-Plm

Дата инвентаризации: 2026-11-18.  
Источник: репозиторий `C:\GitHub\antirkn_vpn` (GitHub `uvarov89/k-pax`), `docs/OPS-RUNBOOK.md`, workflows, `server/*`, локальные артефакты.  
**Секретные значения сюда не записываются** — только имена, пути, наличие fingerprints.

Связанный sidecar (agent store, не в git): `SECRET_INVENTORY_REFERENCES.md`.

---

## Fingerprint (Android signing) — VERIFIED

| Item | Value |
|------|--------|
| Public cert SHA-256 | `4523e7d0220ae8709a34160aa3f604b411cd85ce35c978f78a9aa357df8885ec` |
| Local keystore | `android/app/upload-keystore.jks` + `android/key.properties` (локально, gitignored) |
| Alias (name only) | `upload` |
| MATCH | local K-Pax/X-Plm **1.0.73** и **1.0.68** APK; published GitHub `v1.0.73` + `v1.0.73-xplm` APK; **CI dry-run** run `44321733688` (kpax+xplm release APKs) |
| Brands | K-Pax и X-Plm используют **один и тот же** signing cert |
| Windows | `K-Pax-Setup-1.0.73.exe` / `X-Plm-Setup-1.0.73.exe` — Authenticode **NotSigned** локально |

---

## 1. Что уже работает

- **Продукт в проде:** панель K-Pax (`k-pax.space` / `sub.k-pax.space`), edge X-Plm (`x-plm.online`), exit DE/FI/BG, РФ-фронты `ru`/`ru2`, CDN front `cdn.k-pax.space` (документировано в `docs/OPS-RUNBOOK.md`).
- **Клиентские релизы:** Android APK и Windows EXE публикуются на GitHub Releases (`uvarov89/k-pax`); панель отдаёт updater JSON через константы `ANDROID_APP_*` / `WINDOWS_APP_*` / `XPLM_*` в `server/panel.py` (на момент проверки кода — **1.0.73** asset URL).
- **Локальная подпись Android:** keystore + `key.properties` на машине владельца; скрипты `scripts/publish-android-*.ps1` собирают flavors `kpaxDirect` / `xplmDirect` и сверяют cert с предыдущим релизом.
- **CI smoke (без прод-секретов):**  
  - `vpn-build-smoke.yml` — debug Android + Windows compile (не production-signed)  
  - `vpn-candidate-checks.yml` — analyze/unit tests  
  - `singbox-config-smoke.yml` — native sing-box config check  
  - `android-update-regression.yml` — updater tests  
  Permissions: `contents: read`.
- **One-shot publish workflow:** `publish-1-0-58.yml` (ветка `release/v1.0.58`) — умеет подписывать Android из GitHub Secrets и публиковать Windows **без** Authenticode; `permissions: contents: write`.
- **iOS:** Codemagic workflows `ios-testflight` / `ios-testflight-xplm`, integration `app_store_connect: kpax`, env group `code_signing` (`CERTIFICATE_PRIVATE_KEY`).
- **Серверный бэкап/watch (код в репо):** `k-pax-backup.{service,timer}`, `k-pax-watch.{service,timer}`, `x-plm-backup` / `x-plm-pull`, `k-pax-limit.service`, `k-pax.service`.
- **SSH с ПК владельца:** ключ `~\.ssh\k-pax_ed25519`, Host aliases `kpax`, `xplm`, `kpax-de`, `kpax-fi`, `kpax-bg` (+ ru в runbook).

---

## 2. Какие доступы имеются

| Доступ | Где | Статус |
|--------|-----|--------|
| Git repo (локально) | `C:\GitHub\antirkn_vpn` | YES |
| GitHub repo releases URL | `https://github.com/uvarov89/k-pax` | публичные APK/EXE доступны для скачивания |
| `gh` CLI auth (этот агент / session) | keyring | **YES** (`uvarov89`; scopes repo+workflow+read:org+gist) |
| Android upload keystore | `android/app/upload-keystore.jks` | YES (локально, gitignored) |
| Android signing props | `android/key.properties` | YES (локально; ключи имён: `storePassword`, `keyPassword`, `keyAlias`, `storeFile`) |
| SSH ops key | `~\.ssh\k-pax_ed25519` (+ `.pub`, `config`, `known_hosts`) | YES на ПК владельца |
| Panel/node secrets | `/etc/k-pax/config.json`, `/etc/k-pax/id_ed25519`, `/etc/k-pax/backup.pass`, … | documented; live presence **не проверялась** (no SSH this pass) |
| Codemagic + ASC | integration name `kpax`, group `code_signing` | documented; наличие ключей в UI Codemagic = **UNKNOWN** без входа |
| Windows Authenticode / PFX / Azure Trusted Signing | — | **NOT FOUND** в репо; установщики NotSigned |
| GitHub Actions Android secrets (имена в workflow) | см. §3–4 | наличие в org/repo = **UNKNOWN** без `gh` |

---

## 3. Какие секреты отсутствуют (только названия)

Отсутствуют **для удалённой (phone / CI) аварийной работы**, либо наличие UNKNOWN:

### GitHub Actions (нужны для remote Android publish; presence UNKNOWN)

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_STORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

### Не заведены в workflows вообще (нужны для design ниже)

- Deploy SSH: `KPAX_SSH_PRIVATE_KEY`, `KPAX_SSH_KNOWN_HOSTS` (или эквивалент)
- Windows signing: `WINDOWS_PFX_BASE64`, `WINDOWS_PFX_PASSWORD` **или** Azure Trusted Signing (`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_CLIENT_SECRET`, `AZURE_TRUSTED_SIGNING_*`)
- Optional ops: bot/deploy token с `contents:write` beyond `github.token` если Environments/approval требуют PAT
- Production Environment reviewers / required reviewers — **UNKNOWN** (Environments не инвентаризированы)

### Не на CI / не удалённо доступны (живут только на ПК или на серверах)

- Локальный keystore binary + `key.properties` values (есть на ПК; **не** в git)
- SSH private key владельца (`k-pax_ed25519`) — только на ПК
- Apple: ASC `.p8`, Key ID, Issuer ID, Team ID, Apple ID / app-specific password / 2FA
- Codemagic secure: `CERTIFICATE_PRIVATE_KEY` (и прочие в группе `code_signing`)
- На серверах (имена): `admin` password material, `platega_secret`, `telegram_bot_token`, `telegram_restore_token`, `ss_ws_secret`, `limit_secret`, `backup.pass`, `xplm-backup.pass` / `/etc/x-plm/backup.pass`, Reality keys в `/var/lib/k-pax-ru/reality.env`

### Windows code signing material

- Любой `.pfx` / `.p12` / Azure Trusted Signing account — **отсутствует** в `windows/`, `scripts/`, `docs/`

---

## 4. Какие разрешения нужны GitHub Actions

Текущее vs целевое для remote CI/CD:

| Capability | Сейчас | Для полного remote pipeline |
|------------|--------|-----------------------------|
| `contents: read` | smoke/candidate workflows | Test / Build |
| `contents: write` | только `publish-1-0-58.yml` | Sign+Release (create/upload release assets) |
| Secrets read | Android 4 secrets в publish workflow | + Windows signing + SSH deploy secrets |
| `id-token: write` | нет | если OIDC → cloud signing / deploy |
| Environments | не используются в yaml | **`production`** с **required reviewers** (approval) для Sign/Release/Deploy |
| `actions: write` / `workflows` | нет | не нужно для обычного release |
| Codemagic (вне GHA) | ASC integration `kpax` | iOS TestFlight остаётся на Codemagic, не на GHA |

Минимальный набор permissions для job «publish Android+Windows»:

```yaml
permissions:
  contents: write   # gh release create/upload
# + environment: production (manual approval)
```

Deploy-to-panel job дополнительно: доступ к secret SSH key (не elevates GitHub perms beyond secrets).

---

## 5. Как устроены серверы

По `docs/OPS-RUNBOOK.md` + unit-файлы в `server/`:

| Role | Host alias / IP (public) | Компоненты |
|------|--------------------------|------------|
| Panel + Caddy | `kpax` → `77.221.154.107` | `k-pax.service` → `panel.py` на `127.0.0.1:8787`; Caddy → `k-pax.space` / `sub.k-pax.space`; config `/etc/k-pax/config.json`; DB `/var/lib/k-pax/k-pax.db` |
| Exit DE | `kpax-de` → `31.77.116.51` | sing-box / xray; `k-pax-limit`; `k-pax-watch` |
| Exit FI | `kpax-fi` → `144.31.169.6` | то же |
| Exit BG | `kpax-bg` → `79.124.7.111` | то же |
| X-Plm edge | `xplm` → `45.133.209.80` | Caddy → origin panel IP (не через CF hostname) |
| RU front 1 | `kpax-ru` → `195.133.45.167` | Reality front; SSH с ноутбука может быть закрыт — управление с `kpax` |
| RU front 2 | `kpax-ru2` → `152.228.112.142` | то же |

Потоки:

- Панель пушит пользователей на ноды по SSH (`ssh_key` / `/etc/k-pax/id_ed25519`).
- Ночи: maintenance на exits; `k-pax-backup` шифрует БД (`backup.pass`) и кладёт на exits `/var/backups/k-pax`.
- Watch с exits проверяет сайт/sub/почту → Telegram (`/etc/k-pax-watch.json`).
- Limit agent: Bearer `limit_secret` → `/internal/sessions` (прямой IP панели, не CF).
- Updater: клиенты читают `/app/android` и `/app/windows`; версии **зашиты в `panel.py`** — после GitHub Release нужен деплой обновлённого `panel.py` (или правка констант на сервере).

Деплой панели сегодня: `scp` с Windows + `systemctl restart k-pax` (runbook). **Нет** GitHub Actions deploy.

---

## 6. Что необходимо для удалённой публикации Android и Windows

### Android (remote)

1. Залить в GitHub Secrets (repo `uvarov89/k-pax`):  
   `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`  
   (тот же cert, SHA-256 выше — иначе CI откажется при compare со старым APK).
2. Обобщить `publish-1-0-58.yml` → параметризованный `workflow_dispatch` (версия из `pubspec` / input), не завязанный на ветку `release/v1.0.58`.
3. Job: Flutter build `--flavor kpaxDirect|xplmDirect` → `apksigner` cert match → `gh release create` tags `vX.Y.Z` / `vX.Y.Z-xplm`.
4. После релиза: обновить `ANDROID_APP_*` / `XPLM_ANDROID_*` в `panel.py` и задеплоить панель (иначе клиенты не увидят update).
5. Phone: `workflow_dispatch` через GitHub mobile + approval на Environment `production`.

### Windows (remote)

1. Сейчас CI собирает Inno Setup EXE **без** подписи (`publish-1-0-58.yml` windows job; локальные 1.0.73 NotSigned).
2. Для «как сейчас» (unsigned, как прод historically): достаточно `contents: write` + Flutter/Windows runner + Inno — **уже почти есть**.
3. Для настоящего Authenticode: купить/выпустить code signing cert → secret names выше **или** Azure Trusted Signing; добавить `signtool` step. **Без этого** SmartScreen будет пугать, но публикация возможна.
4. Tags: `vX.Y.Z-windows` / `vX.Y.Z-xplm-windows` + bump `WINDOWS_APP_*` / `XPLM_WINDOWS_*` + panel deploy.

### Общее

- `gh` auth на телефоне = GitHub app; Secrets UI лучше один раз настроить с ПК.
- Не коммитить keystore / PFX в git (`android/.gitignore` уже игнорирует `*.jks`, `key.properties`).

---

## 7. Что необходимо для удалённого обслуживания VPN-серверов

| Нужно | Зачем |
|-------|--------|
| Копия SSH private key в GitHub Secret / или self-hosted runner с ключом / или jump host с phone-friendly VPN | `scp`/`ssh` без ПК владельца |
| `KPAX_SSH_KNOWN_HOSTS` | StrictHostKeyChecking |
| Workflows: `deploy-panel`, `restart-service`, `healthz-check`, optional `rollback-panel` | замена ручного PowerShell из runbook |
| Environment `production` + approval | защита от случайного деплоя с телефона |
| Доступ к панели admin (web) | kick devices, users — **если** admin password известен вне ПК |
| Telegram bot (уже на сервере) | алерты watch; restore token — для recovery flows |
| **Не** хранить `config.json` целиком в GitHub Secrets | только deploy key; конфиг остаётся на сервере |

Ограничения:

- `kpax-ru` / `kpax-ru2` часто только через `kpax` — remote agent должен уметь jump.
- Live SSH/presence в этом прогоне **не проверялись**.

---

## 8. Как реализовать мониторинг и резервное копирование

### Уже заложено в репо

| Механизм | Unit / script | Что делает |
|----------|---------------|------------|
| DB backup | `k-pax-backup.service` + `.timer` → `k-pax-backup.py` | AES encrypted DB → exits `/var/backups/k-pax`, keep 7 |
| Site watch | `k-pax-watch` на DE/FI/BG | HTTP checks → Telegram после 2 fails |
| X-Plm backup | `x-plm-backup` / `x-plm-pull` | encrypted mail/config pull to panel |
| Device limit health | `k-pax-limit` | heartbeats в панель; панель алертит stale |

### Что добавить для phone-only ops

1. **External uptime** (UptimeRobot / Better Stack / Hetrix) на `https://k-pax.space/healthz`, `https://sub.k-pax.space`, `https://x-plm.online` — алерт в Telegram **минуя** зависимость от exit-watch.
2. **GitHub Action cron** `diagnostics`: curl healthz + optional `workflow_dispatch`; не требует SSH.
3. **Offsite copy** encrypted backup: периодический pull последнего `.db.enc` в object storage (S3/R2) с отдельным passphrase secret — сейчас бэкап только panel↔exits.
4. **Release canary:** после publish — Action скачивает APK с Releases и проверяет SHA-256 cert digest == `4523e7d0…8885ec`.
5. Документировать restore: `backup.pass` + последний `.db.enc` + `config.json` (сейф владельца).

---

## 9. Что может помешать выпуску, если компьютер владельца выключен

1. ~~**Android signing secrets не подтверждены в GitHub**~~ **RESOLVED (Stage 1 dry-run 2026-11-18):** env `production` secrets work; CI signed APKs + fingerprint match vs 1.0.73 gate (run `44321733688`). Unsigned debug из smoke по-прежнему **нельзя** раздавать как update.
2. **Нет параметризованного release workflow** — актуальный publish yaml зашит под **1.0.58** / ветку `release/v1.0.58`; свежие 1.0.73 делались локальными `scripts/publish-*.ps1`.
3. **Panel version bump требует SSH/scp** — GitHub Release сам по себе не двигает `/app/android` JSON.
4. **SSH ключ только на ПК** — нельзя починить ноду / откатить `panel.py` с телефона.
5. **Windows без CI signing path для текущей версии** + нет PFX — выпускать можно unsigned (как сейчас), но только если есть рабочий GHA windows job на `workflow_dispatch`.
6. **`gh` / GitHub mobile permissions** — нужны права на Actions + Secrets + Releases у аккаунта `uvarov89`.
7. **iOS:** Codemagic UI с телефона возможен, но ASC/code_signing должны уже быть в облаке; локальный Mac не требуется.
8. **DNS / registrar / Cloudflare / VPS panels** — доступы не инвентаризированы в CI; при падении IP/DNS нужен браузерный логин с телефона (пароли в менеджере — **UNKNOWN** этому агенту).
9. **CI green ≠ VPN works** — unit/smoke не поднимают реальный tunnel к DE/FI/BG (см. phone scenario).

---

## 10. Конкретный порядок настройки всего недостающего

1. **Сейф:** убедиться, что off-PC есть: keystore+passwords, SSH key, ASC `.p8` IDs, Platega/Telegram/SMTP names, `backup.pass`, DNS/registrar logins.
2. **`gh auth login`** (ПК один раз) → `gh secret list` / `gh variable list` / Environments audit.
3. **Загрузить Android 4 secrets** (base64 keystore + passwords + alias `upload`) в repo secrets; dry-run job: build + cert match **без** `gh release`.
4. **Создать GitHub Environment `production`** с required reviewers (владелец / доверенный).
5. **Новый workflow** `release-clients.yml`:  
   `workflow_dispatch` inputs `version`, `platforms=[android,windows]`, `brands=[kpax,xplm]` → Test → Build → Sign → Release (env production).
6. **Новый workflow** `deploy-panel.yml`: SSH secret → backup remote `panel.py` → scp → `py_compile` → restart → curl `healthz` → Rollback job.
7. **(Опционально) Windows Authenticode** — заказать cert / Azure Trusted Signing → secrets → `signtool` в windows job.
8. **External uptime** + Telegram; проверить `k-pax-watch` / backup timers на серверах (SSH с ПК пока жив).
9. **Phone drill:** с выключенным ПК — dispatch smoke → dispatch release (dry) → dispatch deploy → установить APK на test device → **реальный** connect + traffic check.
10. **Документировать** в сейфе: «если ПК мёртв — открыть GitHub Actions → production → …».

---

## Remote CI/CD design (GitHub / phone)

Целевые стадии (каждая — отдельный job или reusable workflow):

| Stage | Trigger | Approval | Что проверяет / делает | CI green значит |
|-------|---------|----------|------------------------|-----------------|
| **Test** | PR / push | no | analyze, unit, sing-box config smoke, updater tests | код не сломан статически |
| **Build** | PR artifact / dispatch | no | debug/release **compile** Android+Windows | артефакт собирается |
| **Sign** | dispatch | **production** | inject keystore / (future) PFX; cert fingerprint gate | тот же publisher ID |
| **Release** | after Sign | **production** | `gh release create` tags + assets | файлы на GitHub |
| **Deploy** | after Release or alone | **production** | SSH panel.py / Caddy; healthz | HTTP ok на origin |
| **Diagnostics** | cron / dispatch | no | healthz, optional release cert check | сайт отвечает |
| **Rollback** | dispatch | **production** | restore `panel.py.bak-*` / previous release tag pointers in panel constants | сервис снова active |

Phone UI: GitHub mobile → Actions → Run workflow → Approve environment.

**Prod needs approval:** Environment `production` на Sign / Release / Deploy / Rollback. Test/Build/Diagnostics — без approval.

---

## Phone-only emergency scenario

**Ситуация:** приложения K-Pax/X-Plm сломаны у пользователей; Hiddify (или другой клиент) по той же подписке `sub.k-pax.space/s/<token>` **работает** → **серверный VPN-путь жив**, баг в клиенте или в updater/подписанном билде.

### Различать

| Сигнал | Значение |
|--------|----------|
| GHA Test/Build green | компиляция/тесты OK; **не** доказательство tunnel/DNS/routing |
| `https://k-pax.space/healthz` = ok | панель жива |
| Hiddify connect + browser OK | exits / Reality / sub delivery OK |
| App connect fail / no traffic | клиентский баг, bad release, updater mismatch, local VPN permission |
| Watch Telegram alerts | внешняя недоступность сайта/sub — чинить сервер, не APK |

### Что можно с телефона (после настройки §10)

1. Diagnostics workflow / browser healthz / Telegram alerts.
2. `workflow_dispatch` hotfix branch build → Sign → Release (нужны secrets).
3. Deploy panel constants / hotfix `panel.py`.
4. Admin web: kick devices, check payments (если пароль admin в менеджере паролей).

### Что **нельзя** заменить CI green

- Реальный VPN traffic test (TUN, DNS leak, country exit, kill-switch behavior).
- Play/TestFlight device entitlement quirks.
- Windows installer SmartScreen / driver (wintun) behavior.

### Нужен test device / remote agent

| Проверка | Нужно |
|----------|--------|
| Android APK install + VPN connect + 1 URL | физический Android (или cloud device farm с VPN capability — обычно слабо) |
| Windows EXE | удалённый Windows agent / чужой ПК |
| iOS TestFlight | устройство в ASC; Codemagic build |
| Exit node deep repair | SSH (secret или jump), иногда console VPS provider |
| Подтверждение «traffic через VPN» | traceroute/IP check **на устройстве**, не в GitHub runner |

**Минимальный phone-only hotfix path (apps broken, Hiddify OK):**  
fix commit (Codespaces/mobile git **или** заранее открытый PR) → Actions Sign+Release Android → Deploy panel version bump → скачать APK на test phone → connect → сравнить IP с Hiddify → только потом объявлять пользователям.

---

## Workflow inventory (evidence)

| File | Role | Secrets used | Notes |
|------|------|--------------|-------|
| `publish-1-0-58.yml` | Android+Windows release 1.0.58 | `ANDROID_*` ×4 | branch-locked; Windows unsigned |
| `vpn-build-smoke.yml` | compile smoke | none | debug APK artifacts |
| `vpn-candidate-checks.yml` | unit/analyze | none | |
| `singbox-config-smoke.yml` | native config | none | |
| `android-update-regression.yml` | updater tests | none | |
| `codemagic.yaml` | iOS TF | Codemagic `code_signing` / ASC `kpax` | not GHA |

`gh workflow list` / `gh secret list`: **UNKNOWN** (CLI not logged in).

---

## Top blockers — phone-only ops

1. GitHub Actions Android signing secrets presence **UNKNOWN** / возможно не загружены → нет remote signed APK.
2. Нет актуального `workflow_dispatch` release (только legacy 1.0.58) + нет Deploy-panel workflow → Release без updater на клиентах.
3. SSH private key только на ПК владельца → нет remote server repair/rollback.
4. Нет GitHub Environment approvals + `gh` session на агенте → нельзя аудитить/настроить secrets с этой машины без логина.
5. CI не умеет доказать реальный VPN traffic → нужен test phone; Windows Authenticode material отсутствует.

---

*Конец отчёта. Не коммитить секреты. Sidecar: agent store `SECRET_INVENTORY_REFERENCES.md`.*

---

## Stage 1 setup (2026-11-18)

### Configured

| Item | Result |
|------|--------|
| `gh auth` | Logged in as `uvarov89`; scopes `repo`, `workflow`, `read:org`, `gist` |
| Environment `production` | Created |
| Required reviewers | **Allowed** (public repo): reviewer `uvarov89`, `prevent_self_review=false` |
| Wait timer | **5 minutes** |
| Deployment branches | `main`, `release/*`, `ci/*` (ci for dry-run branches) |
| Plan limits | Public repo: reviewers + wait timer + custom branch policies **worked**. GraphQL `viewer.plan` unavailable; repo `visibility=public`. |
| Env secrets (names only) | `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` — set on **Environment production** (not repo secrets) |
| Repo secrets | Still empty (no ANDROID_* at repo level) |
| Dry-run workflow | `.github/workflows/android-sign-dry-run.yml` |
| Draft workflows | `release-draft.yml`, `deploy-draft.yml`, `diagnostics-draft.yml`, `rollback-draft.yml` |
| Branches | `ci/android-sign-dry-run` + cherry-pick to `main` (GitHub requires workflow on default branch to dispatch) |
| Dry-run run | https://github.com/uvarov89/k-pax/actions/runs/44321733688 — **success** (owner approved; 5m wait + build + verify) |

### Verified

- Local keystore path `android/app/upload-keystore.jks` + `android/key.properties` present (gitignored).
- Expected cert SHA-256 gate in dry-run: `4523e7d0220ae8709a34160aa3f604b411cd85ce35c978f78a9aa357df8885ec`.
- `gh secret list --env production` shows the four ANDROID_* **names**.
- **CI fingerprint OK (2026-11-18):** run `44321733688` — `OK fingerprint match` for `app-kpaxdirect-release.apk` and `app-xplmdirect-release.apk`; V2 cert SHA-256 = expected gate. No publish/deploy.

### panel.py / OPS-RUNBOOK missing from GitHub `main`

| Path | Local | Tracked? | Why |
|------|-------|----------|-----|
| `server/panel.py` | YES (~483 KB) | **NO** | `.gitignore` line `/server/` |
| `docs/OPS-RUNBOOK.md` | YES (~16 KB) | **NO** | `.gitignore` line `/docs/` |
| Submodule / sparse | — | none | no `.gitmodules`; not sparse — intentional local-only control plane |
| `origin/main` | — | paths absent | `git cat-file` fatal: exists on disk, not in origin/main |

**Recommendation (do not force-add now):** If panel app code should be versioned later, split **code** (`panel.py`, units) from **secrets** (`config.json`, keys, `*.pass`) into a **private** repo or private path; never push `/etc/k-pax` material to public `uvarov89/k-pax`.

### Deploy key design (document only — not installed)

- Do **not** copy owner `~\.ssh\k-pax_ed25519` into CI.
- Future: generate **new limited** deploy key; secret names `KPAX_DEPLOY_SSH_KEY`, `KPAX_DEPLOY_SSH_KNOWN_HOSTS`; install pubkey on panel only when Stage 2 ready.
- Draft workflow: `deploy-draft.yml` (docs-only-stub; no live SSH).

### Owner TODOs

1. ~~Confirm dry-run run conclusion (pass/fail fingerprint) after build finishes.~~ **DONE** — success; fingerprint OK (run `44321733688`).
2. Decide whether to keep `ci/*` in production deployment branches long-term.
3. Create NEW limited deploy key (not personal ops key) when enabling real deploy — do not install on servers yet if not ready.
4. Optional: private mirror for `server/` + `docs/` without secrets.
5. Windows signing material still absent (`WINDOWS_PFX_*` / Azure Trusted Signing).
6. Do not merge random feature branches into production env policy.


### Dry-run conclusion (final)

| Run | Result |
|-----|--------|
| https://github.com/uvarov89/k-pax/actions/runs/44318379431 | **failure** — apksigner exit + old "Signer #1" grep |
| https://github.com/uvarov89/k-pax/actions/runs/44321367260 | **failure** — build-tools 37 prints `V2 Signer:`; parser missed |
| https://github.com/uvarov89/k-pax/actions/runs/44323790266 | **success** — both K-Pax + X-Plm APK fingerprints match `4523e7d0…8885ec`; artifacts uploaded; **no** GitHub Release |

Note: workflows were cherry-picked onto `main` so Actions can discover `workflow_dispatch` (GitHub requires file on default branch). Feature branch `ci/android-sign-dry-run` remains for runs.


