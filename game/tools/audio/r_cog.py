"""고대 룬 기관 홀의 이름 있는 적 둘(g1.3.694)의 소리. 공격 소리는 P(짜는 법 = r_bulwark.py), 몸 소리와 규칙 소리는 이 파일을 돌리면 구워진다.

깨다 만 거상 = 목소리가 없다. 돌이 돌 위로 끌리는 소리(cog_grind)와 부스러지는 소리(cog_crumble)뿐이고, 반쪽 룬이 켜질 때만 울림이 하나 얹힌다.
기름칠하는 기계 = 기름이 마른 쇠의 삐걱임(cog_squeak)·늘어난 용수철(cog_spring)·바닥을 긁는 활대(cog_scrape). 제 몸에는 기름을 치지 않는다.
재료는 이 둘만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 cog_*)이다.

  python3 tools/audio/r_cog.py && python3 tools/audio/r_bulwark.py half_,grease_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD, CUT, FIRE = "tell/swing", "tell/ground", "tell/rune_hold", "tell/rune_cut", "mod/ember_burst"
GRIND, ROCK, HEFT = "boss/cog_grind", "boss/cog_rock", "enemy/half_giant/step"
CREAK, BOING, SKATE, OIL = "enemy/grease_unit/vo_attack", "boss/cog_spring", "boss/cog_skate", "boss/cog_oil"
_LAND = [(-.10, SWING, .7, -13), (0, HEFT, 1, -2), (.01, GROUND, .9, -8), (.05, ROCK, .5, -2)]
P = {
    "half_palm": ("깨다 만 거상 한 손으로 막기: 돌팔이 끌려 올라감 → 손바닥이 떨어짐 → 바닥이 고리로 밀려 나감", [(.25, GRIND, .8, 0), (1.0, GRIND, .5, 3)], _LAND),
    "half_rake": ("깨다 만 거상 폈다가 쥐기: 손가락을 펴 박음 → 다섯 줄로 갈라짐 → 그러모아 쥠", [(.3, GRIND, .7, 2), (.8, SWING, .7, -11)], [(-.35, GRIND, .7, 4), (0, ROCK, 1, 0), (.01, GROUND, .8, -5)]),
    "half_sweep": ("깨다 만 거상 밑돌째 돌아 쓸기: 밑돌이 틀어지며 욺 → 온몸이 돌며 바닥을 쓺", [(.2, GRIND, .7, -3), (.8, GRIND, 1, -1)], [(-.30, SWING, 1, -15), (0, HEFT, .8, 0), (.02, GRIND, .7, 3)]),
    "half_haul": ("깨다 만 거상 몸을 끌고 가다: 두 손을 앞에 박음 → 당겨 끌려옴 → 한 번 더, 몸이 떨어짐", [(.3, GRIND, .6, 1), (.8, HEFT, .7, 2)], [(-.32, GRIND, 1, -2), (0, HEFT, 1, -4), (.02, GROUND, 1, -10), (.06, ROCK, .6, -3)]),
    "half_core": ("깨다 만 거상 반쪽 룬 쏘기: 가슴의 반쪽 바퀴가 돎 → 다듬은 쪽에서만 빛줄기 다섯", [(.25, GRIND, .6, 5), (.75, HOLD, .9, -5)], [(-.05, HOLD, .4, 0), (0, CUT, 1, -6), (.03, ROCK, .3, 3)]),
    "half_sway": ("깨다 만 거상 어쩔 줄 모르기: 몸을 한쪽으로 기울임 → 내리침 → 반대쪽도", [(.3, GRIND, .9, -1), (.9, SWING, .7, -14)], _LAND),
    "half_elbow": ("깨다 만 거상 돌 팔꿈치 내리찍기: 바위 어깨를 치켜듦 → 내리찍음 → 깨진 돌이 날아와 떨어짐", [(.25, GRIND, .8, 1)], {"rock": [(0, ROCK, .9, 2), (.01, GROUND, .5, -2)], "*": [(-.12, SWING, .8, -12), (0, HEFT, 1, -5), (.01, ROCK, 1, -4)]}),
    "half_rise": ("깨다 만 거상 밑돌을 들어 깨뜨리기: 두 팔로 온몸을 들어 올림 → 밑돌이 떨어져 깨짐 → 천장 돌이 떨어짐", [(.3, GRIND, 1, -4), (1.0, GRIND, 1, -1)], {"rock": [(0, ROCK, .9, 1), (.01, GROUND, .5, -3)], "*": [(-.12, SWING, .8, -16), (0, HEFT, 1, -7), (.01, GROUND, 1, -12), (.04, ROCK, 1, -5)]}),
    "grease_arc": ("기름칠하는 기계 기름칠 팔 돌리기: 태엽이 감김 → 팔이 한 바퀴 → 붓이 바닥을 후려침", [(.2, BOING, .5, -3), (.6, CREAK, .6, 0)], [(-.22, SWING, .8, -3), (0, SKATE, .8, 2), (.01, OIL, .6, 3)]),
    "grease_slip": ("기름칠하는 기계 미끄러져 들이받기: 용수철을 누름 → 활대가 긁히며 미끄러져 옴 → 통이 부딪침", [(.25, BOING, .7, -6), (.75, CREAK, .5, 3)], [(-.12, BOING, .8, 2), (0, SKATE, 1, -2), (.05, "hit/blade_metal", .6, -8)]),
    "grease_cross": ("기름칠하는 기계 솔로 두 줄 긋기: 팔이 삐걱이며 올라감 → 젖은 솔이 바닥을 길게 긁음, 두 번 → 그 사이로 미끄러져 옴", [(.3, CREAK, .7, -1), (.7, BOING, .4, 2)], {"rush": [(-.14, BOING, .8, 0), (0, SKATE, 1, -3), (.05, "hit/blade_metal", .5, -6)], "*": [(-.16, SWING, .8, -4), (0, OIL, .9, -1), (.01, SKATE, .6, -6)]}),
    "grease_spark": ("기름칠하는 기계 기름 끼얹고 불씨 긁기: 통이 출렁이며 기름을 셋 끼얹음 → 바닥을 긁어 불씨 → 차례로 불붙음", [(.3, OIL, .8, 0), (.65, OIL, .8, -2), (.95, OIL, .8, 1)], [(-.10, SKATE, .5, 6), (0, FIRE, 1, -5), (.02, OIL, .4, -5)]),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]

    def hall(x: np.ndarray, hi: float, wet: float = .22) -> np.ndarray:
        """돌 천장이 높은 기관 홀: 세 겹의 되튐."""
        x = np.concatenate([x, np.zeros(int(.8 * SR), np.float32)])
        n, out = len(x), x * 1.0
        for ms, k in ((71.0, .55), (109.0, .50), (151.0, .44)):
            d = int(ms * SR / 1000)
            for i in range(1, 5):
                out[d * i:] += x[: n - d * i] * k ** i * wet
        f = np.fft.rfftfreq(n, 1 / SR)
        out = np.fft.irfft(np.fft.rfft(out) / np.sqrt(1 + (42 / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), n).astype(np.float32)
        return out / max(float(np.abs(out).max()), 1e-4) * .8

    def take(sid: str, i: int, semi: float) -> np.ndarray:
        src = snd[sid]["files"]
        x = load(os.path.join(ROOT, src[i % len(src)].replace("res://", "")), semi).copy()
        return x / max(float(np.abs(x).max()), 1e-4)

    def mix(sec: float, rows: list) -> np.ndarray:
        out = np.zeros(int(sec * SR), np.float32)
        for at, x, g in rows:
            a = int(at * SR)
            x = x[: max(len(out) - a, 0)]
            out[a:a + len(x)] += x.astype(np.float32) * g
        f = int(.12 * SR)
        out[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
        return out / max(float(np.abs(out).max()), 1e-4) * .8

    def pool(group: str, semi: float, sec: float) -> list:
        """소리 난 토막들. 끊김 없이 이어지는 녹음은 sec초씩 고르게 자른다."""
        got = []
        for p in sorted(files.glob(f"{SRC}/{group}/*.ogg")):
            for c in cuts(p, semi)[:6]:
                n = int(sec * SR)
                got += [c[a:a + n].copy() for a in range(0, max(len(c) - n, 0) + 1, n)][:5] if len(c) > n else [c]
        assert got, group
        return got

    drag, fall = pool("cog_grind", -7.0, 1.6), pool("cog_crumble", -5.0, 1.2)
    creak, coil = pool("cog_squeak", -2.0, .9), pool("cog_spring", -3.0, 1.0)
    scrape, pour = pool("cog_scrape", -2.0, 1.0), pool("cog_oil", -5.0, .8)
    print("끎", len(drag), "부스러짐", len(fall), "삐걱", len(creak), "용수철", len(coil), "긁음", len(scrape), "기름", len(pour))
    pick = lambda pile, i, sec, soft=.25: ease(pile[i % len(pile)], sec, soft)
    slab = lambda i, sec, hi=1500: hall(pick(drag, i, sec, .4), hi)
    squeal = lambda i, sec: mix(sec + .2, [(0, pick(creak, i, sec), 1.0), (.03, pick(coil, i, sec, .3), .35)])
    a, b = "enemy/half_giant/", "enemy/grease_unit/"
    make = {
        a + "vo_idle": (4, lambda i: mix(2.6, [(0, slab(i, 1.5, 900), .9), (1.4, pick(fall, i, .6), .2)]), "warden", "깨다 만 거상 — 목이 돌며 돌가루가 떨어짐"),
        a + "vo_spot": (3, lambda i: mix(3.6, [(0, slab(i + 1, 1.5), .8), (1.0, take("tell/rune_hold", i, -7), .5), (1.5, slab(i + 5, 1.5, 1900), 1.0)]), "warden", "깨다 만 거상 — 반쪽 룬이 켜지고 몸이 듦"),
        a + "vo_attack": (6, lambda i: mix(1.4, [(0, slab(i, .9, 2000), 1.0)]), "warden", "깨다 만 거상 — 돌 어깨가 끌림"),
        a + "vo_hurt": (6, lambda i: mix(.9, [(0, pick(fall, i, .5), 1.0), (.0, take("hit/blade_stone", i, -7), .6)]), "warden", "깨다 만 거상 — 맞은 자리가 부스러짐"),
        a + "vo_death": (2, lambda i: mix(5.2, [(0, slab(i, 1.6), .8), (1.1, take(GROUND, i, -12), .9), (1.2, pick(fall, i, 1.2), .9), (2.5, take(GROUND, i + 1, -10), .7), (2.6, pick(fall, i + 2, 1.2), .6), (3.4, slab(i + 3, 1.4, 700), .5)]), "warden", "깨다 만 거상 — 한 손씩 내려놓고 멎음"),
        a + "attack": (4, lambda i: mix(1.0, [(.05, take(SWING, i, -13), .8), (.3, take(GROUND, i, -9), .9), (.31, pick(fall, i, .4), .5)]), "warden", "깨다 만 거상 — 돌손을 내리침"),
        a + "step": (6, lambda i: mix(1.1, [(0, take(GROUND, i, -9), .9), (.02, pick(fall, i, .3), .35), (.12, slab(i, .7, 1300), .5)]), "warden", "깨다 만 거상 — 손을 짚고 밑돌이 끌려옴"),
        b + "vo_idle": (4, lambda i: mix(1.6, [(0, squeal(i, .8), .8), (.8, pick(pour, i, .6), .35)]), "warden", "기름칠하는 기계 — 마른 목이 삐걱이고 통이 출렁임"),
        b + "vo_spot": (3, lambda i: mix(2.0, [(0, pick(coil, i, .9), .8), (.5, squeal(i + 2, .9), 1.0)]), "warden", "기름칠하는 기계 — 등이 홱 돌아봄"),
        b + "vo_attack": (6, lambda i: mix(.9, [(0, squeal(i, .65), 1.0)]), "warden", "기름칠하는 기계 — 짧은 삐걱임"),
        b + "vo_hurt": (6, lambda i: mix(.7, [(0, take("hit/blade_metal", i, -6), .9), (.02, pick(coil, i + 1, .45), .6)]), "warden", "기름칠하는 기계 — 빈 통이 울림"),
        b + "vo_death": (2, lambda i: mix(4.0, [(0, squeal(i + 1, .9), .9), (.7, pick(coil, i, 1.0, .5), .8), (1.2, take("loot/drop_metal", i, -8), .8), (1.6, pick(pour, i, .8, .4), .7), (2.3, pick(pour, i + 1, .8, .4), .45)]), "warden", "기름칠하는 기계 — 용수철이 풀리고 남은 기름이 샘"),
        b + "attack": (4, lambda i: mix(.8, [(.05, take(SWING, i, -2), .6), (.25, pick(scrape, i, .4), .8)]), "warden", "기름칠하는 기계 — 붓대로 후림"),
        b + "step": (6, lambda i: mix(.7, [(0, pick(scrape, i, .5, .3), .5), (.04, pick(coil, i, .3), .2)]), "warden", "기름칠하는 기계 — 활대가 바닥을 지침"),
        GRIND: (6, lambda i: mix(1.8, [(0, slab(i, 1.4, 1800), 1.0)]), "slab", "거상의 돌 이음매가 끌림"),
        ROCK: (6, lambda i: mix(1.4, [(0, hall(pick(fall, i, .9, .4), 3000, .15), 1.0)]), "slab", "돌이 깨져 쏟아짐"),
        "boss/cog_spring": (4, lambda i: mix(1.1, [(0, pick(coil, i, 1.0, .4), 1.0)]), "slab", "다리 용수철이 눌렸다 튐"),
        "boss/cog_skate": (5, lambda i: mix(1.1, [(0, pick(scrape, i, 1.0, .4), 1.0)]), "slab", "활대가 돌바닥을 긁으며 미끄러짐"),
        "boss/cog_oil": (4, lambda i: mix(.9, [(0, pick(pour, i, .8, .3), 1.0)]), "slab", "기름이 철썩 끼얹힘"),
        "boss/rule_bale_spared": (3, lambda i: mix(2.4, [(0, slab(i + 2, 1.2, 2200), 1.0), (.35, take("tell/ground", i, 2), .4), (.4, pick(fall, i, .5), .5), (.9, slab(i, 1.0, 1100), .5)]), "slab", "거상이 손을 비키다 비틀거리고 짐이 넘어짐"),
        "boss/rule_bales_lit": (2, lambda i: mix(1.3, [(0, take("tell/rune_hold", i, 4), .6)]), "slab", "남은 짐의 등이 다시 켜짐"),
        "boss/rule_foe_stuck": (3, lambda i: mix(1.8, [(0, take("tell/ground", i, -4), .8), (0, take("hit/blade_metal", i, -9), 1.0), (.12, pick(coil, i, 1.0, .5), .7), (.6, squeal(i, .8), .5)]), "slab", "기계가 벽에 박혀 버둥거림"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc=desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
