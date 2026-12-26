"""이름만 빌려 서 있던 자리의 이름 있는 적 다섯(g1.3.758, tools/named_posts.py)의 소리. 공격 소리는 P(짜는 법 = r_bulwark.py), 재료는 이 파일을 돌리면 구워진다.

균열을 지키는 그림자 = 끌리는 갈고리(hold_hook)와 한 박자 늦게 따라오는 낮은 숨(hold_dark). 결정에 먹힌 사냥꾼 = 시위(hold_bow)·매(hold_hawk)·자라는 결정(hold_crys).
탐식 여왕벌 = 날갯짓(hold_buzz)과 젖은 알(hold_egg). 번호를 부르는 파수장 = 손종(hold_bell)·책장(hold_page)·번호패(hold_plate).
수직갱을 떠받치는 자 = 갱목(hold_log)·돌(hold_slab)·삐걱대는 버팀목(hold_creak). 재료는 이들만 쓰는 Freesound CC0 녹음이다.

  python3 tools/audio/r_hold.py && python3 tools/audio/r_bulwark.py shade_     # game/ 에서. 이어서 hunt_ · hive_ · name_ · prop_
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, DEBRIS, RUBBLE = "tell/swing", "tell/ground", "interact/rubble_hit", "interact/rubble_break"
HOOK, DARK = "boss/hold_hook", "boss/hold_dark"
BOW, HAWK, CRYS = "boss/hold_bow", "boss/hold_hawk", "boss/hold_crys"
BUZZ, EGG = "boss/hold_buzz", "boss/hold_egg"
BELL, PAGE, PLATE = "boss/hold_bell", "boss/hold_page", "boss/hold_plate"
LOG, SLAB, CREAK = "boss/hold_log", "boss/hold_slab", "boss/hold_creak"
P = {
    "shade_rake": ("그림자 그림자째 긋기: 갈고리가 돌바닥에 끌림 → 두 번 그음 → 물러난 자리에서 그림자가 찍음", [(.1, HOOK, .8, -2), (2.0, DARK, .8, 0)], {"swipe": [(-.2, SWING, .9, -2), (0, HOOK, .7, 2)], "*": [(-.35, DARK, .7, -3), (0, GROUND, .9, -6), (.02, HOOK, .5, -6)]}),
    "shade_twice": ("그림자 같은 자리 다시: 갈고리로 왼쪽, 오른쪽을 찍음 → 같은 자리에서 같은 소리가 물속처럼 낮게 다시", [(.3, HOOK, .6, 0), (2.05, DARK, .9, -2)], {"slam": [(-.16, SWING, .8, -3), (0, HOOK, .9, -1), (.02, GROUND, .7, -2)], "*": [(-.3, DARK, .6, -4), (0, GROUND, .9, -8), (.02, HOOK, .4, -8)]}),
    "shade_out": ("그림자 몸은 안, 그림자는 밖: 갈고리가 한 바퀴 돎 → 멎었는데 바람이 더 돎 → 가운데를 찍음", [(.4, HOOK, .7, -3), (1.6, DARK, .8, 0)], {"swipe": [(-.25, SWING, 1, -5), (0, HOOK, .7, -1)], "ring": [(-.3, DARK, 1, -3), (0, SWING, .7, -9)], "*": [(-.15, SWING, .7, -5), (0, GROUND, 1, -5)]}),
    "shade_sink": ("그림자 그림자 속으로: 숨이 빨려 들며 꺼짐 → 조용함 → 등 뒤에서 솟아 걸어 올림 → 네 귀에서 따라 찍음", [(.25, DARK, 1, 2), (1.3, HOOK, .5, -5)], [(-.25, DARK, .7, -2), (0, GROUND, .9, -5), (.02, HOOK, .7, 0)]),
    "shade_many": ("그림자 셋이 둘러서다: 손끝이 바닥을 셋 짚음 → 셋이 한꺼번에 일어섬 → 그 한가운데를 제가 찍음", [(.55, DARK, .5, 3), (.8, DARK, .6, 1), (1.05, DARK, .7, -1)], {"crack": [(-.2, DARK, .7, -4), (0, GROUND, .6, -7)], "*": [(-.2, SWING, .9, -5), (0, HOOK, 1, -4), (.02, GROUND, 1, -4)]}),
    "hunt_hawk": ("사냥꾼 매 띄우기: 휘파람 대신 매가 욺 → 날개가 바람을 접음 → 세 번 내리꽂음", [(.45, HAWK, .9, 0), (1.0, SWING, .5, 5)], [(-.45, HAWK, .5, 3), (-.18, SWING, .8, 3), (0, GROUND, .7, 1)]),
    "hunt_arrow": ("사냥꾼 자라나는 화살: 굳은 시위가 삐걱이며 당겨짐 → 놓음 → 박힌 줄을 따라 결정이 차례로 자람", [(.35, CREAK, .4, 7), (.8, CRYS, .3, 6)], {"rush": [(0, BOW, 1, 0), (.03, SWING, .7, 4)], "*": [(-.05, CRYS, .6, 3), (0, CRYS, .9, -2)]}),
    "hunt_trap": ("사냥꾼 덫 셋 뿌리기: 허리에서 덫을 움킴 → 낮게 흩뿌림 → 톱니가 벌어지며 결정이 돋음", [(.3, PLATE, .4, 6), (.95, SWING, .6, 2)], [(0, PLATE, .5, 3), (.03, CRYS, .8, 1)]),
    "hunt_bow": ("사냥꾼 활대로 치고 물러나 쏘기: 활대가 바람을 가름 → 뒤로 뛰어 디딤 → 시위를 놓음", [(.35, CREAK, .3, 6), (1.62, GROUND, .4, 3), (1.75, CREAK, .4, 7)], {"swipe": [(-.18, SWING, 1, 0), (0, CRYS, .6, -1)], "*": [(0, BOW, 1, -1), (.03, SWING, .7, 3)]}),
    "hunt_fall": ("사냥꾼 하늘로 쏜 다섯 발: 무릎을 꿇음 → 시위가 세 번 → 한참 뒤 하늘에서 결정이 꽂힘", [(.3, GROUND, .4, 2), (.62, BOW, .8, 0), (1.02, BOW, .8, 1), (1.42, BOW, .9, -1)], [(-.3, SWING, .5, 6), (0, CRYS, 1, -3), (.02, GROUND, .5, 0)]),
    "hive_sting": ("여왕벌 침으로 세 번: 날개가 앵 하고 떪 → 짧게, 짧게 → 배까지 실어 깊게", [(.2, BUZZ, .7, 3), (1.75, BUZZ, .9, 1)], [(-.14, SWING, .8, 3), (0, EGG, .7, 1), (.02, "hit/blade_wood", .5, 2)]),
    "hive_comb": ("여왕벌 벌집 찍기: 침으로 바닥을 셋 재고 → 방 셋이 터짐 → 돌아서 나머지 방이 터짐", [(.5, "hit/blade_wood", .3, 6), (.76, "hit/blade_wood", .3, 7), (1.0, BUZZ, .6, 0), (1.75, BUZZ, .6, 2)], [(0, EGG, .8, -3), (.02, GROUND, .6, -2)]),
    "hive_egg": ("여왕벌 알 뱉기: 배가 꿀렁임 → 뱉음 → 알집이 퍽 하고 엉겨 붙음", [(.35, EGG, .7, -5), (.8, EGG, .6, -2)], [(-.45, EGG, .4, 4), (0, EGG, 1, -1)]),
    "hive_wing": ("여왕벌 날개 바람: 날개 넷이 낮게 돌다 높아짐 → 왼쪽을 쓸고 → 오른쪽을 쓺", [(.35, BUZZ, 1, -4), (.8, BUZZ, 1, 0), (1.6, BUZZ, 1, -2)], [(-.1, BUZZ, .9, 3), (0, SWING, 1, -7)]),
    "hive_full": ("여왕벌 벌집 가득: 떠오르며 온 벌집이 욺 → 세 번 내리찍을 때마다 방들이 터짐", [(.3, BUZZ, 1, -5), (.8, BUZZ, 1, -2), (1.75, BUZZ, .9, 0), (2.55, BUZZ, 1, 2)], [(0, EGG, .8, -5), (.02, GROUND, .7, -4)]),
    "name_rod": ("파수장 호명봉 휘둘러 찍기: 번호패들이 쏟아질 듯 쩔렁 → 비스듬히 후림 → 넘겨 찍음", [(.25, PLATE, .7, 2), (1.4, PLATE, .6, 0)], {"swipe": [(-.2, SWING, 1, -2), (0, PLATE, .7, 3)], "*": [(-.18, SWING, .9, -5), (0, PLATE, 1, -4), (.02, GROUND, .8, -3)]}),
    "name_four": ("파수장 넷까지 세기: 손종이 한 번 → 봉으로 짚을 때마다 종이 한 번씩, 앞, 뒤, 오른쪽, 왼쪽", [(.3, BELL, .8, 0), (1.6, PLATE, .3, 3), (2.25, PLATE, .3, 3), (2.9, PLATE, .3, 3)], [(-.06, BELL, .7, 2), (0, GROUND, .9, -3), (.03, RUBBLE, .3, -4)]),
    "name_lane": ("파수장 홀수 줄 짝수 줄: 봉이 바닥에 줄을 그음 → 홀수 줄이 갈라짐 → 책장을 넘김 → 짝수 줄", [(.3, HOOK, .5, 3), (.7, BELL, .7, 0), (1.65, PAGE, 1, 0), (1.95, BELL, .7, 3)], [(0, GROUND, .8, -4), (.03, RUBBLE, .35, -2)]),
    "name_tag": ("파수장 번호패 걸기: 등의 판에서 패를 뽑음 → 셋이 날아가 꽂힘 → 봉을 울리면 마지막 패가 터짐", [(.35, PLATE, .6, 4), (2.7, BELL, .9, -2)], {"slam": [(-.35, SWING, .5, 4), (0, PLATE, 1, 0), (.02, GROUND, .4, 2)], "*": [(-.05, BELL, .8, -5), (0, GROUND, 1, -6), (.02, PLATE, .8, -7)]}),
    "name_all": ("파수장 전원 호명: 명부가 바닥에 떨어짐 → 손종을 잇달아 침 → 앞뒤, 양옆, 그리고 모두", [(.65, PAGE, 1, -4), (.85, BELL, .8, 0), (1.05, BELL, .8, 0), (1.8, BELL, .7, 2), (2.65, BELL, 1, 4)], {"ring": [(-.18, PLATE, .8, -2), (0, GROUND, 1, -8), (.02, BELL, .8, -7)], "*": [(-.08, SWING, .7, -5), (0, GROUND, .8, -4)]}),
    "prop_sweep": ("떠받치는 자 갱목 후리기: 돌이 어깨에서 삐걱 → 통나무가 묵직하게 지나감, 되돌려 한 번 더", [(.25, CREAK, .9, -2), (1.4, CREAK, .8, 0)], [(-.25, SWING, 1, -9), (0, LOG, .8, -2)]),
    "prop_shrug": ("떠받치는 자 어깨 들썩이기: 갱목이 천장을 받침 → 들썩일 때마다 갱이 울음 → 바위가 떨어짐", [(.35, LOG, .7, 0), (.9, CREAK, 1, -4), (1.45, CREAK, .7, -2), (1.95, CREAK, .7, -3), (2.45, CREAK, 1, -5)], [(0, SLAB, .8, 0), (.02, DEBRIS, .7, -3)]),
    "prop_ram": ("떠받치는 자 갱목 밀고 들이받기: 갱목을 낌 → 무거운 걸음으로 내달아 받음 → 돌로 앞을 침", [(.3, CREAK, .8, -1), (.8, SLAB, .4, 3)], {"rush": [(-.24, GROUND, .7, -4), (0, LOG, 1, -3)], "*": [(-.18, SWING, .8, -8), (0, SLAB, 1, -3)]}),
    "prop_down": ("떠받치는 자 돌 엎어 내리기: 밧줄이 욺 → 돌이 머리를 넘어감 → 바닥이 울림 → 금이 세 갈래로", [(.35, CREAK, .9, -5), (1.0, CREAK, .8, -2), (1.95, SLAB, .5, 2)], {"slam": [(-.2, SWING, 1, -10), (0, SLAB, 1, -6), (.02, GROUND, 1, -7)], "*": [(0, RUBBLE, .6, -5), (.02, GROUND, .5, -3)]}),
    "prop_roof": ("떠받치는 자 천장을 놓다: 갱목이 넘어가 구름 → 버팀목이 하나씩 부러짐 → 갱 전체가 무너짐 → 무릎을 꿇음", [(.55, LOG, 1, -1), (.95, CREAK, 1, -6), (1.35, LOG, .8, 3), (1.6, RUBBLE, .8, -4)], {"rock": [(-.1, RUBBLE, 1, -6), (0, SLAB, 1, -7), (.05, DEBRIS, 1, -5), (.25, RUBBLE, .8, -3)], "*": [(0, GROUND, 1, -7), (.02, SLAB, .8, -3)]}),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, SR
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]

    def shape(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
        n = len(x)
        f = np.fft.rfftfreq(n, 1 / SR)
        out = np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), n).astype(np.float32)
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

    names = {"hold_hook": (-5.0, .9), "hold_dark": (-5.0, 1.4), "hold_bow": (-2.0, .6), "hold_hawk": (-2.0, .9), "hold_crys": (-3.0, .9), "hold_buzz": (-3.0, 1.1), "hold_egg": (-4.0, .8),
             "hold_bell": (-3.0, 1.6), "hold_page": (-3.0, .8), "hold_plate": (-5.0, .8), "hold_log": (-6.0, .9), "hold_slab": (-6.0, 1.2), "hold_creak": (-5.0, 1.1)}
    raw = {g: pool(g, semi, sec) for g, (semi, sec) in names.items()}
    print({g: len(v) for g, v in raw.items()})
    # 재료 → [벌 수, 낮은 쪽 자름, 높은 쪽 자름, 끝 여림, 설명]
    rows = {HOOK: (6, 180, 6500, .3, "쇠갈고리가 돌바닥에 끌림"), DARK: (6, 40, 1500, .6, "그림자가 숨처럼 일어섬"), BOW: (6, 120, 7000, .25, "굳은 시위를 놓음"),
            HAWK: (5, 500, 8000, .4, "매가 욺"), CRYS: (6, 200, 9000, .4, "결정이 갈라지며 자람"), BUZZ: (6, 90, 5200, .5, "큰 날개 넷이 떪"), EGG: (6, 70, 5200, .3, "젖은 알집이 터짐"),
            BELL: (5, 250, 8000, .8, "손종 한 번"), PAGE: (5, 150, 7000, .3, "두꺼운 책장을 넘김"), PLATE: (6, 160, 7500, .4, "번호패들이 부딪침"), LOG: (6, 45, 4200, .4, "통나무가 부딪침"),
            SLAB: (6, 35, 3000, .5, "큰 돌이 내려앉음"), CREAK: (6, 60, 3800, .4, "무게에 눌린 버팀목이 욺")}
    make = {sid: (n, lambda i, sid=sid, lo=lo, hi=hi, soft=soft: shape(ease(raw[sid.split("/")[1]][i % len(raw[sid.split("/")[1]])], names[sid.split("/")[1]][1], soft), lo, hi), desc) for sid, (n, lo, hi, soft, desc) in rows.items()}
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
