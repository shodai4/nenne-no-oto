#!/usr/bin/env bash
# 実録音（CC0）の元ファイルを集める。scripts/build_sounds.py の前に一度だけ実行する。
# 出典・ライセンスの確認記録は docs/sound-licenses.md。
#   OpenGameArt … CC0 のゲーム用音（ページ内に CC0 表示）
#   Wikimedia Commons … API の LicenseShortName が CC0
#   Freesound … サウンドページのライセンスが CC0（creativecommons.org/publicdomain/zero/1.0/）
set -euo pipefail

DEST="${1:-sound-src}"
mkdir -p "$DEST"

get() {
  local name="$1" url="$2"
  if [ -f "$DEST/$name" ]; then
    echo "skip $name"
    return
  fi
  curl -fsSL -A "Mozilla/5.0 (nenne-no-oto build)" "$url" -o "$DEST/$name"
  echo "ok   $name ($(wc -c < "$DEST/$name") bytes)"
}

# --- OpenGameArt（CC0） -----------------------------------------------------
get rain_amb2.mp3 "https://opengameart.org/sites/default/files/amb_rain2.mp3"
get rain_gutter.mp3 "https://opengameart.org/sites/default/files/rain-gutter-loop_0.mp3"
get waves_beach.mp3 "https://opengameart.org/sites/default/files/audio_preview/jasinski-wave-prev.ogg.mp3"
get drip_loop.mp3 "https://opengameart.org/sites/default/files/atmo.mp3"
get underwater.mp3 "https://opengameart.org/sites/default/files/audio_preview/underwater_or_space_engine.ogg.mp3"
get crickets.mp3 "https://opengameart.org/sites/default/files/crickets-oneloop.mp3"
get fireplace.wav "https://opengameart.org/sites/default/files/fire.wav"
get ticking_clock.wav "https://opengameart.org/sites/default/files/ticking_clock.wav"

# --- Wikimedia Commons（CC0） -----------------------------------------------
get 363120_fractalstudios_water-trickle.wav "https://upload.wikimedia.org/wikipedia/commons/a/a6/363120_fractalstudios_water-trickle.wav"
get Human_heart_rate.flac "https://upload.wikimedia.org/wikipedia/commons/a/a4/Human_heart_rate.flac"

# --- Freesound（CC0・試聴用 hq mp3） ----------------------------------------
#   滝
get fs_waterfall.mp3 "https://cdn.freesound.org/previews/215/215711_4034520-hq.mp3"
#   ドライヤー
get fs_hair_dryer.mp3 "https://cdn.freesound.org/previews/815/815169_16786392-hq.mp3"
#   掃除機
get fs_vacuum.mp3 "https://cdn.freesound.org/previews/701/701272_1629501-hq.mp3"
#   換気扇
get fs_ventilation.mp3 "https://cdn.freesound.org/previews/452/452146_7522579-hq.mp3"
#   扇風機
get fs_fan.mp3 "https://cdn.freesound.org/previews/170/170870_1038806-hq.mp3"
#   洗濯機
get fs_washing_machine.mp3 "https://cdn.freesound.org/previews/637/637933_612689-hq.mp3"
#   ビニール袋
get fs_plastic_bag.mp3 "https://cdn.freesound.org/previews/278/278125_2412207-hq.mp3"
#   ふね（湖の帆船のキャビン・船体に当たる波）
get fs_boat.mp3 "https://cdn.freesound.org/previews/851/851577_18387771-hq.mp3"
#   たいどう（CTG＝分娩監視装置の録音。胎児の心音＋胎動の「ドスッ」）
get fs_ctg_fetal_movement.mp3 "https://cdn.freesound.org/previews/167/167058_836271-hq.mp3"
#   くるま（一定速度で走る車内のロードノイズ）
get fs_car_road.mp3 "https://cdn.freesound.org/previews/778/778380_8927049-hq.mp3"
#   シャワー
get fs_shower.mp3 "https://cdn.freesound.org/previews/563/563003_12494300-hq.mp3"
#   そよかぜ（木々をわたる風）
get fs_breeze.mp3 "https://cdn.freesound.org/previews/864/864385_5287430-hq.mp3"
#   電車の中
get fs_train.mp3 "https://cdn.freesound.org/previews/712/712292_6742895-hq.mp3"
#   オルゴール（ブラームス ワルツ 作品39-3）
get fs_music_box.mp3 "https://cdn.freesound.org/previews/369/369405_6812364-hq.mp3"
#   ラーメン（家族でラーメンをすする音）
get fs_ramen.mp3 "https://cdn.freesound.org/previews/382/382576_313780-hq.mp3"

echo "done: $DEST"
