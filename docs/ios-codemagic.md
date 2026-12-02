# Codemagic → TestFlight (K-Pax / X-Plm iOS)

## Prerequisites

1. K-Pax: [ios-apple-setup.md](ios-apple-setup.md). X-Plm: [ios-apple-setup-xplm.md](ios-apple-setup-xplm.md).
2. In Codemagic → Team → Integrations → **Developer Portal**, ASC API key named **`kpax`** (same integration for both apps in one Team).
3. Connect the GitHub repo. Workflows: **`ios-testflight`** (K-Pax) or **`ios-testflight-xplm`** (X-Plm).

## What the workflow does

1. `flutter pub get`
2. Builds **Libbox.xcframework** from sing-box tag `LIBBOX_SINGBOX_TAG` (default `v1.13.21` — must match PacketTunnel Libbox API)
3. `BRAND=… ruby ios/scripts/apply_ios_brand.rb` then `setup_packet_tunnel.rb`
4. `pod install`, signing for app + extension
5. `flutter build ipa --release --dart-define=BRAND=…`
6. **`resign_libbox_in_ipa.sh`** — exportArchive re-stamps nested Libbox as Identifier=`Libbox`; script keeps Mach-O basename `Libbox` (so `-framework Libbox` / rpath stay valid), stamps `codesign --identifier=io.nekohasekai.libbox`, re-seals appex→app with **secure timestamp** + DER entitlements (never `--timestamp=none`; that caused device Unable to Install on 1.0.59/37). Do **not** rename Mach-O / `install_name_tool -change` on signed hosts (ASC **90085**).
7. `validate_ipa.py` then publishing uploads the IPA; **`submit_to_testflight: false`** so post-processing does **not** call beta App Review (avoids ASC 422 when another build in the train is already Waiting for Review). **Internal TestFlight** works without that submit; External beta is manual in ASC when ready.

After first green Internal install: pin `environment.xcode` in `codemagic.yaml` away from `latest` to the working build (today’s CI image has been Xcode 26.6 / altool 26.40.1).

## Bundle IDs

| Brand | Runner | PacketTunnel | App Group | Workflow |
|-------|--------|--------------|-----------|----------|
| K-Pax | `space.kpax.app` | `space.kpax.app.extension` | `group.space.kpax.app` | `ios-testflight` |
| X-Plm | `online.xplm.app` | `online.xplm.app.extension` | `group.online.xplm.app` | `ios-testflight-xplm` |

## First install on iPhone

- K-Pax: [ios-testflight-qa.md](ios-testflight-qa.md)
- X-Plm: [ios-testflight-qa-xplm.md](ios-testflight-qa-xplm.md)

VPN does **not** work in the Simulator.

## Local macOS (optional)

```bash
flutter pub get
./ios/scripts/build_libbox.sh
# X-Plm icons once:
python3 ios/scripts/gen_xplm_appicon.py
gem install xcodeproj
BRAND=xplm ruby ios/scripts/apply_ios_brand.rb
BRAND=xplm ruby ios/scripts/setup_packet_tunnel.rb
cd ios && pod install && cd ..
flutter build ipa --release --dart-define=BRAND=xplm
```

Open `ios/Runner.xcworkspace` in Xcode once to confirm signing for both targets.
