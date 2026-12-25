"""기단의 수호자(g1.3.661)의 소리: 말이 없다. 고리가 도는 소리와 돌 끌리는 소리뿐이다.

공격 소리 열둘은 P(짜는 법 = r_bulwark.py)이고, 몸 소리(걸음·움찔·쉬는 소리…)는 이 파일을 돌리면 구워진다.
고리의 울림은 여기서 셈해 만든다: 두꺼운 돌 고리가 낮게 우는 음(어긋난 배음 넷)에 톱니처럼 끊기는 긁힘을 얹는다.

  python3 tools/audio/r_plinth.py && python3 tools/audio/r_bulwark.py plinth_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

DOOR, DRAG, SLAB, HOLD, GRIND = "world/stone_door", "enemy/move_drag", "boss/slab_drop", "tell/rune_hold", "mod/proj_grind"
GROUND, RUB, HEAVY, SWING, STONE, CUT = "tell/ground", "interact/rubble_hit", "interact/rubble_break", "tell/swing", "hit/blade_stone", "tell/rune_cut"
RING = "enemy/cathedral_guardian/vo_idle"      # 고리가 한 번 도는 소리
JOLT = "enemy/cathedral_guardian/vo_hurt"      # 고리가 덜컥 걸리는 소리
_LAND = [(0, SLAB, 1, -4), (.02, GROUND, .8, -4), (.06, RUB, .5, -3)]
_ROLL = [(-.12, SWING, .6, -9), (0, DRAG, 1, -5), (.02, GRIND, .4, -10), (.30, SLAB, .6, -2)]
_PANEL = [(-.28, JOLT, .6, 0), (0, SLAB, .9, -3), (.01, CUT, .5, -5), (.03, GROUND, .8, -3)]

P = {
    "plinth_press": ("기단의 수호자 고리 찍기: 고리를 들어 올리는 끌림 → 고리가 바닥에 둘러 찍힘 → 온몸으로 누름", [(.15, DOOR, .5, -3), (.5, RING, .6, 0)], _LAND),
    "plinth_wheel": ("기단의 수호자 고리 굴리기: 뒤로 뺐다 굴림 → 돌바퀴가 멀어졌다 되돌아와 손에 걸림", [(.2, RING, .7, 2), (1.5, DRAG, .7, -4), (2.6, JOLT, .8, 0)], _ROLL),
    "plinth_wheels": ("기단의 수호자 세 고리 굴리기: 하나씩 세 번 굴려 보냄", [(.15, RING, .8, 2)], _ROLL),
    "plinth_topple": ("기단의 수호자 기둥 쓰러뜨리기: 돌기둥이 기우는 소리 → 통째로 넘어감 → 일어서며 구름", [(.3, DOOR, .8, -5)], [(-.2, SWING, .7, -10), (0, HEAVY, 1, -5), (.02, SLAB, 1, -6), (.05, GROUND, .9, -5)]),
    "plinth_drag": ("기단의 수호자 기단석 세우기: 멍에가 바닥을 길게 긁고 돌이 차례로 솟음", [(.8, DRAG, 1, -4), (.95, DOOR, .7, -1), (2.2, DRAG, 1, -5), (2.35, DOOR, .7, -2)], [(0, RUB, .7, -3), (.03, GROUND, .5, -1)]),
    "plinth_order": ("기단의 수호자 여섯 칸의 차례: 고리가 한 칸 걸릴 때마다 바닥 한 칸이 터짐", [(.1, RING, .9, 0)], _PANEL),
    "plinth_turn": ("기단의 수호자 고리 뒤집기: 돌던 고리를 붙들어 멈춤 → 버티는 떨림 → 거꾸로 꺾임", [(.1, RING, .8, 0), (.7, GRIND, .8, -12), (1.2, DOOR, .8, -7), (1.9, HOLD, .5, -7)], [(-.05, JOLT, 1, -5), (0, HEAVY, 1, -6), (.02, SLAB, 1, -7), (.1, RING, 1, -5)]),
    "plinth_reverse": ("기단의 수호자 거꾸로 도는 차례: 한 음 낮은 고리 소리로 칸이 반대로 터짐", [(.1, RING, .9, -5), (.4, GRIND, .4, -12)], [(-.26, JOLT, .6, -5), (0, SLAB, .9, -6), (.01, CUT, .5, -9), (.03, GROUND, .8, -5)]),
    "plinth_draw": ("기단의 수호자 바닥의 빛 거두기: 당길 때마다 음이 한 층씩 내려가며 꺼짐", [(.2, HOLD, .6, -3)], [(-.2, SWING, .6, -8), (0, CUT, .9, -6), (.02, GROUND, .8, -4), (.06, RING, .5, -7)]),
    "plinth_fall": ("기단의 수호자 끌려 내려온 돌: 고리를 낚아챔 → 위에서 돌이 우는 소리 → 기둥 토막이 박힘", [(.3, JOLT, .8, -3), (.95, JOLT, .8, -4), (1.6, JOLT, .8, -5)], [(-.3, SWING, .8, -11), (0, SLAB, 1, -3), (.02, HEAVY, .8, -4)]),
    "plinth_three": ("기단의 수호자 고리 세 겹: 가운데, 안팎, 다시 가운데 고리를 밟음", [(.2, RING, .7, 1)], [(0, SLAB, .9, -5), (.02, GROUND, .9, -5), (.05, JOLT, .4, -5)]),
    "plinth_loose": ("기단의 수호자 받침을 놓다: 고리 하나가 어긋나 덜컹대다 바닥에 떨어짐", [(.3, JOLT, .7, -2), (.8, JOLT, .9, -4), (1.2, GRIND, .7, -12)], [(0, HEAVY, 1, -7), (.01, SLAB, 1, -8), (.04, GROUND, 1, -6), (.2, RUB, .8, -4)]),
}


def main() -> None:
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/cathedral_guardian/"

    def take(sid: str, i: int, semi: float) -> np.ndarray:
        src = snd[sid]["files"]
        x = load(os.path.join(ROOT, src[i % len(src)].replace("res://", "")), semi).copy()
        return x / max(float(np.abs(x).max()), 1e-4)

    def hum(sec: float, hz: float, bend: float = 0.0) -> np.ndarray:
        """두꺼운 돌 고리의 울음: 어긋난 배음 넷이 서로 밀며 맥놀이한다. bend = 끝에서 음이 내려가는 반음 수."""
        t = np.arange(int(sec * SR)) / SR
        f = hz * 2 ** (-bend * (t / sec) ** 2 / 12)
        ph = 2 * np.pi * np.cumsum(f) / SR
        x = sum(a * np.sin(ph * m) for m, a in ((1, 1.0), (1.006, .7), (2.71, .34), (5.18, .12)))
        env = np.minimum(t / (sec * .3), 1) * np.minimum((sec - t) / (sec * .45), 1)
        return (x * env / 2.2).astype(np.float32)

    def ratchet(sec: float, per: float, seed: int, k: float = 1.0) -> np.ndarray:
        """물린 돌이 한 칸씩 넘어가는 긁힘."""
        g = np.random.default_rng(seed)
        n = int(sec * SR)
        x = np.convolve(g.normal(0, 1, n), np.ones(26) / 26, "same").astype(np.float32)
        t = np.arange(n) / SR
        saw = np.exp(-((t * per) % 1.0) * 7.0)
        return x / np.abs(x).max() * saw * np.minimum(t / .1, 1) * np.minimum((sec - t) / .2, 1) * k

    def mix(sec: float, rows: list) -> np.ndarray:
        out = np.zeros(int(sec * SR), np.float32)
        for at, x, g in rows:
            a = int(at * SR)
            x = x[: max(len(out) - a, 0)]
            out[a:a + len(x)] += x.astype(np.float32) * g
        f = int(.08 * SR)
        out[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
        return out / max(float(np.abs(out).max()), 1e-4) * .8

    make = {
        "vo_idle": (4, lambda i: mix(1.9, [(0, hum(1.8, 74 + 5 * i), .7), (.05, ratchet(1.6, 5.0 + i * .4, i), .8), (0, take(DRAG, i, -6), .35)]), "고리가 한 번 도는 소리"),
        "vo_spot": (3, lambda i: mix(3.0, [(0, take(DOOR, i, -5), .7), (.5, hum(2.4, 62 + 4 * i), .9), (.7, ratchet(2.0, 3.4, 40 + i), .8), (2.3, take(GROUND, i, -5), .6)]), "깨어남: 돌이 풀리고 고리가 돌기 시작"),
        "vo_attack": (4, lambda i: mix(.8, [(0, ratchet(.6, 9.0, 10 + i), .9), (0, hum(.75, 92 + 6 * i, 4), .5)]), "힘을 쓸 때 고리가 빨리 감김"),
        "vo_hurt": (5, lambda i: mix(.7, [(0, take(STONE, i, -7), .7), (.02, hum(.6, 104 - 6 * i, 7), .7), (.03, ratchet(.3, 14.0, 20 + i), .7)]), "고리가 덜컥 걸림"),
        "vo_death": (2, lambda i: mix(4.6, [(0, hum(4.2, 70, 16), 1.0), (.2, ratchet(3.4, 2.4, 30 + i), .8), (.9, take(SLAB, i, -6), .8), (1.9, take(SLAB, i + 1, -8), .9), (2.8, take(SLAB, i + 2, -10), 1.0)]), "고리 셋을 하나씩 내려놓고 멎음"),
        "attack": (4, lambda i: mix(1.0, [(.1, take(SWING, i, -9), .6), (.3, take(SLAB, i, -4), 1.0), (.32, take(GROUND, i, -4), .7)]), "돌몸으로 내리찍음"),
        "step": (6, lambda i: mix(.8, [(0, take("enemy/gatekeeper/step", i, -2), .9), (.02, take(STONE, i, -10), .35), (.1, take(DRAG, i, -4), .2)]), "기둥 받침이 바닥을 짚음"),
    }
    # 싸움 중의 소식 둘: 앞에 터진 칸을 따라 밟음 / 네 번 따라 밟아 고리 하나가 떨어짐
    news = {
        "panel_step": (3, lambda i: mix(.7, [(0, hum(.6, 208 + 6 * i, -2), .8), (0, take(CUT, i, 3), .45), (.02, ratchet(.25, 16.0, 60 + i), .4)]), "기단의 수호자: 앞에 터진 칸을 따라 밟음(고리가 한 칸 풀리는 맑은 돌 울음)", -5),
        "ring_down": (2, lambda i: mix(2.6, [(0, take(JOLT, i, -3), .8), (.1, hum(1.1, 120, 14), .8), (.75, take(HEAVY, i, -6), 1.0), (.78, take(SLAB, i, -7), 1.0), (1.2, ratchet(1.0, 5.0, 70 + i), .5), (1.7, take(SLAB, i + 1, -10), .5)]), "기단의 수호자: 돌 고리 하나가 어긋나 바닥에 떨어져 구르다 멎음", 0),
    }
    if "news" in sys.argv[1:]:   # 소식 소리만
        make = {}
    for what, (n, fn, desc, vol) in news.items():
        files = [save("assets/audio/boss/%s/%d.ogg" % (what, i), fn(i)) for i in range(n)]
        snd["boss/" + what] = dict(files=files, bus="SFX", vol=vol, pitch=0.02, max=2, pos=True, loop=False, dist=50, cat="boss", desc=desc)
    for what, (n, fn, desc) in make.items():
        files = [save("assets/audio/%s%s/%d.ogg" % (kind, what, i), fn(i)) for i in range(n)]
        like = dict(snd["enemy/colossus/" + what])
        like.update(files=files, desc="기단의 수호자 — " + desc)
        snd[kind + what] = like
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
