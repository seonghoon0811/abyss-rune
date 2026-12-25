"""얼굴 없는 영주(g1.3.669)의 소리: 녹아 붙은 투구 속에서만 나는 숨과 신음, 갑옷과 창자루.

공격 소리는 P(짜는 법 = r_bulwark.py)이고, 몸 소리(걸음·움찔·쉬는 소리…)는 이 파일을 돌리면 구워진다.
목소리는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 vo_lord_*)에 투구 울림을 입힌 것이다:
입 구멍이 막힌 쇠통처럼 높은 소리는 죽고, 벽에 되튄 소리가 아주 짧은 사이로 겹친다.

  python3 tools/audio/r_lord.py && python3 tools/audio/r_bulwark.py lord_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, RUB, CUT, HOLD = "tell/swing", "tell/ground", "interact/rubble_hit", "tell/rune_cut", "tell/rune_hold"
METAL, STONE, HEAVY, CHAIN, DRAG = "hit/blade_metal", "hit/blade_stone", "interact/rubble_break", "enemy/move_chain", "enemy/move_drag"
CLOTH, SLAB, BREATH = "hero/cloth", "boss/slab_drop", "enemy/fort_lord/vo_idle"
_STAB = [(-.14, SWING, .9, -3), (0, METAL, .7, -6), (.02, STONE, .5, -4)]
_SWIPE = [(-.16, SWING, 1, -8), (-.02, SWING, .6, -3), (.03, DRAG, .3, 2)]
_BUTT = [(-.1, SWING, .6, -7), (0, METAL, .6, -10), (.01, GROUND, .9, -3), (.03, RUB, .5, -2)]
_NINE = [(0, HEAVY, 1, -5), (0, METAL, .7, -12), (.02, GROUND, 1, -5), (.05, CUT, .6, -7)]
_LEAK = [(-.35, HOLD, .3, 2), (0, CUT, .9, -2), (.02, GROUND, .4, 0)]


def _at(t: float, rows: list, k: float = 1.0) -> list:
    """싸움 중에 펴지는 판정(아홉, 새는 덮개)은 표에 strikes가 없어 때를 여기서 놓는다(balance의 t0·t1·each와 같은 값)."""
    return [(t + a, sid, g * k, semi) for a, sid, g, semi in rows]


P = {
    "lord_thrust": ("얼굴 없는 영주 창끝 둘: 자루를 당기는 쇳소리 → 짧게 한 번, 길게 한 번", [(.2, CLOTH, .5, -4), (.3, CHAIN, .25, 3)], _STAB),
    "lord_sweep": ("얼굴 없는 영주 창대 쓸기: 긴 자루가 낮게 바람을 가르며 왼쪽, 오른쪽", [(.25, CLOTH, .6, -5)], _SWIPE),
    "lord_halt": ("얼굴 없는 영주 「멈추시오」: 창을 던짐 → 바닥에 박힘 → 사슬이 풀리다 팽팽해짐 → 끌려 돌아옴",
                  [(.3, CLOTH, .5, -3), (1.18, SWING, 1, -5), (1.40, CHAIN, .8, -1), (1.56, STONE, .9, -7), (1.58, GROUND, .6, -2), (2.25, CHAIN, 1, -4), (2.34, DRAG, .5, 1)],
                  [(0, METAL, .5, -5)]),
    "lord_pikes": ("얼굴 없는 영주 창 세워 막기: 자루 끝으로 바닥을 침 → 다섯 줄이 솟음", [(.35, CLOTH, .5, -5), (.82, METAL, .5, -10), (.84, GROUND, .7, -4)], [(0, STONE, .9, -6), (.02, METAL, .6, -4), (.05, RUB, .8, -1), (.12, METAL, .4, -1)]),
    "lord_spin": ("얼굴 없는 영주 긴 자루 돌리기: 자루가 한 바퀴 크게 돌고 끝으로 내리찍음", [(.55, SWING, .5, -10), (.8, SWING, .7, -8), (1.0, SWING, .9, -6)], _BUTT),
    "lord_vault": ("얼굴 없는 영주 창 짚고 넘기: 자루를 짚음 → 옷자락이 펄럭 → 떨어져 찍음 → 뽑아 찌름", [(.55, METAL, .6, -9), (.72, CLOTH, 1, -5), (.95, CLOTH, .7, -2)], [(-.1, SWING, .7, -6), (0, STONE, .7, -7), (.01, GROUND, .8, -4), (.03, METAL, .5, -5)]),
    "lord_nine": ("얼굴 없는 영주 아홉: 숨을 길게 들이쉼 → 둘레를 내려침 → 짐마다 줄이 그어짐", [(.3, BREATH, 1, 0), (.9, HOLD, .7, -8)] + _at(2.1, _NINE) + _at(3.05, _LEAK, 1.2) + _at(3.08, _NINE, .8)),
    "lord_cover": ("얼굴 없는 영주 눈을 가리다: 손이 투구를 긁음 → 덮개 아홉이 미끄러짐 → 투구 틈이 터짐", [(.35, METAL, .3, -2), (.6, METAL, .35, -4), (1.0, CLOTH, 1, -7), (1.15, CLOTH, .9, -4), (1.3, HOLD, .8, -5)], [(0, HEAVY, .8, -6), (0, CUT, 1, -6), (.03, GROUND, .8, -5)]),
    "lord_gaze": ("얼굴 없는 영주 새는 눈길: 투구 틈의 빛이 세 번 갈라져 나감", [(.3, HOLD, .8, -3), (.4, METAL, .3, -5)], [(-.12, HOLD, .4, 3), (0, CUT, 1, -4), (.03, RUB, .4, 0)]),
    "lord_leak": ("얼굴 없는 영주 덮개가 새다: 자루로 짚을 때마다 짐 하나에서 빛줄기", [(.5, METAL, .5, -9), (.52, GROUND, .5, -3), (.8, HOLD, .8, -6)] + _at(2.0, _LEAK) + _at(2.55, _LEAK) + _at(3.1, _LEAK, .9) + _at(3.65, _LEAK, .8)),
    "lord_drive": ("얼굴 없는 영주 눈먼 돌진: 창을 낮게 물고 내달림 → 돌아서며 뒤를 쓸어 침", [(.3, CLOTH, .6, -5), (.75, DRAG, .7, 0), (.9, CHAIN, .4, 0)], {"rush": [(-.2, SWING, 1, -7), (0, METAL, .8, -8), (.02, GROUND, .8, -3)], "*": _SWIPE}),
}
P = {k: (v[0], v[1], v[2] if len(v) > 2 else []) for k, v in P.items()}


def main() -> None:
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/fort_lord/"

    def band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
        f = np.fft.rfftfreq(len(x), 1 / SR)
        g = 1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4)
        return np.fft.irfft(np.fft.rfft(x) * g, len(x)).astype(np.float32)

    def helm(x: np.ndarray, hi: float = 2300) -> np.ndarray:
        """쇠통 속의 목소리: 막힌 울림(두 가지 짧은 되튐)과 바깥으로 새는 작은 틈."""
        x = np.concatenate([x, np.zeros(int(.35 * SR), np.float32)])
        n = len(x)
        out = x * .55
        for ms, k in ((1.9, .62), (3.3, .55), (7.1, .30)):
            d, y = int(ms * SR / 1000), x.copy()
            for i in range(1, 9):                                  # 되튐 여덟 번
                y[d * i:] += x[: n - d * i] * k ** i
            out = out + y * .3
        out = band(out, 110, hi)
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
        f = int(.1 * SR)
        out[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
        return out / max(float(np.abs(out).max()), 1e-4) * .8

    groans = [c for s in (344682, 344681, 344680) for c in cuts(f"{SRC}/vo_lord_groan/FSvo_lord_groan_{s}.ogg", -3.0)]
    long = [c for c in groans if len(c) > SR * .9]
    short = [c for c in groans if SR * .22 < len(c) <= SR * .9]
    breaths = [c for c in cuts(f"{SRC}/vo_lord_breath/FSvo_lord_breath_711359.ogg", -2.0) if len(c) > SR * .5]
    print("신음 긴 것", len(long), "짧은 것", len(short), "숨", len(breaths))
    g = lambda i, sec, tail=.2: helm(ease(short[i % len(short)], sec, tail))
    big = lambda i, sec: helm(ease(long[i % len(long)], sec, .5))
    air = lambda i, sec: helm(ease(breaths[i % len(breaths)], sec, .4), 3000)
    make = {
        "vo_idle": (4, lambda i: mix(2.6, [(0, air(i, 2.2), .9), (.9, take(METAL, i, -9), .08)]), "투구 속에서 새는 숨"),
        "vo_spot": (3, lambda i: mix(2.6, [(0, air(i + 1, .8), .7), (.6, big(i, 1.7), 1.0), (.5, take(CHAIN, i, -2), .25)]), "고개를 들고 숨을 뱉으며 신음"),
        "vo_attack": (6, lambda i: mix(.9, [(0, g(i, .55), 1.0)]), "힘을 쓰는 소리"),
        "vo_hurt": (6, lambda i: mix(.9, [(0, g(i + 6, .5), 1.0), (0, take(METAL, i, -7), .22)]), "투구 속의 짧은 신음"),
        "vo_death": (2, lambda i: mix(4.4, [(0, big(i + 3, 2.2), 1.0), (1.5, take(METAL, i, -11), .5), (1.52, take(GROUND, i, -4), .5), (2.3, air(i + 2, 2.0), .8)]), "창을 짚고 숨이 잦아듦"),
        "attack": (4, lambda i: mix(1.0, [(.08, take(SWING, i, -5), .9), (.3, take(METAL, i, -7), .7), (.32, take(STONE, i, -5), .4)]), "창을 휘두름"),
        "step": (6, lambda i: mix(.7, [(0, take("enemy/warden/step", i, -1.5), .9), (.06, take(CLOTH, i, -5), .18), (.12, take(METAL, i, -12), .10)]), "쇠 정강이와 젖은 외투 자락"),
    }
    for what, (n, fn, desc) in make.items():
        files = [save("assets/audio/%s%s/%d.ogg" % (kind, what, i), fn(i)) for i in range(n)]
        like = dict(snd["enemy/warden/" + what])
        like.update(files=files, desc="얼굴 없는 영주 — " + desc)
        snd[kind + what] = like
    # 짐을 세는 소리: 봉인이 하나 걸릴 때, 짐이 밀려날 때
    snd["boss/lord_count"] = dict(snd["boss/slab_drop"], files=[save("assets/audio/boss/lord_count/%d.ogg" % i, mix(.9, [(0, take(METAL, i, -14), .7), (.01, take(CUT, i, -5), .6), (.02, take(STONE, i, -8), .5)])) for i in range(3)], desc="얼굴 없는 영주 — 짐 하나를 셈(짐표에 불이 듦)")
    snd["boss/lord_push"] = dict(snd["boss/slab_drop"], files=[save("assets/audio/boss/lord_push/%d.ogg" % i, mix(1.2, [(0, take(DRAG, i, -3), 1.0), (.05, take("world/stone_door", i, 3), .5), (.4, take(GROUND, i, -2), .6)])) for i in range(3)], desc="얼굴 없는 영주 — 덮개 씌운 짐이 썰매째 밀림")
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make) + 2, "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
