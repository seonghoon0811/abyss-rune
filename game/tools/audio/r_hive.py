"""탐식 군체의 어미(g1.3.706)의 소리: 수천 마리의 날갯짓이 바탕에 깔리고, 그 위에서 마른 껍질이 딱딱거리며 종이 망토가 찢긴다. 봉인을 빨 때만 젖은 소리가 난다.

공격 소리는 P(짜는 법 = r_bulwark.py)이고, 몸 소리와 봉인 소리는 이 파일을 돌리면 구워진다.
재료는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 vo_hive, hive_*)이다. 울음은 사람 목이 아니라 떼 전체가 한 음으로 모이는 것으로 들리게 한다.

  python3 tools/audio/r_hive.py && python3 tools/audio/r_bulwark.py hv_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD = "tell/swing", "tell/ground", "tell/rune_hold"
CRY = "enemy/swarm_mother/vo_attack"
BEES, PASS, PAPER, SNAP, SPIT = "boss/hive_bees", "boss/hive_rows", "boss/hive_paper", "boss/hive_snap", "boss/hive_spit"
_HOOK = [(-.14, SWING, .9, 3), (-.03, SNAP, .8, 0), (.02, PAPER, .35, 3)]
_LAND = [(0, GROUND, .8, -4), (.01, PAPER, .8, -3), (.05, BEES, .6, 0)]
_WET = [(0, SPIT, 1, -2), (.03, GROUND, .35, 0)]
P = {
    "hv_rake": ("군체의 어미 갈고리 훑기: 팔 마디가 딱딱 펴짐 → 왼 갈고리, 오른 갈고리 → 두 팔을 함께 내리찍음", [(.30, SNAP, .7, -3), (.55, SNAP, .6, 0), (2.05, CRY, .6, 0)], {"slam": [(-.12, SWING, .9, -4), (0, GROUND, .8, -3), (.01, SNAP, 1, -4)], "*": _HOOK}),
    "hv_sting": ("군체의 어미 침 찌르기: 배를 앞으로 말아 침을 겨눔 → 세 번 찌름", [(.40, SNAP, .6, -5), (.70, BEES, .5, 3)], [(-.10, SWING, .8, 6), (0, SNAP, 1, -2), (.02, SPIT, .5, 2)]),
    "hv_rows": ("군체의 어미 떼 줄 세우기: 망토를 활짝 엶 → 떼가 줄지어 두 번 지나감", [(.30, PAPER, .8, -2), (.60, BEES, .8, -2), (1.5, PASS, 1, 0), (2.7, PASS, 1, 1)], [(0, PASS, 1, 0)]),
    "hv_rise": ("군체의 어미 발밑에서 솟기: 떼를 땅속으로 쏟음 → 발밑에서 네 번 솟음", [(.35, PAPER, .7, 0), (1.1, BEES, .6, -5)], {"slam": _LAND, "*": [(-.10, BEES, .8, -4), (0, GROUND, .6, 1), (.01, PASS, .8, 3)]}),
    "hv_breath": ("군체의 어미 들숨과 날숨: 떼를 멀리 풀어 모아들임 → 망토를 털어 도로 내보냄", [(.40, BEES, .8, -4), (.80, HOLD, .5, -4), (1.9, PAPER, .8, -3)], [(-.12, PASS, 1, -2), (0, BEES, .9, 1)]),
    "hv_dive": ("군체의 어미 벌집에서 떨어지기: 망토를 접고 솟구침 → 머리 위에서 떨어져 두 팔을 박음 → 떼가 둘레로 퍼짐", [(.45, PAPER, .8, -1), (.75, PASS, .9, -3), (1.7, CRY, .6, 1)], {"slam": [(-.12, SWING, 1, -8)] + _LAND, "*": [(-.08, PASS, .9, 0), (0, BEES, .8, 2)]}),
    "hv_spray": ("군체의 어미 삼킨 빛 뿜기: 배를 조여 빛을 밀어 올림 → 대롱으로 세 번 뿜음", [(.45, SPIT, .7, -6), (.85, HOLD, .5, 0)], _WET),
    "hv_brood": ("군체의 어미 애벌레 방 털기: 망토를 움켜쥐고 뜯음 → 벌집 조각 여섯이 차례로 떨어져 터짐", [(.40, PAPER, .9, -2), (.95, PAPER, 1, 0)], [(0, PAPER, .9, -4), (.01, SPIT, .8, 0), (.04, SNAP, .4, 2)]),
    "hv_choir": ("군체의 어미 군체의 합창: 떼가 한 음으로 모임 → 네 갈래가 세 번 뻗음 → 두 팔로 바닥을 내리침", [(.50, BEES, .9, -5), (.90, CRY, .9, -4), (1.0, HOLD, .7, -6)], {"slam": [(-.12, SWING, 1, -8), (0, GROUND, 1, -6), (.01, PAPER, .9, -5), (.05, PASS, .9, -2)], "*": [(-.06, PASS, .9, 2), (0, BEES, .7, 3)]}),
    "hv_cling": ("군체의 어미 봉인 빨기: 봉인 위로 솟구침 → 갈고리 넷을 박음 → 대롱을 꽂음", [(.35, PASS, .8, -3), (1.2, CRY, .5, 3)], [(0, GROUND, .8, -2), (.01, SNAP, 1, -5), (.10, SNAP, .8, -3)]),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/swarm_mother/"
    rng = np.random.default_rng(706)

    def norm(x: np.ndarray, k: float = .8) -> np.ndarray:
        return (x / max(float(np.abs(x).max()), 1e-4) * k).astype(np.float32)

    def band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
        f = np.fft.rfftfreq(len(x), 1 / SR)
        return norm(np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), len(x)))

    def cave(x: np.ndarray, wet: float = .2) -> np.ndarray:
        """균열 밑바닥: 돌벽 두 겹에서 되돌아온다."""
        x = np.concatenate([x, np.zeros(int(.6 * SR), np.float32)])
        out = x * 1.0
        for ms, k in ((61.0, .5), (103.0, .44)):
            d = int(ms * SR / 1000)
            for i in range(1, 5):
                out[d * i:] += x[: len(x) - d * i] * k ** i * wet
        return norm(out)

    def take(sid: str, i: int, semi: float) -> np.ndarray:
        src = snd[sid]["files"]
        return norm(load(os.path.join(ROOT, src[i % len(src)].replace("res://", "")), semi).copy(), 1.0)

    def mix(sec: float, rows: list) -> np.ndarray:
        out = np.zeros(int(sec * SR), np.float32)
        for at, x, g in rows:
            a = int(at * SR)
            x = x[: max(len(out) - a, 0)]
            out[a:a + len(x)] += x.astype(np.float32) * g
        f = int(.12 * SR)
        out[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
        return norm(out)

    def pool(group: str, semi: float, lo: float, ids: tuple = ()) -> list:
        got = [c for p in sorted(files.glob(f"{SRC}/{group}/*.ogg")) if not ids or int(p.split("_")[-1][:-4]) in ids for c in cuts(p, semi) if len(c) > SR * lo]
        assert got, (group, ids)
        return got

    def bed(group: str, semi: float, sec: float, ids: tuple = ()) -> np.ndarray:
        """이어지는 녹음에서 아무 데나 sec초."""
        got = [p for p in sorted(files.glob(f"{SRC}/{group}/*.ogg")) if not ids or int(p.split("_")[-1][:-4]) in ids]
        x = load(got[rng.integers(len(got))], semi)
        n = int(sec * SR)
        if len(x) < n:
            x = np.tile(x, n // len(x) + 1)
        a = int(rng.integers(max(len(x) - n, 1)))
        return norm(x[a:a + n], 1.0)

    def swell(x: np.ndarray, peak: float, sharp: float = 1.5) -> np.ndarray:
        """peak(0~1) 자리에서 가장 크게 부푼다: 떼가 다가와 지나간다."""
        t = np.linspace(0, 1, len(x), dtype=np.float32)
        k = np.where(t < peak, t / peak, (1 - t) / (1 - peak))
        return x * k ** sharp

    def swarm(sec: float, semi: float = -3.0) -> np.ndarray:
        """떼: 높이가 조금씩 다른 네 겹."""
        return norm(sum(bed("hive_bees", semi + d, sec) * g for d, g in ((0, 1.0), (-5, .8), (3, .5), (-12, .7))))

    moan = pool("vo_hive", -5.0, .5, (643741, 495687))
    tick = pool("vo_hive", -4.0, .06, (467700, 876254))
    paper = pool("hive_paper", -4.0, .08)
    slurp = pool("hive_slurp", -6.0, .08)
    wet = pool("hive_wet", -4.0, .10)
    snap = pool("hive_snap", -6.0, .03)
    stone = pool("hive_stone", -5.0, .10)
    pick = lambda pile, i, sec, soft=.3: ease(pile[i % len(pile)], sec, soft)
    shrill = lambda sec: band(bed("vo_hive", -7.0, sec, (318924,)), 200, 5200)
    cry = lambda i, sec: mix(sec, [(0, swell(swarm(sec, -7.0), .35, 1.0), .9), (0, swell(shrill(sec), .3, 1.0), .55), (.04, band(pick(moan, i, sec, .5), 90, 2200), .75), (.0, pick(tick, i, sec * .7), .45)])
    make = {
        kind + "vo_idle": (5, lambda i: mix(2.6, [(0, swell(swarm(2.4, -5.0), .5, .7), .6), (.5, pick(tick, i, 1.0), .7), (1.3, pick(paper, i, .7), .3)]), "warden", "떼가 낮게 웅웅대고 껍질이 딱딱거림"),
        kind + "vo_spot": (3, lambda i: mix(4.2, [(0, pick(paper, i, 1.2), .8), (.3, swell(swarm(3.6, -5.0), .4, 1.2), .9), (.9, cave(cry(i, 2.4), .3), 1.0)]), "warden", "망토를 찢듯 벌리고 떼가 한꺼번에 깨어남"),
        kind + "vo_attack": (6, lambda i: mix(1.4, [(0, cave(cry(i, .9)), 1.0)]), "warden", "떼가 한 음으로 모이는 짧은 울음"),
        kind + "vo_hurt": (6, lambda i: mix(1.0, [(0, pick(tick, i + 2, .5, .15), 1.0), (0, swell(shrill(.6), .15, 1.0), .6), (.03, pick(paper, i, .5), .5), (.05, pick(wet, i, .4), .4)]), "warden", "껍질이 튀고 떼가 흩어짐"),
        kind + "vo_death": (2, lambda i: mix(6.0, [(0, cave(cry(i + 1, 1.8), .35), 1.0), (1.2, pick(paper, i, 1.4), .8), (1.9, take(GROUND, i, -4), .8), (1.95, pick(wet, i, 1.2), .7), (2.4, pick(tick, i, 1.2), .5), (1.6, swell(swarm(4.2, -2.0), .15, 1.4), .7), (3.6, pick(moan, i, 1.8, 1.0), .25)]), "warden", "무너지고 떼가 하나씩 떠나 조용해짐"),
        kind + "attack": (4, lambda i: mix(.9, [(.05, take(SWING, i, 2), .8), (.22, pick(snap, i, .4, .15), .9), (.24, pick(tick, i, .4, .15), .6)]), "warden", "갈고리가 스침"),
        kind + "step": (6, lambda i: mix(.8, [(0, swell(bed("hive_wing", -6.0, .7), .35, 1.0), 1.0), (.1, pick(paper, i, .3, .15), .15)]), "warden", "큰 날개가 공기를 누름"),
        BEES: (5, lambda i: mix(1.5, [(0, swell(swarm(1.4, -3.0), .30, .9), 1.0)]), "slab", "떼가 쏟아져 나옴"),
        PASS: (5, lambda i: mix(1.3, [(0, swell(swarm(1.2, 0.0), .32, 2.2), 1.0), (.1, swell(bed("hive_wing", -2.0, .9), .3, 1.6), .5)]), "slab", "떼 한 줄이 곁을 스쳐 지나감"),
        PAPER: (5, lambda i: mix(1.0, [(0, pick(paper, i, .9), 1.0), (.05, pick(paper, i + 3, .5), .5)]), "slab", "종이 벌집이 찢김"),
        SNAP: (6, lambda i: mix(.5, [(0, pick(snap, i, .3, .1), .9), (.01, pick(tick, i * 2, .35, .12), .8)]), "slab", "마른 껍질 마디가 딱 맞물림"),
        SPIT: (5, lambda i: mix(1.0, [(0, pick(wet, i, .7), 1.0), (.02, pick(slurp, i, .5), .6)]), "slab", "고인 빛이 걸쭉하게 쏟아짐"),
        "boss/hive_sip": (3, lambda i: mix(5.0, [(k * .82, pick(slurp, i + k, .75, .25), .7 + .06 * k) for k in range(6)] + [(0, swell(swarm(4.9, -9.0), .75, .8), .5)]), "slab", "봉인에 대롱을 꽂고 빛을 빪"),
        "boss/hive_torn": (3, lambda i: mix(2.2, [(0, pick(paper, i, .8), 1.0), (.02, pick(wet, i + 1, .8), .9), (.05, cave(cry(i, 1.4), .3), .8)]), "slab", "봉인에서 뜯겨 나감"),
        "boss/hive_crack": (3, lambda i: mix(2.4, [(0, take(GROUND, i, -7), .6), (0, pick(stone, i * 3, 1.0), 1.0), (.4, pick(stone, i * 3 + 1, 1.2), .7), (.2, swell(swarm(1.8, -6.0), .3, 1.0), .35)]), "slab", "봉인의 금이 한 뼘 자람"),
        "boss/hive_light": (3, lambda i: mix(1.2, [(0, take(HOLD, i, 5), .7), (.02, pick(slurp, i + 4, .4, .2), .35)]), "slab", "떨군 빛이 숨등에 담김"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="군체의 어미 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
