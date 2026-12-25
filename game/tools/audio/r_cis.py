"""얼음 갇힌 저수조의 이름 있는 적 둘(g1.3.695)의 소리. 공격 소리는 P(짜는 법 = r_bulwark.py), 몸 소리와 규칙 소리는 이 파일을 돌리면 구워진다.

서리 등 = 언 사슬 다리가 바닥을 찧는 소리(cis_chain)와 유리처럼 부딪는 고드름(cis_glass). 목소리는 없고 언 불빛이 켜질 때만 울린다.
얼음 낚는 자 = 얼음 송곳(cis_drill)·얼레(cis_reel)·구멍에서 튀는 물(cis_splash). 말은 늘 소리를 죽여 하고, 물렸다고 믿을 때만 크게 낸다(vo_angler).
재료는 이 둘만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 cis_*·vo_angler)이다.

  python3 tools/audio/r_cis.py && python3 tools/audio/r_bulwark.py frost_,hole_,angler_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD, CUT = "tell/swing", "tell/ground", "tell/rune_hold", "tell/rune_cut"
CHAIN, GLASS, CRACK = "boss/cis_chain", "boss/cis_glass", "boss/cis_crack"
DRILL, REEL, WATER, HUM = "boss/cis_drill", "boss/cis_reel", "boss/cis_water", "boss/cis_mutter"
P = {
    "frost_hop": ("서리 등 얼음 디딤 세 번: 사슬 다리를 움츠림 → 튀어 올라 찧음 → 세 번 이어서", [(.2, CHAIN, .8, 0), (.7, CHAIN, .5, 3)], [(-.30, CHAIN, .6, 2), (0, GROUND, .8, 2), (.01, CRACK, 1, 0), (.04, GLASS, .5, 3)]),
    "frost_ring": ("서리 등 서리 테두리: 몸을 한 바퀴 돌림 → 둘레가 고리로 얼어붙음", [(.25, GLASS, .7, -4), (.75, HOLD, .5, 7)], [(-.10, CHAIN, .6, -2), (0, CRACK, 1, -4), (.08, CRACK, .7, 1), (.20, GLASS, .6, 5)]),
    "frost_drop": ("서리 등 유리 추 떨구기: 사슬이 튀어 오름 → 매달린 추가 서로 부딪힘 → 하나씩 떨어져 깨짐", [(.55, CHAIN, .7, 2), (.9, GLASS, .7, 2), (1.12, GLASS, .7, 4)], [(-.12, SWING, .3, 9), (0, GLASS, 1, -2), (.01, CRACK, .8, 3), (.08, GLASS, .5, 6)]),
    "frost_beam": ("서리 등 언 불빛 쏘기: 등의 문이 열림 → 언 빛줄기가 오른쪽부터 셋", [(.2, CHAIN, .5, 5), (.65, HOLD, .9, 5)], [(0, CUT, .9, 6), (.02, GLASS, .7, 0), (.06, CRACK, .4, 5)]),
    "hole_line": ("얼음 낚는 자 얼음 구멍 잇기: 송곳을 바닥에 댐 → 앞으로 가며 구멍 넷을 뚫음", [(.15, DRILL, .8, 0), (.7, DRILL, .7, 2)], [(-.16, DRILL, .7, 3), (0, CRACK, 1, -2), (.05, WATER, .8, 0)]),
    "hole_hook": ("얼음 낚는 자 낚싯바늘 던지기: 줄을 돌림 → 바늘이 날아감 → 얼레를 감아 훑어 옴", [(.25, SWING, .5, 5), (.7, SWING, .6, 6)], {"swipe": [(-.35, REEL, 1, 0), (0, SWING, .8, 1), (.02, CRACK, .5, 4)], "*": [(-.12, REEL, .7, 5), (0, SWING, .9, 4), (.03, "hit/blade_metal", .5, 4)]}),
    "hole_wait": ("얼음 낚는 자 입질 기다리기: 숨죽여 귀를 댐 → 물 밑이 끓음 → 둘레의 얼음이 솟구침", [(.2, HUM, .8, 0), (1.1, WATER, .5, -6), (1.7, WATER, .7, -3)], [(0, CRACK, 1, -7), (.01, GROUND, .8, -5), (.06, WATER, 1, -3)]),
    "angler_slab": ("얼음 낚는 자 얼음장 뒤집기: 송곳을 얼음 밑에 끼움 → 얼음장을 젖혀 올림 → 앞으로 넘김", [(.25, CRACK, .6, -3), (.8, HUM, .6, 2)], {"slam": [(-.10, SWING, .8, -8), (0, GROUND, 1, -6), (.01, CRACK, 1, -6), (.10, GLASS, .5, -3)], "*": [(-.08, SWING, .7, -4), (0, CRACK, 1, -2), (.04, WATER, .5, 0)]}),
    "angler_lamp": ("얼음 낚는 자 가라앉은 등 던지기: 등을 벗겨 듦 → 던짐 → 얼음에 떨어져 잠깐 뒤 터짐", [(.3, CHAIN, .5, 4)], [(-.5, "loot/drop_metal", .5, -2), (0, "mod/ember_burst", .9, -2), (.02, GLASS, .9, -2), (.05, CRACK, .5, 2)]),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]

    def vault(x: np.ndarray, hi: float, wet: float = .22) -> np.ndarray:
        """얼음으로 덮인 저수조: 짧고 맑은 되튐 세 겹."""
        x = np.concatenate([x, np.zeros(int(.8 * SR), np.float32)])
        n, out = len(x), x * 1.0
        for ms, k in ((53.0, .56), (83.0, .52), (127.0, .46)):
            d = int(ms * SR / 1000)
            for i in range(1, 5):
                out[d * i:] += x[: n - d * i] * k ** i * wet
        f = np.fft.rfftfreq(n, 1 / SR)
        out = np.fft.irfft(np.fft.rfft(out) / np.sqrt(1 + (42 / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), n).astype(np.float32)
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

    drill, ice = pool("cis_drill", -2.0, 1.0), pool("cis_ice", -3.0, 1.2)
    glass, chain = pool("cis_glass", -2.0, 1.0), pool("cis_chain", -2.0, .7)
    reel, splash = pool("cis_reel", -3.0, .8), pool("cis_splash", -4.0, .8) + pool("cis_bub", -5.0, .8)
    voice = pool("vo_angler", -1.5, 1.1)
    print("송곳", len(drill), "얼음", len(ice), "유리", len(glass), "사슬", len(chain), "얼레", len(reel), "물", len(splash), "목", len(voice))
    pick = lambda pile, i, sec, soft=.25: ease(pile[i % len(pile)], sec, soft)
    ring = lambda i, sec, hi=5200: vault(pick(glass, i, sec, .4), hi)
    snap = lambda i, sec, hi=4200: vault(pick(ice, i, sec, .4), hi, .16)
    say = lambda i, sec, hi=2600: vault(pick(voice, i, sec, .3), hi, .12)
    a = "enemy/frost_lamp/"
    make = {
        a + "vo_idle": (4, lambda i: mix(1.8, [(0, ring(i, 1.0, 3600), .7), (.5, pick(chain, i, .5), .3)]), "warden", "서리 등 — 고드름이 서로 부딪침"),
        a + "vo_spot": (3, lambda i: mix(2.2, [(0, pick(chain, i, .6), .7), (.35, take("tell/rune_hold", i, 6), .5), (.5, ring(i + 2, 1.1), 1.0)]), "warden", "서리 등 — 언 불빛이 켜지며 돌아봄"),
        a + "vo_attack": (6, lambda i: mix(.9, [(0, ring(i, .6), 1.0), (0, pick(chain, i, .4), .35)]), "warden", "서리 등 — 고드름이 떨림"),
        a + "vo_hurt": (6, lambda i: mix(.7, [(0, snap(i, .5, 5200), 1.0), (.01, ring(i + 1, .4), .5)]), "warden", "서리 등 — 얼음이 튀어 나감"),
        a + "vo_death": (2, lambda i: mix(3.6, [(0, pick(chain, i, .7), .8), (.7, snap(i, 1.1), 1.0), (.75, take(GROUND, i, -3), .7), (1.0, ring(i, 1.2), .8), (1.9, ring(i + 3, 1.2, 2400), .4)]), "warden", "서리 등 — 넘어져 유리가 깨지고 불빛이 꺼짐"),
        a + "attack": (4, lambda i: mix(.8, [(.05, take(SWING, i, 2), .5), (.25, snap(i, .5), .8)]), "warden", "서리 등 — 언 몸으로 들이받음"),
        a + "step": (6, lambda i: mix(.6, [(0, pick(chain, i, .35, .3), .8), (.02, snap(i, .3, 2600), .35)]), "warden", "서리 등 — 사슬 다리로 통 뜀"),
        CHAIN: (6, lambda i: mix(.9, [(0, pick(chain, i, .7, .4), 1.0)]), "slab", "언 사슬이 당겨졌다 풀림"),
        GLASS: (6, lambda i: mix(1.4, [(0, ring(i, 1.0), 1.0)]), "slab", "고드름과 유리가 부딪침"),
        CRACK: (6, lambda i: mix(1.3, [(0, snap(i, 1.0), 1.0)]), "slab", "얼음이 갈라짐"),
        DRILL: (5, lambda i: mix(1.0, [(0, pick(drill, i, .9, .3), 1.0)]), "slab", "송곳이 얼음을 갊"),
        REEL: (4, lambda i: mix(.9, [(0, pick(reel, i, .8, .3), 1.0)]), "slab", "얼레가 감김"),
        WATER: (5, lambda i: mix(1.2, [(0, vault(pick(splash, i, .8, .4), 3400, .14), 1.0)]), "slab", "구멍에서 물이 튐"),
        HUM: (4, lambda i: mix(1.3, [(0, say(i, .9, 1500), 1.0)]), "slab", "얼음 낚는 자가 소리를 죽여 웅얼거림"),
        "boss/rule_rime_set": (2, lambda i: mix(1.5, [(0, snap(i + 1, 1.0, 2600), .7), (.15, ring(i, 1.0), .6)]), "slab", "바닥에 언 고리가 남음"),
        "boss/rule_foe_slipped": (3, lambda i: mix(2.2, [(0, take(SWING, i, 4), .5), (.2, take(GROUND, i, 0), .8), (.21, snap(i + 2, 1.1), 1.0), (.3, ring(i, 1.1), .8), (.8, pick(chain, i, .7), .5)]), "slab", "서리 등이 제 얼음에 미끄러져 넘어짐"),
        "boss/rule_hole_open": (4, lambda i: mix(.8, [(0, vault(pick(splash, i + 1, .5, .3), 2600, .12), .8)]), "slab", "구멍에 물이 차오름"),
        "boss/rule_hole_bite": (3, lambda i: mix(2.4, [(0, vault(pick(splash, i, .8, .3), 4200, .14), .9), (.15, say(i, 1.0, 5200), 1.0), (.5, pick(reel, i, .8), .7), (1.3, pick(reel, i + 1, .8), .6)]), "slab", "입질인 줄 알고 소리치며 얼레를 감음"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc=desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
