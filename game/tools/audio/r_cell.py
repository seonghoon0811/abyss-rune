"""사슬 성채 감방에서 우리 쇠를 두드리는 소리: 쿵, 쿵, 쉬고, 쿵(부탁 q_s29). 여섯 번 되풀이해 이어 돈다.

굵은 쇠막대를 주먹만 한 돌로 치는 소리 = 막대의 휨 떨림(1 : 2.76 : 5.40 : 8.93, 양 끝이 붙은 막대) + 닿는 순간의 짧은 둔탁함.
사람이 치는 것이라 세기와 때가 조금씩 다르다.   python3 tools/audio/r_cell.py          # game/ 에서
"""
from __future__ import annotations

import json
import os
import subprocess

import numpy as np

from r_bulwark import BANK, ROOT, SR
from r_iben import _band

ID, BAR, N = "emit/cell_beat", 3.6, 6     # 한 마디 3.6초: 0 · 0.9 · (쉼) · 2.7


def knock(rng, power: float) -> np.ndarray:
    n = int(1.1 * SR)
    t = np.arange(n) / SR
    f0 = 172 * (1 + rng.uniform(-.004, .004))
    x = sum(a * np.sin(2 * np.pi * f0 * r * t + rng.uniform(0, 6)) * np.exp(-t / d) for r, a, d in ((1, 1.0, .34), (2.76, .55, .20), (5.40, .26, .11), (8.93, .10, .05)))
    thud = _band(rng.standard_normal(n), 130, 110) * np.exp(-t / .028) * 9
    tick = _band(rng.standard_normal(n), 1900, 900) * np.exp(-t / .006) * 1.6
    return (x * .55 + thud + tick) * power * np.minimum(1, t / .0012)


def main() -> None:
    rng = np.random.default_rng(29)
    L = int(BAR * N * SR)
    dry = np.zeros(L)
    for k in range(N):
        for at, p in ((0, 1.0), (.9, .82), (2.7, .92)):
            y = knock(rng, p * rng.uniform(.88, 1.06))
            i = (int((k * BAR + at + rng.uniform(-.018, .018)) * SR) + np.arange(len(y))) % L     # 끝이 처음으로 넘어가 이음매가 없다
            np.add.at(dry, i, y)
    m = int(1.1 * SR)                                                                              # 돌벽 울림
    ir = _band(rng.standard_normal(m), 420, 700) * np.exp(-np.arange(m) / SR / .30)
    ir /= np.sqrt(np.sum(ir ** 2))
    wet = np.fft.irfft(np.fft.rfft(dry) * np.fft.rfft(ir, L), L)
    x = dry + .3 * wet
    x = np.tanh(x * 1.1 / np.abs(x).max()) * .8
    rel = "assets/audio/%s/0.ogg" % ID
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", path], input=x.astype(np.float32).tobytes(), check=True)
    bank = json.load(open(BANK, encoding="utf-8"))
    bank["sounds"][ID] = dict(files=["res://" + rel], bus="SFX", vol=2, pitch=0.0, max=1, pos=True, loop=True, dist=70, cat="emit", desc="감방에서 쇠 우리를 두드리는 소리: 쿵, 쿵, 쉬고, 쿵")
    bank["count"] = len(bank["sounds"])
    bank["files"] = sum(len(s["files"]) for s in bank["sounds"].values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("두드리는 소리", round(L / SR, 1), "초")


if __name__ == "__main__":
    main()
