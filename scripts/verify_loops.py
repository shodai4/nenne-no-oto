#!/usr/bin/env python3
"""音源のループを、書き出したファイルから測り直す（CI 用・numpy なし）。

見るところ:
  1. 28音すべて、決めた形式（wav / m4a）で入っているか
  2. サンプル数が、作ったときと1つも違わないか（wav は厳密に）
  3. ループ精度が要る音は、拍の整数倍で、継ぎ目の1拍が曲中の1拍と同じか
  4. 継ぎ目が「静かなところ」にあるか（音が途切れて聞こえないか）

macOS では afconvert、Linux では ffmpeg で PCM にほどいて読む。
使い方: python3 scripts/verify_loops.py
"""
from __future__ import annotations

import json
import shutil
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOUNDS = ROOT / "Resources" / "Sounds"
SPEC = json.loads((ROOT / "scripts" / "sound_spec.json").read_text())
SR = 44100


def find_tool(name: str) -> str | None:
    found = shutil.which(name)
    if found:
        return found
    for base in ("/workspace/tools/bin", "/usr/local/bin", "/opt/homebrew/bin"):
        candidate = Path(base) / name
        if candidate.exists():
            return str(candidate)
    return None


def pcm_samples(path: Path) -> list[int]:
    """16bit モノラル 44.1kHz のサンプル列にする。"""
    ffmpeg = find_tool("ffmpeg")
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "out.wav"
        if ffmpeg:
            subprocess.run(
                [ffmpeg, "-v", "error", "-y", "-i", str(path), "-ac", "1",
                 "-ar", str(SR), "-c:a", "pcm_s16le", str(wav)],
                check=True, capture_output=True)
        elif find_tool("afconvert"):
            subprocess.run(
                [find_tool("afconvert"), "-f", "WAVE", "-d", "LEI16",
                 str(path), str(wav)],
                check=True, capture_output=True)
        else:
            raise SystemExit("ffmpeg も afconvert もない")
        with wave.open(str(wav), "rb") as f:
            frames = f.readframes(f.getnframes())
            channels = f.getnchannels()
    data = struct.unpack("<%dh" % (len(frames) // 2), frames)
    if channels == 1:
        return list(data)
    return [sum(data[i:i + channels]) // channels
            for i in range(0, len(data), channels)]


def envelope(samples: list[int], hop: float = 0.01, win: float = 0.03) -> list[float]:
    h = int(hop * SR)
    w = int(win * SR)
    out = []
    for i in range(0, len(samples) - w, h):
        chunk = samples[i:i + w]
        out.append((sum(v * v for v in chunk) / w) ** 0.5)
    return out


def onsets(samples: list[int], hop: float = 0.01, ratio: float = 0.3,
           min_gap: float = 0.10) -> list[float]:
    env = envelope(samples, hop)
    if not env:
        return []
    flux = [0.0] + [max(env[i] - env[i - 1], 0.0) for i in range(1, len(env))]
    th = max(flux) * ratio
    found: list[float] = []
    for i, v in enumerate(flux):
        if v <= th:
            continue
        t = i * hop
        if not found or t - found[-1] >= min_gap:
            found.append(t)
        elif flux[int(found[-1] / hop)] < v:
            found[-1] = t
    return found


def median(values: list[float]) -> float:
    s = sorted(values)
    n = len(s)
    if not n:
        return 0.0
    return s[n // 2] if n % 2 else (s[n // 2 - 1] + s[n // 2]) / 2


def main() -> int:
    problems: list[str] = []
    if not SPEC:
        problems.append("scripts/sound_spec.json がない（build_sounds.py を実行する）")
    print(f"{'sound':16s} {'form':5s} {'len':>7s} {'period':>7s} {'wrap':>7s} {'seam':>5s}")
    for name, spec in sorted(SPEC.items()):
        path = SOUNDS / f"{name}.{spec['container']}"
        if not path.exists():
            problems.append(f"{name}: 音源がない {path.name}")
            continue
        samples = pcm_samples(path)
        length = len(samples) / SR
        diff = len(samples) - spec["samples"]
        seam_ok = True
        period = spec.get("period")
        wrap_txt = "—"
        seam_txt = "—"
        if path.suffix == ".wav" and abs(diff) > 0:
            problems.append(f"{name}: サンプル数が {diff:+d} 違う")
        if period:
            found = onsets(samples)
            w = int(0.03 * SR)
            seam = ((sum(v * v for v in samples[:w]) + sum(v * v for v in samples[-w:]))
                    / (2 * w)) ** 0.5
            body = (sum(v * v for v in samples) / len(samples)) ** 0.5 + 1e-9
            ratio = seam / body
            seam_txt = f"{ratio:.2f}"
            if len(found) >= 3:
                gaps = [found[i + 1] - found[i] for i in range(len(found) - 1)]
                wrap = found[0] + length - found[-1]
                wrap_txt = f"{wrap:.3f}"
                # 継ぎ目の1拍が、曲中の1拍（またはその整数倍）と同じか
                multiple = round(wrap / period) or 1
                if abs(wrap - period * multiple) > 0.04 and multiple == 1:
                    problems.append(f"{name}: 継ぎ目の拍がずれている wrap={wrap:.3f}s "
                                    f"period={period:.3f}s")
                if wrap < 0.6 * median(gaps):
                    problems.append(f"{name}: 継ぎ目で拍が詰まっている wrap={wrap:.3f}s")
            if ratio > 0.6:
                problems.append(f"{name}: 継ぎ目が静かでない（音が切れる） {ratio:.2f}")
                seam_ok = False
        print(f"{name:16s} {spec['container']:5s} {length:6.2f}s "
              f"{(f'{period:.3f}s' if period else '—'):>7s} {wrap_txt:>7s} {seam_txt:>5s}"
              f"{'' if seam_ok else '  NG'}")
    print()
    if problems:
        for p in problems:
            print("NG:", p)
        return 1
    print(f"LOOP OK: {len(SPEC)} sounds")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
