"""이름 있는 적의 물건이 내는 소리. 잿빛 왕 오슬란의 문 넷(g1.3.765, FoeRules doors): 무거운 문짝이 맞물리고(0.6초) 빗장이 걸쇠에 떨어진다(1.3초).
문서 지키는 파수장의 문서함(g1.3.766, FoeRules case): 덜컹거리는 서랍, 쏟아지는 낱장, 넘어지는 장(case_drawer·case_paper·case_fall).
공방의 파수병 제7호의 대기 번호(g1.3.781, FoeRules ticket): 번호표 찍는 소리와 부르는 종(ticket_punch·ticket_bell).
재료 = 이들만 쓰는 Freesound CC0 녹음(king_leaf·king_bar, 목록 = fetch_freesound.py).

  python3 tools/audio/r_king.py     # game/ 에서
"""
from __future__ import annotations

import os
import sys

GROUND = "tell/ground"


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]

    def shape(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
        n = len(x)
        f = np.fft.rfftfreq(n, 1 / SR)
        out = np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), n).astype(np.float32)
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

    leaf, bar = pool("king_leaf", -5.0, 1.2), pool("king_bar", -5.0, .9)
    drawer, paper, fall = pool("case_drawer", -4.0, .7), pool("case_paper", -2.0, 1.2), pool("case_fall", -5.0, 1.2)
    punch, bell = pool("ticket_punch", -6.0, .5), pool("ticket_bell", -7.0, 1.4)
    print("번호표", len(punch), "종", len(bell), "서랍", len(drawer), "낱장", len(paper), "장", len(fall), "문짝", len(leaf), "빗장", len(bar))
    pick = lambda pile, i, sec, soft=.25: ease(pile[i % len(pile)], sec, soft)
    make = {
        "boss/rule_king_shut": (3, lambda i: mix(2.4, [(.55, shape(pick(leaf, i, 1.2, .4), 45, 3600), 1.0), (.58, take(GROUND, i, -6), .5), (1.28, shape(pick(bar, i, .9, .3), 50, 4200), .95), (1.30, take(GROUND, i + 1, -3), .4)]), "문짝이 맞물리고 빗장이 걸쇠에 떨어짐"),
        "boss/rule_king_open": (2, lambda i: mix(2.6, [(1.55, shape(pick(bar, i + 1, .9, .3), 50, 3600), .9), (1.75, shape(pick(leaf, i + 2, .8, .5), 40, 1800), .5)]), "왕이 쓰러지고 빗장이 빠짐"),
        "boss/rule_ticket_given": (3, lambda i: mix(.9, [(0, shape(pick(punch, i, .4), 90, 5000), 1.0), (.16, shape(pick(punch, i + 1, .4), 80, 4200), .6)]), "제7호가 번호표를 찍어 내줌"),
        "boss/rule_ticket_call": (3, lambda i: mix(2.2, [(0, shape(pick(bell, i, 1.4, .6), 90, 4200), .8), (.28, take("interact/rubble_hit", i, -8), .5), (.45, take("interact/rubble_hit", i + 1, -9), .5), (.62, take("interact/rubble_hit", i + 2, -8), .5)]), "번호를 부르는 낮은 종, 돌판 셋이 올라옴"),
        "boss/move_seven_ticket": (3, lambda i: mix(3.6, [(1.9, take("enemy/warden/step", i, -3), .5), (2.34, take("tell/swing", i, -8), .6), (2.6, shape(pick(bar, i, .9, .4), 40, 3000), .8), (2.6, take(GROUND, i, -8), 1.0), (2.64, take("interact/rubble_break", i, -6), .6)]), "제7호가 줄을 끊고 빗장을 내리찍음"),
        "boss/rule_wet_burst": (3, lambda i: mix(1.4, [(0, take("boss/move_ladle_splash", i, 2), .7), (.08, take("amb/one/water_plop", i, -3), .6)]), "물자루가 터져 땅이 젖음"),
        "boss/rule_log_doused": (3, lambda i: mix(2.8, [(0, take("boss/carry_hiss", i, 1), 1.0), (.05, take("amb/one/steam", i, 0), .8), (.02, take("interact/rubble_hit", i, -6), .5)]), "구르던 장작이 젖은 땅에서 꺼지며 김이 솟음"),
        "boss/rule_ear_knock": (3, lambda i: mix(2.4, [(at, take("amb/one/stone", i, -5), g) for at, g in ((.7, .8), (1.05, .6), (1.4, .9))]), "벽 너머에서 돌을 두드리는 소리 셋"),
        "boss/rule_ear_answer": (3, lambda i: mix(2.6, [(at, take("amb/one/stone", i + k, s), g) for k, (at, s, g) in enumerate(((.95, 0, .9), (1.25, 0, .8), (1.75, -6, .55), (2.0, -6, .5)))]), "톨이 땅을 두드리자 안에서 대답이 옴"),
        "boss/rule_case_touched": (3, lambda i: mix(1.0, [(0, shape(pick(drawer, i, .5), 90, 5200), 1.0), (.18, shape(pick(drawer, i + 1, .5), 80, 4600), .7)]), "문서함 서랍이 덜컹거림"),
        "boss/rule_case_fell": (2, lambda i: mix(2.6, [(.1, shape(pick(leaf, i, .5, .4), 60, 2400), .4), (.60, shape(pick(fall, i, 1.2, .4), 40, 3600), 1.0), (.62, take(GROUND, i, -7), .7), (.75, shape(pick(paper, i, 1.2, .5), 200, 7000), .6)]), "문서함이 넘어지고 낱장이 쏟아짐"),
        "boss/move_deed_hug": (3, lambda i: mix(2.8, [(.30, take("enemy/faceless_shield/vo_attack", i, -4), .5), (.68, shape(pick(fall, i + 1, .8, .4), 45, 2600), .8), (1.25, shape(pick(paper, i, 1.2, .5), 200, 7500), 1.0), (1.7, shape(pick(drawer, i, .5), 90, 4800), .5)]), "파수장이 문서함을 온몸으로 감싸고 낱장이 쏟아짐"),
    }
    for sid, (n, fn, desc) in make.items():
        base = dict(snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc=desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
