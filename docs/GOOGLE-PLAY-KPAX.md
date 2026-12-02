# Google Play — выкладка K-Pax

Общий чеклист **K-Pax + X-Plm** (СБП, без Play Billing): [play-console-checklist.md](play-console-checklist.md).

Application ID: **`space.kpax.app`**  
Сборка: flavor **`kpaxPlay`** + `--dart-define=PLAY_STORE=true`  
AAB: `build/app/outputs/bundle/kpaxPlayRelease/app-kpax-play-release.aab`

В Play-сборке нет `REQUEST_INSTALL_PACKAGES` (обновления только через магазин).  
`QUERY_ALL_PACKAGES` остаётся — нужен для split tunneling (список приложений); в Console его надо задекларировать как VPN / per-app routing.

---

## 0. Перед стартом (один раз)

1. Есть доступ в [Google Play Console](https://play.google.com/console) к аккаунту разработчика.
2. На ПК есть Flutter, Android SDK, и файл **`android/key.properties`** + keystore (тот же, что для sideload APK).  
   Пример `key.properties` (пути свои):

   ```properties
   storePassword=...
   keyPassword=...
   keyAlias=...
   storeFile=C:\\path\\to\\upload-keystore.jks
   ```

3. Открыты в браузере:
   - Политика: https://k-pax.space/privacy  
   - Соглашение: https://k-pax.space/terms  
   - Сайт: https://k-pax.space/

4. Подготовьте материалы витрины (можно сделать позже, до Production):
   - Иконка 512×512 PNG (без прозрачности для feature? для high-res icon — 512 PNG).
   - Feature graphic **1024×500** JPG/PNG.
   - Скриншоты телефона: минимум **2**, лучше 4–8 (1080×1920 или близко; Play принимает широкий диапазон).
   - Короткое и полное описание (черновики ниже).

---

## 1. Собрать AAB

В корне репозитория:

```powershell
.\scripts\build-kpax-play.ps1
```

Или вручную:

```powershell
flutter build appbundle --release --flavor kpaxPlay --dart-define=BRAND=kpax --dart-define=PLAY_STORE=true
```

Файл:

`build\app\outputs\bundle\kpaxPlayRelease\app-kpax-play-release.aab`

Проверка, что Play-манифест без install-permission (опционально):

```powershell
bundletool dump manifest --bundle build\app\outputs\bundle\kpaxPlayRelease\app-kpax-play-release.aab | findstr REQUEST_INSTALL
```

Ожидание: пусто (строки нет). `QUERY_ALL_PACKAGES` — есть, это нормально.

**Sideload** (как раньше, GitHub APK) — другой flavor:

```powershell
flutter build apk --release --flavor kpaxDirect --dart-define=BRAND=kpax
```

---

## 2. Создать приложение в Play Console

1. Play Console → **Все приложения** → **Создать приложение**.
2. Заполнить:
   - Название приложения: **K-Pax**
   - Язык по умолчанию: **Русский (Россия)**
   - Тип: **Приложение**
   - Бесплатное / платное: **Бесплатно** (подписка оплачивается на сайте, не через цену APK)
3. Принять декларации разработчика → Создать.

---

## 3. Dashboard — пройти «Задачи для публикации»

В левом меню у нового приложения будет чеклист. Идите по разделам ниже по порядку.

### 3.1. Политика конфиденциальности

**Политика приложения** → Privacy policy  
URL: `https://k-pax.space/privacy`

### 3.2. Выбор категорий и тегов

**Основная информация о магазине** (или «Категория приложения»):
- Категория: **Инструменты** (Tools) или **Производительность** — лучше **Инструменты**
- Теги: VPN, безопасность, приватность (по предложенным)

### 3.3. Магазин — основное объявление (Store listing)

**Основное объявление в магазине** (русский):

| Поле | Текст |
|------|--------|
| Название | K-Pax |
| Краткое описание (≤80) | Почта и код — и вы в сети. Официальное приложение K-Pax. |
| Полное описание | см. блок ниже |

**Полное описание (черновик):**

```
K-Pax — официальное приложение сервиса k-pax.space.

Зарегистрируйтесь прямо в приложении: укажите почту, введите код из письма — доступ готов. Без сторонних клиентов и без копирования ссылок.

• Автовыбор сервера и запасные маршруты
• Раздельное туннелирование: можно исключить банки и нужные приложения
• 14 дней бесплатно при первой регистрации
• Продление на сайте: 110 ₽ / 30 дней, без автопродления и без привязки карты

Как начать
1. Откройте K-Pax и укажите почту
2. Введите код подтверждения из письма
3. Подключитесь

Оплата и документы: https://k-pax.space
Поддержка: support@k-pax.space
Политика: https://k-pax.space/privacy
Соглашение: https://k-pax.space/terms
```

Графика:
- Иконка приложения: 512×512
- Feature graphic: 1024×500
- Скриншоты телефона: главная (connect), вход по почте/коду, выбор страны / Auto, настройки split tunnel

Контакты:
- Email: `support@k-pax.space`
- Сайт: `https://k-pax.space/`
- Телефон — по желанию

### 3.4. Графические материалы

Загрузить то же в раздел графики объявления. Без feature graphic Production не откроют.

---

## 4. Контент приложения

### 4.1. Privacy / Data safety («Безопасность данных»)

**Важно:** отвечайте честно по факту вашего сервиса. Ниже — типичные ответы для K-Pax (подправьте, если что-то логируете иначе).

1. Собирает ли приложение данные пользователей? → **Да** (аккаунт / подписка).
2. Данные собираются / передаются:

| Тип данных | Собирается? | Передаётся? | Обязательно для работы? | Цель |
|------------|-------------|-------------|-------------------------|------|
| Email / аккаунт | Да (если пользователь указал) | На ваши серверы k-pax.space | Да, для выдачи доступа | Account management |
| Идентификаторы приложения / устройства (технические) | Да (лимит устройств) | На серверы | Да | Fraud prevention / account |
| Данные о производительности сбоев | Нет / опционально | — | — | Если нет Crashlytics — **Не собираем** |
| Финансовая информация в приложении | Нет (оплата на сайте) | — | — | |
| Содержимое туннеля / история сайтов | **Нет** | — | — | Явно указать, что трафик не продаётся и не читается |

3. Данные шифруются в транзите? → **Да** (HTTPS / VPN tunnel).
4. Можно ли запросить удаление? → **Да** — через `support@k-pax.space` (как в privacy).
5. Соответствует ли политике семейного ПО / дети? → приложение **не** для детей; целевая аудитория 18+ или «не ориентировано на детей».

### 4.2. Advertising ID

Если Advertising ID **не используется** (обычно у VPN без рекламы SDK):  
**Нет, приложение не использует Advertising ID.**

### 4.3. Content rating (IARC)

Запустить анкету:
- Категория: утилита / инструменты
- Нет насилия, секса, наркотиков, пользовательского контента для общения (если нет чата в приложении)
- Покупки: есть оплата сервиса **вне** приложения (сайт) — отметить наличие цифрового сервиса / подписки по смыслу вопросов анкеты
- Ожидаемый рейтион: Everyone / PEGI 3 / аналог

### 4.4. Целевая аудитория

- Возраст: **18 и старше** (или «не для детей»)
- Store presence: не привлекаете детей

### 4.5. News app / COVID / и т.п.

Обычно: **Нет** (это не новостное и не COVID-приложение).

---

## 5. Доступ к приложениям / разрешения (App content → Sensitive permissions)

### 5.1. QUERY_ALL_PACKAGES

Статус: **используется**.  
Обоснование (английский, удобно вставить в форму):

```
K-Pax is a VPN client. QUERY_ALL_PACKAGES is required to show the user a list of installed apps for per-app split tunneling (include/exclude selected apps from the VPN tunnel). We do not use the package list for advertising or analytics.
```

По-русски для себя: список приложений только для split tunneling.  
Permission **оставляем** — без него каталог split tunnel на Android 11+ пустой; сужение через `<queries>` недостаточно для полного списка.

### 5.2. VPN / Foreground service (specialUse)

В манифесте плагина VPN: `foregroundServiceType="specialUse"`, subtype `vpn` / `proxy`.

В декларациях Foreground service / Special use укажите:

```
Persistent VPN tunnel and network proxy while the user is connected. The foreground service keeps the VPN session alive and shows an ongoing connection notification.
```

### 5.3. REQUEST_INSTALL_PACKAGES

В **Play**-сборке permission **нет**. Если Console всё же спросит — ответьте, что не используете / не запрашиваете.

---

## 6. Страны и ценообразование

- Распространение: все страны или только нужные (часто начинают с России + СНГ + «весь мир»).
- Цена приложения: **Бесплатно**.
- Подписка внутри Play Billing: **пока не подключена**. Оплата на https://k-pax.space/pay (СБП).

**Риск ревью:** Google может потребовать Play Billing для цифрового VPN-доступа, продаваемого «в связке» с приложением.  
Если отклонят по платежам — отдельные правки (Billing Library). Для первого прохода: Internal / Closed testing, в описании честно «оплата на сайте», в приложении нет кнопки «Купить в Google Play».

---

## 7. Подпись и загрузка AAB

1. **Setup → App integrity** (или при первой загрузке):
   - Включить **Play App Signing** (рекомендуется).
   - Upload key = ваш текущий keystore из `key.properties`.
2. **Release → Testing → Internal testing** (сначала его):
   - Создать release → Загрузить `app-kpax-play-release.aab`
   - Release name: `1.0.51 (53)` (как в `pubspec.yaml`)
   - Notes: см. what’s new в `docs/STORE-RELEASE-1.0.51.md`
3. Добавить тестеров (email Gmail) в Internal testing → дать ссылку на opt-in.
4. Установить с Play, проверить: VPN, логин/ссылка, split tunnel, отсутствие запроса «установка неизвестных приложений» при обновлении.

Когда Internal ок → **Closed testing** → затем **Production**.

---

## 8. Production checklist перед «Отправить на проверку»

- [ ] Store listing RU заполнен (текст + иконка + feature + ≥2 скрина)
- [ ] Privacy policy URL
- [ ] Data safety заполнена
- [ ] Content rating пройден
- [ ] QUERY_ALL_PACKAGES задекларирован
- [ ] Foreground service / VPN объяснены
- [ ] AAB `kpaxPlay` загружен, без ошибок манифеста
- [ ] Нет критовых предупреждений в Pre-launch report (желательно)
- [ ] Контакт support@k-pax.space работает

Кнопка **Отправить на проверку** / Start rollout to Production.

Срок ревью: обычно от суток до 1–2 недель; VPN часто дольше и могут запросить уточнения.

---

## 9. После публикации

1. На сайте заменить/добавить кнопку Android → ссылка Play:  
   `https://play.google.com/store/apps/details?id=space.kpax.app`  
   (сейчас `ANDROID_APP_URL` ведёт на `/download/android` → APK; для магазина лучше отдельная кнопка «Google Play»).
2. Новые версии Play: снова `.\scripts\build-kpax-play.ps1`, поднять `version:` в `pubspec.yaml` (`versionName+versionCode`), загрузить AAB в новый release.
3. Sideload APK с GitHub можно оставить параллельно (`kpaxDirect`) для пользователей вне Play.

---

## 10. Типичные отказы и что делать

| Отказ | Действие |
|-------|----------|
| QUERY_ALL без обоснования | Заполнить декларацию (раздел 5.1), приложить скрин split tunnel |
| Self-update / install packages | Убедиться, что загружен именно **kpaxPlay** AAB |
| Privacy policy не открывается / не про VPN | Поправить https://k-pax.space/privacy |
| Требуют Play Billing | Отложить Production или внедрить Billing; пока держать Internal |
| «Misleading» / VPN circumvention | В описании не писать «обход блокировок»; формулировки про приватность / рекламу / стабильный доступ |
| Permissions not used | Убрать лишнее или объяснить VPN FGS |

---

## 11. Команды — шпаргалка

```powershell
# Play AAB
.\scripts\build-kpax-play.ps1

# Sideload APK (GitHub)
flutter build apk --release --flavor kpaxDirect --dart-define=BRAND=kpax

# Тесты
dart test test/app_distribution_test.dart test/android_update_test.dart
```

X-Plm в Play — отдельное приложение `online.xplm.app`, flavor `xplmPlay`:

```powershell
.\scripts\build-xplm-play.ps1
# или оба бренда:
.\scripts\build-store-android.ps1
```

AAB: `build/app/outputs/bundle/xplmPlayRelease/app-xplm-play-release.aab`  
Общий чеклист релиза: [STORE-RELEASE-1.0.51.md](STORE-RELEASE-1.0.51.md).
