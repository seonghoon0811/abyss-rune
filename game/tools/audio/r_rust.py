"""잠긴 수로의 이름 있는 적 둘(g1.3.693)의 소리. 공격 소리는 P(짜는 법 = r_bulwark.py), 몸 소리와 물알 소리는 이 파일을 돌리면 구워진다.

녹물 어미 = 목주머니에서 울리는 낮은 울음(Freesound CC0 vo_rust)을 빈 도관에 대고 부는 것처럼 울리고, 물알은 젖은 막이 터지는 소리(rust_roe).
부푼 포자등 = 바람 새는 소리(vo_puff)를 낮춰 숨처럼 쓴다. 말도 울음도 없다 — 부풀고, 새고, 등 유리가 떤다.

  python3 tools/audio/r_rust.py && python3 tools/audio/r_bulwark.py rust_,glow_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, RUB, HOLD, CUT = "tell/swing", "tell/ground", "interact/rubble_hit", "tell/rune_hold", "tell/rune_cut"
CALL, HUFF, STEP = "enemy/rust_mother/vo_attack", "enemy/rust_mother/vo_idle", "enemy/rust_mother/step"
POP, WASH, WET, PLOP = "boss/rule_roe_pop", "boss/eater_splash", "boss/eater_wet", "amb/one/water_plop"
PUFF, LEAK, GLASS, TICK = "enemy/puff_lamp/vo_attack", "enemy/puff_lamp/vo_idle", "hit/blade_crystal", "hit/blade_metal"
P = {
    "rust_wave": ("녹물 어미 녹물 밀어 올리기: 앞몸을 세우며 숨을 들이켬 → 두 발로 내리쳐 물을 밀어냄, 셋", [(.2, HUFF, .7, -2), (.55, WET, .5, -4), (1.7, CALL, .7, -4)], [(-.16, SWING, .7, -9), (0, GROUND, .8, -4), (.01, WASH, .9, -3), (.06, WASH, .5, 2)]),
    "rust_dive": ("녹물 어미 녹물 속으로: 몸이 물로 꺼짐 → 바닥 밑에서 거품 → 물기둥과 함께 솟아 배로 떨어짐", [(.3, WASH, .9, -6), (.95, PLOP, .7, -7), (1.2, PLOP, .7, -4), (1.42, PLOP, .8, -2)], [(-.12, WASH, 1, -2), (0, CALL, 1, 0), (.3, GROUND, .8, -6), (.32, WET, .7, -5)]),
    "rust_hop": ("녹물 어미 세 번 뛰어 덮치기: 웅크리며 부푸는 숨 → 배로 떨어져 물이 튐, 셋 → 물방울이 사방에 떨어짐", [(.45, HUFF, .8, -3), (1.6, WET, .6, -4), (2.5, CALL, .8, -5)], [(-.3, SWING, .5, -8), (0, GROUND, .8, -5), (.02, WASH, .9, -3), (.05, WET, .6, -5)]),
    "rust_brood": ("녹물 어미 물알 터뜨리기: 몸을 비틀어 짜는 소리 → 물알이 하나씩 터져 떨어짐", [(.3, HUFF, .8, 0), (.8, WET, .7, -2)], [(-.45, WET, .7, 0), (-.3, POP, .7, 3), (0, POP, 1, -4), (.02, WASH, .7, 1)]),
    "rust_tongue": ("녹물 어미 녹물 묻은 혀로 훑기: 목주머니가 부풂 → 혀가 날아가 돌바닥에 찰싹 → 질질 훑음", [(.3, HUFF, .6, 3)], {"rush": [(-.10, SWING, .9, 4), (0, WET, 1, 2), (.02, RUB, .4, 3)], "*": [(-.28, "enemy/move_drag", .8, -2), (-.08, SWING, .9, -4), (0, WET, 1, -5)]}),
    "glow_swell": ("부푼 포자등 부풀어 비추기: 숨을 길게 들이켬 → 등 유리가 떨림 → 한꺼번에 터져 나옴", [(.1, LEAK, .7, 4), (.55, HOLD, .8, 2), (.9, GLASS, .4, 5)], [(-.06, PUFF, 1, 0), (0, CUT, .8, -3), (.03, "mod/ember_burst", .6, -4)]),
    "glow_drift": ("부푼 포자등 떠서 다가오기: 몸을 젖히며 숨을 모음 → 미끄러져 와 뿌리로 훑음 → 포자가 내려앉음", [(.3, LEAK, .6, 2), (.72, PUFF, .6, 3)], {"rush": [(-.25, "enemy/move_robe", .8, 1), (0, "hit/blade_husk", .8, -1), (.03, RUB, .3, 6)], "*": [(0, LEAK, .5, 7)]}),
    "glow_spore": ("부푼 포자등 포자 씨 날리기: 뿌리를 꼬며 삐걱임 → 풀리며 돌아 씨가 후드득 떨어져 터짐", [(.4, LEAK, .7, 1), (.8, HOLD, .5, 5), (1.08, PUFF, .8, 2)], [(-.1, "enemy/move_robe", .4, 4), (0, POP, .6, 6), (.02, PUFF, .6, 5)]),
    "glow_blink": ("부푼 포자등 꺼졌다 다시 켜지기: 등이 탁 꺼짐 → 물방울 → 다른 자리에서 유리가 울리며 켜짐", [(.32, TICK, .5, 7), (.4, PUFF, .6, -5), (1.0, PLOP, .5, 2), (1.35, HOLD, .8, 4)], [(-.08, GLASS, .6, 3), (0, PUFF, 1, -1), (.02, CUT, .7, 0)]),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]

    def pipe(x: np.ndarray, hi: float, ms: float = 9.0, k0: float = .5) -> np.ndarray:
        """빈 도관의 울림: 짧은 되튐이 겹쳐 낮은 음 하나가 남는다."""
        x = np.concatenate([x, np.zeros(int(.35 * SR), np.float32)])
        n, out, d = len(x), x * .7, int(ms * SR / 1000)
        for i in range(1, 8):
            out[d * i:] += x[: n - d * i] * k0 ** i
        f = np.fft.rfftfreq(n, 1 / SR)
        out = np.fft.irfft(np.fft.rfft(out) / np.sqrt(1 + (55 / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), n).astype(np.float32)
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

    def pool(group: str, semi: float, lo: float) -> list:
        got = [c for p in sorted(files.glob(f"{SRC}/{group}/*.ogg")) for c in cuts(p, semi) if len(c) > SR * lo]
        assert got, group
        return got

    croak, bark = pool("vo_rust", -6.0, .45), pool("vo_rust", -3.0, .15)
    egg = pool("rust_roe", -1.0, .08)
    air, puff = pool("vo_puff", -7.0, .4), pool("vo_puff", -4.0, .15)
    print("울음", len(croak), "짧은 울음", len(bark), "물알", len(egg), "숨", len(air), "짧은 숨", len(puff))
    big = lambda i, sec, hi=1700: pipe(ease(croak[i % len(croak)], sec, .35), hi)
    cry = lambda i, sec: pipe(ease(bark[i % len(bark)], sec, .15), 2800, 7.0, .4)
    pop = lambda i, sec=.45: ease(egg[i % len(egg)], sec, .15)
    sigh = lambda i, sec, hi=2400: pipe(ease(air[i % len(air)], sec, .4), hi, 5.0, .35)
    burst = lambda i, sec: pipe(ease(puff[i % len(puff)], sec, .15), 3600, 4.0, .3)
    a, b = "enemy/rust_mother/", "enemy/puff_lamp/"
    make = {
        a + "vo_idle": (4, lambda i: mix(2.2, [(0, big(i, 1.4, 1000), .9), (1.3, pop(i), .35)]), "warden", "녹물 어미 — 목주머니에서 울리는 낮은 울음"),
        a + "vo_spot": (3, lambda i: mix(2.6, [(0, big(i + 1, 1.0, 1400), .7), (.7, big(i + 4, 1.8, 2400), 1.0)]), "warden", "녹물 어미 — 두 번 이어 우는 소리"),
        a + "vo_attack": (6, lambda i: mix(1.0, [(0, cry(i, .7), 1.0)]), "warden", "녹물 어미 — 짧게 내지르는 울음"),
        a + "vo_hurt": (6, lambda i: mix(.8, [(0, cry(i + 5, .45), 1.0), (.02, pop(i + 2, .3), .4)]), "warden", "녹물 어미 — 끊기는 울음과 젖은 살"),
        a + "vo_death": (2, lambda i: mix(4.4, [(0, big(i, 2.2, 2200), 1.0), (.8, pop(i), .7), (1.2, pop(i + 1), .7), (1.9, pop(i + 2), .6), (2.1, take(GROUND, i, -5), .6), (2.6, big(i + 3, 1.6, 800), .6)]), "warden", "녹물 어미 — 물알이 꺼지고 울음이 잦아듦"),
        a + "attack": (4, lambda i: mix(.9, [(.05, take(SWING, i, -7), .7), (.26, pop(i), .9), (.28, take(GROUND, i, -3), .5)]), "warden", "녹물 어미 — 앞발로 침"),
        a + "step": (6, lambda i: mix(.6, [(0, pop(i, .28), .8), (.01, take("enemy/warden/step", i, -2), .6), (.12, take("enemy/move_drag", i, -2), .3)]), "warden", "녹물 어미 — 물갈퀴가 붙었다 떨어짐"),
        b + "vo_idle": (4, lambda i: mix(1.8, [(0, sigh(i, 1.3, 1500), 1.0)]), "warden", "부푼 포자등 — 갓이 오므라들며 새는 숨"),
        b + "vo_spot": (3, lambda i: mix(2.0, [(0, sigh(i + 2, 1.5), .9), (.5, take(HOLD, i, 5), .4)]), "warden", "부푼 포자등 — 숨을 들이켜고 등이 밝아짐"),
        b + "vo_attack": (6, lambda i: mix(.8, [(0, burst(i, .55), 1.0)]), "warden", "부푼 포자등 — 한꺼번에 터지는 숨"),
        b + "vo_hurt": (6, lambda i: mix(.7, [(0, burst(i + 3, .35), 1.0), (.02, take(GLASS, i, 4), .3)]), "warden", "부푼 포자등 — 바람 새고 유리가 떪"),
        b + "vo_death": (2, lambda i: mix(3.6, [(0, burst(i, .6), .9), (.4, sigh(i + 1, 2.4, 1200), 1.0), (1.9, take("loot/drop_metal", i, -3), .5)]), "warden", "부푼 포자등 — 긴 숨이 다 빠지고 등이 떨어짐"),
        b + "attack": (4, lambda i: mix(.8, [(.05, take(SWING, i, 2), .6), (.25, burst(i, .4), .8)]), "warden", "부푼 포자등 — 뿌리로 후림"),
        b + "step": (6, lambda i: mix(.6, [(0, sigh(i, .4, 900), .4), (.05, take("enemy/move_robe", i, 2), .3)]), "warden", "부푼 포자등 — 뿌리가 바닥을 스침"),
        "boss/rule_roe_pop": (4, lambda i: mix(1.0, [(0, pop(i, .4), 1.0), (.05, take(WASH, i, 5), .5)]), "slab", "물알이 터짐: 막이 찢어지고 녹물이 쏟아짐"),
        "boss/rule_roe_full": (2, lambda i: mix(1.4, [(.0, take(PLOP, i, -5), .7), (.2, take(PLOP, i + 1, -2), .7), (.4, pop(i + 1), .5)]), "slab", "물알이 다시 참: 꾸르륵 차오름"),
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
