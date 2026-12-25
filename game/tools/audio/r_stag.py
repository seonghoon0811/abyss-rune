"""큰 사슴(beast_stag)의 울음과 콧김. 녹음 재료가 없어 목청의 떨림(톱니 꼴 음)과 목·입의 울림을 셈해 만든다.

  python3 tools/audio/r_stag.py          # game/ 에서. 그다음 r_bulwark.py sg_ 로 기술 소리를 굽는다
"""
from __future__ import annotations

import json
import os
import subprocess

import numpy as np

from r_bulwark import BANK, ROOT, SR
from r_iben import _band, hall


def roar(points, dur: float, rng, rough: float) -> np.ndarray:
    """points = [(때, 음 높이 Hz, 세기)] 사이를 이어 우는 한 숨."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    at, hz, amp = (np.array(c, float) for c in zip(*points))
    wob = np.cumsum(rng.standard_normal(n // 480 + 2)) * .012
    f = np.interp(t, at, hz) * (1 + np.interp(t, np.arange(len(wob)) * 480 / SR, wob - wob.mean()))
    ph = np.cumsum(f) / SR
    x = 2 * (ph % 1) - 1                                       # 목청: 배음이 많은 톱니 꼴
    x *= 1 + rough * np.sin(2 * np.pi * np.cumsum(f * .5) / SR)   # 반 음 아래로 갈라지는 거친 떨림
    x += rng.standard_normal(n) * .22
    y = _band(x, 210, 120) * 1.0 + _band(x, 560, 180) * .9 + _band(x, 1150, 260) * .45 + _band(x, 2500, 500) * .16
    return y * np.interp(t, at, amp)


def snort(rng) -> np.ndarray:
    t = np.arange(int(.55 * SR)) / SR
    w = rng.standard_normal(len(t))
    env = np.minimum(1, t / .015) * np.exp(-t / .13) * (1 + .5 * np.sin(2 * np.pi * 34 * t))
    return (_band(w, 900, 700) + _band(w, 260, 160) * 1.6) * env


SOUND = {
    "boss/stag_bell": ("큰 사슴 울음: 낮게 시작해 올라갔다가 갈라지며 떨어지는 긴 한 숨", 1.9, lambda r: roar([(0, 88, 0), (.12, 104, .7), (.6, 168, 1), (1.15, 150, .95), (1.7, 92, .5), (1.9, 74, 0)], 1.9, r, .45)),
    "boss/stag_grunt": ("큰 사슴 덤빌 때: 짧고 거친 소리", .55, lambda r: roar([(0, 120, 0), (.04, 138, 1), (.3, 112, .8), (.55, 80, 0)], .55, r, .7)),
    "boss/stag_snort": ("큰 사슴 콧김: 코로 세게 뿜는 숨", .55, snort),
}


def main() -> None:
    bank = json.load(open(BANK, encoding="utf-8"))
    for sid, (desc, _, make) in SOUND.items():
        files = []
        for i in range(3):
            rng = np.random.default_rng(140 + i)
            x = hall(make(rng), rng, .22)
            x = np.tanh(x * 1.6 / np.abs(x).max())
            rel = "assets/audio/%s/%d.ogg" % (sid, i)
            path = os.path.join(ROOT, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", path], input=(x * .7).astype(np.float32).tobytes(), check=True)
            files.append("res://" + rel)
        bank["sounds"][sid] = dict(files=files, bus="SFX", vol=0, pitch=0.03, max=1, pos=True, loop=False, dist=44, cat="boss", desc=desc)
    bank["count"] = len(bank["sounds"])
    bank["files"] = sum(len(s["files"]) for s in bank["sounds"].values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("사슴 소리", len(SOUND))


if __name__ == "__main__":
    main()
