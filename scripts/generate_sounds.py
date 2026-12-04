#!/usr/bin/env python3
"""ねんねの音: 純ノイズ3種（ホワイト・ピンク・ブラウン）を合成する。

この3音だけは「本物の録音」に向いた素材がないので、波形から作る。
それ以外の25音は CC0 の実録音で、scripts/build_sounds.py が組み立てる。

出力は Resources/Sounds/*.wav（44.1kHz / 16bit / モノラル）。
ループの境目が鳴らないよう、末尾と先頭を短くクロスフェードして切り詰める。
赤ちゃんの耳に刺さらないよう、高いところは丸め、山はつぶさない。
"""

from __future__ import annotations

import wave
from pathlib import Path

import numpy as np

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Resources" / "Sounds"


def rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


# --- フィルタ（窓関数つきの FIR。scipy を使わない） -------------------------


def _lowpass_kernel(cutoff: float, taps: int) -> np.ndarray:
    taps = taps if taps % 2 == 1 else taps + 1
    k = np.arange(taps) - (taps - 1) / 2
    h = 2 * cutoff / SR * np.sinc(2 * cutoff / SR * k) * np.hamming(taps)
    return h / h.sum()


def lowpass(x: np.ndarray, cutoff: float, taps: int = 511) -> np.ndarray:
    h = _lowpass_kernel(cutoff, taps)
    pad = len(h) // 2
    padded = np.pad(x, pad, mode="reflect")
    return np.convolve(padded, h, mode="same")[pad:pad + len(x)]


def highpass(x: np.ndarray, cutoff: float, taps: int = 511) -> np.ndarray:
    h = _lowpass_kernel(cutoff, taps)
    h = -h
    h[len(h) // 2] += 1.0
    pad = len(h) // 2
    padded = np.pad(x, pad, mode="reflect")
    return np.convolve(padded, h, mode="same")[pad:pad + len(x)]


def bandpass(x: np.ndarray, low: float, high: float, taps: int = 511) -> np.ndarray:
    return highpass(lowpass(x, high, taps), low, taps)


# --- 仕上げ -----------------------------------------------------------------


def loopify(x: np.ndarray, crossfade: float) -> np.ndarray:
    """末尾を先頭に重ねて、環になったとき継ぎ目が鳴らないようにする。"""
    n = int(crossfade * SR)
    if n <= 0 or n * 2 >= len(x):
        return x
    head = x[:n]
    tail = x[-n:]
    weight = np.linspace(0.0, 1.0, n, endpoint=False)
    joined = x[:-n].copy()
    joined[-n:] = tail * (1 - weight) + head * weight
    return joined


def normalize(x: np.ndarray, peak: float = 0.86) -> np.ndarray:
    top = float(np.max(np.abs(x)))
    if top <= 0:
        return x
    return x / top * peak


def loudness(x: np.ndarray, target_rms: float, peak_cap: float = 0.95) -> np.ndarray:
    """耳に届く大きさをそろえる。山が高すぎるときは、丸めて抑える。"""
    rms = float(np.sqrt(np.mean(x ** 2)))
    if rms <= 0:
        return x
    y = x * (target_rms / rms)
    top = float(np.max(np.abs(y)))
    if top > peak_cap:
        y = np.tanh(y * (peak_cap / max(top, 1e-9)) * 1.15) / 1.15
    return y


def peak_level(x: np.ndarray, target_peak: float) -> np.ndarray:
    """山の高い音（粒・オルゴール）は、山を基準に大きさを決める。"""
    top = float(np.max(np.abs(x)))
    if top <= 0:
        return x
    return x * (target_peak / top)


def remove_dc(x: np.ndarray) -> np.ndarray:
    return x - float(np.mean(x))


def write_wav(path: Path, x: np.ndarray) -> None:
    data = np.clip(x, -1.0, 1.0)
    pcm = (data * 32767.0).astype("<i2")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(pcm.tobytes())


# --- ノイズ系 ---------------------------------------------------------------


def make_white_noise() -> np.ndarray:
    """一定のざらつき。夜に耳を刺さないよう、上のほうを丸める。"""
    r = rng(11)
    n = int(10.0 * SR)
    t = np.arange(n) / SR
    x = r.normal(0, 1, n)
    x = highpass(x, 90)
    x = lowpass(x, 6800)
    mod = 1 + 0.06 * np.sin(2 * np.pi * 0.17 * t + 0.7) + 0.03 * np.sin(2 * np.pi * 0.07 * t)
    return x * mod


def make_pink_noise() -> np.ndarray:
    """ピンクノイズ。低いところが少し厚い、やわらかいざらつき。"""
    r = rng(13)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    spec = np.fft.rfft(r.normal(0, 1, n))
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    freqs[0] = freqs[1]
    shaped = spec / np.sqrt(freqs)
    x = np.fft.irfft(shaped, n)
    x = highpass(x, 60)
    x = lowpass(x, 6000)
    mod = 1 + 0.05 * np.sin(2 * np.pi * 0.13 * t + 0.2)
    return x * mod


def make_brown_noise() -> np.ndarray:
    """ブラウンノイズ。低いほうに寄った、深いざわめき。"""
    r = rng(17)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    white = r.normal(0, 1, n)
    walk = np.cumsum(white)
    walk = walk - np.linspace(walk[0], walk[-1], n)  # 環にして戻るように傾きを抜く
    walk = lowpass(walk, 900)
    walk = highpass(walk, 30)
    mod = 1 + 0.04 * np.sin(2 * np.pi * 0.09 * t)
    return walk * mod



SOUNDS = [
    # name, builder, crossfade, target rms
    ("white_noise", make_white_noise, 0.9, 0.120),
    ("pink_noise", make_pink_noise, 0.9, 0.120),
    ("brown_noise", make_brown_noise, 0.9, 0.120),
]


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    total = 0
    for name, build, crossfade, target in SOUNDS:
        x = build()
        x = loopify(x, crossfade)
        x = remove_dc(x)
        x = normalize(x)
        # 負の目標値は「山の高さ」を基準にする（粒の多い音・オルゴール向け）
        x = peak_level(x, -target) if target < 0 else loudness(x, target)
        path = OUT / f"{name}.wav"
        write_wav(path, x)
        seconds = len(x) / SR
        rms = float(np.sqrt(np.mean(x ** 2)))
        total += path.stat().st_size
        print(
            f"{path.name}: {seconds:5.2f}s  peak {np.max(np.abs(x)):.2f}  rms {rms:.3f}  {path.stat().st_size // 1024}KB"
        )
    print(f"{len(SOUNDS)} sounds / {total / 1024 / 1024:.1f}MB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
