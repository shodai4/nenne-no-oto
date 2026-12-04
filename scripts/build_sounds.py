#!/usr/bin/env python3
"""ねんねの音: 25+3音をまとめて作る。

- 実録音（CC0）… sound-src/ に置いた音源から、静かな区間を選んで
  10〜20秒にトリミングし、クロスフェードで継ぎ目を消し、音量をそろえる。
- 自前合成 … scripts/generate_sounds.py の合成音をそのまま使う。
- 仕上げに AAC（.m4a / 44.1kHz / モノラル / 96kbps）へ圧縮する。

どの音がどちらか、出典とライセンスは docs/sound-licenses.md に書く。
実行: python3 scripts/build_sounds.py [--keep-wav]
"""
from __future__ import annotations

import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import generate_sounds as gs  # noqa: E402

SR = gs.SR
OUT = ROOT / "Resources" / "Sounds"
SRC = Path("/workspace/sound-src")
FFMPEG = "/workspace/tools/bin/ffmpeg"

# 実録音（CC0）。ファイル名, 長さ(秒), クロスフェード(秒), 選び方
#   "steady" … いちばん音量の安定した区間を選ぶ（環境音向け）
#   "start"  … 頭から（曲もの向け）
#   "tile"   … もともと短いループを繰り返して長さを出す
REAL: dict[str, tuple[str, float, float, str]] = {
    "rain": ("rain_amb2.mp3", 20.0, 1.5, "steady"),
    "light_rain": ("rain_gutter.mp3", 18.0, 1.2, "steady"),
    "waves": ("waves_beach.mp3", 12.5, 1.2, "steady"),
    "stream": ("363120_fractalstudios_water-trickle.wav", 20.0, 1.5, "steady"),
    "tap_ water": ("drip_loop.mp3", 16.0, 1.0, "steady"),
    "underwater": ("underwater.mp3", 20.0, 1.5, "steady"),
    "night_insects": ("crickets.mp3", 18.0, 1.5, "steady"),
    "bonfire": ("fireplace.wav", 20.0, 1.5, "steady"),
    "heartbeat": ("Human_heart_rate.flac", 16.0, 0.8, "steady"),
    "train": ("Taiwan_railways_EP727_train_cars_sounds.ogg", 20.0, 1.5, "steady"),
    "music_box": ("Polyphon_-_Auf_dem_See.ogg", 20.0, 1.5, "start"),
    "clock": ("ticking_clock.wav", 16.0, 0.25, "tile"),
}
REAL["tap_water"] = REAL.pop("tap_ water")

# 自前合成で残す音（それ以外で REAL にないものは合成）
TARGET_RMS = 0.10


def decode(path: Path) -> np.ndarray:
    cmd = [
        FFMPEG, "-v", "error", "-i", str(path), "-f", "f32le",
        "-acodec", "pcm_f32le", "-ac", "1", "-ar", str(SR), "-",
    ]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def tile_to(x: np.ndarray, seconds: float) -> np.ndarray:
    n = int(seconds * SR)
    if len(x) >= n:
        return x[:n]
    reps = int(np.ceil(n / len(x)))
    return np.tile(x, reps)[:n]


def best_window(x: np.ndarray, seconds: float) -> np.ndarray:
    """0.5秒ごとの音量を見て、いちばん平坦な区間を取る。"""
    frame = int(0.5 * SR)
    usable = len(x) - (len(x) % frame)
    if usable < frame * 8:
        return tile_to(x, seconds)
    frames = x[:usable].reshape(-1, frame)
    rms = np.sqrt((frames ** 2).mean(axis=1)) + 1e-9
    need = int(round(seconds / 0.5))
    if need >= len(rms):
        return tile_to(x, seconds)
    c1 = np.concatenate([[0.0], np.cumsum(rms)])
    c2 = np.concatenate([[0.0], np.cumsum(rms ** 2)])
    best = None
    for start in range(0, len(rms) - need + 1):
        total = c1[start + need] - c1[start]
        if total <= 1e-6:
            continue
        sq = c2[start + need] - c2[start]
        mean = total / need
        std = max(sq / need - mean * mean, 0.0) ** 0.5
        score = std / mean
        if best is None or score < best[0]:
            best = (score, start)
    start = best[1] * frame if best else 0
    return x[start:start + int(seconds * SR)]


def match_level(x: np.ndarray, target: float = 0.09, peak_cap: float = 0.95) -> np.ndarray:
    """鳴っている時間帯の大きさをそろえる（粒の多い音でも小さくなりすぎない）。"""
    frame = int(0.4 * SR)
    usable = len(x) - (len(x) % frame)
    if usable >= frame * 4:
        frames = x[:usable].reshape(-1, frame)
        rms = np.sqrt((frames ** 2).mean(axis=1)) + 1e-9
        active = rms[rms > np.percentile(rms, 25)]
        base = float(active.mean()) if len(active) else float(rms.mean())
    else:
        base = float(np.sqrt(np.mean(x ** 2))) + 1e-9
    y = x * (target / base)
    peak = float(np.max(np.abs(y)))
    if peak > peak_cap:
        y = y * (peak_cap / peak)
    return y


def hf_ratio(x: np.ndarray, cut: float = 12000.0) -> float:
    spec = np.abs(np.fft.rfft(x)) ** 2
    freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
    total = spec.sum() + 1e-12
    return float(spec[freqs > cut].sum() / total)


def write_wav(path: Path, x: np.ndarray) -> None:
    data = np.clip(x, -1.0, 1.0)
    pcm = (data * 32767.0).astype("<i2")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(pcm.tobytes())


def encode_m4a(wav_path: Path, out_path: Path) -> None:
    cmd = [
        FFMPEG, "-y", "-v", "error", "-i", str(wav_path),
        "-c:a", "aac", "-b:a", "96k", "-ar", str(SR), "-ac", "1",
        "-movflags", "+faststart", str(out_path),
    ]
    subprocess.run(cmd, check=True)


SYNTH = {name: fn for name, fn, _xf, _t in gs.SOUNDS}


def main() -> int:
    keep_wav = "--keep-wav" in sys.argv
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="nenne-sounds-"))

    names = [name for name, _fn, _xf, _t in gs.SOUNDS] + ["clock"]
    total = 0
    for name in names:
        if name in REAL:
            src_name, seconds, xf, mode = REAL[name]
            src = SRC / src_name
            if not src.exists():
                print(f"NG: 音源がない {src}", file=sys.stderr)
                return 1
            x = decode(src)
            if mode == "start":
                x = x[int(0.5 * SR):]
                x = x[: int(seconds * SR)]
            elif mode == "tile":
                x = tile_to(x, seconds)
            else:
                x = best_window(x, seconds)
            before = hf_ratio(x)
            x = gs.loopify(x, xf)
            x = gs.remove_dc(x)
            x = gs.lowpass(x, 15000)
            x = gs.normalize(x, 0.86)
            x = match_level(x)
            after = hf_ratio(x)
            kind = f"real {src_name}  hf {before:.2f}->{after:.2f}"
        else:
            fn = SYNTH[name]
            x = fn()
            x = gs.loopify(x, 0.9)
            x = gs.remove_dc(x)
            x = gs.lowpass(x, 15000)
            x = gs.normalize(x, 0.86)
            x = match_level(x)
            kind = "synth"

        wav_path = tmp / f"{name}.wav"
        write_wav(wav_path, x)
        out_path = OUT / f"{name}.m4a"
        encode_m4a(wav_path, out_path)
        rms = float(np.sqrt(np.mean(x ** 2)))
        peak = float(np.max(np.abs(x)))
        total += out_path.stat().st_size
        print(f"{name:15s} {len(x) / SR:5.1f}s rms {rms:.3f} peak {peak:.2f} "
              f"{out_path.stat().st_size // 1024:4d}KB  {kind}")

    for old in OUT.glob("*.wav"):
        if not keep_wav:
            old.unlink()
    print(f"{len(names)} sounds / {total / 1024 / 1024:.1f}MB (m4a)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
