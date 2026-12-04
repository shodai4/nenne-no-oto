#!/usr/bin/env python3
"""ねんねの音: アプリに入れる環境音を合成する。

外部から音源を持ち込まず、すべてこのスクリプトで作る。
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


# --- 水・自然 ---------------------------------------------------------------


def make_rain() -> np.ndarray:
    """細かい雨。下地のざわめきと、粒の音を重ねる。"""
    r = rng(23)
    dur = 13.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    body = lowpass(r.normal(0, 1, n), 2400) * 0.50
    hiss = lowpass(r.normal(0, 1, n), 9500) * 0.32
    mod = 0.86 + 0.14 * np.sin(2 * np.pi * 0.05 * t + 0.4)
    x = (body + hiss) * mod

    for _ in range(170):
        start = int(r.uniform(0.0, dur - 0.08) * SR)
        length = int(r.uniform(0.006, 0.030) * SR)
        if start + length >= n:
            continue
        freq = r.uniform(900, 5200)
        tt = np.arange(length) / SR
        env = np.exp(-tt / r.uniform(0.003, 0.010))
        ping = np.sin(2 * np.pi * freq * tt) * env * r.uniform(0.04, 0.20)
        x[start:start + length] += ping

    x += 0.04 * np.sin(2 * np.pi * 68 * t + 1.1) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.03 * t))
    return x


def make_light_rain() -> np.ndarray:
    """小雨。屋根に当たる、まばらで細い音。"""
    r = rng(29)
    dur = 12.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    body = lowpass(r.normal(0, 1, n), 1500) * 0.30
    hiss = lowpass(r.normal(0, 1, n), 7000) * 0.20
    x = (body + hiss) * (0.9 + 0.1 * np.sin(2 * np.pi * 0.04 * t))

    for _ in range(90):
        start = int(r.uniform(0.0, dur - 0.08) * SR)
        length = int(r.uniform(0.005, 0.022) * SR)
        if start + length >= n:
            continue
        freq = r.uniform(1200, 4200)
        tt = np.arange(length) / SR
        env = np.exp(-tt / r.uniform(0.002, 0.007))
        x[start:start + length] += np.sin(2 * np.pi * freq * tt) * env * r.uniform(0.05, 0.16)
    return x


def make_waves() -> np.ndarray:
    """波の音。寄せては返す、ゆっくりした満ち引き。"""
    r = rng(71)
    dur = 15.0
    period = 5.0  # ちょうど3回ぶん。環にしても満ち引きが途切れない
    n = int(dur * SR)
    t = np.arange(n) / SR

    phase = 2 * np.pi * t / period
    swell = (0.5 + 0.5 * np.cos(phase + np.pi)) ** 1.7
    foam = swell ** 2.4

    body = lowpass(r.normal(0, 1, n), 1300) * 0.75
    deep = lowpass(r.normal(0, 1, n), 240) * 0.80
    hiss = bandpass(r.normal(0, 1, n), 2200, 7000) * 0.55
    x = (body + deep) * (0.55 + 0.75 * swell) + hiss * (0.12 + 0.85 * foam)
    pull = 0.03 * np.sin(phase * 2 + 0.6)
    return x * (1 + pull)


def make_stream() -> np.ndarray:
    """小川。さらさら流れながら、ところどころ泡がはじける。"""
    r = rng(73)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    flow = bandpass(r.normal(0, 1, n), 300, 4600) * 0.75
    low = lowpass(r.normal(0, 1, n), 700) * 0.55
    mod = 1 + 0.06 * np.sin(2 * np.pi * 0.23 * t + 0.3) + 0.04 * np.sin(2 * np.pi * 0.61 * t)
    x = (flow + low) * mod

    for _ in range(220):
        start = int(r.uniform(0.0, dur - 0.10) * SR)
        length = int(r.uniform(0.015, 0.055) * SR)
        if start + length >= n:
            continue
        freq = r.uniform(420, 1700)
        tt = np.arange(length) / SR
        env = (1 - np.exp(-tt / 0.004)) * np.exp(-tt / r.uniform(0.012, 0.035))
        blip = np.sin(2 * np.pi * freq * tt) * env * r.uniform(0.02, 0.075)
        x[start:start + length] += blip
    return lowpass(x, 6000)


def make_waterfall() -> np.ndarray:
    """滝。太い水の柱と、砕ける細かいしぶき。"""
    r = rng(31)
    dur = 11.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    column = lowpass(r.normal(0, 1, n), 1800) * 0.95
    deep = lowpass(r.normal(0, 1, n), 300) * 0.85
    spray = bandpass(r.normal(0, 1, n), 2500, 8000) * 0.42
    swell = 1 + 0.05 * np.sin(2 * np.pi * 0.11 * t + 0.5) + 0.03 * np.sin(2 * np.pi * 0.27 * t)
    x = (column + deep + spray) * swell

    for _ in range(120):
        start = int(r.uniform(0.0, dur - 0.06) * SR)
        length = int(r.uniform(0.004, 0.020) * SR)
        if start + length >= n:
            continue
        tt = np.arange(length) / SR
        env = np.exp(-tt / r.uniform(0.002, 0.006))
        spray_hit = r.normal(0, 1, length) * env * r.uniform(0.05, 0.18)
        x[start:start + length] += spray_hit
    return lowpass(x, 9000)


def make_tap_water() -> np.ndarray:
    """水道。蛇口から落ちる、細く一定の水。"""
    r = rng(37)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    pour = bandpass(r.normal(0, 1, n), 700, 5200) * 0.55
    body = lowpass(r.normal(0, 1, n), 900) * 0.35
    x = pour + body

    # 水面を叩く、細かい泡
    for _ in range(260):
        start = int(r.uniform(0.0, dur - 0.05) * SR)
        length = int(r.uniform(0.004, 0.018) * SR)
        if start + length >= n:
            continue
        freq = r.uniform(700, 2400)
        tt = np.arange(length) / SR
        env = np.exp(-tt / r.uniform(0.002, 0.006))
        x[start:start + length] += np.sin(2 * np.pi * freq * tt) * env * r.uniform(0.03, 0.10)
    return lowpass(x, 7000)


def make_underwater() -> np.ndarray:
    """水中。こもった音と、ゆっくり昇る泡。"""
    r = rng(41)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    murk = lowpass(r.normal(0, 1, n), 320) * 0.95
    hum = lowpass(r.normal(0, 1, n), 120) * 0.55
    x = (murk + hum) * (0.85 + 0.15 * np.sin(2 * np.pi * 0.09 * t))

    # 泡。昇るにつれて高くなる、短い音。
    for _ in range(40):
        at = r.uniform(0.0, dur - 0.6)
        length = int(r.uniform(0.12, 0.45) * SR)
        start = int(at * SR)
        if start + length >= n:
            continue
        tt = np.arange(length) / SR
        f0 = r.uniform(180, 420)
        freq = f0 * (1 + 1.6 * tt / tt[-1])
        env = np.sin(np.pi * tt / tt[-1]) ** 2 * r.uniform(0.05, 0.14)
        x[start:start + length] += np.sin(2 * np.pi * np.cumsum(freq) / SR) * env
    return lowpass(x, 2200)


def make_night_insects() -> np.ndarray:
    """夜の虫。遠くの鈴虫と、そよぐ風。"""
    r = rng(43)
    dur = 12.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    wind = lowpass(r.normal(0, 1, n), 1100) * 0.22
    wind *= 0.7 + 0.3 * np.sin(2 * np.pi * 0.07 * t + 0.4)
    x = wind

    # 鈴虫。りんりん、と一定の間隔で。
    period = 1.5
    for b in range(int(dur / period)):
        at = b * period + 0.1
        for _ in range(12):
            start = int((at + r.uniform(0, 0.55)) * SR)
            length = int(r.uniform(0.03, 0.07) * SR)
            if start + length >= n:
                continue
            tt = np.arange(length) / SR
            freq = r.uniform(3800, 4600)
            trem = 0.55 + 0.45 * np.sin(2 * np.pi * 42 * tt)
            env = np.clip(np.sin(np.pi * tt / tt[-1]), 0.0, 1.0) ** 1.4
            x[start:start + length] += np.sin(2 * np.pi * freq * tt) * env * trem * 0.05
    return lowpass(x, 9000)


def make_bonfire() -> np.ndarray:
    """焚き火。静かな火のざわめきと、はぜる音。"""
    r = rng(89)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    base = lowpass(r.normal(0, 1, n), 1400) * 0.70
    deep = lowpass(r.normal(0, 1, n), 220) * 0.55
    glow = 1 + 0.07 * np.sin(2 * np.pi * 0.21 * t + 0.5)
    x = (base + deep) * glow

    for _ in range(60):
        start = int(r.uniform(0.1, dur - 0.10) * SR)
        length = int(r.uniform(0.006, 0.028) * SR)
        if start + length >= n:
            continue
        tt = np.arange(length) / SR
        env = np.exp(-tt / r.uniform(0.003, 0.011))
        spark = bandpass(r.normal(0, 1, length), 1100, r.uniform(3500, 6200), taps=63)
        x[start:start + length] += spark * env * r.uniform(0.05, 0.22)
    return lowpass(x, 6500)


# --- 家電・生活 -------------------------------------------------------------


def make_dryer() -> np.ndarray:
    """ドライヤー。太い風の音に、羽根の細かいゆれを重ねる。"""
    r = rng(47)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    air = highpass(lowpass(r.normal(0, 1, n), 4300), 180)
    body = lowpass(r.normal(0, 1, n), 320) * 1.05
    motor = bandpass(r.normal(0, 1, n), 1900, 2600) * 0.50
    whine = 0.05 * np.sin(2 * np.pi * 2250 * t)
    flutter = 1 + 0.035 * np.sin(2 * np.pi * 21.5 * t)
    return (air + body + motor + whine) * flutter


def make_vacuum() -> np.ndarray:
    """掃除機。低いごう音と、吸い込む風。"""
    r = rng(61)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    rumble = lowpass(r.normal(0, 1, n), 150) * 1.35
    body = lowpass(r.normal(0, 1, n), 900) * 0.85
    suction = bandpass(r.normal(0, 1, n), 1600, 5200) * 0.16
    motor = 0.06 * np.sin(2 * np.pi * 98 * t) + 0.03 * np.sin(2 * np.pi * 196 * t + 0.4)
    flutter = 1 + 0.05 * np.sin(2 * np.pi * 7.3 * t) + 0.02 * np.sin(2 * np.pi * 12.7 * t + 1.2)
    x = (rumble + body + suction + motor) * flutter
    return lowpass(x, 3600)


def make_ventilation() -> np.ndarray:
    """換気扇。細かな風切りが、ずっと同じ調子で続く。"""
    r = rng(67)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    air = bandpass(r.normal(0, 1, n), 180, 3400) * 0.95
    breath = lowpass(r.normal(0, 1, n), 500) * 0.55
    hum = 0.035 * np.sin(2 * np.pi * 100 * t) + 0.018 * np.sin(2 * np.pi * 200 * t + 0.9)
    blades = 1 + 0.03 * np.sin(2 * np.pi * 23.5 * t)
    x = (air + breath + hum) * blades
    return lowpass(x, 5000)


def make_fan() -> np.ndarray:
    """扇風機。ゆっくり回る羽根の、やわらかい風。"""
    r = rng(53)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    air = bandpass(r.normal(0, 1, n), 140, 2600) * 0.85
    body = lowpass(r.normal(0, 1, n), 420) * 0.65
    motor = 0.04 * np.sin(2 * np.pi * 62 * t) + 0.02 * np.sin(2 * np.pi * 124 * t + 0.3)
    # 羽根が近づくたびに、わずかに強くなる（首振りではなく、回転のむら）
    blades = 1 + 0.06 * np.sin(2 * np.pi * 9.0 * t) + 0.02 * np.sin(2 * np.pi * 18.0 * t + 1.1)
    x = (air + body + motor) * blades
    return lowpass(x, 4200)


def make_washing_machine() -> np.ndarray:
    """洗濯機。回るドラムと、ときどき跳ねる水。"""
    r = rng(59)
    dur = 12.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    drum = lowpass(r.normal(0, 1, n), 260) * 1.05
    swirl = bandpass(r.normal(0, 1, n), 500, 2200) * 0.35
    motor = 0.05 * np.sin(2 * np.pi * 74 * t)
    phase = 2 * np.pi * t / 4.0  # 4秒でひと回し
    wash = (drum + swirl + motor) * (0.75 + 0.25 * np.cos(phase + np.pi))

    # 跳ねる水。回し始めと終わりに寄せる。
    for _ in range(70):
        at = r.uniform(0.0, dur - 0.2)
        start = int(at * SR)
        length = int(r.uniform(0.01, 0.04) * SR)
        if start + length >= n:
            continue
        tt = np.arange(length) / SR
        env = np.exp(-tt / r.uniform(0.004, 0.012))
        x_splash = bandpass(r.normal(0, 1, length), 600, 4000, taps=63) * env * r.uniform(0.04, 0.16)
        wash[start:start + length] += x_splash
    return lowpass(wash, 3600)


def make_plastic_bag() -> np.ndarray:
    """ビニール袋。まとまって、かさつく。"""
    r = rng(53)
    dur = 10.0
    n = int(dur * SR)
    x = np.zeros(n)

    at = 0.30
    while at < dur - 0.45:
        move = r.uniform(0.05, 0.32)
        gap = r.uniform(0.18, 0.75)
        for _ in range(int(r.integers(5, 18))):
            start = int((at + r.uniform(0, move)) * SR)
            length = int(r.uniform(0.004, 0.020) * SR)
            if start + length >= n:
                continue
            tt = np.arange(length) / SR
            env = np.exp(-tt / r.uniform(0.002, 0.008))
            noise = r.normal(0, 1, length)
            noise = bandpass(noise, r.uniform(1800, 3200), r.uniform(5000, 9000), taps=63)
            x[start:start + length] += noise * env * r.uniform(0.10, 0.50)
        at += move + gap

    x += lowpass(r.normal(0, 1, n), 900) * 0.05
    return x


def make_slurp() -> np.ndarray:
    """ラーメン。すする、短い息づかい。"""
    r = rng(71)
    dur = 10.0
    n = int(dur * SR)
    x = lowpass(r.normal(0, 1, n), 700) * 0.05  # 完全な無音を作らない

    at = 0.4
    while at < dur - 0.9:
        length = int(r.uniform(0.32, 0.55) * SR)
        start = int(at * SR)
        if start + length >= n:
            break
        tt = np.arange(length) / SR
        # 吸う音。高いほうから低いほうへ、すっと抜ける。
        sweep = 900 + 1500 * np.exp(-tt / 0.18)
        breath = r.normal(0, 1, length)
        breath = bandpass(breath, 400, 3200, taps=127)
        env = np.sin(np.pi * np.clip(tt / tt[-1], 0, 1)) ** 1.6
        tone = 0.35 * np.sin(2 * np.pi * np.cumsum(sweep) / SR)
        x[start:start + length] += (breath * 0.8 + tone) * env * r.uniform(0.22, 0.34)
        at += r.uniform(0.75, 1.25)
    return lowpass(x, 5000)


# --- 胎内・あやし・乗り物・音色 ---------------------------------------------


def make_heartbeat() -> np.ndarray:
    """心音。こもった、ゆっくりした鼓動。"""
    r = rng(41)
    period = 0.95
    lead = 0.12
    beats = 6
    total = lead + period * beats + 0.10
    n = int(total * SR)
    x = np.zeros(n)

    def thump(at: float, freq: float, amp: float, decay: float) -> None:
        start = max(0, int(at * SR))
        length = int(0.55 * SR)
        end = min(n, start + length)
        if end <= start:
            return
        tt = np.arange(end - start) / SR
        env = (1 - np.exp(-tt / 0.006)) * np.exp(-tt / decay)
        tone = np.sin(2 * np.pi * freq * tt) + 0.45 * np.sin(2 * np.pi * freq * 2.1 * tt)
        x[start:end] += tone * env * amp

    for b in range(beats):
        t0 = lead + b * period + r.uniform(-0.012, 0.012)
        thump(t0, 54, 0.9, 0.16)
        thump(t0 + 0.30, 66, 0.55, 0.13)

    x += lowpass(r.normal(0, 1, n), 500) * 0.045
    return lowpass(x, 1000)


def make_womb() -> np.ndarray:
    """たいおん。おなかの中の、こもった音。心音と、水のゆれ。"""
    r = rng(43)
    dur = 12.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = lowpass(r.normal(0, 1, n), 260) * 0.55

    period = 1.1
    for b in range(int(dur / period)):
        at = 0.15 + b * period + r.uniform(-0.02, 0.02)
        start = int(at * SR)
        length = int(0.5 * SR)
        if start + length >= n:
            continue
        tt = np.arange(length) / SR
        env = (1 - np.exp(-tt / 0.01)) * np.exp(-tt / 0.14)
        thump = np.sin(2 * np.pi * 48 * tt) + 0.4 * np.sin(2 * np.pi * 96 * tt)
        x[start:start + length] += thump * env * 0.55

    # 羊水の、ゆっくりしたうねり
    x += 0.06 * np.sin(2 * np.pi * 0.11 * t) * lowpass(r.normal(0, 1, n), 400)
    return lowpass(x, 900)


def make_shushing() -> np.ndarray:
    """シーシー音。ゆっくり寄せて引く「シー」を、静かに重ねる。"""
    r = rng(97)
    dur = 9.6
    period = 2.4  # ちょうど4回ぶん
    n = int(dur * SR)
    t = np.arange(n) / SR

    phase = 2 * np.pi * t / period
    envelope = (0.5 + 0.5 * np.cos(phase + np.pi)) ** 1.3

    breath = bandpass(r.normal(0, 1, n), 550, 5200) * 0.85
    formant = bandpass(r.normal(0, 1, n), 1400, 4200) * 0.35
    x = (breath + formant) * (0.28 + 0.85 * envelope)
    return lowpass(x, 6200)


def make_train() -> np.ndarray:
    """電車。遠くを走る、低い響きと継ぎ目の音。"""
    r = rng(79)
    dur = 12.0
    period = 1.2  # 10回ぶん。レールの継ぎ目
    n = int(dur * SR)
    t = np.arange(n) / SR

    rumble = lowpass(r.normal(0, 1, n), 280) * 1.15
    air = bandpass(r.normal(0, 1, n), 300, 2300) * 0.55
    sway = 1 + 0.04 * np.sin(2 * np.pi * 0.45 * t) + 0.02 * np.sin(2 * np.pi * 0.9 * t + 0.8)
    x = (rumble + air) * sway

    for b in range(int(dur / period)):
        at = b * period + 0.15
        start = int(at * SR)
        length = int(0.28 * SR)
        if start + length >= n:
            continue
        tt = np.arange(length) / SR
        env = np.exp(-tt / 0.055)
        knock = (
            np.sin(2 * np.pi * 62 * tt) * 0.7
            + np.sin(2 * np.pi * 124 * tt + 0.4) * 0.25
            + lowpass(r.normal(0, 1, length), 900) * 0.5
        )
        x[start:start + length] += knock * env * 0.28
    return lowpass(x, 3200)


def make_car() -> np.ndarray:
    """車。低いエンジンと、タイヤのこもった走行音。"""
    r = rng(83)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    engine = lowpass(r.normal(0, 1, n), 220) * 1.10
    hum = 0.05 * np.sin(2 * np.pi * 46 * t) + 0.025 * np.sin(2 * np.pi * 92 * t + 0.7)
    road = bandpass(r.normal(0, 1, n), 380, 2400) * 0.45
    sway = 1 + 0.05 * np.sin(2 * np.pi * 0.33 * t + 0.2) + 0.02 * np.sin(2 * np.pi * 0.71 * t)
    x = (engine + hum + road) * sway
    return lowpass(x, 4200)


def make_music_box() -> np.ndarray:
    """オルゴール。きらきら星を、ゆっくり。輪にしても切れない長さで。"""
    # きらきら星（メロディのみ）。ハ長調、1音0.5秒。
    melody = [
        (60, 1), (60, 1), (67, 1), (67, 1), (69, 1), (69, 1), (67, 2),
        (65, 1), (65, 1), (64, 1), (64, 1), (62, 1), (62, 1), (60, 2),
        (67, 1), (67, 1), (65, 1), (65, 1), (64, 1), (64, 1), (62, 2),
        (67, 1), (67, 1), (65, 1), (65, 1), (64, 1), (64, 1), (62, 2),
        (60, 1), (60, 1), (67, 1), (67, 1), (69, 1), (69, 1), (67, 2),
        (65, 1), (65, 1), (64, 1), (64, 1), (62, 1), (62, 1), (60, 2),
    ]
    unit = 0.44
    lead = 0.15
    dur = lead + sum(beats for _, beats in melody) * unit + 0.9
    n = int(dur * SR)
    x = np.zeros(n)

    def note(at: float, midi: int, amp: float) -> None:
        start = int(at * SR)
        length = int(1.5 * SR)
        end = min(n, start + length)
        if end <= start:
            return
        tt = np.arange(end - start) / SR
        freq = 440.0 * 2 ** ((midi - 69) / 12)
        env = (1 - np.exp(-tt / 0.004)) * np.exp(-tt / 0.55)
        # オルゴールの、金属のきらめき
        tone = (
            np.sin(2 * np.pi * freq * tt)
            + 0.30 * np.sin(2 * np.pi * freq * 2 * tt)
            + 0.16 * np.sin(2 * np.pi * freq * 3 * tt + 0.4)
            + 0.08 * np.sin(2 * np.pi * freq * 4.2 * tt + 0.7)
        )
        x[start:end] += tone * env * amp

    at = lead
    for step, (midi, beats) in enumerate(melody):
        note(at, midi, 0.55 if step % 2 == 0 else 0.45)
        at += beats * unit

    # ごく薄い、部屋の空気
    x += lowpass(rng(101).normal(0, 1, n), 500) * 0.012
    return lowpass(x, 6000)



def make_shower() -> np.ndarray:
    """シャワー。細かい水しぶきと、粒の跳ねる音。"""
    r = rng(131)
    dur = 12.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    body = lowpass(r.normal(0, 1, n), 5200) * 0.55
    hiss = highpass(lowpass(r.normal(0, 1, n), 11000), 2500) * 0.30
    x = (body + hiss) * (0.96 + 0.04 * np.sin(2 * np.pi * 0.11 * t))

    for _ in range(260):
        start = int(r.uniform(0.0, dur - 0.05) * SR)
        length = int(r.uniform(0.004, 0.018) * SR)
        if start + length >= n:
            continue
        freq = r.uniform(1500, 7000)
        tt = np.arange(length) / SR
        env = np.exp(-tt / r.uniform(0.002, 0.006))
        x[start:start + length] += np.sin(2 * np.pi * freq * tt) * env * r.uniform(0.03, 0.14)

    # 配管の低い唸り
    x += 0.05 * np.sin(2 * np.pi * 95 * t)
    return x


def make_breeze() -> np.ndarray:
    """そよかぜ。ゆっくり寄せては返す、やわらかい風。"""
    r = rng(137)
    dur = 14.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    base = highpass(lowpass(r.normal(0, 1, n), 3800), 180)
    swell = 0.55 + 0.45 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.07 * t + 1.2)) * (
        0.6 + 0.4 * np.sin(2 * np.pi * 0.031 * t)
    )
    leaves = highpass(lowpass(r.normal(0, 1, n), 9000), 4000) * 0.25 * (
        0.5 + 0.5 * np.sin(2 * np.pi * 0.13 * t + 0.4)
    )
    return base * swell + leaves


SOUNDS = [
    # name, builder, crossfade, target rms
    ("white_noise", make_white_noise, 0.9, 0.120),
    ("pink_noise", make_pink_noise, 0.9, 0.120),
    ("brown_noise", make_brown_noise, 0.9, 0.120),
    ("rain", make_rain, 0.9, 0.120),
    ("light_rain", make_light_rain, 0.9, 0.100),
    ("waves", make_waves, 1.2, 0.110),
    ("stream", make_stream, 0.9, 0.110),
    ("waterfall", make_waterfall, 0.9, 0.105),
    ("tap_water", make_tap_water, 0.9, 0.100),
    ("underwater", make_underwater, 0.9, 0.110),
    ("night_insects", make_night_insects, 0.9, 0.085),
    ("bonfire", make_bonfire, 0.9, 0.100),
    ("dryer", make_dryer, 0.9, 0.135),
    ("vacuum", make_vacuum, 0.9, 0.115),
    ("ventilation", make_ventilation, 0.9, 0.115),
    ("fan", make_fan, 0.9, 0.110),
    ("washing_machine", make_washing_machine, 0.9, 0.105),
    ("plastic_bag", make_plastic_bag, 0.9, -0.62),
    ("slurp", make_slurp, 0.9, -0.70),
    ("heartbeat", make_heartbeat, 0.04, 0.120),
    ("womb", make_womb, 0.6, 0.120),
    ("shushing", make_shushing, 1.2, 0.110),
    ("train", make_train, 1.2, 0.115),
    ("car", make_car, 0.9, 0.115),
    ("music_box", make_music_box, 0.6, 0.110),
    ("shower", make_shower, 1.0, 0.115),
    ("breeze", make_breeze, 1.2, 0.110),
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
