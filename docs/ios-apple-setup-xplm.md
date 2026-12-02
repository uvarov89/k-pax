# iOS / Apple Developer — X-Plm (отдельно от K-Pax)

Нужно **до** первого запуска workflow `ios-testflight-xplm`.  
K-Pax App IDs **нельзя** переиспользовать: у X-Plm свои Bundle ID (`online.xplm.app`), как на Android.

Войдите в аккаунт с ролью **Account Holder / Admin**:  
https://developer.apple.com/account

---

## 0. Порядок (важно)

1. Сначала **App Group**  
2. Потом App ID **приложения** `online.xplm.app`  
3. Потом App ID **расширения** `online.xplm.app.extension`  
4. Потом приложение в **App Store Connect**  
5. Только затем билд Codemagic **iOS TestFlight (X-Plm)**

Список всех Identifiers:  
https://developer.apple.com/account/resources/identifiers/list

---

## 1. App Group `group.online.xplm.app`

1. Откройте: https://developer.apple.com/account/resources/identifiers/list/applicationGroup  
   (или Identifiers → сверху фильтр **App Groups**)
2. Нажмите **+** (Register a new identifier).
3. Выберите **App Groups** → **Continue**.
4. Заполните:
   - **Description:** только буквы/цифры/пробелы — **без** `-` `.` `@` и т.п.  
     Пример: `XPlm App Group` (не `X-Plm …`).
   - **Identifier:** `group.online.xplm.app`  
     Здесь точки **можно**. Префикс `group.` обязателен.
5. **Continue** → **Register**.

Проверка: в списке App Groups есть `group.online.xplm.app`.

---

## 2. App ID приложения `online.xplm.app`

1. Откройте: https://developer.apple.com/account/resources/identifiers/list/bundleId  
   (Identifiers → фильтр **App IDs**)
2. Нажмите **+**.
3. Тип: **App IDs** → **Continue**.
4. Тип приложения: **App** → **Continue**.
5. Заполните:
   - **Description:** `X-Plm`
   - **Bundle ID:** выберите **Explicit**
   - Поле Bundle ID: `online.xplm.app`  
     Не Wildcard (`*`). Не `online.xplm.app.extension`.
6. В **Capabilities** включите галочки:
   - **App Groups**
   - **Network Extensions**  
     Кнопки **Configure → Packet Tunnel** часто **нет** — так и у K-Pax.  
     Достаточно включённой галочки **Network Extensions** (подтип Packet Tunnel
     задаётся entitlement’ами приложения / профилем Codemagic).
7. **Continue** → **Register**.

### 2.1. Привязать App Group к приложению

1. В списке App IDs откройте только что созданный **`online.xplm.app`**:  
   https://developer.apple.com/account/resources/identifiers/list/bundleId
2. Найдите capability **App Groups** → **Configure** / Edit.
3. Отметьте **`group.online.xplm.app`** → **Continue** → **Save**.
4. Подтвердите **Confirm**.

**Network Extensions:** если Configure нет — ничего дополнительно не жмите, это нормально.

---

## 3. App ID расширения `online.xplm.app.extension`

1. Снова: https://developer.apple.com/account/resources/identifiers/list/bundleId  
2. **+** → **App IDs** → **Continue** → **App** → **Continue**.
3. Заполните:
   - **Description:** `X-Plm Packet Tunnel`
   - **Bundle ID:** **Explicit** `online.xplm.app.extension`  
     Именно `.extension` в конце — как в Codemagic / `FilePath`.  
     Не `…PacketTunnel`, не `…packet-tunnel`.
4. Capabilities:
   - **App Groups**
   - **Network Extensions** (Configure/Packet Tunnel может отсутствовать — ок)
5. **Continue** → **Register**.

### 3.1. App Group на расширении

1. Откройте App ID **`online.xplm.app.extension`**.
2. **App Groups** → Configure → отметьте **`group.online.xplm.app`** (тот же, что у приложения).
3. **Save** → **Confirm**.

Итог: и приложение, и расширение используют **один** App Group `group.online.xplm.app`.

---

## 4. Проверка (чеклист)

В https://developer.apple.com/account/resources/identifiers/list должно быть:

| Тип        | Identifier                         | App Groups                 | Network Extensions |
|------------|------------------------------------|----------------------------|--------------------|
| App Group  | `group.online.xplm.app`            | —                          | —                  |
| App ID     | `online.xplm.app`                  | `group.online.xplm.app`    | галочка включена   |
| App ID     | `online.xplm.app.extension`        | `group.online.xplm.app`    | галочка включена   |

Профили (Provisioning Profiles) вручную создавать не обязательно: Codemagic с `--create` сделает App Store profiles сам, **если** эти App IDs уже существуют.

---

## 5. App Store Connect — новое приложение X-Plm

1. https://appstoreconnect.apple.com/apps → **+** → **New App**.
2. Платформы: **iOS**.
3. **Name:** `X-Plm` (или `X-Plm VPN` — как хотите видеть в Store/TestFlight).
4. Primary Language: Russian (или English).
5. **Bundle ID:** выберите **`online.xplm.app`** из списка.  
   Если его нет — App ID ещё не создан / не прогрузился (подождите пару минут, обновите страницу).
6. SKU: например `xplm-ios-001` (внутренний код, пользователи не видят).
7. User Access: Full Access → **Create**.

Не выбирайте Bundle ID K-Pax (`space.kpax.app`).

---

## 6. Codemagic

1. https://codemagic.io → приложение репозитория `k-pax` / `antirkn_vpn`.
2. **Start new build**.
3. Workflow: **`iOS TestFlight (X-Plm)`** (`ios-testflight-xplm` в `codemagic.yaml`).
4. Branch: **`main`**.
5. Интеграция ASC API key **`kpax`** и env group **`code_signing`** — те же, что для K-Pax (один Apple Team).

---

## 7. Что делает репозиторий (справка)

| Шаг | Файл / команда |
|-----|----------------|
| Иконки X-Plm | `ios/Runner/Assets.xcassets/AppIcon-Xplm.appiconset` (`python ios/scripts/gen_xplm_appicon.py`) |
| Bundle / имена / scheme `xplm` | `BRAND=xplm ruby ios/scripts/apply_ios_brand.rb` |
| Packet Tunnel target | `BRAND=xplm ruby ios/scripts/setup_packet_tunnel.rb` |
| Dart-бренд | `--dart-define=BRAND=xplm` |
| App Group в рантайме | `group.online.xplm.app` |

Deep links: `xplm://confirmed`, `xplm://paid` (не `kpax://`).

## 8. QA

См. [ios-testflight-qa-xplm.md](ios-testflight-qa-xplm.md). VPN в Simulator не работает.
