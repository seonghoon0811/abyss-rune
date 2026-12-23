"""적 몸 소리: 쓰러짐(몸 종류마다)·움직임(갑옷·사슬·뼈·결정·기계·두루마기) (g1.3.426, 성훈 님 12-23 「몬스터 별로도 소리 추가」).

전에는 모든 적이 같은 「enemy/collapse」 하나로 쓰러졌고, 걷는 동안엔 발소리밖에 없었다.
- enemy/fall_<몸>: 쓰러져 땅에 닿는 몸. 감염자 = 마른 껍데기가 꺾이며 재가 흩어짐, 사람 = 묵직한 몸 + 장비,
  짐승 = 옆으로 쓰러지는 살덩이 + 숨 빠짐, 갑옷 = 쇠판이 와르르, 거구 = 땅이 울림, 결정 = 쩍 갈라져 쏟아짐,
  기계 = 쇠 덩이 + 멈추는 서보, 날짐승 = 날개가 퍼덕이다 툭.
- enemy/fall_heavy: 큰 몸(BIG)에 겹치는 땅 울림.
- enemy/move_<결>: 걷는 동안 가끔 — 갑옷 짤랑·사슬 끌림·뼈 달그락·결정 사각·서보 윙·옷자락.
SoundDirector.FOE_BODY / FOE_MOVE 표가 종류 → 이름을 고른다. 전부 진짜 녹음(Freesound CC0·Oculus) 위주.
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_points, hp, lp, mix, noise, pick, resample_pitch, sec
from r_world import fs_one


def _fs(group: str, rng, maxlen: float, semis: float = 0.0, thr: float = -32) -> np.ndarray:
    try:
        x = fs_one(group, rng, maxlen, semis + rng.uniform(-0.8, 0.8), thr)
    except (KeyError, IndexError, ValueError):
        return np.zeros(sec(0.2), np.float32)
    return dsp.fade(x, 0.003, min(0.2, len(x) / dsp.SR * 0.3))


def _norm(x: np.ndarray, peak: float = 0.9) -> np.ndarray:
    m = float(np.max(np.abs(x))) + 1e-9
    return (x * (peak / m)).astype(np.float32)


# ------------------------------------------------------------------ 쓰러짐

@snd("enemy/fall_husk", n=6, cat="impact", vol=-3, max=3, desc="감염자 쓰러짐: 마른 껍데기 몸이 꺾여 무너지고 재가 흩어짐")
def _f_husk(rng, i):
    body = _fs("body_fall", rng, 1.2, -2)
    bone = _fs("bone_rattle", rng, 0.6, 0) * 0.5
    dust = bp(noise(1.0, rng, "pink"), 1500, 6000) * env_points(1.0, [(0, 0), (0.05, 1), (1.0, 0)]) * 0.18
    return mix((body, 0, 1.0), (bone, 0.05, 1.0), (dust, 0.08, 1.0))


@snd("enemy/fall_flesh", n=6, cat="impact", vol=-2, max=3, desc="사람 적 쓰러짐: 묵직한 몸이 흙에 떨어지고 장비가 덜컥")
def _f_flesh(rng, i):
    body = _fs("body_fall", rng, 1.4, -1)
    gear = pick("CLOTHMvmt_", rng)[: sec(0.5)] * 0.5 if rng.random() < 0.5 else pick("METLImpt_MetalObjDrop", rng) * 0.35
    return mix((body, 0, 1.0), (dsp.fade(gear, 0.002, 0.15), 0.1, 1.0))


@snd("enemy/fall_beast", n=6, cat="impact", vol=-2, max=3, desc="짐승 쓰러짐: 옆으로 쓰러지는 살덩이 + 마지막 숨이 빠짐")
def _f_beast(rng, i):
    body = _fs("body_fall", rng, 1.4, -4)
    try:
        br = kit.seg("FSbreath_beast_", rng, -32, 0.3, 1.2)
        br = dsp.fade(resample_pitch(br, rng.uniform(-3, -1)), 0.02, 0.4) * 0.45
    except (KeyError, IndexError):
        br = np.zeros(sec(0.2), np.float32)
    return mix((body, 0, 1.0), (br, 0.25, 1.0))


@snd("enemy/fall_armor", n=6, cat="impact", vol=-2, max=3, desc="갑옷 입은 적 쓰러짐: 쇠판이 와르르 부딪치며 땅에 닿음")
def _f_armor(rng, i):
    met = _fs("metal_fall", rng, 1.6, -2)
    chain = kit.seg("CHAINMvmt_", rng, -32, 0.2, 0.8) * 0.4
    body = _fs("body_fall", rng, 1.0, -3) * 0.7
    return mix((body, 0, 1.0), (met, 0.03, 0.9), (dsp.fade(chain, 0.003, 0.2), 0.08, 1.0))


@snd("enemy/fall_big", n=5, cat="impact", vol=0, max=2, dist=40, desc="거구 쓰러짐: 돌 같은 몸이 무너져 땅이 울리고 돌 부스러기가 튐")
def _f_big(rng, i):
    body = resample_pitch(_fs("body_fall", rng, 1.6, 0), -7)
    deb = kit.debris(rng, 1.0, 1.0) * 0.5
    return mix((dsp.thump(0.9, 70, 28, 0.35), 0, 1.0), (body, 0.02, 1.0), (deb, 0.1, 1.0))


@snd("enemy/fall_crystal", n=6, cat="impact", vol=-3, max=3, desc="결정 몸 쓰러짐: 쩍 갈라지며 조각이 땅에 쏟아짐")
def _f_crystal(rng, i):
    brk = pick("GLASBrk_", rng) * 0.55
    body = _fs("body_fall", rng, 0.8, 2) * 0.6
    return mix((body, 0, 1.0), (brk, 0.04, 1.0), (kit.shard_tinkle(rng, 1.0, 10) * 0.45, 0.12, 1.0))


@snd("enemy/fall_machine", n=5, cat="impact", vol=-2, max=2, desc="고대 기계 쓰러짐: 쇠 덩이가 떨어지고 서보가 느려지며 멈춤")
def _f_machine(rng, i):
    met = _fs("metal_fall", rng, 1.8, -4)
    try:
        sv = kit.seg("MOTRSrvo_", rng, -30, 0.3, 1.2)
    except (KeyError, IndexError):
        sv = _fs("servo", rng, 1.2, 0)
    n = len(sv)
    # 서보가 멈추듯 음이 내려감: 점점 느리게 읽음
    t = np.cumsum(np.linspace(1.0, 0.35, n))
    t = t[t < n - 1]
    wind = np.interp(t, np.arange(n), sv).astype(np.float32)
    wind = dsp.fade(wind, 0.01, 0.3) * 0.5
    return mix((wind, 0, 1.0), (met, 0.25, 1.0))


@snd("enemy/fall_fly", n=5, cat="impact", vol=-4, max=3, desc="날짐승 떨어짐: 날개가 몇 번 퍼덕이다 땅에 툭")
def _f_fly(rng, i):
    w = _fs("wing_flap", rng, 0.7, 0)
    body = _fs("body_fall", rng, 0.6, 5) * 0.6
    return mix((w, 0, 0.8), (body, 0.35, 1.0))


@snd("enemy/fall_heavy", n=4, cat="impact", vol=-4, max=2, dist=45, desc="큰 몸이 쓰러질 때 겹치는 땅 울림")
def _f_heavy(rng, i):
    return mix((dsp.thump(1.2, 55, 24, 0.5), 0, 1.0), (lp(kit.debris(rng, 1.2, 1.2), 1500) * 0.4, 0.05, 1.0))


# ------------------------------------------------------------------ 움직임(걷는 동안 가끔)

@snd("enemy/move_armor", n=8, cat="cloth", vol=-9, max=3, dist=16, desc="갑옷 입은 적이 걸을 때 쇠판·사슬 갑옷 짤랑")
def _m_armor(rng, i):
    x = kit.seg("CHAINMvmt_", rng, -32, 0.2, 0.7)
    return dsp.fade(resample_pitch(x, rng.uniform(-3, 0)), 0.005, 0.15)


@snd("enemy/move_chain", n=8, cat="cloth", vol=-8, max=3, dist=16, desc="사슬을 끄는 적(노예상·사슬 노예·사슬 개): 땅에 끌리는 사슬")
def _m_chain(rng, i):
    x = _fs("chain_drag", rng, 1.0, rng.uniform(-2, 0))
    return lp(x, 7000)


@snd("enemy/move_bone", n=8, cat="cloth", vol=-10, max=3, dist=12, desc="감염자가 걸을 때 마른 뼈·껍데기가 달그락")
def _m_bone(rng, i):
    return hp(_fs("bone_rattle", rng, 0.5, rng.uniform(-2, 2)), 300)


@snd("enemy/move_crystal", n=8, cat="cloth", vol=-12, max=3, dist=12, desc="결정에 먹힌 적이 움직일 때 결정끼리 사각·짤랑")
def _m_crystal(rng, i):
    return kit.shard_tinkle(rng, 0.45, 4) * 0.7


@snd("enemy/move_machine", n=8, cat="cloth", vol=-10, max=3, dist=16, desc="고대 기계가 움직일 때 서보가 윙")
def _m_machine(rng, i):
    try:
        x = kit.seg("MOTRSrvo_", rng, -30, 0.15, 0.6)
    except (KeyError, IndexError):
        x = _fs("servo", rng, 0.6)
    return dsp.fade(resample_pitch(x, rng.uniform(-4, -1)), 0.01, 0.15)


@snd("enemy/move_robe", n=8, cat="cloth", vol=-11, max=3, dist=10, desc="두루마기·누더기 입은 적(사제·등지기)의 옷자락 스침")
def _m_robe(rng, i):
    return dsp.fade(resample_pitch(pick("CLOTHMvmt_", rng), rng.uniform(-4, -1))[: sec(0.6)], 0.01, 0.2)


@snd("enemy/move_drag", n=6, cat="cloth", vol=-10, max=3, dist=12, desc="기는 것·쓰러질 듯한 것이 몸을 땅에 끄는 소리")
def _m_drag(rng, i):
    return lp(_fs("flesh_drag", rng, 0.9, rng.uniform(-2, 0)), 5000)


# 허수아비가 「공격」 소식을 받을 때(전엔 이름이 없어 경고만 났다)
@snd("enemy/dummy/attack", n=3, cat="impact", vol=-10, max=2, dist=10, desc="연습 허수아비가 흔들리며 삐걱")
def _dummy_attack(rng, i):
    try:
        x = kit.seg("FSwood_creak_", rng, -30, 0.2, 0.8)
    except (KeyError, IndexError):
        x = pick("WOODFric_", rng)[: sec(0.6)]
    return dsp.fade(x, 0.01, 0.2)
