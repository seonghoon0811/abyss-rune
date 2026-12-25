"""보스 규칙 소식의 소리(g1.3.672): 수호자의 바닥 판과 떨어지는 고리, 영주의 풀린 짐, 심지에 불이 붙는 등, 도관에 사레들린 포식자.

이미 구워 둔 재료 소리(sound_bank.json)를 겹쳐 새 소리로 만든다. 여러 번 돌려도 같다.

  python3 tools/audio/r_bossword.py     # game/ 에서
"""
from __future__ import annotations

import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from r_bulwark import BANK, ROOT, SR, load  # noqa: E402
from r_crown import ease, save  # noqa: E402

HOLD, CUT, GROUND, SLAB = "tell/rune_hold", "tell/rune_cut", "tell/ground", "boss/slab_drop"
# 이름 → (설명, 길이, 몇 벌, [(시작 초, 재료, 크기, 반음, 쓰는 길이)])
MAKE = {
    "boss/guard_panel": ("대성당의 수호자: 맞는 바닥 판을 딛음", 1.2, 3, [(0, CUT, .8, 5, .5), (.02, HOLD, .6, 7, .9), (0, "hit/blade_stone", .4, -6, .3)]),
    "boss/guard_ring": ("대성당의 수호자: 도는 고리가 떨어짐", 2.4, 3, [(0, CUT, .6, -8, .5), (.25, SLAB, 1.0, -3, 1.4), (.27, GROUND, 1.0, -7, 1.2), (.7, "hit/blade_stone", .5, -10, .6)]),
    "boss/lord_open": ("요새의 영주: 짐이 풀려 쏟아짐", 1.8, 3, [(0, "boss/lord_push", .8, -2, 1.0), (.2, SLAB, .8, 1, 1.2), (.35, GROUND, .6, -4, 1.0)]),
    "boss/lamp_warm": ("꺼진 등의 심지에 불이 붙음", 1.1, 3, [(0, "boss/priest_lamp_off", .35, 7, .3), (.12, "enemy/shot/orb_fire", .6, -2, .8), (.2, HOLD, .25, 3, .8)]),
    "boss/eater_choke": ("수로의 포식자: 도관 빛에 사레들림", 2.4, 3, [(0, "boss/eater_gulp", 1.0, -2, .9), (.45, "enemy/aque_eater/vo_hurt", .9, 2, .8), (.95, "boss/eater_splash", .7, -3, 1.2), (1.1, "enemy/aque_eater/vo_hurt", .7, -2, 1.0)]),
}


def main() -> None:
    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    for sid, (desc, sec, n, rows) in MAKE.items():
        made = []
        for i in range(n):
            out = np.zeros(int(sec * SR), np.float32)
            for at, src, gain, semi, long in rows:
                got = snd[src]["files"]
                x = load(os.path.join(ROOT, got[i % len(got)].replace("res://", "")), semi).copy()
                x = ease(x / max(float(np.abs(x).max()), 1e-4), long, long * .5) * gain
                a = int(at * SR)
                x = x[: max(len(out) - a, 0)]
                out[a:a + len(x)] += x.astype(np.float32)
            f = int(.12 * SR)
            out[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
            made.append(save("assets/audio/%s/%d.ogg" % (sid, i), out / max(float(np.abs(out).max()), 1e-4) * .8))
        snd[sid] = dict(snd[SLAB], files=made, desc=desc)
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(MAKE), "가지")


if __name__ == "__main__":
    main()
