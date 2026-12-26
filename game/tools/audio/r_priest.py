"""교단 사제장(g1.3.671)의 소리: 천 너머로 나직이 읊조리는 늙은 목소리, 긴 연장의 쇠, 밸브에서 새는 김, 등이 꺼지는 숨.

공격 소리는 P(짜는 법 = r_bulwark.py)이고, 몸 소리와 등 소리는 이 파일을 돌리면 구워진다.
재료는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 vo_priest_*, priest_*)이다: 목소리는 낮춘 뒤 높은 소리를 천이 먹은 듯
깎고, 돌로 지은 성소의 긴 울림을 얹는다. 소리치지 않는다 — 가장 큰 공격에서도 낮게 읊조릴 뿐이다.

  python3 tools/audio/r_priest.py && python3 tools/audio/r_bulwark.py pr_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, CUT, HOLD = "tell/swing", "tell/ground", "tell/rune_cut", "tell/rune_hold"
STONE, SLAB = "hit/blade_stone", "boss/slab_drop"
HUM, STEP = "enemy/shrine_priest/vo_idle", "enemy/shrine_priest/step"
IRON, STEAM, SNUFF = "boss/priest_iron", "boss/priest_steam", "boss/priest_lamp_off"
CRAWL, CLOTH, WET, GRAB = "enemy/move_drag", "hero/cloth", "boss/eater_wet", "reach/under_burst"   # 기는 그늘(creep)
_HOOK = [(-.14, SWING, .6, -3), (0, IRON, .7, 0), (.02, STONE, .4, -5)]
_PRESS = [(-.16, SWING, .8, -8), (0, GROUND, .9, -5), (0, IRON, .8, -7), (.05, SNUFF, .5, -5)]
_JET = [(-.04, STEAM, .7, -2), (0, CUT, .7, -7)]
_POOL = [(0, SNUFF, .8, -7), (.02, CUT, .6, -10)]
P = {
    "pr_hook": ("교단 사제장 집게와 덮개: 연장이 천을 스침 → 집게로 옆을 걷어 냄 → 덮개로 길게 찌름", [(.4, STEP, .6, 0), (1.3, HUM, .4, 0)], _HOOK),
    "pr_press": ("교단 사제장 덮어 누르기: 긴 연장을 치켜듦 → 덮개로 두 번 눌러 끔", [(.3, SWING, .4, -9), (.6, HUM, .5, 0)], _PRESS),
    "pr_valve": ("교단 사제장 밸브를 열다: 바퀴를 두 번 돌림 → 김이 차오름 → 세 줄, 두 줄로 쏟음", [(.35, IRON, .6, 3), (.7, IRON, .6, 1), (.95, HOLD, .7, -9)], _JET),
    "pr_bowls": ("교단 사제장 그늘을 퍼내다: 등의 통에서 꿀럭 퍼냄 → 셋을 던짐 → 바닥에 퍼짐", [(.5, STEAM, .4, -8), (1.0, SWING, .5, -6), (1.4, SWING, .5, -5), (1.8, SWING, .5, -7)], _POOL),
    # g1.3.897: 유리 울림·공허 기둥 → 땅을 타고 기는 그늘에서 손이 차례로 솟아 움켜쥠(fx creep). 젖은 것·천이 끌리는 낮은 소리.
    "pr_hands": ("교단 사제장 그늘의 손: 바닥을 짚음 → 그늘이 땅을 타고 기어감 → 손이 차례로 솟아 움켜쥠", [(.5, HUM, .7, -2), (.95, GROUND, .5, -9), (.98, CRAWL, .7, -5)],
                 [(-.14, CRAWL, .45, -4), (-.03, CLOTH, .5, -7), (0, GRAB, .6, -4), (.03, WET, .35, -7)]),
    "pr_step": ("교단 사제장 그림자 걸음: 그림자로 꺼짐 → 발밑에서 읊조림이 돎 → 솟으며 후림", [(.45, SNUFF, 1, -8), (1.2, HUM, .7, -4), (1.8, HOLD, .6, -12)], [(-.1, SNUFF, .7, -6), (0, CUT, .8, -7), (.01, SWING, .6, -5)]),
    "pr_snuff": ("교단 사제장 등을 끄다: 덮개를 등에 씌움 → 불이 숨지며 어둠이 번짐", [(.5, IRON, .4, 2), (.8, HUM, .8, 0)], [(-.06, IRON, .7, -4), (0, SNUFF, 1, 0), (.05, CUT, .7, -12)]),
    "pr_offer": ("교단 사제장 쉬라고 권하다: 손을 펴며 읊조림 → 앞을 쓸고 → 돌아서 뒤를 쓺", [(.3, HUM, 1, 0), (1.2, HOLD, .5, -10)], [(-.2, SWING, .9, -11), (0, STEAM, .5, -7), (.02, CUT, .6, -9)]),
    "pr_night": ("교단 사제장 온 밤: 두 팔을 들며 길게 읊조림 → 등이 차례로 숨짐 → 어둠이 내려앉음", [(.4, HUM, 1, -2), (1.2, HOLD, .8, -12), (1.95, SNUFF, 1, -3), (2.05, SNUFF, .9, -5), (2.15, SNUFF, .8, -7)], [(0, GROUND, 1, -9), (0, SLAB, .6, -11), (.02, CUT, .9, -12)]),
    "pr_stakes": ("교단 사제장 관을 박다: 등의 관을 뽑아 던짐 → 셋이 내리꽂힘 → 십자로 김이 샘", [(.35, IRON, .7, -2), (.7, IRON, .7, 0), (2.2, HOLD, .8, -8), (2.86, STEAM, 1, -3), (2.9, CUT, .9, -6)], [(-.08, SWING, .5, -4), (0, IRON, 1, -5), (.01, GROUND, .6, -4)]),
    "pr_close": ("교단 사제장 좁혀 오는 그늘: 연장으로 바닥을 그음 → 그늘이 양옆에서 가운데로 끌려옴", [(.5, STONE, .4, -6), (.8, HUM, .7, -1), (1.0, CRAWL, .6, -6)],
                 [(-.32, CRAWL, .6, -5), (-.06, CLOTH, .5, -8), (0, WET, .55, -8), (.02, GROUND, .35, -9)]),
    "pr_swallow": ("교단 사제장 마지막 등을 삼키다: 등을 가슴에 안음 → 유리 통이 차오름 → 터지는 울림", [(.5, IRON, .5, 2), (1.0, HUM, 1, -3), (1.3, HOLD, 1, -7), (2.0, SNUFF, 1, -2)], [(0, SLAB, .7, -9), (0, GROUND, 1, -7), (.02, CUT, 1, -5)]),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/shrine_priest/"

    def hall(x: np.ndarray, hi: float, wet: float = .35) -> np.ndarray:
        """성소의 울림: 높은 소리는 얼굴의 천이 먹고, 돌벽에서 늦게 돌아온다."""
        x = np.concatenate([x, np.zeros(int(.9 * SR), np.float32)])
        n, out = len(x), x * 1.0
        for ms, k in ((67.0, .62), (89.0, .58), (113.0, .52)):
            d, y = int(ms * SR / 1000), np.zeros_like(x)
            for i in range(1, 9):
                y[d * i:] += x[: n - d * i] * k ** i
            out = out + y * wet * .5
        f = np.fft.rfftfreq(n, 1 / SR)
        out = np.fft.irfft(np.fft.rfft(out) / np.sqrt(1 + (70 / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), n).astype(np.float32)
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
        assert got, group
        return got

    hums = pool("vo_priest_hum", -3.0, .8)
    groan = pool("vo_priest_hum", -1.0, .25)
    steam = pool("priest_steam", -2.0, .4)
    iron = pool("priest_iron", -3.0, .12)
    snuff = pool("priest_snuff", -3.0, .12)
    print("읊조림", len(hums), "신음", len(groan), "김", len(steam), "쇠", len(iron), "불 끄는 숨", len(snuff))
    say = lambda i, sec: hall(ease(hums[i % len(hums)], sec, .5), 1500)
    ugh = lambda i, sec: hall(ease(groan[i % len(groan)], sec, .25), 2000)
    hiss = lambda i, sec: ease(steam[i % len(steam)], sec, sec * .5)
    clank = lambda i, sec=.6: ease(iron[i % len(iron)], sec, .3)
    puff = lambda i, sec=.6: ease(snuff[i % len(snuff)], sec, .25)
    make = {
        kind + "vo_idle": (5, lambda i: mix(2.6, [(0, say(i, 1.8), 1.0)]), "warden", "천 너머로 나직이 읊조림"),
        kind + "vo_spot": (3, lambda i: mix(3.0, [(0, say(i + 5, 2.4), 1.0), (.4, clank(i, .8), .35)]), "warden", "일어서며 길게 읊조림"),
        kind + "vo_attack": (6, lambda i: mix(1.2, [(0, ugh(i, .8), 1.0)]), "warden", "힘을 싣는 낮은 숨"),
        kind + "vo_hurt": (6, lambda i: mix(.9, [(0, ugh(i + 6, .5), 1.0), (.02, clank(i, .3), .3)]), "warden", "짧은 신음과 관이 부딪는 쇠"),
        kind + "vo_death": (2, lambda i: mix(4.8, [(0, ugh(i + 2, 1.0), .9), (.7, clank(i, .9), .6), (1.0, take(GROUND, i, -3), .5), (1.6, hiss(i, 1.6), .3), (2.2, say(i + 3, 2.2), .8)]), "warden", "무릎을 꿇고 잦아드는 읊조림"),
        kind + "attack": (4, lambda i: mix(1.0, [(.05, take(SWING, i, -4), .8), (.28, clank(i, .6), .9)]), "warden", "긴 연장을 휘두름"),
        kind + "step": (6, lambda i: mix(.7, [(0, take("enemy/warden/step", i, 0), .7), (.06, clank(i + 3, .25), .22)]), "warden", "끌리는 옷자락과 흔들리는 관"),
        "boss/priest_iron": (6, lambda i: mix(.9, [(0, clank(i), 1.0)]), "slab", "긴 연장의 쇠"),
        "boss/priest_steam": (5, lambda i: mix(1.3, [(0, hiss(i, 1.1), 1.0)]), "slab", "밸브에서 새는 김"),
        "boss/priest_lamp_off": (4, lambda i: mix(1.8, [(0, puff(i), 1.0), (.05, hall(take(HOLD, i, -12)[: SR], 900), .5)]), "slab", "성소의 등이 숨짐"),
        "boss/priest_lamp_on": (3, lambda i: mix(1.8, [(0, puff(i + 2, .3), .4), (.05, take(HOLD, i, 2), .8), (.05, take(CUT, i, 4), .4)]), "slab", "성소의 등이 켜짐"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="교단 사제장 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
