"""저수조의 얼음 군주(g1.3.676)의 소리: 호수 얼음이 우는 금, 부러지는 고드름, 얼음 덮인 몸의 느린 숨.

말은 하지 않는다. 큰 숨 하나와 얼음 우는 소리가 그의 목소리다.
재료는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 rime_*, vo_rime)이다.

  python3 tools/audio/r_ice.py && python3 tools/audio/r_bulwark.py il_     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD = "tell/swing", "tell/ground", "tell/rune_hold"
CRY, STEP = "enemy/ice_lord/vo_attack", "enemy/ice_lord/step"
PALM, SHARD, RUN, FROST = "boss/ice_palm", "boss/ice_shard", "boss/ice_run", "boss/ice_frost"
_PALM = [(-.10, SWING, .6, -13), (0, PALM, 1, 0), (.01, GROUND, .8, -10)]
_RISE = [(-.04, RUN, .4, 3), (0, SHARD, .8, 1)]
_LINE = [(0, RUN, 1, 0), (.02, GROUND, .6, -9)]
P = {
    "il_press": ("얼음 군주 손바닥으로 누르기: 두 손을 듦 → 얼음을 누름 → 눌린 자리에서 얼음이 번짐", [(.35, CRY, .6, 0)], _PALM + [(.1, FROST, .5, 0)]),
    "il_rub": ("얼음 군주 금 문지르기: 몸을 낮춤 → 팔로 바닥을 크게 훑음 → 되돌려 훑음", [(.4, CRY, .5, 1)], [(-.2, SWING, .8, -13), (0, FROST, 1, 0), (.02, SHARD, .4, -3)]),
    "il_stitch": ("얼음 군주 고드름 꿰매기: 손끝을 얼음에 박음 → 고드름이 한 땀씩 줄지어 솟음", [(.45, CRY, .5, 2), (1.05, PALM, .7, 2)], _RISE),
    "il_pound": ("얼음 군주 다져 붙이기: 주먹을 번갈아 내리다짐 → 두 주먹으로 눌러 다짐", [(.3, CRY, .7, 1)], _PALM),
    "il_breath": ("얼음 군주 입김으로 얼리기: 깊이 들이쉼 → 세 번 나눠 내쉬어 바닥이 얾", [(.3, CRY, 1, 3), (1.1, HOLD, .3, -8)], [(0, FROST, 1, 2), (.05, CRY, .5, 4)]),
    "il_rip": ("얼음 군주 상한 판 던지기: 얼음판을 뜯어 올림 → 던짐 → 떨어져 조각이 솟음", [(.55, RUN, .9, -2), (.9, CRY, .8, -1), (1.45, SWING, .9, -12)], [(0, SHARD, 1, -3), (.01, GROUND, .8, -8)]),
    "il_crawl": ("얼음 군주 네 발로 달려들기: 손을 짚고 엎드림 → 세 번 뛰어 덮침", [(.35, CRY, 1, -2), (.8, SHARD, .4, 0)], _PALM),
    "il_drip": ("얼음 군주 천장 울리기: 바닥을 크게 침 → 천장 얼음이 떨어짐", [(.35, CRY, .6, 0), (1.35, RUN, .7, 2)], [(0, SHARD, 1, -2), (.01, GROUND, .8, -9)]),
    "il_pry": ("얼음 군주 금 벌리기: 손가락을 금에 넣음 → 벌리자 금이 네 갈래로 달림 → 엇갈려 다시 달림", [(.45, SHARD, .5, -3), (.8, CRY, .8, -2)], _LINE),
    "il_halves": ("얼음 군주 둘로 갈린 얼음: 두 주먹으로 가름 → 왼쪽 얼음이 솟음 → 오른쪽 얼음이 솟음", [(.35, CRY, .9, -3), (2.5, RUN, .6, 1)], [(0, RUN, 1, -3), (0, PALM, .9, -2), (.05, SHARD, .8, -4)]),
    "il_rim": ("얼음 군주 테두리 얼리기: 팔을 벌려 찬 기운을 모음 → 바깥이 얼어 솟음 → 발밑을 내리침", [(.4, CRY, .7, 1), (1.0, FROST, .7, -2)], [(0, SHARD, 1, -3), (0, RUN, .8, -2)]),
    "il_seal": ("얼음 군주 온몸으로 봉하기: 금 위에 엎드림 → 여섯 갈래로 금이 달림 → 고리 둘이 안에서 밖으로 솟음", [(.4, CRY, 1, -4), (1.3, FROST, .8, -3)], [(0, RUN, 1, -3), (.02, SHARD, .8, -4), (.02, GROUND, .8, -10)]),
    "il_mend": ("얼음 군주 금 메우기: 무릎 꿇고 금에 두 손을 얹음 → 온 힘으로 누르자 얼음이 붙음", [(.3, PALM, .7, 1), (.8, CRY, .8, -2), (1.2, FROST, .9, -2), (2.7, SHARD, .5, -5)], []),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/ice_lord/"

    def hall(x: np.ndarray, hi: float, wet: float = .3) -> np.ndarray:
        """얼음 덮인 저수조: 물 위에서 소리가 길게 돌아온다."""
        x = np.concatenate([x, np.zeros(int(1.0 * SR), np.float32)])
        n, out = len(x), x * 1.0
        for ms, k in ((89.0, .62), (127.0, .57), (173.0, .50)):
            d = int(ms * SR / 1000)
            for i in range(1, 6):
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

    def slices(group: str, semi: float, sec: float, ids: tuple = ()) -> list:
        """이어지는 소리(끓음·김·사슬)는 틈이 없으므로 고르게 잘라 쓴다."""
        out = []
        for p in sorted(files.glob(f"{SRC}/{group}/*.ogg")):
            if ids and int(p.split("_")[-1][:-4]) not in ids:
                continue
            x, n = load(p, semi), int(sec * SR)
            got = [x[a:a + n].copy() for a in range(0, len(x) - n + 1, n)]
            top = max([float(np.abs(g).max()) for g in got] + [1e-4])
            out += [g / max(float(np.abs(g).max()), 1e-4) for g in got if np.abs(g).max() > top * .25]
        assert out, group
        return out

    crack = pool("rime_crack", -5.0, .12)
    shard = pool("rime_shard", -4.0, .10)
    water = pool("rime_water", -6.0, .2)
    drip = pool("rime_drip", -2.0, .05)
    breath = pool("vo_rime", -5.0, .6)
    frost = slices("rime_crack", -2.0, 1.4, (452645, 268862))
    print("금", len(crack), "조각", len(shard), "물", len(water), "방울", len(drip), "숨", len(breath), "서리", len(frost))
    pick = lambda pile, i, sec, soft=.3: ease(pile[i % len(pile)], sec, soft)
    cry = lambda i, sec: mix(sec, [(0, pick(breath, i, sec, .5), 1.0), (.08, pick(crack, i, min(sec, .7), .4), .35)])
    make = {
        kind + "vo_idle": (4, lambda i: mix(2.8, [(0, hall(pick(breath, i, 1.7, .8), 1000), 1.0), (1.5, hall(pick(drip, i, .3), 3000), .3)]), "warden", "얼음 덮인 몸의 느린 숨"),
        kind + "vo_spot": (3, lambda i: mix(4.4, [(0, pick(crack, i, .5), .6), (.45, hall(cry(i, 2.4), 1500, .5), 1.0), (1.5, hall(pick(shard, i, .8), 3200), .5)]), "warden", "몸에 붙은 얼음을 깨고 일어남"),
        kind + "vo_attack": (6, lambda i: mix(1.6, [(0, hall(cry(i, 1.0), 1700), 1.0)]), "warden", "짧게 몰아쉬는 숨"),
        kind + "vo_hurt": (6, lambda i: mix(1.1, [(0, hall(pick(shard, i, .4, .2), 3400), 1.0), (.04, hall(pick(breath, i + 1, .6, .3), 1500), .7)]), "warden", "얼음이 떨어져 나가며 숨이 끊김"),
        kind + "vo_death": (2, lambda i: mix(6.4, [(0, hall(cry(i + 1, 2.2), 1300, .5), 1.0), (1.8, take(GROUND, i, -12), .7), (2.6, hall(pick(frost, i, 1.4, .8), 2600), .7), (3.9, hall(pick(breath, i + 2, 1.8, 1.2), 800), .5), (5.2, hall(pick(drip, i, .3), 3000), .3)]), "warden", "금 위에 손을 얹고 얼어붙음, 마지막에 물방울 하나"),
        kind + "attack": (4, lambda i: mix(1.1, [(.05, take(SWING, i, -12), .8), (.3, pick(shard, i, .4, .2), .7)]), "warden", "언 팔을 휘두름"),
        kind + "step": (6, lambda i: mix(.9, [(0, take(GROUND, i, -10), 1.0), (.01, pick(crack, i, .3, .2), .5)]), "warden", "무거운 발이 얼음을 디딤"),
        PALM: (6, lambda i: mix(1.4, [(0, hall(pick(crack, i, .6, .4), 2600), 1.0), (0, take(GROUND, i, -11), .8)]), "slab", "큰 손바닥이 얼음을 누름"),
        SHARD: (6, lambda i: mix(1.3, [(0, hall(pick(shard, i, .9, .5), 4200, .2), 1.0), (0, pick(crack, i + 3, .4, .3), .5)]), "slab", "고드름이 솟거나 깨짐"),
        RUN: (5, lambda i: mix(1.8, [(0, hall(pick(crack, i * 2, .8, .5), 3000, .5), 1.0), (.18, hall(pick(crack, i * 2 + 1, .6, .4), 2200, .5), .6)]), "slab", "금이 얼음을 타고 달림"),
        FROST: (5, lambda i: mix(1.6, [(0, hall(pick(frost, i * 3, 1.4, .7), 3600, .2), 1.0)]), "slab", "얼음이 번지며 바작거림"),
        "boss/ice_crack": (3, lambda i: mix(3.0, [(0, hall(pick(crack, i * 2, .9, .5), 2600, .6), 1.0), (0, take(GROUND, i, -12), .7), (.5, hall(pick(water, i, .9, .5), 2400), .8), (.8, hall(pick(shard, i, .8, .4), 3400), .5)]), "slab", "한가운데 금이 벌어지고 가장자리가 물에 떨어짐"),
        "boss/ice_mend": (3, lambda i: mix(3.2, [(0, hall(pick(frost, i * 2 + 1, 1.4, .8), 2800, .4), 1.0), (.5, hall(pick(breath, i, 1.8, .9), 1200), .7), (2.3, pick(crack, i, .5), .5)]), "slab", "손바닥 밑에서 금이 붙음"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="저수조의 얼음 군주 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
