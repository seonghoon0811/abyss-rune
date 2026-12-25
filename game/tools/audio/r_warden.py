"""마지막 수문장(g1.3.738)의 소리: 속이 비었다. 목소리는 사람이 아니라 바람이 빈 관을 지나는 울림이고, 움직일 때마다 덧문 살과 빗장이 늦게 멎는다.

공격 소리는 P(짜는 법 = r_bulwark.py)이고, 몸 소리와 창걸이 소리는 이 파일을 돌리면 구워진다.
재료는 이 하나만 쓰는 Freesound CC0 녹음(freesound_cc0.json의 vo_warden, ward_*)이다.

  python3 tools/audio/r_warden.py && python3 tools/audio/r_bulwark.py gw_ && python3 tools/audio/r_bulwark.py gu_two     # game/ 에서
"""
from __future__ import annotations

import os
import sys

SWING, GROUND, HOLD = "tell/swing", "tell/ground", "tell/rune_hold"
CRY = "enemy/gate_warden/vo_attack"
SLATS, BOLT, POLE, RIBBON, NAME = "boss/warden_slats", "boss/warden_bolt", "boss/warden_pole", "boss/warden_ribbon", "boss/warden_name"
_STAB = [(-.12, SWING, .9, 4), (-.02, POLE, .55, 4), (.02, RIBBON, .4, 3)]
_SWEEP = [(-.16, SWING, 1, -3), (-.05, RIBBON, .7, -1), (.0, POLE, .35, 0)]
_BUTT = [(0, POLE, 1, -4), (0, GROUND, .9, -4), (.05, BOLT, .4, -2)]
P = {
    "gw_thrust": ("수문장 창 세 번: 창을 뒤로 당김 → 짧게 두 번 찌름 → 끝까지 당겼다가 온몸으로 내지름", [(.35, BOLT, .5, 2), (1.85, SLATS, .4, 2), (2.0, CRY, .55, 0)], {"line": _STAB}),
    "gw_shut": ("수문장 덧문 닫기: 방패를 어깨까지 당김 → 살이 와르르 펴지며 내리꽂힘 → 그대로 밀고 나감", [(.35, SLATS, .6, 3), (.80, SLATS, 1, 0), (1.45, CRY, .5, -2)], {"slam": [(0, GROUND, .9, -5), (0, BOLT, 1, -5)], "*": [(-.14, SWING, .8, -7), (0, SLATS, .9, -4), (.02, BOLT, .7, -3)]}),
    "gw_spin": ("수문장 창 자루 돌리기: 자루를 길게 고쳐 쥠 → 둘레를 두 번 쓺 → 꽁무니로 발밑을 찍음", [(.30, POLE, .5, 5), (.70, RIBBON, .7, 0)], {"slam": _BUTT, "*": _SWEEP}),
    "gw_throw": ("수문장 빌린 창 던지기: 빈 손을 들어 동료의 창을 부름 → 젖혔다가 멀리 던짐 → 박힌 자리가 터짐", [(.68, POLE, .7, 6), (1.35, CRY, .6, 1)], {"blast": [(0, GROUND, .8, -2), (.0, POLE, .9, 2), (.04, NAME, .5, 0)], "*": [(-.12, SWING, 1, 2), (.0, RIBBON, .8, 2)]}),
    "gw_rain": ("수문장 이름 세기: 꽁무니로 바닥을 세 번 울림 → 동료들의 창이 하나씩 내리꽂힘", [(.70, POLE, .8, -4), (1.1, POLE, .8, -3), (1.5, POLE, 1, -2), (1.5, NAME, .7, -3)], [(-.10, SWING, .7, 6), (0, POLE, 1, 1), (.01, GROUND, .6, 1)]),
    "gw_vault": ("수문장 빗장 지르기: 웅크렸다 솟구침 → 창을 거꾸로 내리꽂음 → 비틀어 네 갈래로 금을 냄", [(.45, SLATS, .5, 4), (.85, RIBBON, .9, -2), (1.35, CRY, .6, 0)], {"slam": [(-.14, SWING, 1, -5)] + _BUTT, "*": [(-.05, BOLT, .9, -4), (0, GROUND, .8, -1)]}),
    "gw_names": ("수문장 여섯 왕의 명: 창을 치켜들고 이름을 부름 → 부를 때마다 바닥이 울림(세 번)", [(.60, CRY, .8, -4), (.95, NAME, .9, -5), (2.2, NAME, .9, -3), (3.3, NAME, 1, 0)], [(0, POLE, .9, -5), (0, GROUND, .9, -5), (.03, HOLD, .6, -3)]),
    "gw_six": ("수문장 여섯 자리: 창으로 한 바퀴 금을 그음 → 가운데를 찍어 세 칸씩 내려앉힘(두 번)", [(.45, POLE, .5, 3), (.60, RIBBON, .7, -2), (1.0, BOLT, .7, -4)], [(0, POLE, .7, -5), (0, GROUND, 1, -6), (.03, BOLT, .7, -6)]),
    "gw_drop": ("수문장 방패를 버리다: 덧문을 활짝 폄 → 휘둘러 던짐, 살이 흩어져 박힘 → 두 손으로 창을 내리침", [(.40, SLATS, .9, 0), (1.05, CRY, .9, -3), (1.75, SLATS, .7, -3)], {"slam": [(-.14, SWING, 1, -5)] + _BUTT, "*": [(-.12, SWING, .9, -4), (0, SLATS, .8, 2), (.16, GROUND, .5, 0)]}),
    "gw_back": ("수문장 창 돌려놓기: 창을 걸이에 세움 → 이름띠를 바로 펴 줌 → 제 창을 다시 집음", [(1.55, RIBBON, .5, 2), (2.3, POLE, .5, 3)], [(0, POLE, .5, 0)]),
    "gu_two": ("수문장 두 손 창: 오른쪽에서 후림 → 되받아 후림 → 찌름 → 머리 위로 돌려 내리침", [(.40, BOLT, .5, 3), (2.6, CRY, .7, 1)], {"slam": [(-.14, SWING, 1, -5)] + _BUTT, "line": _STAB, "*": _SWEEP}),
}


def main() -> None:
    import glob as files
    import json

    import numpy as np

    from r_bulwark import BANK, ROOT, SR, load
    from r_crown import SRC, cuts, ease, save

    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    kind = "enemy/gate_warden/"
    rng = np.random.default_rng(738)

    def norm(x: np.ndarray, k: float = .8) -> np.ndarray:
        return (x / max(float(np.abs(x).max()), 1e-4) * k).astype(np.float32)

    def band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
        f = np.fft.rfftfreq(len(x), 1 / SR)
        return norm(np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 4), len(x)))

    def cave(x: np.ndarray, wet: float = .2) -> np.ndarray:
        """하강로: 아래가 깊어 소리가 오래 되돌아온다."""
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

    pipe = pool("vo_warden", -7.0, .35, (735879, 737367, 737352))
    groan = pool("vo_warden", -8.0, .12, (481787, 481788))
    tube = pool("vo_warden", -5.0, .10, (396618,))
    slats = pool("ward_shutter", -3.0, .15)
    lock = pool("ward_lock", -4.0, .08)
    pole = pool("ward_pole", -6.0, .08)
    cloth = pool("ward_cloth", -2.0, .10)
    scrape = pool("ward_scrape", -4.0, .10)
    pick = lambda pile, i, sec, soft=.3: ease(pile[i % len(pile)], sec, soft)

    def cry(i: int, sec: float, semi: int = 0) -> np.ndarray:
        """빈 껍데기의 목소리: 관을 지나는 바람 두 겹이 어긋나 울고, 쇠가 떨린다."""
        return mix(sec, [(0, band(pick(pipe, i + semi, sec, .5), 70, 2600), 1.0), (.05, band(pick(pipe, i + semi + 3, sec * .85, .5), 60, 1400), .6), (.02, pick(groan, i, min(sec, .9), .4), .5)])

    make = {
        kind + "vo_idle": (5, lambda i: mix(3.0, [(0, cave(cry(i, 2.0), .3), .6), (.9, pick(tube, i, .6), .35), (1.6, pick(cloth, i, .8), .3)]), "warden", "빈 몸을 바람이 지나감"),
        kind + "vo_spot": (3, lambda i: mix(4.4, [(0, pick(lock, i, 1.0), .7), (.5, pick(slats, i, 1.2), .8), (1.1, cave(cry(i, 2.4), .35), 1.0), (2.6, pick(pole, i, .8), .8), (2.6, take(GROUND, i, -5), .7)]), "warden", "고개가 들리고 덧문이 접히고 창으로 바닥을 울림"),
        kind + "vo_attack": (6, lambda i: mix(1.5, [(0, cave(cry(i, 1.0), .25), 1.0)]), "warden", "빈 관이 짧게 욺"),
        kind + "vo_hurt": (6, lambda i: mix(1.0, [(0, pick(tube, i, .6, .15), 1.0), (.0, pick(groan, i, .5, .15), .7), (.04, pick(lock, i * 2, .5), .5)]), "warden", "속이 빈 판이 울림"),
        kind + "vo_death": (2, lambda i: mix(6.0, [(0, cave(cry(i, 1.8), .35), .8), (.5, pick(slats, i + 2, 1.2), .7), (1.7, pick(pole, i, .9), .9), (1.72, take(GROUND, i, -4), .6), (2.6, cave(cry(i + 2, 2.8), .5), .55), (3.8, pick(cloth, i, 1.0), .35), (4.5, pick(lock, i + 1, 1.2), .6)]), "warden", "창을 세우고 비켜서서 빗장을 풂"),
        kind + "attack": (4, lambda i: mix(.9, [(.04, take(SWING, i, 3), .8), (.2, pick(pole, i, .4, .15), .6), (.22, pick(lock, i, .35, .15), .4)]), "warden", "창이 스침"),
        kind + "step": (6, lambda i: mix(.7, [(0, pick(tube, i, .4, .15), .8), (.02, pick(lock, i * 3, .3, .12), .45), (.0, take(GROUND, i, 3), .25)]), "warden", "빈 쇠신이 돌을 디딤"),
        SLATS: (5, lambda i: mix(1.2, [(0, pick(slats, i, 1.0), 1.0), (.03, pick(slats, i + 4, .7), .5), (.35, pick(lock, i, .6), .5)]), "slab", "덧문 살이 와르르 펴짐"),
        BOLT: (5, lambda i: mix(.9, [(0, pick(lock, i, .8), 1.0), (.02, pick(scrape, i, .4), .3)]), "slab", "굵은 빗장이 걸림"),
        POLE: (6, lambda i: mix(1.0, [(0, pick(pole, i, .9), 1.0), (.01, pick(tube, i, .3, .15), .35)]), "slab", "창 자루가 돌바닥을 울림"),
        RIBBON: (5, lambda i: mix(.9, [(0, pick(cloth, i, .8), 1.0)]), "slab", "이름띠 망토가 펄럭임"),
        NAME: (4, lambda i: mix(2.4, [(0, take(HOLD, i, -4), .7), (.0, cave(band(pick(pipe, i * 2, 1.6, .6), 90, 1800), .4), .9), (.02, pick(tube, i, .5), .3)]), "slab", "이름돌 하나가 켜지며 욺"),
        "boss/warden_take": (4, lambda i: mix(1.4, [(0, pick(scrape, i, .5), .6), (.05, pick(pole, i + 2, .6), .8), (.25, take(SWING, i, 5), .7), (.1, take(HOLD, i, 4), .5)]), "slab", "걸이에서 창이 뽑혀 날아감"),
        "boss/warden_walk": (3, lambda i: mix(1.4, [(0, pick(cloth, i, .9), .7), (.2, pick(tube, i, .6), .6)]), "slab", "걸이 앞에 돌아섬"),
        "boss/warden_put": (3, lambda i: mix(2.2, [(0, pick(pole, i, .8), 1.0), (.05, pick(lock, i, .6), .6), (.1, take(HOLD, i, 0), .6), (.5, cave(cry(i, 1.2), .4), .3)]), "slab", "창이 제자리에 섬"),
    }
    for sid, (n, fn, like, desc) in make.items():
        base = dict(snd["enemy/warden/" + sid.split("/")[-1]] if like == "warden" else snd["boss/slab_drop"])
        base.update(files=[save("assets/audio/%s/%d.ogg" % (sid, i), fn(i)) for i in range(n)], desc="마지막 수문장 — " + desc)
        snd[sid] = base
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("구움", len(make), "가지")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
