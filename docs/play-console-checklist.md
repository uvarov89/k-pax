# Google Play — чеклист обоих брендов (СБП, без Play Billing)

Оплата: **СБП на сайте** (`/pay`). Google Play Billing **не используем** — для РФ Visa/Mastercard через Play часто недоступны.

Подробный гайд по K-Pax: [GOOGLE-PLAY-KPAX.md](GOOGLE-PLAY-KPAX.md). Ниже — общий чеклист для **двух** приложений.

| | K-Pax | X-Plm |
|---|-------|-------|
| Application ID | `space.kpax.app` | `online.xplm.app` |
| Flavor | `kpaxPlay` | `xplmPlay` |
| Build | `.\scripts\build-kpax-play.ps1` | `.\scripts\build-xplm-play.ps1` |
| AAB | `build/app/outputs/bundle/kpaxPlayRelease/app-kpax-play-release.aab` | `build/app/outputs/bundle/xplmPlayRelease/app-xplm-play-release.aab` |
| Privacy | https://k-pax.space/privacy | https://x-plm.online/privacy |
| Terms | https://k-pax.space/terms | https://x-plm.online/terms |
| Pay | https://k-pax.space/pay | https://x-plm.online/pay |
| Support | support@k-pax.space | support@x-plm.online |
| Play listing | `id=space.kpax.app` | `id=online.xplm.app` |

Оба AAB сразу: `.\scripts\build-store-android.ps1`

Проверка permissions после сборки: `.\scripts\check-play-aab-permissions.ps1`

---

## Перед загрузкой (оба AAB)

- [ ] `pubspec.yaml` version bumped (один `versionName+versionCode` на оба)
- [ ] AAB собран с `--flavor *Play` и `PLAY_STORE=true`
- [ ] В merged manifest **нет** `REQUEST_INSTALL_PACKAGES`
- [ ] Есть `QUERY_ALL_PACKAGES` (split tunneling) — задекларировать в Console
- [ ] В приложении About → «Открыть в Play Store» (не APK self-update)

---

## Console — на каждое приложение отдельно

### App access (для ревьюера)

- [ ] Дать способ войти: trial / тестовый email+код или готовая sub-ссылка
- [ ] Кратко: «Register with email → code from mail → Connect»

### Data safety

| Тип | Собирается | Зачем |
|-----|------------|-------|
| Email / аккаунт | Да (если указан) | Выдача и продление доступа |
| Device / app identifiers | Да (лимит устройств) | Account / anti-abuse |
| Tunnel contents / browsing history | **Нет** | — |
| Payment card data in-app | **Нет** (оплата на сайте СБП) | — |
| Advertising ID | **Нет** | — |

- Шифрование в транзите: **Да**
- Удаление данных: через support@ бренда

### QUERY_ALL_PACKAGES

Вставить в форму (подставить имя бренда):

```
<Brand> is a VPN client. QUERY_ALL_PACKAGES is required to show the user a list of
installed apps for per-app split tunneling (include/exclude selected apps from the
VPN tunnel). We do not use the package list for advertising or analytics.
```

### VPN / Foreground service (specialUse)

```
Persistent VPN tunnel and network proxy while the user is connected. The foreground
service keeps the VPN session alive and shows an ongoing connection notification.
```

### Content rating / Audience

- Утилита / Tools; не для детей; 18+
- Цифровой сервис оплачивается **на сайте** (не Play Billing)

### Store listing (минимум)

- [ ] Название, краткое (≤80) и полное описание
- [ ] Иконка 512×512, feature graphic 1024×500, ≥2 скриншота телефона
- [ ] Privacy policy URL бренда
- [ ] В описании: приватность / стабильный доступ — **не** «обход блокировок»

---

## Оплата (осознанный выбор)

- Кнопка в приложении открывает браузер на `/pay` (СБП / Platega).
- Play Billing не подключаем.
- Остаточный риск отклонения по Payments policy есть; Internal testing сначала.
- Sideload (`*Direct`) и Windows — тот же СБП, без изменений.

---

## Production checklist

**K-Pax**

- [ ] Listing RU + графика
- [ ] Data safety / rating / QUERY_ALL / FGS
- [ ] AAB `kpaxPlay` в Internal → затем Production
- [ ] support@k-pax.space отвечает

**X-Plm**

- [ ] Listing RU + графика
- [ ] Data safety / rating / QUERY_ALL / FGS
- [ ] AAB `xplmPlay` в Internal → затем Production
- [ ] support@x-plm.online отвечает

---

## Типичные отказы

| Отказ | Действие |
|-------|----------|
| QUERY_ALL без обоснования | Текст выше + скрин split tunnel |
| Self-update / install packages | Загружен именно `*Play` AAB |
| Требуют Play Billing | Держать Internal; Billing не подходит для РФ/СБП |
| Misleading / circumvention | Смягчить store copy |
| Privacy URL | Проверить `/privacy` бренда |
