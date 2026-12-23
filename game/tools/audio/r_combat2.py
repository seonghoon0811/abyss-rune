"""새 무기마다 맞히는 소리 · 주인공이 무엇에 맞았는지 · 방패 막기 (g1.3.428, 성훈 님 12-23 「타격음·피격음…이런 모든 소리」).

전에는 무기가 넷(대검·검과 방패·양손도끼·쌍도끼)이어도 맞히는 소리는 대검 하나(hit/blade_*), 쇠뇌 둘도 화살 소리였고,
주인공은 무엇에 맞든 같은 「둔탁한 타격」(hero/hurt_body) 하나였다.
- hit/axe_<재질>(+_crit): 도끼 — 날이 두껍게 쪼개고 박힘(나무 쪼개는 녹음 + 낮은 쿵).
- hit/sword_<재질>(+_crit): 한손검 — 대검보다 가볍고 빠른 베기.
- hit/bolt_<재질>: 쇠뇌 살 — 화살보다 짧고 무겁게 박힘.
- hero/hurt_<claw·blade·blunt·crystal·pierce·blast>: 무엇에 맞았는지(발톱 할큄·날에 베임·둔기·결정 조각·살·터짐) — 목소리와 따로.
- hero/shield_block: 방패로 받음(쇠판 + 나무 방패 쿵).
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
import real
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec

MATS = ("flesh", "husk", "metal", "stone", "crystal", "wood")


def _axe_hit(rng, m: str, crit: bool = False) -> np.ndarray:
    body = kit.impact(rng, m, 1.3)
    chop = resample_pitch(kit.seg("WEAPAxe_", rng, -30, 0.05, 0.5), rng.uniform(-4, -1)) if rng.random() < 0.6 else resample_pitch(pick("chop", rng), -4)
    chop = dsp.fade(hp(chop, 120)[: sec(0.45)], 0.001, 0.15)
    parts = [(body, 0, 1.0), (chop, 0, 0.7), (dsp.thump(0.35, 110, 40, 0.1), 0, 0.6)]
    if crit:
        parts += [(dsp.thump(0.6, 80, 28, 0.25), 0, 0.9), (resample_pitch(pick("impactMetal_heavy", rng), -5) * 0.3, 0, 1.0),
                  (kit.ember_burst(rng, 0.4), 0.02, 0.45)]
    return mix(*parts)


def _sword_hit(rng, m: str, crit: bool = False) -> np.ndarray:
    body = kit.impact(rng, m, 0.75)
    sl = pick("knifeSlice", rng) if rng.random() < 0.5 else pick("WEAPSwrd_", rng)
    sl = dsp.fade(hp(resample_pitch(sl, rng.uniform(-1, 1.5)), 400)[: sec(0.3)], 0.001, 0.1)
    parts = [(body, 0, 1.0), (sl, 0, 0.55)]
    if crit:
        parts += [(dsp.thump(0.4, 120, 40, 0.15), 0, 0.8), (resample_pitch(pick("impactMetal_heavy", rng), -1) * 0.3, 0, 1.0)]
    return mix(*parts)


def _bolt_hit(rng, m: str) -> np.ndarray:
    thunk = resample_pitch(pick("impactWood_heavy", rng), rng.uniform(-3, -1))
    body = kit.impact(rng, m, 0.8) * 0.8
    return mix((thunk, 0, 0.9), (body, 0, 1.0), (dsp.thump(0.2, 160, 60, 0.05), 0, 0.5))


for _m in MATS:
    def _mk(m=_m):
        snd(f"hit/axe_{m}", n=10, cat="impact", max=5, pitch=0.06, desc=f"도끼(양손·쌍)가 {m} 몸을 쪼갬")(
            lambda rng, i: _axe_hit(rng, m))
        snd(f"hit/axe_{m}_crit", n=5, cat="impact", vol=3, max=3, desc=f"도끼 치명타 — {m}")(
            lambda rng, i: _axe_hit(rng, m, True))
        snd(f"hit/sword_{m}", n=10, cat="impact", max=5, pitch=0.06, desc=f"한손검이 {m} 몸을 벰")(
            lambda rng, i: _sword_hit(rng, m))
        snd(f"hit/sword_{m}_crit", n=5, cat="impact", vol=3, max=3, desc=f"한손검 치명타 — {m}")(
            lambda rng, i: _sword_hit(rng, m, True))
        snd(f"hit/bolt_{m}", n=8, cat="impact", vol=-1, max=5, pitch=0.06, desc=f"쇠뇌 살이 {m} 몸에 박힘")(
            lambda rng, i: _bolt_hit(rng, m))
    _mk()


# ------------------------------------------------------------------ 주인공이 무엇에 맞았나

def _cloth_hit(rng) -> np.ndarray:
    return mix((resample_pitch(pick("impactPunch_medium", rng), -3) * 0.7, 0, 1.0), (pick("cloth", rng) * 0.4, 0, 1.0))


@snd("hero/hurt_claw", n=8, cat="impact", vol=4, max=2, pos=False, desc="짐승·감염자 발톱에 할퀴임: 가죽이 찢기듯 긁힘 + 둔탁")
def _h_claw(rng, i):
    scr = pick("WEAPKnif_KnifeScrape", rng) if rng.random() < 0.5 else pick("knifeSlice", rng)
    scr = dsp.fade(bp(resample_pitch(scr, rng.uniform(-6, -3)), 500, 6000)[: sec(0.3)], 0.002, 0.1)
    return mix((_cloth_hit(rng), 0, 1.0), (scr, 0.0, 0.6), (pick("cloth", rng) * 0.4, 0.04, 1.0))


@snd("hero/hurt_blade", n=8, cat="impact", vol=4, max=2, pos=False, desc="사람 적의 날붙이에 베임: 짧은 쇠 스침 + 가죽 위 타격")
def _h_blade(rng, i):
    sl = dsp.fade(hp(resample_pitch(pick("WEAPSwrd_", rng), rng.uniform(-2, 0)), 500)[: sec(0.25)], 0.001, 0.08)
    return mix((_cloth_hit(rng), 0, 1.0), (sl, 0, 0.5))


@snd("hero/hurt_blunt", n=8, cat="impact", vol=5, max=2, pos=False, desc="거구·기계·둔기에 얻어맞음: 무겁고 낮은 쿵 + 숨이 밀림")
def _h_blunt(rng, i):
    return mix((resample_pitch(pick("FGHTImpt_PunchHard", rng), -5), 0, 1.0), (dsp.thump(0.45, 90, 32, 0.14), 0, 0.9),
               (pick("cloth", rng) * 0.4, 0, 1.0))


@snd("hero/hurt_crystal", n=8, cat="impact", vol=3, max=2, pos=False, desc="결정 몸·결정 조각에 맞음: 유리 같은 깨짐 + 타격")
def _h_crystal(rng, i):
    return mix((_cloth_hit(rng), 0, 1.0), (kit.shard_tinkle(rng, 0.4, 5) * 0.6, 0, 1.0), (pick("GLASImpt_", rng)[: sec(0.3)] * 0.3, 0, 1.0))


@snd("hero/hurt_pierce", n=8, cat="impact", vol=3, max=2, pos=False, desc="살·탄에 맞음: 짧게 박히는 퍽 + 깃 떨림")
def _h_pierce(rng, i):
    thunk = resample_pitch(pick("impactSoft_medium", rng), rng.uniform(-3, 0))
    quiver = real.twang(rng.uniform(150, 210), 0.2, rng, 0.05) * osc(30, 0.2) * 0.12
    return mix((thunk, 0, 1.0), (_cloth_hit(rng) * 0.6, 0, 1.0), (quiver, 0.01, 1.0))


@snd("hero/hurt_blast", n=6, cat="impact", vol=4, max=2, pos=False, desc="터짐·장판에 휩쓸림: 몸이 밀리는 바람 + 흙·재 튐 + 둔탁")
def _h_blast(rng, i):
    gust = kit.whoosh(0.4, rng, 2500, 300, 0.6, q=1.5) * 0.5
    grit = bp(noise(0.5, rng, "pink"), 1500, 7000) * env_exp(0.5, 0.12) * 0.25
    return mix((_cloth_hit(rng), 0, 1.0), (gust, 0, 1.0), (grit, 0.02, 1.0))


@snd("hero/shield_block", n=8, cat="impact", vol=2, max=2, desc="방패로 받음: 쇠 테 두른 나무 방패에 쿵 + 쇠 울림")
def _shield_block(rng, i):
    wood = resample_pitch(pick("impactWood_heavy", rng), rng.uniform(-4, -2))
    ring = resample_pitch(pick("impactMetal_heavy", rng), rng.uniform(-3, 0)) * 0.45
    return mix((wood, 0, 1.0), (ring, 0, 1.0), (dsp.thump(0.3, 120, 45, 0.08), 0, 0.6))
