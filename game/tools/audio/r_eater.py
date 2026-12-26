"""수로의 포식자(g1.3.670)의 소리: 부레에 물과 빛이 가득 찬 물짐승의 목구멍, 젖은 살이 돌에 붙었다 떨어지는 소리, 빨리는 빛.

공격 소리는 P(짜는 법 = r_bulwark.py)이고, 몸 소리와 도관 소리는 이 파일을 돌리면 구워진다.
목소리는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 vo_eater_*, eater_*)이다: 악어의 낮은 울음을 더 낮추고,
꿀럭이는 삼킴을 겹친 뒤, 불룩한 배 속에서 울리듯 낮은 되튐을 얹는다.

  python3 tools/audio/r_eater.py && python3 tools/audio/r_bulwark.py ae_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, RUB, CUT, HOLD = "tell/swing", "tell/ground", "interact/rubble_hit", "tell/rune_cut", "tell/rune_hold"
STONE, HEAVY, SLAB = "hit/blade_stone", "interact/rubble_break", "boss/slab_drop"
ROAR, HUFF, STEP = "enemy/aque_eater/vo_attack", "enemy/aque_eater/vo_idle", "enemy/aque_eater/step"
WET, WASH, GULP = "boss/eater_wet", "boss/eater_splash", "boss/eater_gulp"
_JAW = [(-.12, SWING, .5, -8), (0, STONE, .5, 3), (.01, "hit/axe_flesh", .8, -6), (.02, WET, .8, -3)]
_TAIL = [(-.2, SWING, 1, -10), (-.02, WET, .5, -5), (.02, GROUND, .6, -4), (.05, RUB, .4, -2)]
_BELLY = [(0, GROUND, 1, -7), (0, WET, 1, -8), (.02, SLAB, .5, -9), (.06, WASH, .5, -4)]
_LUMP = [(0, WET, .9, 1), (.01, CUT, .7, -3), (.03, WASH, .35, 3)]
P = {
    "ae_bite": ("수로의 포식자 이어 물기: 목을 당기며 그르렁 → 턱이 세 번 닫힘", [(.15, HUFF, .5, -2)], _JAW),
    "ae_tail": ("수로의 포식자 꼬리 후리기: 배가 돌바닥에 쓸림 → 굵은 꼬리가 왼쪽, 오른쪽", [(.3, WET, .5, -6), (.5, STEP, .7, -3)], _TAIL),
    # oysmkn 926: 뱉기가 2.2·2.65·3.1초로 늦어지고 뒤에 바닥 물 튐 둘(3.85·4.45, fx splash)이 붙음
    "ae_spit": ("수로의 포식자 삼킨 빛 뱉기: 꿀럭이며 목으로 올라옴 → 세 번 뱉음 → 바닥에 고인 것이 두 번 철퍽 튐", [(.35, GULP, 1, -5), (.75, GULP, .8, -2), (1.3, GULP, .9, -6), (1.8, WET, .6, -4)],
                {"splash": [(0, WASH, 1, -3), (.02, WET, .6, -5), (.05, GROUND, .4, -6)], "*": _LUMP}),
    "ae_coil": ("수로의 포식자 휘감아 돌기: 비늘 없는 살이 바닥을 빙 쓸고 → 조여 찍음", [(.4, WET, .6, -7), (.8, WET, .7, -5)], [(-.15, SWING, .9, -10), (0, GROUND, .8, -5), (.02, WET, .8, -6)]),
    "ae_dive": ("수로의 포식자 물 밑에서 솟기: 물로 꺼짐 → 바닥 밑에서 꾸르륵 → 물기둥과 함께 솟음", [(.5, WASH, 1, -5), (1.2, GULP, .6, -10), (1.75, GULP, .7, -8)], [(-.12, WASH, 1, -3), (0, ROAR, .8, -2), (.0, GROUND, 1, -6), (.05, HEAVY, .4, -5)]),
    "ae_roll": ("수로의 포식자 비틀어 구르기: 몸을 틀며 구름 → 배로 떨어짐", [(.6, WET, .6, -5), (.95, SWING, .8, -9), (1.25, WET, .8, -7)], _BELLY),
    "ae_slam": ("수로의 포식자 가슴으로 찍기: 몸을 세움 → 떨어져 찍음 → 물결이 두 번 퍼짐", [(.3, HUFF, .7, -4), (.85, SWING, .7, -10)], [(0, GROUND, .9, -6), (.01, WASH, .8, -5), (.03, RUB, .4, -3)]),
    "ae_latch": ("수로의 포식자 도관 물기: 이가 쇠에 박힘 → 꿀꺽꿀꺽 삼킴 → 관이 비면서 울림", [(.68, "hit/blade_metal", .8, -10), (.7, WET, .8, -4), (1.2, GULP, .8, -6), (1.75, GULP, .9, -4), (2.3, GULP, .9, -5), (2.8, GULP, 1, -3), (3.25, GULP, 1, -2), (3.6, HOLD, .6, -9)], []),
    "ae_gush": ("수로의 포식자 빛줄기 내뿜기: 숨을 들이켬 → 고개를 돌리며 다섯 번 쏟음", [(.4, HUFF, 1, -3), (.8, GULP, .7, -6), (1.0, HOLD, .8, -6)], [(-.05, WASH, .5, 2), (0, CUT, .9, -5), (.03, WET, .4, 0)]),
    # g1.3.897: 다섯 갈래로 물이 쏟아져 나감(boss_rules burst, fx flood) — 룬 긋는 소리를 빼고 물이 터져 퍼지는 소리를 겹침
    "ae_flood": ("수로의 포식자 다섯 갈래로 쏟기: 배가 부풀며 꿀럭임 → 토해 내듯 다섯 갈래로 물이 쏟아져 퍼짐", [(.3, GULP, 1, -9), (.8, GULP, 1, -7), (1.0, WET, .6, -8), (1.5, GULP, .8, -10), (1.95, ROAR, 1, -5), (2.1, HEAVY, .8, -7),
                 (2.1, WASH, 1, -6), (2.15, WASH, .9, -4), (2.22, WASH, .7, -8), (2.3, WASH, .5, -5), (2.12, WET, .8, -6)], []),
    "ae_thrash": ("수로의 포식자 몸부림: 앞발 → 꼬리 → 온몸으로 덮침", [(.4, HUFF, .6, 0)], _TAIL),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/aque_eater/"

    def cave(x: np.ndarray, hi: float) -> np.ndarray:
        """배 속의 울림: 높은 소리는 살에 먹히고 낮은 되튐이 꿀렁인다."""
        x = np.concatenate([x, np.zeros(int(.3 * SR), np.float32)])
        n, out = len(x), x * .7
        for ms, k in ((13.0, .45), (21.0, .35)):
            d, y = int(ms * SR / 1000), x.copy()
            for i in range(1, 6):
                y[d * i:] += x[: n - d * i] * k ** i
            out = out + y * .35
        f = np.fft.rfftfreq(n, 1 / SR)
        out = np.fft.irfft(np.fft.rfft(out) / np.sqrt(1 + (45 / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), n).astype(np.float32)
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

    def pool(group: str, semi: float, lo: float, ids: tuple = ()) -> list:
        got = [c for p in sorted(files.glob(f"{SRC}/{group}/*.ogg")) if not ids or int(p.split("_")[-1][:-4]) in ids for c in cuts(p, semi) if len(c) > SR * lo]
        assert got, group
        return got

    growl = pool("vo_eater_growl", -5.0, .5)
    short = pool("vo_eater_growl", -3.0, .2)
    gulps = pool("eater_gulp", -4.0, .13, (517173, 56270, 320139, 194808))
    wash = pool("eater_water", -4.0, .5, (442773, 398032, 9508, 547521, 320330))
    wet = pool("eater_wet", -4.0, .15)
    print("울음", len(growl), "짧은 울음", len(short), "삼킴", len(gulps), "물", len(wash), "젖은 살", len(wet))
    big = lambda i, sec, hi=1500: cave(ease(growl[i % len(growl)], sec, .4), hi)
    cry = lambda i, sec: cave(ease(short[i % len(short)], sec, .2), 2600)
    gul = lambda i, sec=.5: cave(ease(gulps[i % len(gulps)], sec, .12), 1800)
    sp = lambda i, sec=1.4: ease(wash[i % len(wash)], sec, .5)
    sq = lambda i, sec=.5: ease(wet[i % len(wet)], sec, .15)
    make = {
        kind + "vo_idle": (4, lambda i: mix(2.4, [(0, big(i, 1.6, 900), .8), (1.1, gul(i), .6), (1.6, gul(i + 3), .4)]), "warden", "낮게 그르렁거리며 꿀럭임"),
        kind + "vo_spot": (3, lambda i: mix(2.8, [(0, gul(i), .7), (.35, big(i + 2, 2.2, 2400), 1.0)]), "warden", "아가미를 펴며 길게 울음"),
        kind + "vo_attack": (6, lambda i: mix(1.1, [(0, cry(i, .8), 1.0)]), "warden", "덮치며 내지르는 소리"),
        kind + "vo_hurt": (6, lambda i: mix(.9, [(0, cry(i + 5, .5), 1.0), (.02, sq(i), .4)]), "warden", "짧은 울음과 젖은 살"),
        kind + "vo_death": (2, lambda i: mix(4.6, [(0, big(i, 2.4, 2200), 1.0), (1.2, gul(i, .6), .8), (1.7, sp(i, 2.0), .8), (2.0, take(GROUND, i, -5), .6), (2.9, big(i + 4, 1.6, 700), .6)]), "warden", "삼킨 것을 다 토하고 잦아듦"),
        kind + "attack": (4, lambda i: mix(1.0, [(.05, take(SWING, i, -8), .7), (.28, sq(i), 1.0), (.3, take(GROUND, i, -4), .5)]), "warden", "젖은 앞발로 후려침"),
        kind + "step": (6, lambda i: mix(.7, [(0, sq(i, .35), .8), (.01, take("enemy/warden/step", i, -4), .6), (.10, sq(i + 7, .4), .35)]), "warden", "무거운 손바닥이 붙었다 떨어지고 배가 끌림"),
        "boss/eater_gulp": (5, lambda i: mix(.8, [(0, gul(i, .6), 1.0)]), "slab", "꿀꺽 삼킴"),
        "boss/eater_splash": (5, lambda i: mix(1.6, [(0, sp(i), 1.0)]), "slab", "큰 물이 튐"),
        "boss/eater_wet": (6, lambda i: mix(.7, [(0, sq(i, .5), 1.0)]), "slab", "젖은 살이 눌림"),
        "boss/eater_drink": (2, lambda i: mix(1.6, [(.0, take(HOLD, i, -7), .4), (.55, take("hit/blade_metal", i, -9), .8), (.6, sq(i), .7)]), "slab", "도관에 이를 박음"),
        "boss/eater_pipe_off": (2, lambda i: mix(2.0, [(0, take(HOLD, i, -12), 1.0), (.1, take(SLAB, i, -12), .5), (.3, gul(i), .4)]), "slab", "도관의 빛이 꺼짐"),
        "boss/eater_pipe_on": (3, lambda i: mix(1.8, [(0, sq(i), .6), (.0, take(CUT, i, 2), .7), (.1, take(HOLD, i, 0), .7)]), "slab", "도관에 빛이 돌아옴"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="수로의 포식자 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
