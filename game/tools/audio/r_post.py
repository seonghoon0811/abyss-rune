"""이름만 빌려 서 있던 자리의 이름 있는 적(g1.3.750, tools/named_posts.py)의 소리. 공격 소리는 P(짜는 법 = r_bulwark.py), 재료와 규칙 소리는 이 파일을 돌리면 구워진다.

승강로 파수병 = 얼레 톱니(post_winch)·당겨지는 줄(post_rope)·쇳덩이(post_weight). 등잔 파수병 = 기름 붓는 소리(post_pour)와 불이 옮겨붙는 소리(post_fire).
명령을 기다리는 기관 = 찍는 기계(post_press)·새는 김(post_hiss)·구멍 뚫린 띠를 읽는 소리(post_tape). 재료는 이들만 쓰는 Freesound CC0 녹음이다.

  python3 tools/audio/r_post.py && python3 tools/audio/r_bulwark.py lift_     # game/ 에서. 이어서 oil_ · order_
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, DEBRIS = "tell/swing", "tell/ground", "interact/rubble_hit"
WINCH, ROPE, DROP = "boss/post_winch", "boss/post_rope", "boss/post_weight"
POUR, FIRE = "boss/post_pour", "boss/post_fire"
PRESS, HISS, TAPE = "boss/post_press", "boss/post_hiss", "boss/post_tape"
P = {
    "lift_swing": ("승강로 파수병 균형추 후리기: 줄이 팽팽해짐 → 추가 바람을 가르며 두 번 지나감 → 머리 위로 넘겨 찍음", [(.2, ROPE, .8, 0), (1.35, ROPE, .5, 2), (2.0, WINCH, .5, 3)], {"swipe": [(-.22, SWING, 1, -5), (0, DROP, .6, 2)], "*": [(-.2, SWING, 1, -7), (0, DROP, 1, -3), (.02, DEBRIS, .7, -2)]}),
    "lift_drop": ("승강로 파수병 줄 놓아 떨구기: 머리 위의 줄을 당김 → 얼레가 풀림 → 추가 하나씩 떨어져 박힘", [(.3, ROPE, .8, -2), (.75, WINCH, .8, 0), (1.5, WINCH, .6, 2), (2.1, ROPE, .7, -4)], [(-.4, WINCH, .5, 5), (0, DROP, 1, -4), (.02, DEBRIS, .6, -3)]),
    "lift_toll": ("승강로 파수병 통행세 함 들이밀기: 함 속의 표들이 쏟아질 듯 달그락거림 → 어깨로 들이받음 → 추를 찍음", [(.25, "loot/drop_metal", .7, -3), (.7, "loot/drop_metal", .6, -1), (1.5, ROPE, .5, 1)], {"rush": [(-.2, SWING, .7, -6), (0, "hit/blade_wood", 1, -6), (.03, "loot/drop_metal", .8, -4)], "*": [(-.16, SWING, .8, -5), (0, DROP, 1, -2)]}),
    "lift_sink": ("승강로 파수병 승강대 내려앉히기: 줄에 매달려 뜸 → 두 발로 찍음 → 바닥이 한 층 내려앉으며 톱니가 튐", [(.3, ROPE, .9, -3), (.8, WINCH, .6, -2)], {"slam": [(0, GROUND, 1, -5), (.02, DROP, .8, -6)], "ring": [(-.15, WINCH, .8, -4), (0, GROUND, 1, -8), (.05, DEBRIS, .8, -4)]}),
    "lift_rows": ("승강로 파수병 매단 추 모두 풀기: 줄들이 한꺼번에 울음 → 얼레가 미친 듯 풀림 → 추가 줄지어 떨어짐, 비켜선 자리로 또", [(.2, ROPE, 1, -5), (.55, WINCH, 1, -3), (.9, WINCH, .9, 0), (1.7, WINCH, 1, 2)], [(0, DROP, .8, -5), (.03, DEBRIS, .35, -4)]),
    "oil_line": ("등잔 파수병 기름 긋고 불붙이기: 통이 출렁임 → 기름이 두 줄로 촤악 → 부싯깃이 튀고 → 줄을 타고 불이 달림", [(.3, POUR, .7, 0), (1.95, "tell/rune_hold", .5, 5)], {"splash": [(-.12, SWING, .5, 2), (0, POUR, 1, 1)], "*": [(-.08, FIRE, .5, 5), (0, FIRE, .9, -2)]}),
    "oil_swing": ("등잔 파수병 기름통 후려치기: 반쯤 찬 통이 출렁 → 빈 배를 울리며 후려침, 되돌려 한 번 더", [(.3, POUR, .8, -3), (1.25, POUR, .6, -1)], [(-.18, SWING, .9, -4), (0, "hit/blade_metal", .8, -9), (.04, POUR, .5, 3)]),
    "oil_dish": ("등잔 파수병 켜진 등잔 던지기: 선반에서 등잔을 집음 → 불꼬리를 끌고 날아감 → 깨지며 퍼짐", [(.3, "loot/drop_metal", .5, 5)], [(-.5, SWING, .5, 4), (0, "hit/blade_crystal", .5, -4), (.02, FIRE, 1, 0)]),
    "oil_moat": ("등잔 파수병 둘레에 부어 태우기: 돌며 붓는 긴 물줄기 → 손바닥으로 바닥을 침 → 둥근 불담이 솟음", [(.4, POUR, .9, -4), (1.0, POUR, .8, -3), (2.0, "tell/rune_hold", .6, 3)], [(0, FIRE, 1, -4), (.04, GROUND, .4, 0)]),
    "oil_cross": ("등잔 파수병 네 갈래로 부어 태우기: 통을 머리 위에서 엎음 → 네 쪽으로 불길 → 빗겨 선 네 쪽으로 또", [(.5, POUR, .8, -5), (1.0, POUR, 1, -2), (2.0, "tell/rune_hold", .6, 2), (2.95, "tell/rune_hold", .7, 4)], {"splash": [(0, POUR, .6, -1)], "*": [(0, FIRE, .6, -3), (.06, FIRE, .35, 2)]}),
    "order_stamp": ("기관 규격대로 세 번 찍기: 띠를 읽는 소리 → 같은 세기로 왼쪽, 오른쪽 → 가운데는 두 배로", [(.15, TAPE, .8, 0), (.8, HISS, .4, 2), (2.05, HISS, .6, -2)], [(-.14, SWING, .5, -6), (0, PRESS, 1, -2), (.02, GROUND, .7, -2)]),
    "order_vent": ("기관 양옆으로 김 빼기: 눌린 김이 떨림 → 옆구리의 문이 열려 뿜음 → 앞뒤의 문이 마저 열림", [(.2, PRESS, .5, 4), (.55, HISS, .5, 6), (1.75, PRESS, .5, 3)], [(-.05, PRESS, .5, 6), (0, HISS, .9, -3)]),
    "order_align": ("기관 네 방향 맞추기: 기둥을 세움 → 박아 금이 네 쪽으로 감 → 톱니가 여덟 칸 돌고 → 다시 박음", [(.2, TAPE, .6, 2), (.75, PRESS, .5, 3), (1.7, TAPE, .7, 5)], [(0, PRESS, .7, -5), (.03, "interact/rubble_break", .3, -4)]),
    "order_go": ("기관 명령 받음: 아무 소리 없음 → 띠가 와락 돌아감 → 곧게 내달아 찌르고 찍음", [(.9, TAPE, 1, 4), (1.15, HISS, .6, 0)], {"rush": [(-.2, HISS, .8, 2), (0, PRESS, 1, 1), (.02, SWING, .7, -5)], "*": [(-.14, SWING, .6, -6), (0, PRESS, 1, -4), (.02, GROUND, .7, -3)]}),
    "order_again": ("기관 같은 명령 되풀이: 띠의 같은 자리가 자꾸 읽힘 → 똑같은 소리로 네 번 → 가운데를 크게", [(.2, TAPE, .9, 0), (1.35, TAPE, .5, 0), (1.8, TAPE, .5, 0), (2.25, TAPE, .5, 0), (2.8, HISS, .8, -4)], {"ring": [(-.18, SWING, .8, -8), (0, PRESS, 1, -7), (.02, GROUND, 1, -6)], "*": [(-.14, SWING, .5, -6), (0, PRESS, 1, -2)]}),
}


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

    winch, rope, iron = pool("post_winch", -4.0, .9), pool("post_rope", -4.0, 1.0), pool("post_weight", -7.0, .9)
    pour, fire = pool("post_pour", -3.0, 1.0), pool("post_fire", -2.0, 1.2)
    press, hiss, tape = pool("post_press", -4.0, .8), pool("post_hiss", -1.0, 1.0), pool("post_tape", -5.0, .7)
    print("얼레", len(winch), "줄", len(rope), "쇠", len(iron), "기름", len(pour), "불", len(fire), "찍기", len(press), "김", len(hiss), "띠", len(tape))
    pick = lambda pile, i, sec, soft=.25: ease(pile[i % len(pile)], sec, soft)
    thud = lambda i: mix(1.2, [(0, shape(pick(iron, i, .9, .4), 40, 3200), 1.0), (0, take(GROUND, i, -7), .7)])
    make = {
        WINCH: (6, lambda i: shape(pick(winch, i, .8, .3), 90, 5200), "얼레 톱니가 드르륵 풀림"),
        ROPE: (6, lambda i: shape(pick(rope, i, .9, .3), 70, 3800), "무거운 것을 매단 줄이 당겨져 욺"),
        DROP: (6, thud, "쇳덩이가 바닥에 박힘"),
        POUR: (6, lambda i: shape(pick(pour, i, .9, .3), 80, 4200), "걸쭉한 기름이 쏟아짐"),
        FIRE: (6, lambda i: shape(pick(fire, i, 1.1, .5), 60, 6000), "기름에 불이 옮겨붙어 훅 일어남"),
        PRESS: (6, lambda i: mix(.9, [(0, shape(pick(press, i, .7, .4), 45, 4200), 1.0), (0, take("hit/blade_metal", i, -12), .5)]), "찍는 기계가 끝까지 내려옴"),
        HISS: (6, lambda i: shape(pick(hiss, i, .9, .4), 200, 7500), "눌린 김이 새어 나옴"),
        TAPE: (5, lambda i: shape(pick(tape, i, .6, .2), 160, 4600), "구멍 뚫린 띠를 읽는 톱니"),
        "boss/rule_rope_lost": (3, lambda i: mix(2.4, [(0, shape(pick(winch, i, .9), 90, 6000), .9), (.35, shape(pick(rope, i, .6), 80, 5000), .7), (.5, thud(i), 1.0), (.75, thud(i + 2), .7), (1.0, take("interact/rubble_hit", i, -3), .5)]), "줄을 놓쳐 추가 제 머리 위로 쏟아짐"),
        "boss/rule_order_wait": (3, lambda i: mix(2.2, [(0, shape(pick(tape, i, .6, .2), 160, 4600), .8), (.6, shape(pick(hiss, i, 1.0, .6), 200, 5000), .5), (1.2, shape(pick(press, i, .5), 50, 1800), .4)]), "띠가 헛돌다 멎고 김이 빠짐"),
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
