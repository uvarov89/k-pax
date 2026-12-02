# K-Pax — roadmap (актуально)

Состояние продукта на 2026-11: рабочий клиент **Android / Windows**, панель **k-pax.space**, вход почтой/@ником, оплата СБП на сайте, автообновления APK/EXE. **iOS** — код Packet Tunnel + Codemagic yaml готовы; Apple Developer доступен — первый шаг TestFlight (K-Pax, затем X-Plm), не сразу App Store review.

Операционка: [OPS-RUNBOOK.md](OPS-RUNBOOK.md).

---

## Уже сделано

- [x] Tуннель: Android (Libbox), Windows (sing-box + wintun), iOS код NE (не в TestFlight)
- [x] Подписка `sub.k-pax.space`, логин `/app/login`, confirm, deep links `kpax://`
- [x] Paywall → сайт `/pay`, «Обновить доступ», `kpax://paid`
- [x] Split tunnel Android / Windows; на iOS скрыт
- [x] Kill switch (Windows firewall + `strict_route`)
- [x] Устройства: список + kick (`/app/devices`)
- [x] Авто-reconnect при обрыве (budget 2 / 5 aggressive)
- [x] Codemagic `ios-testflight` + docs

---

## Сейчас (без Apple)

1. Релиз клиента с импакт-фичами (трафик Android, deep links, устройства, reconnect UX) → GitHub + `/app/android` `/app/windows`
2. Смоук на реальных Android/Windows после оплаты и confirm
3. Полировка копирайта / мёртвых строк UI по мере нахождения

---

## iOS публикация (порядок)

1. K-Pax: App IDs + Group + ASC app + API key `kpax` в Codemagic → workflow `ios-testflight` → [ios-testflight-qa.md](ios-testflight-qa.md)  
2. X-Plm: те же шаги с `online.xplm.app*` → `ios-testflight-xplm` → [ios-testflight-qa-xplm.md](ios-testflight-qa-xplm.md)  
3. Только после стабильного TestFlight — App Store (VPN-ревью, скрины, privacy)

---

## Дальше (конкуренция с Happ / Hiddify)

| Приоритет | Тема |
|-----------|------|
| P1 | Ещё меньше трения после оплаты (уже snackbar + аккаунт) |
| P1 | Стабильность reconnect на слабых сетях |
| P2 | Правила маршрутизации «РФ напрямую» (без полного Hiddify-UI) |
| P2 | Видимость статуса нод / простой health banner |
| P3 | macOS / Linux клиент |
| P3 | RuStore при необходимости |

---

## Вне скоупа ближайшего времени

Полный паритет split-tunnel с Hiddify, AmneziaWG, свой веб-ЛК вместо панели, мультивалюта.
