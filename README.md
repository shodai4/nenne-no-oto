# ねんねの音

赤ちゃんが泣き止む音・寝かしつけに特化した、単機能のiOSアプリ。
28種の環境音を **すべてアプリ内に同梱**（外部配信なし・完全オフライン）し、
ドット絵のタイルを1タップで鳴らせる。画面は夜の寝室向けの濃紺で、文字は最小限。

- 言語: 日本語／英語（端末の優先言語が日本語以外のとき英語。`Sources/L10n.swift`・`Resources/{ja,en}.lproj/InfoPlist.strings`）
- Bundle ID: `com.shodai4.nenneoto`
- 対応: iOS 17.0 以上 / iPhone（縦のみ）
- フォント: DotGothic16（SIL OFL 1.1）
- 広告: 普段は画面下部の AdMob バナー1本だけ（Proで非表示）。勝手に出る全画面広告はなし
- 課金: 買い切り Pro `com.shodai4.nenneoto.pro`（¥600）
- 再生: **既定は1音だけ**。別のタイルを押すと、いまの音がフェードして入れ替わる。
  ヘッダーの「かさねる」トグルをオンにすると3音まで重ねられる（Pro／きょういっぱい）
- おためし: ロック中の音やミックスを押したときだけ「広告を見て 今日いっぱいつかう」か「買い切り」を2択で出す
  （AdMob リワード `ca-app-pub-5739782559889389/5855277422`。期限は「見た日の翌 0:00」までで、端末内の UserDefaults だけ）

## 音源

`Resources/Sounds/` の28音は `python3 scripts/build_sounds.py` で作る。
内訳は次の2種類だけで、CC0 以外のライセンスは使っていない。

- **CC0 の実録音 25音**（雨・波・小川・滝・焚き火・心音・胎動（おなかの中の音）・電車・船・車・オルゴール・
  ドライヤー・掃除機・換気扇・扇風機・洗濯機・シャワー・時計など）
- **自前合成 3音**（`python3 scripts/generate_sounds.py`。ホワイト／ピンク／ブラウンだけ）

ループの作り方は音の性質で4とおり（拍の整数倍で切る `periodic`、等パワーのクロスフェード `steady`、
静かなところで切る `quietcut`、素材そのまま `whole`）。拍が命の6音（とけい・しんおん・
むしのこえ・すいどう・オルゴール・たいどう）は、AAC のエンコーダ詰め物で継ぎ目が
ずれないよう **WAV（PCM）** で同梱する。ほかは AAC 96kbps。

`docs/loop-check.md`（自動生成）と `scripts/verify_loops.py`（CI）が、サンプル数・拍の整数倍・
継ぎ目の静かさを数値で点検する。出典とライセンス確認の記録は `docs/sound-licenses.md`。

無料10音: ホワイトノイズ / ピンクノイズ / ブラウンノイズ / あめ / こさめ / なみ / おがわ / たき / すいどう / みずのなか
Pro: 残り18音 + 3音までの重ねがけ（かさねるトグル） + 広告非表示

## アイコン

`python3 scripts/generate_icons.py` が
28音ぶんの16x16ドット絵・ヘッダーのマスコット・アプリアイコン（1024px）を生成し、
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
