"""묘지의 군주 바르곤(g1.3.681)의 소리: 밀리는 돌뚜껑, 이름돌이 부딪는 소리, 삽질하는 흙, 마른 뼈, 낮은 종.

목소리는 한 사람의 신음 밑에 여럿이 웅얼거리는 소리를 깐 것이다(그가 부르는 이름들).
재료는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 tomb_*, vo_bargon)이다.

  python3 tools/audio/r_bargon.py && python3 tools/audio/r_bulwark.py bg_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD = "tell/swing", "tell/ground", "tell/rune_hold"
CRY, STEP = "enemy/bargon/vo_attack", "enemy/bargon/step"
SLAB, DIRT, CHAIN, CALL = "boss/tomb_slab", "boss/tomb_dirt", "boss/tomb_chain", "boss/tomb_call"
_CUT = [(-.14, SWING, 1, -14), (0, SLAB, .6, 3), (.02, DIRT, .6, 1)]
_CHOP = [(-.16, SWING, 1, -15), (0, SLAB, 1, -2), (.01, GROUND, .9, -10), (.05, DIRT, .7, -2)]
_STONE = [(0, SLAB, .9, 2), (.03, DIRT, .5, 2)]
P = {
    "bg_cut": ("바르곤 끌어 베기: 끌던 칼을 허리로 당김 → 크게 쓸어 벰 → 칼 무게를 따라 되쓸어 벰", [(.1, CHAIN, .6, 0), (.45, CRY, .6, 0)], _CUT),
    "bg_fall": ("바르곤 묻어 내리기: 칼을 머리 위로 세움 → 돌처럼 내리찍음 → 비틀어 뽑아 다시 내리찍음", [(.35, CRY, .9, -1), (1.85, CHAIN, .6, 2)], _CHOP),
    "bg_plant": ("바르곤 칼 꽂기: 칼을 거꾸로 들어 올림 → 꽂음 → 누를 때마다 땅이 바깥으로 밀림", [(.4, CRY, .8, -2)], [(0, SLAB, 1, -4), (0, DIRT, .9, -3), (.01, GROUND, .8, -12)]),
    "bg_three": ("바르곤 느린 셋: 왼쪽 위 → 오른쪽 위 → 머리 위, 같은 박자로 무겁게 셋", [(.35, CRY, .7, 1), (2.75, CRY, 1, -3)], _CHOP),
    "bg_names": ("바르곤 이름 부르기: 고개를 들고 이름을 부름 → 부른 만큼 위에서 이름돌이 떨어짐", [(.3, CALL, 1, 0), (1.9, CALL, .8, -2), (3.4, CALL, .7, 1)], _STONE),
    "bg_row": ("바르곤 비석 세우기: 무릎을 꿇고 땅을 짚음 → 비석이 한 줄로 솟음 → 양옆으로 두 줄이 더 솟음", [(.6, DIRT, .8, -2), (.9, CRY, .7, 0)], [(-.05, DIRT, .8, 1), (0, SLAB, .8, 4)]),
    "bg_stride": ("바르곤 성큼 걸어 베기: 두 걸음을 크게 디딤 → 밑에서 걷어 올림 → 한 걸음 더 디뎌 찌름", [(.3, CRY, .7, 2), (.95, STEP, 1, 0), (2.2, STEP, .8, 0)], _CUT),
    "bg_shed": ("바르곤 이름돌 털기: 망토를 끌어모음 → 떨쳐 돌을 뿌림 → 칼을 내리찍음", [(.4, CHAIN, .8, 3), (1.35, CRY, .9, 1), (1.45, SWING, .9, -10)], _STONE),
    "bg_rest": ("바르곤 관에 눕다: 땅속으로 가라앉음 → 이름돌이 떨어짐 → 다른 관 곁에서 솟아 내리찍음", [(.4, DIRT, 1, -3), (.9, SLAB, .7, -5), (2.75, DIRT, 1, -1), (2.9, CRY, 1, -2)], _CHOP),
    "bg_lids": ("바르곤 열린 뚜껑: 칼로 바닥을 두드림 → 열린 관의 뚜껑이 차례로 넘어짐", [(.95, SLAB, .5, 5), (1.5, SLAB, .5, 5), (2.0, SLAB, .5, 5)], [(-.3, DIRT, .5, 3), (0, SLAB, 1, -5), (.01, GROUND, 1, -12)]),
    "bg_halve": ("바르곤 무덤 가르기: 칼을 돌려 세움 → 곧게 내려 땅을 가름 → 비틀 때마다 옆으로 더 갈라짐", [(.35, CHAIN, .7, 0), (.7, CRY, 1, -2)], [(0, SLAB, 1, -3), (0, DIRT, 1, -4), (.01, GROUND, .8, -11)]),
    "bg_last": ("바르곤 마지막 이름: 칼을 꽂고 무릎 꿇음 → 제 이름을 부름 → 여섯 관 쪽으로 땅이 갈라짐 → 바깥부터 무너짐", [(.5, CHAIN, 1, -2), (1.35, SLAB, .8, -4), (1.8, CALL, 1, -5), (3.0, CRY, .8, -4)], [(0, DIRT, 1, -4), (0, SLAB, .9, -5), (.01, GROUND, .9, -13)]),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/bargon/"

    def hall(x: np.ndarray, hi: float, wet: float = .3) -> np.ndarray:
        """돌방 묘지: 짧고 단단한 울림이 두어 번 돌아온다."""
        x = np.concatenate([x, np.zeros(int(1.0 * SR), np.float32)])
        n, out = len(x), x * 1.0
        for ms, k in ((61.0, .52), (83.0, .48), (107.0, .42)):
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
        """이어지는 소리(사슬·웅얼거림·끌림)는 틈이 없으므로 고르게 잘라 쓴다."""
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

    lid = pool("tomb_lid", -4.0, .25)
    drag = slices("tomb_lid", -5.0, 1.6, (424169, 457529))
    dirt = pool("tomb_dirt", -4.0, .12)
    bone = pool("tomb_bones", -3.0, .06)
    chain = slices("tomb_chain", -3.0, .9)
    bell = pool("tomb_bell", -5.0, 2.0)
    groan = pool("vo_bargon", -6.0, .35, (642949,))
    murmur = slices("vo_bargon", -7.0, 1.5, (480756,))
    print("뚜껑", len(lid), "끌림", len(drag), "흙", len(dirt), "뼈", len(bone), "사슬", len(chain), "종", len(bell), "신음", len(groan), "웅얼", len(murmur))
    pick = lambda pile, i, sec, soft=.3: ease(pile[i % len(pile)], sec, soft)
    cry = lambda i, sec: mix(sec, [(0, pick(groan, i, sec, .4), 1.0), (.1, pick(murmur, i, min(sec, 1.4), .6), .45), (.0, pick(bone, i, .3, .2), .25)])
    make = {
        kind + "vo_idle": (4, lambda i: mix(2.6, [(0, hall(pick(murmur, i * 2, 1.5, .7), 1300), 1.0), (1.3, hall(pick(bone, i, .3), 3000), .3)]), "warden", "이름을 웅얼거림"),
        kind + "vo_spot": (3, lambda i: mix(4.6, [(0, hall(pick(chain, i, .8, .4), 2600), .5), (.6, hall(cry(i, 2.2), 1700, .5), 1.0), (1.9, hall(pick(murmur, i + 3, 1.4, .7), 1500, .5), .6)]), "warden", "꽂은 칼을 뽑으며 고개를 듦"),
        kind + "vo_attack": (6, lambda i: mix(1.6, [(0, hall(cry(i, 1.0), 1900), 1.0)]), "warden", "신음 밑에 여럿의 웅얼거림"),
        kind + "vo_hurt": (6, lambda i: mix(1.1, [(0, hall(pick(bone, i * 2, .3, .2), 3600), 1.0), (.03, hall(pick(groan, i + 1, .6, .3), 1700), .7)]), "warden", "뼈와 이름돌이 부딪고 숨이 끊김"),
        kind + "vo_death": (2, lambda i: mix(6.4, [(0, hall(cry(i + 1, 2.0), 1500, .5), 1.0), (1.7, hall(pick(chain, i + 2, .9, .5), 2400), .6), (2.7, hall(pick(murmur, i * 3, 1.5, .9), 1200), .6), (3.6, hall(pick(bell, i, 2.6, 1.6), 900), .6)]), "warden", "이름을 마저 부르고 제 관에 누움"),
        kind + "attack": (4, lambda i: mix(1.1, [(.05, take(SWING, i, -13), .9), (.3, pick(lid, i, .4, .2), .5)]), "warden", "이름돌 칼을 휘두름"),
        kind + "step": (6, lambda i: mix(.9, [(0, take(GROUND, i, -11), 1.0), (.02, pick(bone, i, .3, .2), .35), (.05, pick(dirt, i, .4, .3), .3)]), "warden", "돌을 진 마른 발이 바닥을 디딤"),
        SLAB: (6, lambda i: mix(1.5, [(0, take(GROUND, i, -9), .9), (0, hall(pick(lid, i, .8, .4), 3200, .2), 1.0)]), "slab", "이름돌이 바닥을 침"),
        DIRT: (6, lambda i: mix(1.2, [(0, hall(pick(dirt, i * 2, .8, .4), 3400, .15), 1.0), (.12, pick(dirt, i * 2 + 1, .6, .4), .6)]), "slab", "흙이 파이고 쏟아짐"),
        CHAIN: (5, lambda i: mix(1.1, [(0, hall(pick(chain, i, .8, .4), 3000, .2), 1.0)]), "slab", "칼등의 사슬이 끌림"),
        CALL: (5, lambda i: mix(2.6, [(0, hall(pick(groan, i, 1.0, .4), 1800, .5), .9), (.1, hall(pick(murmur, i * 2 + 1, 1.5, .7), 2000, .5), 1.0)]), "slab", "이름을 부름"),
        "boss/tomb_shut": (3, lambda i: mix(2.6, [(0, hall(pick(drag, i * 2, 1.0, .4), 2800), .8), (.75, take(GROUND, i, -10), 1.0), (.75, hall(pick(lid, i, .8, .4), 2200, .5), 1.0)]), "slab", "관 뚜껑이 밀려 닫힘"),
        "boss/tomb_open": (3, lambda i: mix(2.4, [(0, hall(pick(lid, i + 2, .8, .4), 2400, .5), 1.0), (.3, hall(pick(drag, i * 2 + 1, 1.5, .7), 2600), .9)]), "slab", "닫힌 관이 다시 열림"),
        "boss/tomb_rattle": (3, lambda i: mix(2.2, [(.18 * k, pick(lid, i + k, .25, .15), .5 + .05 * k) for k in range(9)] + [(0, hall(pick(bone, i, .5), 2600), .4)]), "slab", "관이 안에서 덜컹거림"),
        "boss/tomb_king": (2, lambda i: mix(5.4, [(0, hall(pick(drag, i, 1.5, .5), 2400), .8), (1.2, take(GROUND, i, -13), 1.0), (1.2, hall(pick(lid, i, 1.0, .5), 1800, .6), 1.0), (1.8, hall(pick(bell, i, 3.4, 2.2), 1100), .8)]), "slab", "왕의 관이 닫히고 종이 한 번 울림"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="묘지의 군주 바르곤 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
