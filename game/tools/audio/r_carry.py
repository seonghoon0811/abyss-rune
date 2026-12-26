"""깨어난 거상 마흔하나(g1.3.673)의 소리: 오래 쉰 이음매가 우는 쇠, 느린 톱니와 사슬, 땅에 닿는 무쇠 손, 쇳물에 식는 다리.

사람 목소리는 쓰지 않는다. 우는 소리는 모두 쇠가 휘는 소리를 낮춘 것이고, 부품을 들여다볼 때만 낮은 종 하나가 길게 울린다.
재료는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 carry_*)이다.

  python3 tools/audio/r_carry.py && python3 tools/audio/r_bulwark.py ca_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD, STONE = "tell/swing", "tell/ground", "tell/rune_hold", "hit/blade_stone"
FIRE, POP = "enemy/shot/orb_fire", "mod/ember_burst"
CRY, STEP = "enemy/colossus_41/vo_attack", "enemy/colossus_41/step"
HAND, GEAR, MELT, HISS = "boss/carry_hand", "boss/carry_gear", "boss/carry_melt", "boss/carry_hiss"
_PALM = [(-.10, SWING, .7, -14), (0, HAND, 1, -3), (.01, GROUND, 1, -9)]
_FOOT = [(0, STEP, 1, -1), (.02, GROUND, .8, -8)]
_ARM = [(-.18, SWING, 1, -13), (0, HAND, .5, 0), (.04, STONE, .4, -9)]
_BLOB = [(0, MELT, .9, 0), (.02, FIRE, .5, -8), (.05, HISS, .4, 0)]
P = {
    "ca_hand": ("깨어난 거상 내려오는 손: 이음매가 울며 팔이 오름 → 머리 위에서 조용히 멈춤 → 톱니가 풀리며 손이 떨어짐", [(.3, CRY, .6, -1), (1.0, GEAR, .6, -2), (2.9, GEAR, .9, 1)], _PALM),
    "ca_clap": ("깨어난 거상 맞부딪는 손: 두 팔을 벌림 → 손바닥이 맞부딪음 → 모은 손을 내리찍음", [(.35, GEAR, .8, 0), (.9, SWING, .8, -12)], [(-.08, SWING, .6, -11), (0, HAND, 1, 0), (.01, HAND, .6, -5)]),
    "ca_sweep": ("깨어난 거상 긴 팔 쓸기: 팔을 뒤로 끎 → 넓게 쓸고 → 되돌려 쓸음", [(.35, CRY, .5, 1), (.8, GEAR, .6, 1)], _ARM),
    "ca_drag": ("깨어난 거상 바닥 긁어 올리기: 두 손을 바닥에 박음 → 긁어 올리자 다섯 줄로 갈라짐", [(.4, GEAR, .7, -1), (1.55, STONE, .8, -12), (1.8, CRY, .4, 0)], [(0, GROUND, .9, -6), (.02, STONE, .6, -8), (.04, HAND, .4, -4)]),
    "ca_stamp": ("깨어난 거상 두 번 구르기: 무릎을 들어 → 왼발 → 오른발, 바닥이 고리로 울림", [(.35, GEAR, .7, 1), (1.4, GEAR, .5, 2)], _FOOT),
    "ca_lift": ("깨어난 거상 쇳덩이 던지기: 쇳덩이를 움켜 올림 → 셋을 던짐", [(.4, HAND, .5, 2), (.8, CRY, .5, 0), (1.35, SWING, .9, -13)], [(0, HAND, .9, 2), (0, GROUND, .7, -5)]),
    "ca_carry": ("깨어난 거상 짐 나르는 걸음: 어깨를 낮춤 → 무거운 걸음 셋 → 두 손으로 내려놓듯 찍음", [(.3, GEAR, .8, -1), (.55, CRY, .6, -2)], _FOOT),
    "ca_press": ("깨어난 거상 두 손으로 내리누르기: 두 손을 머리 위로 모음 → 온몸으로 누름 → 바닥이 두 겹으로 밀려 나감", [(.3, CRY, .8, -3), (.9, GEAR, .9, -2)], _PALM),
    "ca_poke": ("깨어난 거상 손가락으로 짚기: 손가락을 세움 → 네 번 짚어 나감", [(.35, GEAR, .7, 3)], [(-.06, SWING, .4, -7), (0, HAND, .6, 4), (.01, GROUND, .5, -4)]),
    "ca_ladle": ("깨어난 거상 쇳물 퍼 뿌리기: 손을 쇳물에 담금 → 흩뿌림 → 떨어진 자리가 끓음", [(.45, MELT, 1, -3), (.8, HISS, .5, -2), (1.3, SWING, .8, -10)], _BLOB),
    "ca_pour": ("깨어난 거상 쇳물 막음 깨기: 주먹을 듦 → 막음이 깨짐 → 쇳물이 도랑으로 달림", [(.4, CRY, .8, -2), (1.0, GEAR, .8, -2)], [(0, HAND, .8, -4), (0, MELT, 1, -2), (.05, FIRE, .7, -10)]),
    "ca_gather": ("깨어난 거상 쓸어 모으기: 두 팔을 멀리 뻗음 → 바닥을 훑어 모음 → 모은 것을 내리누름", [(.4, CRY, .9, -3), (1.0, GEAR, .7, -1), (1.45, STONE, .8, -13)], [(-.18, SWING, 1, -15), (0, HAND, .9, -4), (.02, GROUND, 1, -9)]),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/colossus_41/"

    def hall(x: np.ndarray, hi: float, wet: float = .3) -> np.ndarray:
        """높은 쇠 천장의 주형실: 낮은 소리가 길게 남는다."""
        x = np.concatenate([x, np.zeros(int(1.0 * SR), np.float32)])
        n, out = len(x), x * 1.0
        for ms, k in ((89.0, .62), (127.0, .57), (173.0, .50)):
            d = int(ms * SR / 1000)
            for i in range(1, 6):
                out[d * i:] += x[: n - d * i] * k ** i * wet
        f = np.fft.rfftfreq(n, 1 / SR)
        out = np.fft.irfft(np.fft.rfft(out) / np.sqrt(1 + (38 / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), n).astype(np.float32)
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
        assert got, (group, ids)
        return got

    def slices(group: str, semi: float, sec: float, ids: tuple = ()) -> list:
        """이어지는 소리(끓음·김·사슬)는 틈이 없으므로 고르게 잘라 쓴다."""
        out = []
        for p in sorted(files.glob(f"{SRC}/{group}/*.ogg")):
            if ids and int(p.split("_")[-1][:-4]) not in ids:
                continue
            x, n = load(p, semi), int(sec * SR)
            got = [x[a:a + n].copy() for a in range(0, len(x) - n + 1, n)]
            top = max([float(np.abs(g).max()) for g in got] + [1e-4])
            out += [g / max(float(np.abs(g).max()), 1e-4) for g in got if np.abs(g).max() > top * .25]
        assert out, group
        return out

    groan = pool("carry_groan", -7.0, .5)
    slam = pool("carry_slam", -8.0, .15)
    chain = slices("carry_chain", -5.0, 1.4)
    hiss = slices("carry_hiss", -4.0, 1.6)
    melt = slices("carry_melt", -9.0, 1.6)
    gong = pool("carry_gong", -5.0, 1.0)
    print("쇠 울음", len(groan), "부딪음", len(slam), "사슬", len(chain), "김", len(hiss), "쇳물", len(melt), "종", len(gong))
    pick = lambda pile, i, sec, soft=.3: ease(pile[i % len(pile)], sec, soft)
    cry = lambda i, sec: mix(sec, [(0, pick(groan, i, sec, .5), 1.0), (.06, pick(groan, i + 2, sec * .8, .5), .45), (.02, pick(chain, i, min(sec, 1.3)), .30)])
    make = {
        kind + "vo_idle": (4, lambda i: mix(2.8, [(0, hall(pick(groan, i, 1.6, .8), 1100), 1.0), (1.2, pick(chain, i + 3, .9), .25)]), "warden", "쉬던 이음매가 낮게 욺"),
        kind + "vo_spot": (3, lambda i: mix(4.4, [(0, pick(chain, i, 1.3), .5), (.5, hall(cry(i, 2.6), 1700, .5), 1.0), (2.2, hall(pick(gong, i, 1.8, .9), 900), .5)]), "warden", "톱니가 도로 물리며 몸을 일으킴"),
        kind + "vo_attack": (6, lambda i: mix(1.6, [(0, hall(cry(i, 1.0), 1900), 1.0)]), "warden", "쇠가 휘는 짧은 울음"),
        kind + "vo_hurt": (6, lambda i: mix(1.1, [(0, hall(pick(slam, i, .4, .2), 2600), 1.0), (.05, hall(pick(groan, i + 1, .7, .4), 1600), .6)]), "warden", "맞은 쇠가 울림"),
        kind + "vo_death": (2, lambda i: mix(6.4, [(0, hall(cry(i + 1, 2.0), 1500, .5), 1.0), (1.0, take(GROUND, i, -12), .9), (2.3, pick(slam, i, .5, .3), .5), (3.4, pick(slam, i + 1, .5, .3), .45), (3.9, hall(pick(gong, i, 2.2, 1.2), 700), .7)]), "warden", "무릎이 꺾이고 두 손을 내려놓은 뒤 톱니가 멎음"),
        kind + "attack": (4, lambda i: mix(1.1, [(.05, take(SWING, i, -13), .8), (.3, pick(slam, i, .4, .2), .8)]), "warden", "무쇠 손을 휘두름"),
        kind + "step": (6, lambda i: mix(1.0, [(0, take(GROUND, i, -11), 1.0), (.01, pick(slam, i, .35, .2), .45), (.14, pick(chain, i, .5), .16)]), "warden", "넓은 쇠 발이 바닥을 누름"),
        HAND: (6, lambda i: mix(1.5, [(0, hall(pick(slam, i, .7, .4), 2400), 1.0), (0, take(GROUND, i, -12), .8)]), "slab", "무쇠 손바닥이 닿음"),
        GEAR: (6, lambda i: mix(1.4, [(0, hall(pick(chain, i * 3, 1.1, .4), 2200, .2), 1.0), (.1, pick(groan, i, .8, .4), .3)]), "slab", "팔의 톱니와 사슬이 돎"),
        MELT: (5, lambda i: mix(1.7, [(0, hall(pick(melt, i * 4, 1.4, .6), 1500, .2), 1.0), (0, take(GROUND, i, -10), .3)]), "slab", "걸쭉한 쇳물이 철썩임"),
        HISS: (5, lambda i: mix(1.6, [(0, pick(hiss, i * 3, 1.5, .8), 1.0)]), "slab", "쇠가 식으며 김을 뿜음"),
        "boss/carry_take": (3, lambda i: mix(4.4, [(0, pick(slam, i + 2, .5, .3), .7), (.35, hall(pick(chain, i, 1.0, .5), 1800), .45), (1.0, hall(pick(gong, i, 2.6, 1.4), 900, .4), 1.0), (3.35, pick(slam, i + 4, .5, .3), .6)]), "slab", "부품을 집어 들여다보다 가슴에 넣음"),
        "boss/carry_flow": (3, lambda i: mix(2.6, [(0, hall(pick(melt, i * 5 + 1, 1.6, .8), 1300, .3), 1.0), (.3, pick(hiss, i, 1.4, .8), .35)]), "slab", "도랑에 쇳물이 참"),
        "boss/carry_set": (3, lambda i: mix(3.0, [(0, pick(hiss, i * 2 + 1, 1.5, .9), 1.0), (.25, hall(cry(i, 1.4), 1500, .4), .8), (.9, pick(slam, i, .4, .2), .5)]), "slab", "쇳물에 담근 다리가 식어 굳음"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="깨어난 거상 마흔하나 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
