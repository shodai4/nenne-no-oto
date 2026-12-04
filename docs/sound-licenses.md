# ねんねの音 — 音源の出典とライセンス

最終確認日: 2026-12-04（すべての音源ページで、ライセンスが **CC0（Public Domain）** であることを直接確認済み）

- 本アプリの音源は、**CC0 の実録音**（12音）と、**このリポジトリの `scripts/generate_sounds.py` で作る自前合成**（16音）だけで構成しています。
- CC BY / CC BY-SA / 非商用ライセンスの音源は **1つも使っていません**。
- CC0 は「著作権者が権利を放棄した」ライセンスで、商用利用・改変・クレジット表記なしでの再配布ができます。それでも出典はここに残します。

## 実録音（CC0）— 12音

| アプリの音 | ファイル | 出典（ページ） | ライセンス確認 | 作成者 | 元の録音の内容 |
| --- | --- | --- | --- | --- | --- |
| あめ `rain` | rain.m4a | https://opengameart.org/content/amb-rain-loop-2 | ページ内に `CC0` 表示（ライセンス欄） | Kresiek The Furry | GoPro Hero 12 で録った雨（ロング） |
| こさめ `light_rain` | light_rain.m4a | https://opengameart.org/content/rain-gutter-loop | 同 `CC0` | Ogrebane | 屋根と雨どいに落ちる雨のループ |
| なみ `waves` | waves.m4a | https://opengameart.org/content/beach-ocean-waves | 同 `CC0` | jasinski（freesound 由来） | 海岸の波打ち際 |
| こがわ `stream` | stream.m4a | https://commons.wikimedia.org/wiki/File:363120_fractalstudios_water-trickle.wav | Wikimedia Commons API の `LicenseShortName: CC0` / https://creativecommons.org/publicdomain/zero/1.0/ | FractalStudios | 森の小川のせせらぎ（Zoom H1） |
| すいどう `tap_water` | tap_water.m4a | https://opengameart.org/content/dripping-water-loop | ページ内に `CC0` 表示 | Independent.nu | 水滴のループ（蛇口のしずく） |
| みずのなか `underwater` | underwater.m4a | https://opengameart.org/content/underwater-or-space-engine-rumble | 同 `CC0` | gmason | 荒れた日の海を 200Hz でローパスした水中の唸り |
| むしのこえ `night_insects` | night_insects.m4a | https://opengameart.org/content/crickets-ambient-noise-loopable | 同 `CC0` | Wolfgang_ | 夜のコオロギ（11秒のループ） |
| たきび `bonfire` | bonfire.m4a | https://opengameart.org/content/fireplace-sound-loop | 同 `CC0` | PagDev | 薪のはぜる暖炉のループ |
| しんおん `heartbeat` | heartbeat.m4a | https://commons.wikimedia.org/wiki/File:Human_heart_rate.flac | API の `LicenseShortName: CC0` | Wilfredo Rodríguez (Wilfredor) | 心音の聴診録音 |
| でんしゃ `train` | train.m4a | https://commons.wikimedia.org/wiki/File:Taiwan_railways_EP727_train_cars_sounds.ogg | API の `LicenseShortName: CC0` | Jidanni | 台湾鉄道 EP727 の車内音 |
| オルゴール `music_box` | music_box.m4a | https://commons.wikimedia.org/wiki/File:Polyphon_-_Auf_dem_See.ogg | API の `LicenseShortName: CC0` | 作者不明（1890年頃の Polyphon 蓄音機、著作権消滅） | 実物のアンティーク・オルゴール演奏 |
| とけい `clock` | clock.m4a | https://opengameart.org/content/ticking-clock | ページ内に `CC0` 表示 | bart | 振り子時計の秒針（8回分のループ） |

## 自前合成 — 16音

`scripts/generate_sounds.py` が、外部の音源を一切使わずに波形から作っています（ライセンスの心配がない音）。
純ノイズ系と、明確な CC0 実録音が見つからなかった音はこちらです。

| アプリの音 | ファイル | 作り方 |
| --- | --- | --- |
| ホワイト `white_noise` | white_noise.m4a | 自前合成（白色雑音・高域を丸める） |
| ピンク `pink_noise` | pink_noise.m4a | 自前合成（1/f 特性） |
| ブラウン `brown_noise` | brown_noise.m4a | 自前合成（低域寄りの雑音） |
| たき `waterfall` | waterfall.m4a | 自前合成（滝の帯域ノイズ） |
| ドライヤー `dryer` | dryer.m4a | 自前合成（モーター音＋風切り） |
| そうじき `vacuum` | vacuum.m4a | 自前合成（モーター音＋吸引ノイズ） |
| かんき `ventilation` | ventilation.m4a | 自前合成（換気扇の低い唸り） |
| せんぷうき `fan` | fan.m4a | 自前合成（羽根の風切り） |
| せんたく `washing_machine` | washing_machine.m4a | 自前合成（モーター＋水の跳ね） |
| ビニール `plastic_bag` | plastic_bag.m4a | 自前合成（袋のこすれ） |
| ラーメン `slurp` | slurp.m4a | 自前合成（すする音） |
| おなか `womb` | womb.m4a | 自前合成（胎内の血流音） |
| シーシー `shushing` | shushing.m4a | 自前合成（シーッという息） |
| くるま `car` | car.m4a | 自前合成（車内のロードノイズ） |
| シャワー `shower` | shower.m4a | 自前合成（水しぶき＋粒＋配管の唸り） |
| そよかぜ `breeze` | breeze.m4a | 自前合成（ゆっくり寄せる風） |

## 加工のしかた（`scripts/build_sounds.py`）

実録音は、次の手順で「寝かしつけ用のループ」に整えています。

1. **区間選び**: 0.5秒ごとの音量を計算し、いちばん平坦な 10〜20秒を切り出す（曲ものは頭から）。
2. **シームレスループ**: 末尾と先頭を 0.8〜1.5秒クロスフェードして、継ぎ目が鳴らないようにする。
3. **音量そろえ**: 鳴っている時間帯の RMS を 0.09 前後に統一。粒の多い音（しずく・時計など）は山が高いぶん、聞こえ方に合わせてカタログ側の `gain` で少し持ち上げています。
4. **高域チェック**: 12kHz 以上のエネルギー比を測り、耳に刺さらないよう 15kHz でローパス。
5. **圧縮**: AAC 96kbps / 44.1kHz / モノラル（.m4a）に変換。28音で合計約 4.2MB（WAV 時代は約 22MB）。

## 更新するときの約束

- 新しい音源を足すときは、**ページ上で CC0 と書かれているものだけ**を使い、この表に URL・確認日・作成者を追記する。
- 「CC0 っぽい」だけのサイト（Pixabay・Zapsplat・BBC など）は、ライセンスが CC0 ではないので使わない。
