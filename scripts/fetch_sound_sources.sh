#!/usr/bin/env bash
# 実録音（CC0）の元ファイルを集める。scripts/build_sounds.py の前に一度だけ実行する。
# 出典・ライセンスの確認記録は docs/sound-licenses.md。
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

# OpenGameArt（CC0）
get rain_amb2.mp3 "https://opengameart.org/sites/default/files/amb_rain2.mp3"
get rain_gutter.mp3 "https://opengameart.org/sites/default/files/rain-gutter-loop_0.mp3"
get waves_beach.mp3 "https://opengameart.org/sites/default/files/audio_preview/jasinski-wave-prev.ogg.mp3"
get drip_loop.mp3 "https://opengameart.org/sites/default/files/atmo.mp3"
get underwater.mp3 "https://opengameart.org/sites/default/files/audio_preview/underwater_or_space_engine.ogg.mp3"
get crickets.mp3 "https://opengameart.org/sites/default/files/crickets-oneloop.mp3"
get fireplace.wav "https://opengameart.org/sites/default/files/fire.wav"
get ticking_clock.wav "https://opengameart.org/sites/default/files/ticking_clock.wav"

# Wikimedia Commons（CC0）
get 363120_fractalstudios_water-trickle.wav "https://upload.wikimedia.org/wikipedia/commons/a/a6/363120_fractalstudios_water-trickle.wav"
get Human_heart_rate.flac "https://upload.wikimedia.org/wikipedia/commons/a/a4/Human_heart_rate.flac"
get Taiwan_railways_EP727_train_cars_sounds.ogg "https://upload.wikimedia.org/wikipedia/commons/8/83/Taiwan_railways_EP727_train_cars_sounds.ogg"
get Polyphon_-_Auf_dem_See.ogg "https://upload.wikimedia.org/wikipedia/commons/0/08/Polyphon_-_Auf_dem_See.ogg"

echo "done: $DEST"
