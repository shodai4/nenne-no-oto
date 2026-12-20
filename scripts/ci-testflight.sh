#!/usr/bin/env bash
# ねんねの音: GitHub Actions から App Store Connect(TestFlight) へ配信する。
# 必要な Secrets: APP_STORE_CONNECT_KEY_ID / APP_STORE_CONNECT_ISSUER_ID /
#                 APP_STORE_CONNECT_PRIVATE_KEY(p8の中身) / APPLE_TEAM_ID
set -euo pipefail

APP_NAME="NenneNoOto"
SCHEME="NenneNoOto"
BUNDLE_ID="com.shodai4.nenneoto"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

: "${KEY_ID:?APP_STORE_CONNECT_KEY_ID is missing}"
: "${ISSUER_ID:?APP_STORE_CONNECT_ISSUER_ID is missing}"
: "${TEAM_ID:?APPLE_TEAM_ID is missing}"
: "${PRIVATE_KEY:?APP_STORE_CONNECT_PRIVATE_KEY is missing}"

echo "== Toolchain"
xcodebuild -version
ls -d /Applications/Xcode*.app || true

echo "== 音源の点検（28音・形式・サンプル数・ループの拍・継ぎ目の静かさ）"
python3 scripts/verify_loops.py

echo "== カタログの自己テスト（28音・無料10・Pro18・音源のそろい・きょういっぱいの期限・シートの状態・日英のことば）"
swiftc -O -o "$RUNNER_TEMP/catalog-selftest" \
  Sources/L10n.swift Sources/SoundCatalog.swift Sources/TrialWindow.swift Sources/UnlockPresentation.swift Sources/ReviewGate.swift scripts/selftest/main.swift
"$RUNNER_TEMP/catalog-selftest"

echo "== GoogleMobileAds（静的フレームワークを取得）"
bash scripts/fetch-google-mobile-ads.sh

echo "== XcodeGen"
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi
xcodegen generate
xcodebuild -list -project "$APP_NAME.xcodeproj"

echo "== Export compliance (ITSAppUsesNonExemptEncryption = false)"
grep -A1 '<key>ITSAppUsesNonExemptEncryption</key>' Resources/Info.plist | grep -q '<false/>'

echo "== AdMob アプリID"
grep -A1 '<key>GADApplicationIdentifier</key>' Resources/Info.plist | grep -q 'ca-app-pub-'

echo "== Install App Store Connect API key"
KEY_DIR="$HOME/.appstoreconnect/private_keys"
mkdir -p "$KEY_DIR"
printf '%s\n' "$PRIVATE_KEY" > "$KEY_DIR/AuthKey_${KEY_ID}.p8"
chmod 600 "$KEY_DIR/AuthKey_${KEY_ID}.p8"
KEY_PATH="$RUNNER_TEMP/AuthKey_${KEY_ID}.p8"
printf '%s\n' "$PRIVATE_KEY" > "$KEY_PATH"
chmod 600 "$KEY_PATH"

echo "== Archive (build $BUILD_NUMBER)"
ARCHIVE="$RUNNER_TEMP/${APP_NAME}.xcarchive"
rm -rf "$ARCHIVE"
xcodebuild archive \
  -project "$APP_NAME.xcodeproj" \
  -scheme "$SCHEME" \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$KEY_ID" \
  -authenticationKeyIssuerID "$ISSUER_ID" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""

echo "== アプリバンドルの点検（フォント・音源・Info.plist）"
APP_PATH="$ARCHIVE/Products/Applications/${APP_NAME}.app"
if [ ! -d "$APP_PATH" ]; then
  echo "ERROR: アーカイブに .app が見つからない: $APP_PATH"
  exit 1
fi
if [ ! -f "$APP_PATH/DotGothic16-Regular.ttf" ]; then
  echo "ERROR: バンドルに DotGothic16-Regular.ttf がない"
  exit 1
fi
python3 - "$APP_PATH/Info.plist" "$APP_PATH" <<'PY'
import os, plistlib, sys

plist_path, app_root = sys.argv[1], sys.argv[2]
with open(plist_path, "rb") as handle:
    info = plistlib.load(handle)
fonts = info.get("UIAppFonts", [])
print("UIAppFonts:", fonts)
if "DotGothic16-Regular.ttf" not in fonts:
    print("ERROR: UIAppFonts に DotGothic16-Regular.ttf がない")
    sys.exit(1)
missing = [name for name in fonts if not os.path.exists(os.path.join(app_root, name))]
if missing:
    print("ERROR: UIAppFonts のファイルがバンドルにない:", missing)
    sys.exit(1)
if not str(info.get("GADApplicationIdentifier", "")).startswith("ca-app-pub-"):
    print("ERROR: GADApplicationIdentifier がない")
    sys.exit(1)
if "audio" not in info.get("UIBackgroundModes", []):
    print("ERROR: UIBackgroundModes に audio がない")
    sys.exit(1)
# App Store の「言語」欄は、バンドルのローカライズ宣言から決まる（ja だけだと日本語アプリ扱いになる）。
localizations = info.get("CFBundleLocalizations", [])
print("CFBundleLocalizations:", localizations)
if "ja" not in localizations or "en" not in localizations:
    print("ERROR: CFBundleLocalizations に ja と en がない")
    sys.exit(1)
if info.get("CFBundleDevelopmentRegion") != "ja":
    print("ERROR: CFBundleDevelopmentRegion が ja ではない:", info.get("CFBundleDevelopmentRegion"))
    sys.exit(1)
for lang in ("ja", "en"):
    strings_path = os.path.join(app_root, f"{lang}.lproj", "InfoPlist.strings")
    if not os.path.exists(strings_path):
        print("ERROR: %s.lproj/InfoPlist.strings がバンドルにない" % lang)
        sys.exit(1)
print("Info.plist OK")
PY

echo "== ExportOptions"
EXPORT_OPTIONS="$RUNNER_TEMP/ExportOptions.plist"
rm -f "$EXPORT_OPTIONS"
plutil -create xml1 "$EXPORT_OPTIONS"
plutil -insert method -string app-store-connect "$EXPORT_OPTIONS"
plutil -insert teamID -string "$TEAM_ID" "$EXPORT_OPTIONS"
plutil -insert signingStyle -string automatic "$EXPORT_OPTIONS"
plutil -insert destination -string export "$EXPORT_OPTIONS"
plutil -insert manageAppVersionAndBuildNumber -bool false "$EXPORT_OPTIONS"
plutil -insert uploadSymbols -bool true "$EXPORT_OPTIONS"
plutil -insert stripSwiftSymbols -bool true "$EXPORT_OPTIONS"
plutil -lint "$EXPORT_OPTIONS"

echo "== Export IPA (cloud signing)"
EXPORT_DIR="$RUNNER_TEMP/export"
rm -rf "$EXPORT_DIR"
mkdir -p "$EXPORT_DIR"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$EXPORT_OPTIONS" \
  -exportPath "$EXPORT_DIR" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$KEY_ID" \
  -authenticationKeyIssuerID "$ISSUER_ID"

IPA=$(ls -1 "$EXPORT_DIR"/*.ipa | head -n 1)
test -n "$IPA"
echo "IPA: $IPA"
unzip -p "$IPA" "Payload/*.app/Info.plist" > "$RUNNER_TEMP/ipa-info.plist" || true
plutil -extract CFBundleIdentifier raw -o - "$RUNNER_TEMP/ipa-info.plist" || true
plutil -extract CFBundleShortVersionString raw -o - "$RUNNER_TEMP/ipa-info.plist" || true
plutil -extract CFBundleVersion raw -o - "$RUNNER_TEMP/ipa-info.plist" || true

echo "== Bundled assets check"
unzip -l "$IPA" | grep -q "Payload/${APP_NAME}.app/DotGothic16-Regular.ttf" \
  || { echo "ERROR: DotGothic16-Regular.ttf is not in the app bundle"; exit 1; }
unzip -l "$IPA" | grep -q "Payload/${APP_NAME}.app/Assets.car" \
  || { echo "ERROR: Assets.car is not in the app bundle"; exit 1; }
unzip -l "$IPA" | grep -q "Payload/${APP_NAME}.app/Sounds/rain.m4a" \
  || { echo "ERROR: Sounds/rain.m4a is not in the app bundle"; exit 1; }
unzip -l "$IPA" | grep -q "Payload/${APP_NAME}.app/Sounds/clock.wav" \
  || { echo "ERROR: Sounds/clock.wav is not in the app bundle"; exit 1; }
for lang in ja en; do
  unzip -l "$IPA" | grep -q "Payload/${APP_NAME}.app/${lang}.lproj/InfoPlist.strings" \
    || { echo "ERROR: ${lang}.lproj/InfoPlist.strings is not in the app bundle"; exit 1; }
done
echo "ローカライズ: ja.lproj / en.lproj OK"
SOUND_COUNT=$(unzip -l "$IPA" | grep -E -c "Payload/${APP_NAME}.app/Sounds/.*\.(wav|m4a)$" || true)
[ "$SOUND_COUNT" = "28" ] || { echo "ERROR: 同梱された音源が28個ではない: $SOUND_COUNT"; exit 1; }
echo "font / Assets.car / Sounds ($SOUND_COUNT): OK"

echo "== Upload to TestFlight"
xcrun altool --upload-app -f "$IPA" -t ios \
  --apiKey "$KEY_ID" --apiIssuer "$ISSUER_ID" --output-format json

# ---------------------------------------------------------------------------
# シミュレータで実際に起動してスクリーンショットを撮り、画面の崩れを自動検出する。
# アップロード後の確認なので、失敗してもビルド自体は失敗させない。
# ---------------------------------------------------------------------------
echo "== Simulator smoke screenshot"
set +e
SMOKE_DIR="$RUNNER_TEMP/smoke"
rm -rf "$SMOKE_DIR"
mkdir -p "$SMOKE_DIR"
SIM_DD="$RUNNER_TEMP/simdd"
if xcodebuild build -project "$APP_NAME.xcodeproj" -scheme "$SCHEME" -configuration Debug \
     -destination 'generic/platform=iOS Simulator' -derivedDataPath "$SIM_DD" \
     CODE_SIGNING_ALLOWED=NO > "$SMOKE_DIR/sim-build.log" 2>&1; then
  SIM_APP=$(find "$SIM_DD/Build/Products/Debug-iphonesimulator" -maxdepth 1 -name "${APP_NAME}.app" | head -n 1)
  echo "sim app: ${SIM_APP:-not found}"
  UDID=$(xcrun simctl list devices available --json | python3 -c 'import json,sys; d=json.load(sys.stdin)["devices"]; c=[x for v in d.values() for x in v if x.get("isAvailable") and x.get("name","").startswith("iPhone")]; print(c[0]["udid"] if c else "")')
  echo "simulator: ${UDID:-none}"
  if [ -n "$SIM_APP" ] && [ -n "$UDID" ]; then
    xcrun simctl boot "$UDID" 2>/dev/null || true
    xcrun simctl bootstatus "$UDID" -b >/dev/null 2>&1 || true
    xcrun simctl install "$UDID" "$SIM_APP" && \
      xcrun simctl launch "$UDID" "$BUNDLE_ID" && \
      sleep 12 && \
      xcrun simctl io "$UDID" screenshot "$SMOKE_DIR/shot.png"
    if [ -f "$SMOKE_DIR/shot.png" ]; then
      sips -s format jpeg -Z 900 -s formatOptions 62 "$SMOKE_DIR/shot.png" --out "$SMOKE_DIR/shot-small.jpg" >/dev/null 2>&1
      if [ -f "$SMOKE_DIR/shot-small.jpg" ]; then
        echo "--- screenshot (base64 jpeg) ---"
        base64 -i "$SMOKE_DIR/shot-small.jpg" | tr -d '\n' | fold -w 900 | sed 's/^/SHOT64: /'
        echo "--- end screenshot ---"
      fi

      # 「ひらく」シートの見た目も確認する（Debug 限定の入口 --smoke-unlock）
      xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
      xcrun simctl launch "$UDID" "$BUNDLE_ID" --smoke-unlock >/dev/null 2>&1 || true
      sleep 8
      xcrun simctl io "$UDID" screenshot "$SMOKE_DIR/unlock.png" >/dev/null 2>&1 || true
      if [ -f "$SMOKE_DIR/unlock.png" ]; then
        sips -s format jpeg -Z 900 -s formatOptions 62 "$SMOKE_DIR/unlock.png" --out "$SMOKE_DIR/unlock-small.jpg" >/dev/null 2>&1
        if [ -f "$SMOKE_DIR/unlock-small.jpg" ]; then
          echo "--- unlock sheet (base64 jpeg) ---"
          base64 -i "$SMOKE_DIR/unlock-small.jpg" | tr -d '\n' | fold -w 900 | sed 's/^/SHOT2: /'
          echo "--- end unlock sheet ---"
        fi
      fi

      # きょういっぱい中（解放状態のヘッダー表示）も確認する（Debug 限定の入口 --smoke-trial）
      xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
      xcrun simctl launch "$UDID" "$BUNDLE_ID" --smoke-trial >/dev/null 2>&1 || true
      sleep 8
      xcrun simctl io "$UDID" screenshot "$SMOKE_DIR/trial.png" >/dev/null 2>&1 || true
      if [ -f "$SMOKE_DIR/trial.png" ]; then
        sips -s format jpeg -Z 900 -s formatOptions 62 "$SMOKE_DIR/trial.png" --out "$SMOKE_DIR/trial-small.jpg" >/dev/null 2>&1
        if [ -f "$SMOKE_DIR/trial-small.jpg" ]; then
          echo "--- trial header (base64 jpeg) ---"
          base64 -i "$SMOKE_DIR/trial-small.jpg" | tr -d '\n' | fold -w 900 | sed 's/^/SHOT3: /'
          echo "--- end trial header ---"
        fi
      fi

      # きょういっぱい中にシートをひらいたところ（広告ボタンが重ならないか）
      xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
      xcrun simctl launch "$UDID" "$BUNDLE_ID" --smoke-trial --smoke-unlock >/dev/null 2>&1 || true
      sleep 8
      xcrun simctl io "$UDID" screenshot "$SMOKE_DIR/trial-sheet.png" >/dev/null 2>&1 || true
      if [ -f "$SMOKE_DIR/trial-sheet.png" ]; then
        sips -s format jpeg -Z 900 -s formatOptions 62 "$SMOKE_DIR/trial-sheet.png" --out "$SMOKE_DIR/trial-sheet-small.jpg" >/dev/null 2>&1
        if [ -f "$SMOKE_DIR/trial-sheet-small.jpg" ]; then
          echo "--- trial sheet (base64 jpeg) ---"
          base64 -i "$SMOKE_DIR/trial-sheet-small.jpg" | tr -d '\n' | fold -w 900 | sed 's/^/SHOT4: /'
          echo "--- end trial sheet ---"
        fi
      fi

      # 買い切り済み（ヘッダーの「こうにゅうずみ」と、シートの解放ずみ表示）
      xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
      xcrun simctl launch "$UDID" "$BUNDLE_ID" --smoke-pro --smoke-unlock >/dev/null 2>&1 || true
      sleep 8
      xcrun simctl io "$UDID" screenshot "$SMOKE_DIR/pro.png" >/dev/null 2>&1 || true
      if [ -f "$SMOKE_DIR/pro.png" ]; then
        sips -s format jpeg -Z 900 -s formatOptions 62 "$SMOKE_DIR/pro.png" --out "$SMOKE_DIR/pro-small.jpg" >/dev/null 2>&1
        if [ -f "$SMOKE_DIR/pro-small.jpg" ]; then
          echo "--- purchased (base64 jpeg) ---"
          base64 -i "$SMOKE_DIR/pro-small.jpg" | tr -d '\n' | fold -w 900 | sed 's/^/SHOT5: /'
          echo "--- end purchased ---"
        fi
      fi
    else
      echo "SIMULATOR SMOKE: screenshot が取れなかった"
    fi
  else
    echo "SIMULATOR SMOKE: シミュレータか .app が見つからない"
  fi
else
  echo "SIMULATOR SMOKE: シミュレータ向けビルドに失敗（TestFlight 配信には影響なし）"
  tail -30 "$SMOKE_DIR/sim-build.log"
fi
set -e

echo "== Done: build $BUILD_NUMBER uploaded"
