"""등불을 삼키는 자(g1.3.672)의 소리: 쉰 목으로 길게 우는 큰 새, 딱딱 부딪는 부리, 꿀꺽 넘기는 목, 찌그러지는 등롱.

공격 소리는 P(짜는 법 = r_bulwark.py)이고, 몸 소리와 등 소리는 이 파일을 돌리면 구워진다.
재료는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 vo_gulper, gulper_*)이다: 낙타와 거위, 왜가리의 울음을 크게 낮춰 겹치면
빈 목을 긁고 올라오는 소리가 된다. 셋째 단계에서도 크게 울지 않는다. 부리 소리로 어디 있는지 알려 준다.

  python3 tools/audio/r_lamp.py && python3 tools/audio/r_bulwark.py lg_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD = "tell/swing", "tell/ground", "tell/rune_hold"
FIRE, POP, STONE = "enemy/shot/orb_fire", "mod/ember_burst", "hit/blade_stone"
CRY, STEP = "enemy/lamp_eater/vo_attack", "enemy/lamp_eater/step"
BEAK, GULP, LAMP = "boss/gulper_beak", "boss/gulper_throat", "boss/gulper_lantern"
_PECK = [(-.12, SWING, .4, -3), (0, BEAK, .6, -2), (.01, STONE, .5, -5)]
_CLAW = [(-.14, SWING, .6, -7), (0, STONE, .7, -7), (.03, GROUND, .4, -5)]
_BLAST = [(-.03, FIRE, .7, -3), (0, POP, .9, -4), (.02, GROUND, .5, -5)]
_RUSH = [(-.12, SWING, .7, -9), (0, GROUND, .8, -5), (.05, STEP, .7, -2)]
_OIL = [(0, POP, .5, 0), (.03, FIRE, .7, -4)]
_BEAM = [(0, FIRE, .9, 2), (.02, POP, .5, 1)]
P = {
    "lg_peck": ("등불을 삼키는 자 부리로 쪼기: 부리를 딱 부딪침 → 앞을 쪼고, 돌아 다시 쪼고, 내리찍음", [(.35, BEAK, .7, 0), (.6, CRY, .4, 2)], _PECK),
    "lg_scythe": ("등불을 삼키는 자 갈고리 낫질: 앞발을 들어 → 옆으로 두 번 걷고 → 두 발로 찍음", [(.4, CRY, .6, 0)], _CLAW),
    "lg_breath": ("등불을 삼키는 자 불덩이 숨: 목주머니가 부풂 → 가까이부터 멀리로 셋 터짐 → 돌려서 다시 셋", [(.45, GULP, .7, -4), (.8, HOLD, .6, -9), (1.3, FIRE, .8, -5)], _BLAST),
    "lg_dash": ("등불을 삼키는 자 세 번 내닫기: 땅을 긁음 → 세 번 내달림", [(.35, STONE, .6, -8), (.6, STEP, .8, 0), (.8, BEAK, .5, 1)], _RUSH),
    "lg_spill": ("등불을 삼키는 자 등기름 뿌리기: 꿀럭 게움 → 넷을 흩뿌림 → 떨어진 자리가 탐", [(.5, GULP, .8, -5), (1.0, SWING, .4, -4), (1.3, SWING, .4, -5), (1.6, SWING, .4, -3)], _OIL),
    "lg_wick": ("등불을 삼키는 자 심지 긋기: 부리 끝에 불이 맺힘 → 옆에서부터 다섯 줄 → 사이로 넷", [(.5, BEAK, .5, 3), (.8, HOLD, .8, -5)], _BEAM),
    "lg_leap": ("등불을 삼키는 자 뛰어 덮치기: 웅크림 → 날개가 바람을 침 → 내려앉으며 땅이 울림", [(.4, CRY, .5, -2), (.8, SWING, 1, -12), (1.9, SWING, .7, -10)], [(0, GROUND, 1, -8), (.02, STEP, .9, -4), (.04, POP, .4, -7)]),
    "lg_sweep": ("등불을 삼키는 자 목 휘두르기: 목을 뒤로 감음 → 크게 한 바퀴 → 가슴으로 내려앉음", [(.5, CRY, .6, -1), (1.0, SWING, .8, -12)], [(-.18, SWING, 1, -11), (0, GROUND, .7, -6), (.02, BEAK, .4, -4)]),
    "lg_flare": ("등불을 삼키는 자 목에서 터지는 불: 삼킨 빛이 차오름 → 여섯 줄로 터짐 → 어긋나 또 여섯", [(.4, GULP, 1, -6), (.9, HOLD, 1, -10), (1.5, FIRE, 1, -7)], [(0, POP, 1, -8), (0, GROUND, .8, -7), (.03, FIRE, .9, -3)]),
    "lg_cages": ("등불을 삼키는 자 등 뱉기: 목이 울컥거림 → 삼킨 등 셋이 쇠 소리로 떨어짐 → 차례로 터짐", [(.4, GULP, 1, -4), (.9, LAMP, .5, -2), (1.25, LAMP, .5, 0), (1.6, LAMP, .5, -1)], [(-.02, LAMP, .8, -4), (0, POP, .9, -5), (.02, GROUND, .6, -4)]),
    "lg_black": ("등불을 삼키는 자 불 꺼진 사냥: 제 불을 삼킴 → 어둠 속에서 부리가 세 번 울림 → 세 번 덮침", [(.3, GULP, 1, -7), (.55, FIRE, .6, -9), (1.1, BEAK, 1, 0), (2.25, BEAK, 1, 1), (3.4, BEAK, 1, 2)], [(-.12, SWING, .8, -10), (0, GROUND, 1, -7), (.02, STONE, .5, -8)]),
    "lg_gulp": ("등불을 삼키는 자 등 삼키기: 목을 길게 뻗음 → 등롱을 덮어 묾", [(.4, CRY, .5, -3), (.9, LAMP, .8, -1), (1.25, BEAK, .8, -4)], [(0, GULP, 1, -3)]),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/lamp_eater/"

    def dark(x: np.ndarray, hi: float, wet: float = .25) -> np.ndarray:
        """넓은 돌 광장: 낮게 가라앉은 소리가 담벼락에서 두어 번 돌아온다."""
        x = np.concatenate([x, np.zeros(int(.8 * SR), np.float32)])
        n, out = len(x), x * 1.0
        for ms, k in ((131.0, .50), (197.0, .44)):
            d = int(ms * SR / 1000)
            for i in range(1, 5):
                out[d * i:] += x[: n - d * i] * k ** i * wet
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
        assert got, (group, ids)
        return got

    low = pool("vo_gulper", -7.0, .5, (693564, 385912))     # 낙타: 가슴에서 올라오는 소리
    rasp = pool("vo_gulper", -9.0, .25, (740195, 581156))   # 거위: 목을 긁는 숨
    call = pool("vo_gulper", -12.0, .3, (834209, 263615))   # 왜가리와 두루미: 길게 끊기는 울음
    beak = pool("gulper_beak", -7.0, .03)
    gulp = pool("gulper_throat", -8.0, .10)
    cage = pool("gulper_lantern", -4.0, .10)
    print("낮은 울음", len(low), "긁는 숨", len(rasp), "부름", len(call), "부리", len(beak), "목", len(gulp), "등롱", len(cage))
    pick = lambda pile, i, sec, soft=.3: ease(pile[i % len(pile)], sec, soft)
    cry = lambda i, sec: mix(sec, [(0, pick(low, i, sec, .4), .9), (.04, pick(rasp, i, sec * .8), .5), (.10, pick(call, i, sec * .8, .4), .55)])
    clack = lambda i, n, gap: mix(gap * n + .5, [(gap * k * (1 - .04 * k), pick(beak, i + k, .35, .15), 1.0 - .08 * k) for k in range(n)])
    make = {
        kind + "vo_idle": (5, lambda i: mix(2.4, [(0, dark(pick(rasp, i, 1.4, .6), 1400), 1.0), (.9, clack(i, 3, .13), .35)]), "warden", "목을 긁는 숨과 부리 부딪침"),
        kind + "vo_spot": (3, lambda i: mix(4.0, [(0, clack(i, 5, .16), .6), (.7, dark(cry(i, 2.4), 2400, .4), 1.0)]), "warden", "부리를 부딪다 목을 세워 욺"),
        kind + "vo_attack": (6, lambda i: mix(1.4, [(0, dark(cry(i, .9), 2600), 1.0)]), "warden", "짧고 쉰 울음"),
        kind + "vo_hurt": (6, lambda i: mix(1.0, [(0, dark(cry(i + 3, .55), 3000), 1.0), (.02, pick(beak, i, .3, .15), .4)]), "warden", "울음이 끊기며 부리가 부딪침"),
        kind + "vo_death": (2, lambda i: mix(5.6, [(0, dark(cry(i + 1, 1.6), 2400, .4), 1.0), (.75, pick(cage, i, 1.0), .6), (1.5, pick(cage, i + 1, 1.0), .5), (2.25, pick(cage, i + 2, 1.0), .4), (2.6, take(GROUND, i, -6), .8), (3.1, dark(pick(rasp, i, 2.0, 1.2), 1000), .6)]), "warden", "삼킨 등을 하나씩 게우며 주저앉음"),
        kind + "attack": (4, lambda i: mix(1.0, [(.05, take(SWING, i, -9), .8), (.25, pick(beak, i, .3, .15), .8)]), "warden", "목을 휘둘러 부리를 부딪침"),
        kind + "step": (6, lambda i: mix(.8, [(0, take(GROUND, i, -7), .8), (.03, take(STONE, i, -9), .35), (.12, take(SWING, i, -12), .2)]), "warden", "갈고리 발이 돌을 딛음"),
        BEAK: (6, lambda i: mix(.9, [(0, dark(clack(i, 2, .11), 4200), 1.0)]), "slab", "부리 부딪침"),
        GULP: (5, lambda i: mix(1.3, [(0, pick(gulp, i, .6), 1.0), (.28, dark(pick(gulp, i + 2, .6), 900), .8)]), "slab", "꿀꺽 넘기는 목"),
        LAMP: (5, lambda i: mix(1.2, [(0, pick(cage, i, .9), 1.0), (.02, take(STONE, i, -6), .3)]), "slab", "찌그러지는 등롱"),
        "boss/gulper_swallow": (3, lambda i: mix(3.0, [(0, pick(cage, i, .8), .7), (.10, pick(beak, i, .3, .15), .8), (.3, pick(gulp, i, .7), 1.0), (.75, dark(pick(gulp, i + 1, .7), 900), 1.0), (.9, dark(take(HOLD, i, -9)[: SR], 1200), .6)]), "slab", "큰 등을 통째로 삼킴"),
        "boss/gulper_choke": (3, lambda i: mix(3.2, [(0, dark(pick(rasp, i, .5), 2600), 1.0), (.4, pick(gulp, i, .5), .8), (.8, dark(pick(rasp, i + 1, .5), 2600), 1.0), (1.25, pick(cage, i, .8), .7), (1.5, dark(cry(i, .9), 2000), .9)]), "slab", "삼킨 등에 사레들림"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="등불을 삼키는 자 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
