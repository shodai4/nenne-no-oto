#!/usr/bin/env bash
# AdMob の静的フレームワークを取得する。
#
# SwiftPM のパッケージとして入れると、フレームワークがアプリ内（Frameworks/）に
# 埋め込まれる。署名を切って作るアーカイブではその中身が未署名のまま残り、
# TestFlight へのアップロードが ITMS-90035（Invalid Signature）で弾かれる。
# ここでは xcframework を直接ダウンロードし、静的リンク（embed なし）で使う。
set -euo pipefail

VERSION="11.13.0"
CHECKSUM="f2c09c60ee331ce029f563304ad73a481d57ace0d4bc11ce33a2bf59497c59bf"
URL="https://dl.google.com/googleadmobadssdk/f2c09c60ee331ce0/googlemobileadsios-spm-${VERSION}.zip"
DEST="Vendor/GoogleMobileAds.xcframework"

if [ -d "$DEST" ]; then
  echo "GoogleMobileAds.xcframework: 取得済み"
  exit 0
fi

mkdir -p Vendor
ZIP="$(mktemp -t googlemobileads).zip"
curl -fsSL "$URL" -o "$ZIP"
echo "${CHECKSUM}  ${ZIP}" | shasum -a 256 -c -
unzip -q "$ZIP" -d Vendor
rm -f "$ZIP"
test -d "$DEST"
echo "GoogleMobileAds.xcframework: 展開しました（${VERSION}）"
