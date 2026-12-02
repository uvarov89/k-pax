# Store release 1.0.51 (K-Pax + X-Plm)

Version: **1.0.51+53** (`pubspec.yaml`)

Цель: выкладка в **Google Play** и **App Store / TestFlight** для обоих брендов.

## Что вошло (кратко)

- Email-first: почта → код в приложении, без копирования ссылки в UI
- Туннель: IPv6 в TUN + блок утечки, DNS через VPN, reject QUIC → стабильнее ТГ / YouTube / IG / AI-сервисы
- Play-сборки без `REQUEST_INSTALL_PACKAGES` (`kpaxPlay` / `xplmPlay`)

## Android — Google Play

| Бренд | applicationId | Flavor | AAB |
|-------|---------------|--------|-----|
| K-Pax | `space.kpax.app` | `kpaxPlay` | `build/app/outputs/bundle/kpaxPlayRelease/app-kpax-play-release.aab` |
| X-Plm | `online.xplm.app` | `xplmPlay` | `build/app/outputs/bundle/xplmPlayRelease/app-xplm-play-release.aab` |

Сборка:

```powershell
.\scripts\build-store-android.ps1
```

Инструкции Console:

- K-Pax: [GOOGLE-PLAY-KPAX.md](GOOGLE-PLAY-KPAX.md)
- X-Plm: то же по шагам, package `online.xplm.app`, тексты с брендом X-Plm / 299 ₽ / x-plm.online

Release name в Play: `1.0.51 (53)`.

### What’s new (RU, для магазина)

```
• Вход по почте и коду прямо в приложении
• Стабильнее интернет через VPN (DNS, IPv6, видео и мессенджеры)
• Обновления только через магазин
```

### What’s new (EN)

```
• Sign in with email and a code in the app
• More reliable VPN connectivity (DNS, IPv6, video and messengers)
• Updates via the store only
```

## iOS — TestFlight → App Store

Workflows Codemagic (уже в репо):

| Бренд | Workflow | Bundle ID |
|-------|----------|-----------|
| K-Pax | `ios-testflight` | `space.kpax.app` (+ `.extension`) |
| X-Plm | `ios-testflight-xplm` | `online.xplm.app` (+ `.extension`) |

Перед запуском (один раз на бренд): [ios-apple-setup.md](ios-apple-setup.md) / [ios-apple-setup-xplm.md](ios-apple-setup-xplm.md) — App IDs, groups, ASC app, signing в Codemagic integration `kpax`.

Запуск из Codemagic UI (ветка с 1.0.51) или CLI:

```bash
# если установлен codemagic CLI и настроен токен
codemagic-cli-tools // или через API/dashboard
```

После IPA в TestFlight: [ios-testflight-qa.md](ios-testflight-qa.md) / [ios-testflight-qa-xplm.md](ios-testflight-qa-xplm.md).

App Store Production: только после стабильного TestFlight (VPN review, privacy, скрины).

## Порядок выкладки

1. Закоммитить/запушить `1.0.51` (если ещё не в remote).
2. Собрать AABs → Internal testing Play (оба бренда).
3. Запустить Codemagic `ios-testflight` и `ios-testflight-xplm`.
4. QA: VPN + ТГ/YouTube/Instagram + вход почтой.
5. Production Play / Submit App Store.

## Sideload (не магазин)

Пока сайты качают APK/EXE с GitHub — после магазинов можно оставить parallel `kpaxDirect` / Windows или вести на store links. Константы в `panel.py` уже на `1.0.51` (нужен отдельный GitHub Release для sideload-ассетов).
