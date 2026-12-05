#!/usr/bin/env python3
"""ねんねの音: 28音をまとめて作る。

- 純ノイズ3種（ホワイト・ピンク・ブラウン）だけ、scripts/generate_sounds.py で合成する。
- それ以外の25音は、すべて CC0 の実録音（sound-src/）から作る。
- ループの作り方は音の性質で4とおり:
    periodic  … 拍（周期）の整数倍で切り、拍と拍のあいだの静かなところで継ぐ。
                リズムが命の音（時計・心音・鈴虫・しーしー・たいどう など）。
                録音の音量ムラは even、急な大音量は limit（下の REAL を参照）で整える。
    steady    … いちばん平坦な区間を取り、等パワーでクロスフェードして環にする。
                リズムのない環境音（雨・家電・水 など）。
    quietcut  … 区間の長さを変えず、いちばん静かなところで切る（曲もの・水滴）。
    whole     … 素材そのものがループ（時計・水滴ループ）。
- ループの精度が要る6音は WAV（PCM）、それ以外は AAC（.m4a）で書き出す。

実行: python3 scripts/build_sounds.py [--keep-wav]
      docs/loop-check.md と scripts/sound_spec.json も書き出す。
"""
from __future__ import annotations

import json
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

# 実録音（CC0）。出典は docs/sound-licenses.md。
#   src     … sound-src/ のファイル名
#   mode    … periodic / steady / quietcut / whole
#   seconds … だいたいの長さ（periodic はこの長さに近い拍数に丸める）
#   period  … 拍の周期（秒）。None なら音源から測る
#   xf      … steady のクロスフェード（秒）
#   start   … 頭の捨て秒数
#   skip    … quietcut で、いちばん長い無音のあとから始める
REAL: dict[str, dict] = {
    "rain": dict(src="rain_amb2.mp3", mode="steady", seconds=20.0, xf=1.5),
    "light_rain": dict(src="rain_gutter.mp3", mode="steady", seconds=18.0, xf=1.2),
    "waves": dict(src="waves_beach.mp3", mode="steady", seconds=12.5, xf=1.2),
    "stream": dict(src="363120_fractalstudios_water-trickle.wav", mode="steady",
                   seconds=20.0, xf=1.5),
    "tap_water": dict(src="drip_loop.mp3", mode="whole", seconds=20.11),
    "underwater": dict(src="underwater.mp3", mode="steady", seconds=20.0, xf=1.5),
    "night_insects": dict(src="crickets.mp3", mode="periodic", seconds=16.3),
    "bonfire": dict(src="fireplace.wav", mode="steady", seconds=20.0, xf=1.5),
    "heartbeat": dict(src="Human_heart_rate.flac", mode="periodic", seconds=15.7),
    "train": dict(src="fs_train.mp3", mode="steady", seconds=20.0, xf=1.5),
    "music_box": dict(src="fs_music_box.mp3", mode="quietcut", seconds=13.05),
    "clock": dict(src="ticking_clock.wav", mode="whole", seconds=8.0, period=1.0),
    "waterfall": dict(src="fs_waterfall.mp3", mode="steady", seconds=15.0, xf=1.5),
    "dryer": dict(src="fs_hair_dryer.mp3", mode="steady", seconds=20.0, xf=1.2),
    "vacuum": dict(src="fs_vacuum.mp3", mode="steady", seconds=15.0, xf=1.2),
    "ventilation": dict(src="fs_ventilation.mp3", mode="steady", seconds=20.0, xf=1.2),
    "fan": dict(src="fs_fan.mp3", mode="steady", seconds=20.0, xf=1.2),
    "washing_machine": dict(src="fs_washing_machine.mp3", mode="steady",
                            seconds=16.0, xf=1.0),
    "plastic_bag": dict(src="fs_plastic_bag.mp3", mode="steady", seconds=16.0, xf=1.2),
    "slurp": dict(src="fs_ramen.mp3", mode="steady", seconds=15.4, xf=1.2),
    # おなか: CTG（分娩監視装置）の実録音。胎児の心音に、胎動の「ドスッ」が混ざる。
    #   録音そのものは前半が小さく後半が大きいので、1秒ごとの音量をならし（even）、
    #   胎動の大きな音だけ丸めて（limit）、耳を驚かせないようにしている。
    "womb": dict(src="fs_ctg_fetal_movement.mp3", mode="periodic", seconds=15.0,
                 lowpass=4000, even=1.0, limit=0.4),
    "boat": dict(src="fs_boat.mp3", mode="steady", seconds=20.0, xf=1.5),
    "car": dict(src="fs_car_road.mp3", mode="steady", seconds=20.0, xf=1.5),
    "shower": dict(src="fs_shower.mp3", mode="steady", seconds=9.3, xf=1.0),
    "breeze": dict(src="fs_breeze.mp3", mode="steady", seconds=20.0, xf=1.5),
}

# ループの精度が要る音は WAV（PCM）。AAC のエンコーダ詰め物で継ぎ目がずれない。
# （ALAC も試したが、ffmpeg の CAF 書き出しが末尾を落とすことがあるため、確実な PCM にする）
LOOP_CRITICAL = {"clock", "heartbeat", "night_insects", "tap_water", "music_box",
                 "womb"}

TARGET_RMS = 0.10


# --- 読み書き ---------------------------------------------------------------

def decode(path: Path) -> np.ndarray:
    cmd = [FFMPEG, "-v", "error", "-i", str(path), "-f", "f32le",
           "-acodec", "pcm_f32le", "-ac", "1", "-ar", str(SR), "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def write_wav(path: Path, x: np.ndarray) -> None:
    data = np.clip(x, -1.0, 1.0)
    pcm = (data * 32767.0).astype("<i2")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(pcm.tobytes())


def encode(wav_path: Path, out_path: Path, container: str) -> None:
    if container == "wav":
        # PCM そのまま。サンプル数が1つも変わらないので、ループが絶対にずれない。
        out_path.write_bytes(wav_path.read_bytes())
        return
    cmd = [FFMPEG, "-y", "-v", "error", "-i", str(wav_path),
           "-c:a", "aac", "-b:a", "96k", "-ar", str(SR), "-ac", "1",
           "-movflags", "+faststart", str(out_path)]
    subprocess.run(cmd, check=True)


# --- 解析 -------------------------------------------------------------------

def envelope(x: np.ndarray, hop: float = 0.01, win: float = 0.03) -> tuple[np.ndarray, float]:
    h = int(hop * SR)
    w = int(win * SR)
    n = max(1, (len(x) - w) // h)
    frames = np.lib.stride_tricks.sliding_window_view(x, w)[::h][:n]
    return np.sqrt((frames ** 2).mean(axis=1)) + 1e-9, hop


def onsets(x: np.ndarray, hop: float = 0.01, ratio: float = 0.3,
           min_gap: float = 0.12) -> np.ndarray:
    """立ち上がりの時刻（秒）。"""
    env, hop = envelope(x, hop)
    flux = np.maximum(np.diff(env, prepend=env[0]), 0)
    th = flux.max() * ratio if len(flux) else 0.0
    out: list[float] = []
    for i in np.where(flux > th)[0]:
        t = i * hop
        if not out or t - out[-1] >= min_gap:
            out.append(t)
        elif flux[i] > flux[int(out[-1] / hop)]:
            out[-1] = t
    return np.array(out)


def measure_period(x: np.ndarray, lo: float = 0.3, hi: float = 6.0) -> tuple[float, float]:
    """拍の周期と、その確からしさ（自己相関の高さ）。"""
    env, hop = envelope(x)
    a = env - env.mean()
    ac = np.correlate(a, a, mode="full")[len(a) - 1:]
    ac /= (ac[0] + 1e-12)
    lags = np.arange(len(ac)) * hop
    mask = (lags >= lo) & (lags <= hi)
    if not mask.any():
        return 1.0, 0.0
    i = int(np.argmax(np.where(mask, ac, -1.0)))
    return float(lags[i]), float(ac[i])


def best_window(x: np.ndarray, seconds: float) -> np.ndarray:
    """0.5秒ごとの音量を見て、いちばん平坦な区間を取る。"""
    frame = int(0.5 * SR)
    need = max(1, int(round(seconds / 0.5)))
    usable = len(x) - (len(x) % frame)
    if usable < frame * (need + 1):
        return x[: int(seconds * SR)]
    frames = x[:usable].reshape(-1, frame)
    rms = np.sqrt((frames ** 2).mean(axis=1)) + 1e-9
    if need >= len(rms):
        return x[: int(seconds * SR)]
    c1 = np.concatenate([[0.0], np.cumsum(rms)])
    c2 = np.concatenate([[0.0], np.cumsum(rms ** 2)])
    best = None
    for start in range(0, len(rms) - need + 1):
        total = c1[start + need] - c1[start]
        if total <= 1e-6:
            continue
        mean = total / need
        var = (c2[start + need] - c2[start]) / need - mean * mean
        score = max(var, 0.0) ** 0.5 / mean
        if best is None or score < best[0]:
            best = (score, start)
    start = best[1] * frame if best else 0
    return x[start:start + int(round(seconds * SR))]


def quietest_index(x: np.ndarray, target: int, tol: int, win: int) -> int:
    """target のまわりで、いちばん静かな win サンプルの中心を返す。"""
    lo = max(win, target - tol)
    hi = min(len(x) - win - 1, target + tol)
    if hi <= lo:
        return min(max(target, win), len(x) - win - 1)
    idx = np.arange(lo, hi, max(1, win // 4))
    energy = [float(np.mean(x[i - win // 2:i + win // 2] ** 2)) for i in idx]
    return int(idx[int(np.argmin(energy))])


def fade_edges(x: np.ndarray, seconds: float) -> np.ndarray:
    """継ぎ目の両端を、ごく短く0へ。静かなところで切ってあるので聞こえない。"""
    n = max(1, int(seconds * SR))
    n = min(n, len(x) // 4)
    y = x.copy()
    ramp = np.linspace(0.0, 1.0, n, endpoint=False)
    y[:n] *= ramp
    y[-n:] *= ramp[::-1]
    return y


def crossfade_loop(x: np.ndarray, seconds: float) -> np.ndarray:
    """等パワーで末尾を先頭に重ねる（リズムのない音むけ）。"""
    n = max(1, int(seconds * SR))
    if n * 2 >= len(x):
        return x
    head = x[:n]
    tail = x[-n:]
    w = np.linspace(0.0, 1.0, n, endpoint=False)
    gain_out = np.cos(w * np.pi / 2)
    gain_in = np.sin(w * np.pi / 2)
    joined = x[:-n].copy()
    joined[-n:] = tail * gain_out + head * gain_in
    return joined


def match_level(x: np.ndarray, target: float = TARGET_RMS,
                peak_cap: float = 0.95) -> np.ndarray:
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


def even_level(x: np.ndarray, window: float = 1.0,
               strength: float = 1.0) -> np.ndarray:
    """ゆっくりした音量差をならす（1秒ごとの大きさを中央値に寄せる）。

    録音の前半が小さく後半が大きい、といった数秒〜十数秒のムラを消す。
    拍の一つひとつは動かさないので、リズムはそのまま残る。
    """
    w = max(1, int(window * SR))
    n = len(x) // w
    if n < 3:
        return x
    rms = np.array([float(np.sqrt(np.mean(x[i * w:(i + 1) * w] ** 2)))
                    for i in range(n)]) + 1e-9
    target = float(np.median(rms))
    gain = np.clip(target / rms, 0.5, 2.0)
    k = 3
    smooth = np.convolve(np.pad(gain, (k, k), mode="edge"),
                         np.ones(2 * k + 1) / (2 * k + 1), mode="valid")
    gains = np.repeat(smooth, w)
    gains = np.concatenate([gains, np.full(len(x) - len(gains), smooth[-1])])
    # 区間の境目で急に変わらないよう、さらに0.25秒でならす。
    n2 = int(0.25 * SR)
    if n2 > 1:
        gains = np.convolve(gains, np.ones(n2) / n2, mode="same")
    return x * (1.0 + (gains - 1.0) * strength)


def soft_limit(x: np.ndarray, knee: float) -> np.ndarray:
    """大きい音だけを丸める（tanh）。急な大音量で耳を驚かせない。"""
    return np.tanh(x / knee) * knee


def hf_ratio(x: np.ndarray, cut: float = 12000.0) -> float:
    spec = np.abs(np.fft.rfft(x)) ** 2
    freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
    return float(spec[freqs > cut].sum() / (spec.sum() + 1e-12))


# --- ループの組み立て -------------------------------------------------------

def build_periodic(x: np.ndarray, seconds: float, period: float | None,
                   seam: float = 0.02) -> tuple[np.ndarray, dict]:
    """拍の整数倍で切り、拍のあいだの静かなところで継ぐ。

    継ぎ目の位置（静かなところ）は動かさず、長さだけを「継ぎ目の1拍が曲中の1拍と
    同じになる」ように決める。こうすると、何周くり返しても拍がずれない。
    """
    span = seconds + 4.0 * (period or 1.0) + 2.0
    window = best_window(x, min(span, len(x) / SR - 0.1))
    found = onsets(window)
    if len(found) < 3:
        raise RuntimeError("拍が見つからない")
    auto, conf = measure_period(window)
    median_gap = float(np.median(np.diff(found)))
    if period is None:
        # くり返しの自己相関がはっきりしていればそれを、弱ければ立ち上がりの間隔を使う
        period = auto if conf >= 0.30 else (median_gap if 0.2 < median_gap < 4.0 else auto)
    cycles = max(1, int(round(seconds / period)))
    length = int(round(cycles * period * SR))

    # 継ぎ目は、拍の位相がそろう位置（最初の拍から length 秒）の近くの静かなところ
    target = int(min(len(window) - int(0.06 * SR), round(found[0] * SR) + length))
    cut = quietest_index(window, target, tol=int(0.30 * period * SR),
                         win=int(0.04 * SR))

    # 継ぎ目の1拍が、曲中の1拍と同じ長さになるよう、長さを微調整する。
    # 拍がそろっていない音では調整しない（無理にそろえると、かえって拍が1つ抜けた感じになる）。
    gaps = np.diff(found)
    iqr = float(np.subtract(*np.percentile(gaps, [75, 25]))) if len(gaps) else 9.9
    regular = (len(gaps) > 4
               and abs(median_gap - period) < 0.15 * period
               and iqr < 0.30 * period)
    limit = len(window) - int(0.02 * SR)
    for _ in range(6 if regular else 1):
        if cut - length < 0:
            cut = min(limit, cut + (length - cut))
        start = cut - length
        if start < 0:
            raise RuntimeError("切る位置がおかしい")
        if not regular:
            break
        inside = found[(found * SR >= start) & (found * SR < cut)]
        if len(inside) < 2:
            break
        wrap = float(inside[0] + length / SR - inside[-1])
        err = wrap - period
        if abs(err) < 0.015 or abs(err) > 2.0 * period:
            break
        length = int(round(length - err * SR))
    y = fade_edges(window[start:cut], seam)
    return y, dict(period=period, cycles=cycles, measured=median_gap,
                   confidence=conf, regular=bool(regular), length=len(y) / SR)


def build_quietcut(x: np.ndarray, seconds: float, seam: float = 0.02) -> tuple[np.ndarray, dict]:
    """区間の長さを変えず、いちばん静かなところで切る（曲もの）。"""
    window = best_window(x, min(seconds, len(x) / SR - 0.1))
    end = quietest_index(window, len(window) - 1, tol=int(0.5 * SR),
                         win=int(0.04 * SR))
    if end < int(0.5 * SR):
        end = len(window)
    y = fade_edges(window[:end], seam)
    return y, dict(length=len(y) / SR)


def build_steady(x: np.ndarray, seconds: float, xf: float) -> tuple[np.ndarray, dict]:
    usable = len(x) / SR - 0.2
    seconds = min(seconds, usable)
    window = best_window(x, seconds)
    xf = min(xf, 0.18 * len(window) / SR)
    y = crossfade_loop(window, xf)
    return y, dict(xf=xf, length=len(y) / SR)


# --- 自己点検 ---------------------------------------------------------------

def loop_report(y: np.ndarray, period: float | None, regular: bool = True) -> dict:
    found = onsets(y, min_gap=0.10)
    length = len(y) / SR
    w = int(0.03 * SR)
    seam_rms = float(np.sqrt(np.mean(np.concatenate([y[:w], y[-w:]]) ** 2)))
    body = float(np.sqrt(np.mean(y ** 2)))
    seam_ratio = seam_rms / (body + 1e-12)
    if len(found) < 3:
        return dict(ok=seam_ratio < 0.6, note="拍なし", onsets=len(found),
                    seam_ratio=seam_ratio, length=length)
    gaps = np.diff(found)
    median = float(np.median(gaps))
    wrap = float(found[0] + length - found[-1])
    if period is None:
        ok = seam_ratio < 0.6
    elif regular:
        ok = abs(wrap - period) <= 0.03 and seam_ratio < 0.6
    else:
        # 人の声など拍がそろわない音は、「継ぎ目で1つ詰まっていないか」だけを見る
        ok = wrap >= 0.6 * median and seam_ratio < 0.6
    return dict(ok=ok, onsets=len(found), median=median, wrap=wrap,
                period=period, seam_ratio=seam_ratio, length=length)


SYNTH_NAMES = ["white_noise", "pink_noise", "brown_noise"]
SYNTH = {name: fn for name, fn, _xf, _t in gs.SOUNDS}


def main() -> int:
    keep_wav = "--keep-wav" in sys.argv
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="nenne-sounds-"))

    names = SYNTH_NAMES + list(REAL)
    spec_out: dict[str, dict] = {}
    report: list[dict] = []
    total = 0
    failures: list[str] = []

    for name in names:
        if name in REAL:
            cfg = REAL[name]
            src = SRC / cfg["src"]
            if not src.exists():
                print(f"NG: 音源がない {src}", file=sys.stderr)
                return 1
            x = decode(src)
            if cfg.get("start"):
                x = x[int(cfg["start"] * SR):]
            if cfg.get("lowpass"):
                x = gs.lowpass(x, float(cfg["lowpass"]))
            if cfg.get("even"):
                x = even_level(x, 1.0, float(cfg["even"]))
            if cfg.get("limit"):
                x = soft_limit(x, float(cfg["limit"]))
            mode = cfg["mode"]
            info: dict = {}
            if mode == "whole":
                y = x[: int(round(cfg["seconds"] * SR))]
                y = fade_edges(y, 0.01)
                info = dict(length=len(y) / SR)
                period = cfg.get("period")
            elif mode == "periodic":
                y, info = build_periodic(x, cfg["seconds"], cfg.get("period"))
                period = info["period"]
            elif mode == "quietcut":
                y, info = build_quietcut(x, cfg["seconds"])
                period = None
            else:
                y, info = build_steady(x, cfg["seconds"], cfg.get("xf", 1.2))
                period = None
            before = hf_ratio(y)
            y = gs.remove_dc(y)
            y = gs.lowpass(y, 15000)
            y = gs.normalize(y, 0.86)
            y = match_level(y)
            after = hf_ratio(y)
            kind = f"real {cfg['src']} hf {before:.2f}->{after:.2f}"
        else:
            x = SYNTH[name]()
            y = gs.loopify(x, 0.9)
            y = gs.remove_dc(y)
            y = gs.lowpass(y, 15000)
            y = gs.normalize(y, 0.86)
            y = match_level(y)
            info = dict(length=len(y) / SR)
            period = None
            kind = "synth"

        container = "wav" if name in LOOP_CRITICAL else "m4a"
        wav_path = tmp / f"{name}.wav"
        write_wav(wav_path, y)
        out_path = OUT / f"{name}.{container}"
        encode(wav_path, out_path, container)
        # 使わなくなった古い拡張子を残さない
        for ext in ("m4a", "caf", "wav"):
            stale = OUT / f"{name}.{ext}"
            if stale != out_path and stale.exists():
                stale.unlink()

        check = (loop_report(y, period, bool(info.get("regular", True)))
                 if name in LOOP_CRITICAL else dict(ok=True, length=len(y) / SR))
        if name in LOOP_CRITICAL and not check["ok"]:
            failures.append(f"{name}: 継ぎ目が怪しい wrap={check.get('wrap', 0):.3f}s "
                            f"period={period:.3f}s 静かさ={check['seam_ratio']:.2f}")
        rms = float(np.sqrt(np.mean(y ** 2)))
        peak = float(np.max(np.abs(y)))
        size = out_path.stat().st_size
        total += size
        spec_out[name] = dict(container=container, samples=len(y), seconds=round(len(y) / SR, 4),
                              period=period, mode=REAL.get(name, {}).get("mode", "synth"))
        report.append(dict(name=name, kind=kind, size=size, rms=rms, peak=peak,
                           container=container, check=check, info=info))
        wrap = (f"wrap {check['wrap']:.3f}s seam {check['seam_ratio']:.2f}"
                if check.get("wrap") else "wrap -")
        print(f"{name:15s} {len(y)/SR:5.2f}s rms {rms:.3f} peak {peak:.2f} "
              f"{size//1024:4d}KB {container}  {wrap}  {kind}")

    write_docs(report, total)
    same = (ROOT / "scripts" / "sound_spec.json")
    same.write_text(json.dumps(spec_out, ensure_ascii=False, indent=1, sort_keys=True),
                    encoding="utf-8")
    print(f"{len(names)} sounds / {total / 1024 / 1024:.1f}MB")
    if failures:
        for f in failures:
            print(f"NG: {f}", file=sys.stderr)
        return 1
    return 0


def write_docs(report: list[dict], total: int) -> None:
    lines = [
        "# ループの点検（自動生成）",
        "",
        "`python3 scripts/build_sounds.py` が、書き出した音源を読み直して測った結果。",
        "拍のある音は「拍の整数倍で切る」→「継ぎ目の1拍が、曲中の1拍と同じ長さ」を確かめている。",
        "ループ精度が要る音は WAV（PCM）＝AAC のエンコーダ詰め物がない形式で持つ。",
        "",
        "| 音 | 形式 | 長さ | 拍 | 継ぎ目の拍 | 曲中の拍（中央値） | 判定 |",
        "| --- | --- | --- | --- | --- | --- | --- |",
    ]
    for row in report:
        c = row["check"]
        if row["name"] not in LOOP_CRITICAL:
            lines.append(f"| {row['name']} | {row['container']} | {c.get('length', 0):.2f}s | "
                         f"— | — | — | —（拍なし） |")
            continue
        period = f"{c['period']:.3f}s" if c.get("period") else "—"
        wrap = f"{c['wrap']:.3f}s" if c.get("wrap") else "—"
        median = f"{c['median']:.3f}s" if c.get("median") else "—"
        verdict = "OK" if c.get("ok") else "要確認"
        lines.append(f"| {row['name']} | {row['container']} | {c.get('length', 0):.2f}s | "
                     f"{period} | {wrap} | {median} | {verdict} |")
    lines += ["", f"合計 {total / 1024 / 1024:.1f}MB（28音）。", ""]
    (ROOT / "docs" / "loop-check.md").write_text("\n".join(lines), encoding="utf-8")


if __name__ == "__main__":
    raise SystemExit(main())
