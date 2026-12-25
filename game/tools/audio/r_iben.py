"""피리 부는 이벤의 뼈 피리 소리(긴 음·세 음 가락·짧은 삑). 녹음 재료가 없어 관 속 공기의 떨림을 셈해 만든다.

관을 울리는 음 = 낮은 배음 몇 개 + 입김(음 높이 둘레만 남긴 잡음) + 불기 시작할 때의 툭 터지는 바람. 숨이 세지면 배음이 늘고 음이 조금 높아진다.
  python3 tools/audio/r_iben.py          # game/ 에서. 그다음 r_bulwark.py even_ 로 기술 소리를 굽는다
"""
from __future__ import annotations

import json
import os
import subprocess

import numpy as np

from r_bulwark import BANK, ROOT, SR

HARM = (1.0, .42, .30, .11, .07, .03)     # 뼈 피리: 홀수 배음이 조금 센 둥근 음


def _band(n: np.ndarray, f: float, w: float) -> np.ndarray:
    s = np.fft.rfft(n)
    q = np.fft.rfftfreq(len(n), 1 / SR)
    return np.fft.irfft(s * np.exp(-((q - f) / w) ** 2), len(n))


def note(f0: float, f1: float, dur: float, rng, push: float = 1.0, cut: bool = False) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    k = t / dur
    env = np.minimum(1, t / .09) * (np.minimum(1, (dur - t) / (.03 if cut else .28)))
    breath = 1 + .06 * np.sin(2 * np.pi * 4.7 * t + rng.uniform(0, 6)) * np.clip((t - .25) / .4, 0, 1)
    f = (f0 + (f1 - f0) * np.clip((k - .55) / .35, 0, 1)) * (1 - .03 * np.exp(-t / .035)) * (1 + .004 * (breath - 1) / .06)
    ph = np.cumsum(f) / SR * 2 * np.pi
    x = sum(a * push ** i * np.sin(ph * (i + 1) + rng.uniform(0, 6)) for i, a in enumerate(HARM))
    w = rng.standard_normal(n)
    air = _band(w, f0, 90) * 5 + _band(w, f0 * 2, 160) * 3 + _band(w, 2600, 1500) * .35
    chiff = _band(rng.standard_normal(n), 1900, 900) * np.exp(-t / .03) * .9
    return (x * breath * .5 + air * .22 + chiff) * env * push



def hall(x: np.ndarray, rng, wet: float = .28) -> np.ndarray:
    """숲의 트인 울림: 짧고 어두운 꼬리."""
    n = int(1.6 * SR)
    ir = _band(rng.standard_normal(n), 500, 900) * np.exp(-np.arange(n) / SR / .38)
    ir /= np.sqrt(np.sum(ir ** 2))
    m = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
    return np.concatenate([x, np.zeros(n)]) + wet * y


def seq(parts, rng) -> np.ndarray:
    out = np.zeros(int((max(t + d for t, _, _, d, _, _ in parts) + .1) * SR))
    for t, f0, f1, d, push, cut in parts:
        x = note(f0, f1, d, rng, push, cut)
        a = int(t * SR)
        out[a:a + len(x)] += x
    return hall(out, rng)


SOUND = {
    "boss/even_pipe_long": ("이벤 뼈 피리: 길게 부는 한 음", [(0, 247, 262, 1.0, 1.15, False)]),
    "boss/even_pipe_lull": ("이벤 뼈 피리: 차례로 낮아지는 세 음, 끝에서 숨이 끊김", [(0, 330, 330, .95, .85, False), (.85, 294, 294, .72, .85, False), (1.45, 220, 214, .95, .9, False), (2.4, 220, 190, .22, .6, True)]),
    "boss/even_pipe_short": ("이벤 뼈 피리: 짧게 삑", [(0, 392, 440, .3, 1.35, True)]),
}


def main() -> None:
    bank = json.load(open(BANK, encoding="utf-8"))
    for sid, (desc, parts) in SOUND.items():
        files = []
        for i in range(2):
            rng = np.random.default_rng(71 + i)
            x = seq([(t, a * (1 + .006 * i), b * (1 + .006 * i), d, p, c) for t, a, b, d, p, c in parts], rng)
            x = np.tanh(x * .9 / np.abs(x).max())
            rel = "assets/audio/%s/%d.ogg" % (sid, i)
            path = os.path.join(ROOT, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", path], input=(x * .7).astype(np.float32).tobytes(), check=True)
            files.append("res://" + rel)
        bank["sounds"][sid] = dict(files=files, bus="SFX", vol=0, pitch=0.02, max=1, pos=True, loop=False, dist=44, cat="boss", desc=desc)
    bank["count"] = len(bank["sounds"])
    bank["files"] = sum(len(s["files"]) for s in bank["sounds"].values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("뼈 피리", len(SOUND))


if __name__ == "__main__":
    main()
