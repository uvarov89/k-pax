# iOS / Apple Developer — что сделать вам (K-Pax)

Без этого Codemagic не подпишет IPA и Network Extension не заработает.

Для отдельного приложения **X-Plm** см. [ios-apple-setup-xplm.md](ios-apple-setup-xplm.md) (`online.xplm.app`).

## 1. Apple Developer Program

1. https://developer.apple.com/programs/ — оплатите членство (99 $/год).
2. Дождитесь активации (иногда до 48 часов).

## 2. Identifiers

В [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list):

### App ID — основное приложение

- Description: `K-Pax`
- Bundle ID: **Explicit** `space.kpax.app`
- Capabilities:
  - **App Groups** → `group.space.kpax.app`
  - **Network Extensions** → Packet Tunnel

### App ID — расширение (Packet Tunnel)

- Description: `K-Pax Packet Tunnel`
- Bundle ID: **Explicit** `space.kpax.app.extension`  
  (не `…PacketTunnel` — идентификатор должен совпадать с `FilePath` / Codemagic)
- Capabilities: те же App Group + Network Extensions (Packet Tunnel)

### App Group

- Identifier: `group.space.kpax.app`

## 3. App Store Connect

1. https://appstoreconnect.apple.com → My Apps → **+** → New App
2. Bundle ID: `space.kpax.app`, имя **K-Pax**, язык Russian

## 4. API Key для Codemagic

1. App Store Connect → Users and Access → Integrations → **App Store Connect API**
2. Generate key, роль **App Manager**
3. Скачайте `.p8` один раз; запишите **Key ID** и **Issuer ID**
4. Codemagic → Team settings → Integrations → **Developer Portal** → Add key  
   - Name: например `kpax` (это имя потом в `codemagic.yaml` → `integrations.app_store_connect`)

## 5. Codemagic app

1. https://codemagic.io — войдите через GitHub
2. Add application → репозиторий `antirkn_vpn` / `k-pax`
3. Используйте `codemagic.yaml` из корня репо
4. Workflow `ios-testflight` → Start new build

После первого успешного билда установите через **TestFlight** на iPhone (VPN в Simulator не работает).
