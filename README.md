# ねんねの音

赤ちゃんが泣き止む音・寝かしつけに特化した、単機能のiOSアプリ。
25種の環境音を **すべてアプリ内で自前合成**（外部配信なし・完全オフライン）し、
ドット絵のタイルを1タップで鳴らせる。画面は夜の寝室向けの濃紺で、文字は最小限。

- Bundle ID: `com.shodai4.nenneoto`
- 対応: iOS 17.0 以上 / iPhone（縦のみ）
- フォント: DotGothic16（SIL OFL 1.1）
- 広告: 普段は画面下部の AdMob バナー1本だけ（Proで非表示）。勝手に出る全画面広告はなし
- 課金: 買い切り Pro `com.shodai4.nenneoto.pro`（¥600）
- おためし: ロック中の音やミックスを押したときだけ「動画で1時間」か「買い切り」を2択で出す
  （AdMob リワード `ca-app-pub-5739782559889389/5855277422`。期限は端末内の UserDefaults だけ）

## 音源

`Resources/Sounds/*.wav`（44.1kHz / 16bit / モノラル）は
`python3 scripts/generate_sounds.py` で生成する。手で用意した素材は使っていない。
末尾と先頭をクロスフェードして環にし、継ぎ目が鳴らないようにしている。

無料4音: ホワイトノイズ / あめ / しんおん / ドライヤー
Pro: 残り21音 + 3音までの重ねがけ + 広告非表示

## アイコン

`python3 scripts/generate_icons.py` が
25音ぶんの16x16ドット絵・ヘッダーのマスコット・アプリアイコン（1024px）を生成し、
`Sources/PixelArtData.swift` に埋め込む。確認用に `scripts/preview/` へPNGも書く。

## ビルド

XcodeGen でプロジェクトを作る（`.xcodeproj` はリポジトリに入れない）。

```sh
bash scripts/fetch-google-mobile-ads.sh
xcodegen generate
open NenneNoOto.xcodeproj
```

## TestFlight

`main` への push で GitHub Actions（`.github/workflows/ios.yml`）が走り、
App Store Connect へビルドをアップロードする。

必要な Secrets:

| Secret | 内容 |
| --- | --- |
| `APP_STORE_CONNECT_KEY_ID` | App Store Connect API キーの Key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID |
| `APP_STORE_CONNECT_PRIVATE_KEY` | `.p8` の中身 |
| `APPLE_TEAM_ID` | 86WNUS2875 |
