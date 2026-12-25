"""잿불을 삼킨 것(g1.3.705)의 소리: 가슴에서 올라오는 들소의 낮은 콧김, 쾅 닫히는 큰 대문, 무게를 못 이겨 삐걱대는 집들, 숯이 튀는 소리.

공격 소리는 P(짜는 법 = r_bulwark.py)이고, 몸 소리와 불빛 소리는 이 파일을 돌리면 구워진다.
재료는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 vo_ember, ember_*)이다. 울음 밑에는 늘 집이 삐걱이고, 저녁상 기술에는 그릇 부딪는 소리가 섞인다:
짐승 한 마리가 아니라 삼켜진 골목이 움직이는 것으로 들리게.

  python3 tools/audio/r_ember.py && python3 tools/audio/r_bulwark.py ee_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD = "tell/swing", "tell/ground", "tell/rune_hold"
FIRE, POP, STONE = "enemy/shot/orb_fire", "mod/ember_burst", "hit/blade_stone"
CRY, STEP = "enemy/ember_eater/vo_attack", "enemy/ember_eater/step"
DOOR, CREAK, DISH, TILE, COAL = "boss/ember_door", "boss/ember_creak", "boss/ember_dish", "boss/ember_tile", "boss/ember_coal"
_SLAM = [(-.14, SWING, .7, -10), (0, DOOR, 1, -3), (.03, GROUND, .5, -5)]
_BURST = [(0, POP, .7, -3), (.02, COAL, .7, 0)]
_STOMP = [(0, GROUND, 1, -7), (.02, STEP, .9, -3), (.05, CREAK, .5, -2)]
P = {
    "ee_doors": ("잿불을 삼킨 것 문짝 치기: 돌쩌귀가 운다 → 오른 문짝, 왼 문짝 → 두 짝이 함께 쾅", [(.35, CREAK, .8, 0), (1.45, CREAK, .6, 2), (2.35, CRY, .6, -2)], _SLAM),
    "ee_windows": ("잿불을 삼킨 것 창마다 불 켜기: 집들이 흔들린다 → 걸쇠가 하나씩 풀리며 여덟 곳이 터짐 → 앞발을 구름", [(.3, CREAK, .8, -2), (1.3, CREAK, .5, 1), (2.7, CRY, .6, -1)], {"slam": _STOMP, "*": [(-.10, "boss/ember_latch", .8, 0)] + _BURST}),
    "ee_alley": ("잿불을 삼킨 것 골목 내달리기: 앞발로 두 번 긁음 → 내달림 → 돌아서 다시", [(.35, STONE, .7, -9), (.68, STONE, .7, -8), (.85, CRY, .7, 0), (2.25, STONE, .7, -9), (2.6, CRY, .6, 1)], [(-.10, STEP, 1, -2), (.05, STEP, .9, -1), (.22, STEP, .9, -3), (.38, STEP, .8, -2), (.12, CREAK, .6, -1), (.10, FIRE, .6, -6)]),
    "ee_chomp": ("잿불을 삼킨 것 대문으로 물기: 대문이 활짝 열림 → 쾅 묾 → 다시 열고 묾", [(.30, CREAK, .8, 1), (.60, FIRE, .5, -7), (1.45, CREAK, .6, 3)], [(-.10, SWING, .7, -8), (0, DOOR, 1, -1), (.02, STONE, .5, -6)]),
    "ee_chimney": ("잿불을 삼킨 것 굴뚝 불씨: 속 불을 키움 → 굴뚝이 네 번 튕김 → 불씨가 떨어져 탐", [(.45, HOLD, .5, -9), (1.0, POP, .6, -7), (1.35, POP, .6, -6), (1.7, POP, .6, -5), (2.05, POP, .6, -4)], _BURST + [(.05, FIRE, .5, -5)]),
    "ee_tail": ("잿불을 삼킨 것 골목 휩쓸기: 몸을 튼다 → 끌고 온 골목이 둘레를 훑음 → 앞발을 구름", [(.40, CREAK, .8, -3)], {"slam": _STOMP, "*": [(-.20, SWING, 1, -13), (-.05, STONE, .8, -9), (.05, STONE, .7, -7), (.12, TILE, .6, -3)]}),
    "ee_roof": ("잿불을 삼킨 것 지붕 떨구기: 뒷다리로 일어섬 → 내리찍음 → 처마 조각이 쏟아짐", [(.55, CRY, .8, -2), (.9, CREAK, .8, -1)], [(0, GROUND, .9, -5), (.01, TILE, .9, -2), (.04, STEP, .5, -4)]),
    "ee_supper": ("잿불을 삼킨 것 저녁 차리기: 그릇이 덜그럭거림 → 대문이 열리며 불이 세 겹 번짐", [(.3, DISH, .8, -3), (.7, DISH, .7, -1), (.9, HOLD, .8, -8), (1.75, DISH, .5, 0), (2.45, DISH, .5, 1)], [(-.05, CREAK, .5, 2), (0, POP, 1, -8), (.02, FIRE, 1, -5), (.05, COAL, .7, -2)]),
    "ee_gather": ("잿불을 삼킨 것 불빛 거두기: 숨을 들이쉼 → 바깥부터 불이 안으로 → 일어서서 내리찍음 → 주저앉아 헐떡임", [(.6, CREAK, .8, -2), (1.0, HOLD, 1, -9), (2.65, CRY, .9, -3), (4.0, "enemy/ember_eater/vo_idle", .8, 0)], {"slam": [(-.10, SWING, .9, -12), (0, GROUND, 1, -10), (.01, DOOR, 1, -5), (.03, POP, .9, -9), (.08, TILE, .8, -4)], "*": [(-.12, FIRE, .8, -8), (0, POP, .8, -5)]}),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/ember_eater/"

    def dark(x: np.ndarray, hi: float, wet: float = .22) -> np.ndarray:
        """막힌 균열: 낮은 소리가 가까운 벽에서 짧게 되돌아온다."""
        x = np.concatenate([x, np.zeros(int(.7 * SR), np.float32)])
        n, out = len(x), x * 1.0
        for ms, k in ((83.0, .48), (127.0, .42)):
            d = int(ms * SR / 1000)
            for i in range(1, 5):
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

    low = pool("vo_ember", -8.0, .4, (519594, 873888))      # 들소의 긴 울음: 가슴에서 올라온다
    huff = pool("vo_ember", -6.0, .15, (867549, 513560))    # 콧김과 숨
    door = pool("ember_door", -5.0, .08, (218890, 218888, 218889))
    gate = pool("ember_door", -4.0, .10, (556971, 322193))  # 빗장과 돌쩌귀
    creak = pool("ember_creak", -7.0, .12)
    dish = pool("ember_dish", -3.0, .05)
    latch = pool("ember_latch", -2.0, .03)
    tile = pool("ember_tile", -4.0, .08)
    coal = pool("ember_coal", -2.0, .04)
    print("울음", len(low), "숨", len(huff), "문", len(door), "빗장", len(gate), "삐걱", len(creak), "그릇", len(dish), "걸쇠", len(latch), "기와", len(tile), "숯", len(coal))
    pick = lambda pile, i, sec, soft=.3: ease(pile[i % len(pile)], sec, soft)
    cry = lambda i, sec: mix(sec, [(0, pick(low, i, sec, .4), 1.0), (.05, pick(huff, i, sec * .7), .5), (.0, pick(creak, i, sec), .30)])
    spit = lambda i, sec: mix(sec, [(sec * k / 5, pick(coal, i * 5 + k, .25, .1), .9 - .1 * k) for k in range(5)])
    make = {
        kind + "vo_idle": (5, lambda i: mix(2.6, [(0, dark(pick(huff, i, 1.4, .6), 1200), 1.0), (.8, pick(creak, i, 1.2, .4), .45), (1.4, spit(i, .8), .25)]), "warden", "콧김과 삐걱대는 집들"),
        kind + "vo_spot": (3, lambda i: mix(4.4, [(0, pick(creak, i, 1.4), .6), (.5, pick(gate, i, .8), .6), (1.1, dark(cry(i, 2.6), 2200, .35), 1.0), (3.2, pick(door, i, .8), .8)]), "warden", "대문을 열어젖히고 울다 쾅 닫음"),
        kind + "vo_attack": (6, lambda i: mix(1.5, [(0, dark(cry(i, 1.0), 2400), 1.0)]), "warden", "짧게 끊는 울음"),
        kind + "vo_hurt": (6, lambda i: mix(1.1, [(0, dark(pick(huff, i + 2, .6), 2600), 1.0), (.03, pick(tile, i, .5), .5), (.05, pick(creak, i + 3, .5), .5)]), "warden", "숨이 터지고 기와가 튐"),
        kind + "vo_death": (2, lambda i: mix(6.0, [(0, dark(cry(i + 1, 1.6), 2000, .35), 1.0), (.68, take(GROUND, i, -7), .9), (.9, pick(tile, i, 1.2), .6), (1.6, pick(creak, i, 1.6), .8), (2.6, pick(creak, i + 2, 1.6), .6), (3.0, dark(pick(huff, i, 1.6, 1.0), 900), .6), (4.3, pick(gate, i, .8), .6), (4.6, spit(i, 1.0), .3)]), "warden", "집들이 내려앉고 대문이 천천히 닫힘"),
        kind + "attack": (4, lambda i: mix(1.0, [(.05, take(SWING, i, -11), .7), (.25, pick(door, i, .6, .2), 1.0)]), "warden", "대문이 쾅 닫힘"),
        kind + "step": (6, lambda i: mix(.9, [(0, take(GROUND, i, -9), 1.0), (.04, take(STONE, i, -12), .4), (.10, pick(creak, i, .5, .2), .35)]), "warden", "숯덩이 발이 땅을 디디고 집들이 삐걱임"),
        DOOR: (6, lambda i: mix(1.3, [(0, pick(door, i, 1.0, .3), 1.0), (.02, pick(gate, i, .6), .4)]), "slab", "큰 대문이 쾅 닫힘"),
        CREAK: (6, lambda i: mix(1.3, [(0, pick(creak, i, 1.1, .3), 1.0)]), "slab", "진 집들이 삐걱임"),
        DISH: (5, lambda i: mix(1.0, [(0, pick(dish, i, .7), 1.0), (.18, pick(dish, i + 3, .5), .6)]), "slab", "그릇이 덜그럭거림"),
        TILE: (5, lambda i: mix(1.2, [(0, pick(tile, i, 1.0), 1.0), (.08, pick(tile, i + 2, .7), .5)]), "slab", "처마 조각이 부서짐"),
        COAL: (5, lambda i: mix(.9, [(0, spit(i, .8), 1.0)]), "slab", "숯이 튐"),
        "boss/ember_latch": (5, lambda i: mix(.5, [(0, pick(latch, i, .4, .15), 1.0)]), "slab", "창 걸쇠가 풀림"),
        "boss/ember_fall": (4, lambda i: mix(1.3, [(0, pick(latch, i, .4, .15), .8), (.10, pick(tile, i, .5), .5), (.45, pick(latch, i + 2, .4), .6), (.50, spit(i, .7), .4)]), "slab", "불 켜진 창 한 장이 떨어짐"),
        "boss/ember_take": (3, lambda i: mix(.9, [(0, pick(latch, i + 1, .4, .15), 1.0), (.08, spit(i, .6), .5)]), "slab", "불빛을 들어 올림"),
        "boss/ember_gone": (3, lambda i: mix(1.4, [(0, take(FIRE, i, -9), .8), (.35, pick(door, i, .7), .7)]), "slab", "불빛이 도로 삼켜짐"),
        "boss/ember_home": (3, lambda i: mix(2.4, [(0, pick(gate, i, .7), .7), (.25, pick(latch, i, .4), .9), (.55, pick(latch, i + 1, .4), .8), (.80, pick(latch, i + 2, .4), .7), (.6, pick(dish, i, .7), .35), (.9, spit(i, 1.2), .5)]), "slab", "빈 집의 창이 차례로 켜짐"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="잿불을 삼킨 것 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
