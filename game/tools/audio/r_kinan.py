"""줄을 쥔 키난(g1.3.749)의 소리: 큰 소리를 내지 않는 노인이다. 숨과 낮은 힘주는 소리, 그리고 그가 쥔 줄이 대신 운다.

굵은 줄이 비틀리고(TWIST), 팽팽해지고(STRAIN), 튕기고(PLUCK), 채찍처럼 끊어 친다(CRACK).
재료는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 vo_kinan, kinan_*)이다.

  python3 tools/audio/r_kinan.py && python3 tools/audio/r_bulwark.py kr_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD = "tell/swing", "tell/ground", "tell/rune_hold"
CRY = "enemy/kinan_rope/vo_attack"
TWIST, STRAIN, PLUCK, CRACK, PALM = "boss/kinan_twist", "boss/kinan_strain", "boss/kinan_pluck", "boss/kinan_crack", "boss/kinan_palm"
_PALM = [(-.20, SWING, .8, -9), (0, PALM, 1, 0), (0, GROUND, 1, -6), (.05, TWIST, .5, -3)]
P = {
    "kr_press": ("키난 지그시 누르기: 손바닥을 내리면 줄로 엮은 큰 손이 따라 내려와 바닥을 누름(세 번, 끝이 가장 무겁다)", [(.30, TWIST, .7, -2), (1.95, CRY, .45, 0)], _PALM),
    "kr_pinch": ("키난 심지 집기: 두 손가락을 모음 → 큰 손가락이 콕콕 네 번 집음", [(.30, TWIST, .5, 4)], [(-.10, SWING, .5, -2), (0, PLUCK, .8, 0), (0, GROUND, .55, 0)]),
    "kr_wipe": ("키난 그을음 닦기: 큰 손을 눕혀 바닥을 한 줄씩 문질러 지나감", [(.35, TWIST, .8, -4), (.95, CRY, .4, -1)], [(-.14, SWING, .7, -8), (0, TWIST, .9, -5), (.02, GROUND, .4, -5)]),
    "kr_wring": ("키난 비틀어 짜기: 두 손으로 젖은 천을 짜듯 비틂 → 둘레가 먼저, 발밑이 나중에 조여 듦", [(.35, STRAIN, .9, -3), (1.0, TWIST, .8, -1), (1.45, CRY, .5, -1)], [(-.10, TWIST, .8, -3), (0, STRAIN, .7, 2), (0, GROUND, .9, -5)]),
    "kr_lash": ("키난 손목의 줄: 손목에 감은 줄을 풀어 왼쪽으로, 되받아 오른쪽으로 후려침", [(.35, TWIST, .5, 3), (.80, CRY, .35, 1)], [(-.16, SWING, .8, 1), (0, CRACK, 1, 0)]),
    "kr_lamps": ("키난 등 매달기: 줄을 천장으로 던져 걺 → 매단 등 여섯이 하나씩 떨어져 깨짐", [(.40, SWING, .6, 3), (.62, PLUCK, .7, 2), (1.2, STRAIN, .6, 3)], [(-.08, PLUCK, .4, 5), (0, "boss/kinan_lamp", 1, 0), (.02, GROUND, .35, 1)]),
    "kr_knot": ("키난 십자 매듭: 두 줄을 엇걸어 당김 → 바닥에 X자, 이어 십자로 줄이 조임", [(.35, TWIST, .7, 1), (.85, STRAIN, .6, 1)], [(-.05, STRAIN, .5, 5), (0, CRACK, .7, -4), (0, GROUND, .6, -2)]),
    "kr_clap": ("키난 손뼉으로 끄기: 두 손을 벌림 → 큰 손 둘이 마주침 → 바람이 둘레로 퍼짐", [(.35, TWIST, .7, -4), (1.05, CRY, .5, 0)], {"slam": [(-.22, SWING, 1, -8), (0, PALM, 1, -3), (0, GROUND, .8, -4)], "*": [(-.10, SWING, .9, -5), (0, CRACK, .4, -7), (0, GROUND, .5, -3)]}),
    "kr_lift": ("키난 줄에 매달리기: 줄을 낚아채 딸려 올라감 → 놓고 떨어져 바닥을 침 → 줄이 둘레로 물결침", [(.45, STRAIN, .9, 2), (.80, PLUCK, .8, -2)], {"slam": [(-.18, SWING, 1, -3), (0, GROUND, 1, -4), (.02, PALM, .6, -2)], "*": [(0, CRACK, .7, -3), (0, TWIST, .7, -2)]}),
    "kr_pull": ("키난 실뜨기 당기기: 바닥에 걸어 둔 줄을 모두 손에 감아쥠 → 한꺼번에 튕겨 올림(두 번)", [(.30, TWIST, .9, -2), (.65, STRAIN, 1, 0), (1.45, CRY, .6, 0)], [(-.04, PLUCK, 1, -5), (0, CRACK, .9, -2)]),
    "kr_nine": ("키난 아홉째 사슬: 두 손을 치켜들어 줄 아홉을 한꺼번에 쥠 → 세 갈래씩 세 번 내려침", [(.35, STRAIN, 1, -5), (.90, HOLD, .7, -5), (1.6, CRY, .8, -2)], [(-.12, SWING, .8, -7), (0, CRACK, .8, -5), (0, GROUND, .9, -6)]),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/kinan_rope/"
    rng = np.random.default_rng(742)

    def norm(x: np.ndarray, k: float = .8) -> np.ndarray:
        return (x / max(float(np.abs(x).max()), 1e-4) * k).astype(np.float32)

    def band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
        f = np.fft.rfftfreq(len(x), 1 / SR)
        return norm(np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), len(x)))

    def cave(x: np.ndarray, wet: float = .2) -> np.ndarray:
        """봉인 앞: 아래가 깊어 소리가 오래 되돌아온다."""
        x = np.concatenate([x, np.zeros(int(.6 * SR), np.float32)])
        out = x * 1.0
        for ms, k in ((73.0, .52), (131.0, .46)):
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

    breath = pool("vo_kinan", -3.0, .30, (569568, 402146, 443496, 434830))
    grunt = pool("vo_kinan", -4.5, .15, (680135, 714591))
    creak = pool("kinan_rope", -4.0, .15, (145786, 708114, 391946, 624487))
    whip = pool("kinan_whip", -2.0, .06)
    string = pool("kinan_string", -9.0, .10)
    palm = pool("kinan_palm", -7.0, .06)
    pick = lambda pile, i, sec, soft=.3: ease(pile[i % len(pile)], sec, soft)
    strain = lambda i, sec, semi=-5.0: band(bed("kinan_rope", semi, sec, (547862, 596513, 145786)), 60, 5200)

    def voice(i: int, sec: float) -> np.ndarray:
        """나이 든 목: 힘주는 소리에 숨이 얹힌다. 외치지 않는다."""
        return mix(sec, [(0, band(pick(grunt, i, sec, .4), 70, 3000), 1.0), (.10, band(pick(breath, i + 1, sec * .9, .5), 120, 4200), .45)])

    make = {
        kind + "vo_idle": (5, lambda i: mix(3.2, [(0, band(pick(breath, i, 2.0, .6), 100, 3600), .6), (1.2, pick(creak, i, 1.2), .35)]), "warden", "긴 숨을 쉬며 줄을 고쳐 쥠"),
        kind + "vo_spot": (3, lambda i: mix(4.4, [(0, pick(creak, i, 1.4), .8), (.7, cave(band(pick(breath, i, 1.8, .6), 90, 3200), .35), .8), (1.5, strain(i, 1.6), .7), (2.7, pick(string, i, 1.4, .8), .9), (2.7, take(HOLD, i, -5), .5)]), "warden", "귀를 기울이다 줄을 팽팽하게 당김"),
        kind + "vo_attack": (6, lambda i: mix(1.2, [(0, cave(voice(i, .8), .2), 1.0)]), "warden", "낮게 힘을 줌"),
        kind + "vo_hurt": (6, lambda i: mix(.9, [(0, voice(i + 2, .6), 1.0), (.05, pick(creak, i + 3, .4), .3)]), "warden", "숨이 막힘"),
        kind + "vo_death": (2, lambda i: mix(6.0, [(0, voice(i, .9), .9), (.5, pick(string, i, 1.4, .8), .8), (.9, pick(string, i + 1, 1.4, .8), .7), (1.4, pick(creak, i, 1.6), .6), (2.2, take(GROUND, i, -2), .5), (3.0, cave(band(pick(breath, i, 2.4, .8), 90, 3000), .5), .8)]), "warden", "줄이 하나씩 풀리고 주저앉음"),
        kind + "attack": (4, lambda i: mix(.8, [(.04, take(SWING, i, 2), .7), (.18, pick(whip, i, .4, .15), .9)]), "warden", "줄이 스침"),
        kind + "step": (6, lambda i: mix(.6, [(0, take(GROUND, i, 5), .5), (.03, pick(creak, i * 2, .3, .12), .35)]), "warden", "가죽신이 돌을 디디고 줄 꾸러미가 삐걱임"),
        TWIST: (6, lambda i: mix(1.1, [(0, pick(creak, i, 1.0), 1.0), (.05, strain(i, .8, -8.0), .5)]), "slab", "굵은 줄이 비틀림"),
        STRAIN: (5, lambda i: mix(1.6, [(0, strain(i, 1.5), 1.0), (.1, pick(creak, i + 2, 1.0), .4)]), "slab", "줄이 팽팽하게 욺"),
        PLUCK: (6, lambda i: mix(1.5, [(0, pick(string, i, 1.4, .8), 1.0), (0, pick(whip, i, .15, .08), .3)]), "slab", "굵은 줄이 튕김"),
        CRACK: (6, lambda i: mix(.9, [(0, pick(whip, i, .5, .2), 1.0), (.0, pick(string, i, .6, .4), .35)]), "slab", "줄이 채찍처럼 끊어 침"),
        PALM: (5, lambda i: mix(1.1, [(0, pick(palm, i, .4, .2), 1.0), (.0, take(GROUND, i, -7), .8), (.03, pick(creak, i, .6), .4)]), "slab", "줄로 엮은 손바닥이 바닥을 누름"),
        "boss/kinan_lamp": (5, lambda i: mix(1.3, [(0, take("boss/priest_lamp_off", i, 0), 1.0), (.02, pick(whip, i, .2, .1), .3)]), "slab", "매단 등이 떨어져 깨짐"),
        "boss/kinan_weave": (4, lambda i: mix(1.3, [(0, pick(creak, i, .6), .6), (.35, pick(string, i, .9, .5), .9), (.0, take(SWING, i, 4), .4)]), "slab", "말뚝 사이에 줄이 걸림"),
        "boss/kinan_off": (4, lambda i: mix(1.4, [(0, pick(whip, i, .3, .15), 1.0), (.02, pick(string, i + 2, 1.2, .8), .8), (.25, pick(creak, i, .6), .4)]), "slab", "말뚝에서 줄이 벗겨져 튕겨 나감"),
        "boss/kinan_yank": (3, lambda i: mix(2.4, [(0, pick(whip, i, .3, .15), .8), (.03, pick(string, i, 1.4, .8), 1.0), (.12, voice(i, .9), .9), (.7, take(GROUND, i, -3), .7), (.8, pick(creak, i, 1.2), .5)]), "slab", "제 줄에 딸려 가 휘청임"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="줄을 쥔 키난 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
