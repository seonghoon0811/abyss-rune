"""꺼진 등불 수도원(PR #15) 보스 오르엔 기술 6 · 네임드 13명 기술 43 · 적 룬 예고(어긋난 음이 끊기면 피함) (g1.3.196).

원칙(r_enemy와 같음): 성당 종·성가 금지. 수도원은 「등불을 지키던 일꾼들이 굳은 곳」이라 소리 재료는
일하던 물건(맷돌·솥·국자·장부 낱장·장대·묘석·고리등·심지·재·정)과 등불(유리·심지·불꽃)에서 온다.
진짜 녹음(Oculus·Kenney·Freesound CC0)을 주로 쓰고, 합성은 룬의 어긋난 음과 땅 울림에만.
적 쪽 룬은 늘 반음 어긋난 음정(주인공 룬빛 5음계와 구별) — 「적의 룬은 어긋난 음을 낸다」(소리 기획서 12).
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec


def fs(group: str, rng, maxlen: float = 2.0, semis: float = 0.0, thr: float = -30) -> np.ndarray:
    x = kit.seg(f"FS{group}_", rng, thr, 0.06, maxlen)
    return resample_pitch(x, semis) if semis else x


def swing(rng, heavy: float = 1.0) -> np.ndarray:
    """무거운 물건 휘두름: 진짜 휘두름 녹음 + 바람."""
    try:
        r = fs("rope_swish", rng, 0.6, rng.uniform(-6, -3) * heavy)
    except KeyError:
        r = np.zeros(sec(0.3), np.float32)
    return mix((kit.whoosh(0.45, rng, 120, 1300, 0.5, weight=2.2 + heavy), 0, 1.0), (r * 0.5, 0.05, 1.0))


def off_rune(rng, dur: float = 1.2, base: int = 62) -> np.ndarray:
    """적 쪽 룬: 50센트(반의 반음) 어긋난 두 음이 맥놀이(유리 녹음 바탕) — 시트 13 룬_규칙 「적 = 50센트 어긋난 음」."""
    a = kit.glass_hum(dur, rng, dsp.mtof(base), 0.4)
    b = kit.glass_hum(dur, rng, dsp.mtof(base + 0.5), 0.6)
    return (a + b) * 0.5 * env_points(dur, [(0, 0), (0.15, 1), (dur * 0.8, 0.9), (dur, 0)])


def lamp_glass(rng, semis: float = 0.0) -> np.ndarray:
    return resample_pitch(pick("GLASImpt_", rng), semis + rng.uniform(-1, 1))


def flame(rng, dur: float = 0.8) -> np.ndarray:
    try:
        x = fs("fire_whoosh", rng, dur + 0.3)
        return dsp.fade(dsp.pad(x, sec(dur))[: sec(dur)], 0.005, dur * 0.4)
    except KeyError:
        return kit.fire_whoosh(rng, dur, 0.12)


def ash_puff(rng, dur: float = 0.6) -> np.ndarray:
    """식은 재가 확 일어남: 마른 쓸림 + 낮은 훅."""
    sand = bp(noise(dur, rng, "pink"), 600, 5000) * env_points(dur, [(0, 0), (0.04, 1), (dur, 0)]) ** 1.6
    return mix((sand, 0, 0.7), (lp(noise(dur, rng, "brown"), 160) * env_exp(dur, 0.15), 0, 0.7),
               (kit.debris(rng, dur, 0.3) * 0.3, 0.02, 1.0))


def thud(rng, size: float = 1.0) -> np.ndarray:
    return kit.ground_slam(rng, size)


def rocks(rng, maxlen: float = 1.6) -> np.ndarray:
    try:
        return fs("rockfall", rng, maxlen, rng.uniform(-3, 0))
    except KeyError:
        return kit.debris(rng, maxlen, 1.0)


def grunt(rng, semis: float = -3) -> np.ndarray:
    return kit.creature_vox(rng, "CREAHmn_OgreEffort", semis=semis, grit=0.25, maxlen=1.2)


def B(id_, desc, n=2, vol=0, dist=44):
    return snd(f"boss/move_{id_}", n=n, cat="boss", vol=vol, max=1, dist=dist, desc=desc)


# ================================================================== 보스 오르엔(등불을 든 수도원장)

@B("lamp_sweep", "오르엔 등불 휘두르기 셋: 사슬에 매단 큰 등이 크게 돌며 유리·사슬 울림, 마지막이 가장 무거움", n=3)
def _lamp_sweep(rng, i):
    parts = []
    for k, t in enumerate((0.0, 0.55, 1.2)):
        h = 1.0 + 0.4 * (k == 2)
        parts += [(swing(rng, h), t, 1.0), (kit.chain_rattle(rng, 0.5) * 0.5, t, 1.0), (lamp_glass(rng, -5) * 0.3, t + 0.2, 1.0)]
    return mix(*parts)


@B("ash_wave", "재 물결: 등을 바닥에 쓸자 식은 재가 다섯 갈래로 솟음(재 훅 다섯 + 낮은 울림)", vol=1)
def _ash_wave(rng, i):
    parts = [(kit.stone_scrape(rng, 0.7, -8) * 0.5, 0, 1.0)]
    for k in range(5):
        parts.append((ash_puff(rng, 0.7), 0.6 + k * 0.07, 0.9))
    parts.append((dsp.thump(1.2, 60, 25, 0.4), 0.6, 0.8))
    return mix(*parts)


@B("lamp_slam", "등불 내리찍기: 큰 등을 들어 땅에 박음 → 유리 깨짐 + 불이 바닥에 번져 탐", vol=2)
def _lamp_slam(rng, i):
    return mix((grunt(rng, -4) * 0.6, 0, 1.0), (swing(rng, 1.4), 0.4, 1.0), (thud(rng, 1.4), 0.95, 1.0),
               (pick("GLASBrk_", rng) * 0.7, 0.97, 1.0), (flame(rng, 1.4), 1.05, 0.9))


@B("rune_reap", "룬 거두기: 둘레의 룬빛을 빨아들이는 어긋난 음이 차오름 → 바깥 고리로 터지고 → 안으로 닫힘", vol=2, dist=60)
def _rune_reap(rng, i):
    d = 2.6
    rise = off_rune(rng, 1.3, 61) * env_points(1.3, [(0, 0.2), (1.2, 1), (1.3, 0)])
    rev = kit.whoosh(1.2, rng, 200, 3000, 0.95, weight=1.5)
    return mix((rise, 0, 1.0), (rev, 0.1, 0.6), (dsp.thump(d, 70, 25, 0.5), 1.3, 1.0), (kit.shard_tinkle(rng, 0.9, 6) * 0.5, 1.3, 1.0),
               (lp(off_rune(rng, 0.9, 49), 1200), 2.3, 0.9), (dsp.thump(0.8, 90, 30, 0.3), 2.4, 0.9))


@B("wick_turn", "도는 심지 빛(2단계): 등 속 심지가 돌며 빛줄기 넷이 쓸고 지나감(불꽃 쉭 + 어긋난 맥놀이)", vol=1)
def _wick_turn(rng, i):
    parts = [(flame(rng, 0.6), 0, 1.0), (off_rune(rng, 2.6, 63) * 0.6, 0.2, 1.0)]
    for k in range(4):
        parts.append((kit.whoosh(0.5, rng, 400, 3500, 0.5, weight=1.2), 0.9 + k * 0.28, 0.8))
    return mix(*parts)


@B("lights_out", "등불 끄기(2단계): 모든 불이 한꺼번에 숨을 빼앗기듯 꺼짐 → 정적 → 어둠 속에서 등불 껍데기가 일어남", vol=2, dist=70)
def _lights_out(rng, i):
    try:
        blow = fs("match", rng, 1.0, -3)
    except KeyError:
        blow = bp(noise(0.5, rng), 500, 4000) * env_exp(0.5, 0.1)
    inhale = kit.whoosh(0.9, rng, 300, 2500, 0.95, weight=1.0)[::-1].copy()
    return mix((inhale, 0, 0.8), (blow * 0.8, 0.85, 1.0), (lp(noise(0.4, rng, "brown"), 120) * env_exp(0.4, 0.1), 0.9, 0.8),
               (kit.creature_vox(rng, "VOXMale_GroanCreepy", semis=-5, hollow=0.8, maxlen=1.5) * 0.6, 1.6, 1.0),
               (kit.stone_scrape(rng, 0.6, -6) * 0.4, 1.7, 1.0))


# ================================================================== 네임드 13명(일하던 물건이 곧 기술)

N = {}


def nm(id_, desc, n=2, vol=0):
    def deco(fn):
        N[id_] = desc
        return B(id_, desc, n=n, vol=vol, dist=40)(fn)
    return deco


@nm("nm_swing2", "네임드 두 번 휘두르기(일하던 물건 그대로)", n=3)
def _nm_swing2(rng, i):
    return mix((swing(rng, 1.0), 0, 1.0), (swing(rng, 1.2), 0.5, 1.0))


# 도르(맷돌)
@nm("mill_roll", "도르 맷돌 굴리기: 돌 굴러가는 갈림 + 쿵 넷")
def _mill_roll(rng, i):
    try:
        g = fs("grind", rng, 3.0, -5)
    except KeyError:
        g = kit.stone_scrape(rng, 2.5, -8)
    parts = [(dsp.fade(dsp.pad(g, sec(2.8))[: sec(2.8)], 0.05, 0.4) * 0.8, 0, 1.0)]
    parts += [(dsp.thump(0.5, 70, 30, 0.2), 0.4 + k * 0.6, 0.8) for k in range(4)]
    return mix(*parts)


@nm("mill_drop", "도르 맷돌 찧기: 들어 올려 내려찍음 → 땅 고리 울림", vol=1)
def _mill_drop(rng, i):
    return mix((grunt(rng, -5) * 0.6, 0, 1.0), (thud(rng, 1.3), 0.8, 1.0), (kit.stone_scrape(rng, 0.5, -10) * 0.4, 0.82, 1.0),
               (dsp.thump(1.0, 55, 22, 0.6), 1.4, 0.8))


# 부스(솥)
@nm("ladle_splash", "부스 끓는 재 끼얹기: 국자로 퍼서 세 번 뿌림(질척한 철퍽 + 지글)")
def _ladle(rng, i):
    parts = []
    for k in range(3):
        try:
            s = fs("splash", rng, 0.8, -4)
        except KeyError:
            s = pick("WATRPlmb_", rng)[: sec(0.5)]
        parts += [(kit.whoosh(0.3, rng, 300, 2000, 0.5), k * 0.45, 0.6), (lp(s, 3000) * 0.8, k * 0.45 + 0.2, 1.0),
                  (dsp.crackle(0.6, rng, 40) * 0.4, k * 0.45 + 0.25, 1.0)]
    return mix(*parts)


@nm("pot_spin", "부스 솥 휘두르기: 무쇠 솥이 셋 돌며 웅웅 울림")
def _pot_spin(rng, i):
    parts = []
    for k in range(3):
        parts += [(swing(rng, 1.3), k * 0.55, 1.0), (resample_pitch(pick("impactPlate_heavy", rng), -10) * 0.3, k * 0.55 + 0.3, 1.0)]
    return mix(*parts)


# 미온(장부)
@nm("tally", "미온 숫자 세기: 마른 목소리로 하나·둘·셋·넷 세듯 땅이 넷 터짐(낱장 넘김 + 재 훅)")
def _tally(rng, i):
    parts = []
    for k in range(4):
        try:
            p = fs("paper", rng, 0.4)
        except KeyError:
            p = pick("PAPRHndl_", rng)[: sec(0.3)]
        parts += [(p * 0.6, k * 0.6, 1.0), (ash_puff(rng, 0.5), k * 0.6 + 0.4, 0.8),
                  (lp(kit.seg("VOXWhsp_WhispersCreepy_OS", rng, -30, 0.1, 0.4), 2500) * 0.4, k * 0.6, 1.0)]
    return mix(*parts)


@nm("page_fan", "미온 낱장 부채: 장부를 찢어 날림 — 종이 펄럭 넷이 날아감")
def _page_fan(rng, i):
    parts = [(pick("PAPRHndl_", rng)[: sec(0.5)] * 0.6, 0, 1.0)]
    for k in range(4):
        try:
            p = fs("paper", rng, 0.5, 2)
        except KeyError:
            p = kit.whoosh(0.3, rng, 1000, 6000, 0.4)
        parts += [(p * 0.5, 0.5 + k * 0.08, 1.0), (kit.whoosh(0.35, rng, 1500, 7000, 0.4, weight=0.6), 0.55 + k * 0.08, 0.6)]
    return mix(*parts)


@nm("step_back", "미온 물러서며 긋기: 발 끌며 뒤로 사라졌다가 날카롭게 그음")
def _step_back(rng, i):
    return mix((kit.whoosh(0.5, rng, 300, 2500, 0.95, weight=1.0)[::-1].copy() * 0.6, 0, 1.0),
               (pick("FEETHmn_ShoeDirtLand", rng) * 0.5, 0.1, 1.0), (kit.whoosh(0.25, rng, 800, 5000, 0.3, ring=0.6), 0.6, 1.0))


# 카즈(담 넘던 자)
@nm("pounce", "카즈 덮치기: 낮게 웅크린 숨 → 뛰어 덮침")
def _pounce(rng, i):
    return mix((lp(kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.2, 0.6), 2500) * 0.6, 0, 1.0),
               (kit.whoosh(0.4, rng, 200, 1800, 0.6, weight=2.0), 0.4, 1.0), (kit.impact(rng, "flesh", 1.3), 0.8, 1.0),
               (kit.creature_vox(rng, "VOXScrm_MaleScream", semis=-4, grit=0.4, maxlen=0.6) * 0.5, 0.45, 1.0))


@nm("pounce_on", "카즈 이어 덮치기: 덮치고 바로 갈고리로 할큄")
def _pounce_on(rng, i):
    return mix((kit.whoosh(0.4, rng, 200, 1800, 0.6, weight=2.0), 0, 1.0), (kit.impact(rng, "flesh", 1.2), 0.45, 1.0),
               (kit.whoosh(0.25, rng, 900, 5000, 0.4, ring=0.8), 0.9, 1.0), (resample_pitch(pick("metalLatch", rng), -2) * 0.4, 1.0, 1.0))


@nm("hook_rake", "카즈 갈고리 긁기 셋: 쇠갈고리가 돌바닥을 긁고 지나감")
def _hook_rake(rng, i):
    parts = []
    for k in range(3):
        parts += [(kit.whoosh(0.25, rng, 900, 5000, 0.4, ring=0.8), k * 0.35, 1.0),
                  (resample_pitch(pick("METLFric_ScratchCreepy_", rng)[: sec(0.4)], rng.uniform(-2, 1)) * 0.5, k * 0.35 + 0.1, 1.0)]
    return mix(*parts)


# 오단(까마귀 먹이는 자)
@nm("pole_sweep", "오단 장대 후리기: 긴 나무 장대가 낮게 쓸림")
def _pole_sweep(rng, i):
    return mix((swing(rng, 0.8), 0, 1.0), (resample_pitch(pick("impactWood_heavy", rng), -4) * 0.5, 0.4, 1.0))


@nm("crow_call", "오단 까마귀 부르기: 휘파람 같은 쉰 소리 → 까마귀 떼가 날아듦")
def _crow_call(rng, i):
    from r_world import crow_caw
    parts = [(kit.creature_vox(rng, "VOXMale_GroanCreepy", semis=2, maxlen=0.8) * 0.5, 0, 1.0)]
    for k in range(4):
        try:
            w = fs("flutter", rng, 0.8)
        except KeyError:
            w = np.zeros(sec(0.2), np.float32)
        parts += [(w * 0.5, 0.5 + k * 0.2, 1.0), (crow_caw(rng) * 0.6, 0.6 + k * 0.25, 1.0)]
    return mix(*parts)


@nm("feather_rain", "오단 깃 떨구기: 머리 위 날갯짓 → 깃 섞인 오물이 넷 떨어짐")
def _feather_rain(rng, i):
    parts = []
    for k in range(4):
        try:
            w = fs("flutter", rng, 0.6)
        except KeyError:
            w = np.zeros(sec(0.2), np.float32)
        parts += [(w * 0.5, k * 0.3, 1.0), (ash_puff(rng, 0.4) * 0.8, k * 0.3 + 0.9, 1.0)]
    return mix(*parts)


# 벤(묘지기)
@nm("grave_row", "벤 묘비 줄 세우기: 묘석이 차례로 땅에서 솟음(돌 끌림 + 쿵 넷)")
def _grave_row(rng, i):
    parts = []
    for k in range(4):
        parts += [(kit.stone_scrape(rng, 0.4, -8) * 0.5, k * 0.25, 1.0), (dsp.thump(0.5, 80, 30, 0.2), k * 0.25 + 0.3, 0.9)]
    parts.append((rocks(rng, 1.2) * 0.4, 0.4, 1.0))
    return mix(*parts)


@nm("grave_wake", "벤 묻힌 이 깨우기: 삽으로 땅을 두드림 → 흙 속 긁는 소리 + 신음")
def _grave_wake(rng, i):
    return mix((resample_pitch(pick("impactMining", rng), -2) * 0.7, 0, 1.0), (resample_pitch(pick("impactMining", rng), -3) * 0.6, 0.35, 1.0),
               (kit.stone_scrape(rng, 0.9, -10) * 0.4, 0.6, 1.0),
               (kit.creature_vox(rng, "VOXMale_GroanCreepy", semis=-4, hollow=0.8, maxlen=1.5) * 0.6, 0.9, 1.0))


@nm("stone_toss", "벤 묘석 던지기: 들어 올리는 힘 → 날아감 → 깨지며 둘레로 튐", vol=1)
def _stone_toss(rng, i):
    return mix((grunt(rng, -3) * 0.6, 0, 1.0), (kit.whoosh(0.6, rng, 150, 1200, 0.5, weight=2.5), 0.4, 1.0),
               (thud(rng, 1.1), 1.0, 1.0), (rocks(rng, 1.0) * 0.6, 1.05, 1.0))


# 하겐(고리등)
@nm("ring_throw", "하겐 고리등 던지기: 쇠고리 등 넷이 휘휘 날아가 떨어지며 쨍")
def _ring_throw(rng, i):
    parts = []
    for k in range(4):
        parts += [(kit.whoosh(0.5, rng, 600, 3500, 0.5, weight=1.0, ring=0.9), k * 0.3, 0.9),
                  (resample_pitch(pick("impactPlate_light", rng), rng.uniform(-6, -2)) * 0.6, k * 0.3 + 0.55, 1.0),
                  (lamp_glass(rng, -2) * 0.25, k * 0.3 + 0.57, 1.0)]
    return mix(*parts)


@nm("ring_dance", "하겐 고리 춤: 고리등 돌리며 맴돌다 내려찍고 다시 던짐")
def _ring_dance(rng, i):
    parts = [(kit.chain_rattle(rng, 0.9) * 0.5, 0, 1.0)]
    parts += [(kit.whoosh(0.4, rng, 500, 3000, 0.5, ring=0.9), k * 0.3, 0.8) for k in range(3)]
    parts += [(thud(rng, 0.9), 1.1, 1.0), (resample_pitch(pick("impactPlate_light", rng), -4) * 0.6, 1.9, 1.0)]
    return mix(*parts)


# 유리에(심지)
@nm("wick_net", "유리에 심지 그물: 불붙은 심지 줄 셋이 쉭쉭 그물처럼 펼쳐짐")
def _wick_net(rng, i):
    parts = []
    for k in range(3):
        parts += [(kit.whoosh(0.4, rng, 1200, 6000, 0.4, weight=0.6), k * 0.25, 0.9), (flame(rng, 0.5) * 0.5, k * 0.25 + 0.1, 1.0)]
    return mix(*parts)


@nm("wick_pull", "유리에 심지 당기기: 줄이 팽팽해지며 끌어당김")
def _wick_pull(rng, i):
    try:
        r = fs("rope_swish", rng, 0.5)
    except KeyError:
        r = kit.whoosh(0.3, rng, 800, 4000, 0.4)
    return mix((r * 0.7, 0, 1.0), (kit.whoosh(0.6, rng, 300, 2000, 0.9, weight=1.0)[::-1].copy() * 0.6, 0.2, 1.0),
               (flame(rng, 0.4) * 0.4, 0.3, 1.0))


@nm("wick_knot", "유리에 매듭 풀기: 매듭이 풀리며 불이 확 일고 둘레로 퍼짐")
def _wick_knot(rng, i):
    return mix((kit.chain_rattle(rng, 0.4) * 0.3, 0, 1.0), (flame(rng, 1.0), 0.5, 1.0), (dsp.thump(0.8, 90, 30, 0.3), 0.55, 0.8))


def _hits(mid: str) -> list:
    """balance(또는 BAL_JSON) named·boss moves의 판정 [(t, fx)] — 같은 때는 하나로."""
    import json, os
    p = os.environ.get("BAL_JSON") or os.path.join(os.path.dirname(__file__), "..", "..", "data", "balance.json")
    b = json.load(open(p, encoding="utf-8"))
    m = b["named"]["moves"].get(mid) or b.get("boss", {}).get("moves", {}).get(mid, {})
    return sorted({round(float(x["t"]), 2): str(x.get("fx", "")) for x in m.get("strikes", [])}.items())


@nm("wick_burn", "유리에 타들어 가는 심지: 성냥 → 심지를 따라 불이 여섯 번 이어 붙음 → 끝에서 확 터짐(판정 박자)")
def _wick_burn(rng, i):
    try:
        m = fs("match", rng, 0.6)
    except KeyError:
        m = np.zeros(sec(0.2), np.float32)
    h = _hits("wick_burn")
    parts = [(m * 0.6, max(0.0, h[0][0] - 0.45), 1.0), (dsp.crackle(h[-1][0] - h[0][0] + 0.4, rng, 25) * 0.4, h[0][0] - 0.1, 1.0)]
    for t, fx in h[:-1]:
        parts.append((kit.ember_burst(rng, 0.35), t, 0.6))
    parts += [(kit.fire_whoosh(rng, 0.7, 0.05), h[-1][0] - 0.05, 0.9), (kit.ember_burst(rng, 0.8), h[-1][0], 1.0)]
    return mix(*parts)


# 이레(난간의 파수)
@nm("beam_sweep", "이레 등불 빛 훑기: 등 덮개를 열자 빛줄기 넷이 어긋난 음으로 쓸어감")
def _beam_sweep(rng, i):
    parts = [(resample_pitch(pick("metalLatch", rng), -1) * 0.5, 0, 1.0), (off_rune(rng, 2.0, 66) * 0.5, 0.2, 1.0)]
    parts += [(kit.whoosh(0.45, rng, 600, 4500, 0.5, weight=0.8), 0.5 + k * 0.32, 0.7) for k in range(4)]
    return mix(*parts)


@nm("light_step", "이레 빛 건너뛰기: 빛 속으로 사라졌다 다른 곳에 나타나 벰")
def _light_step(rng, i):
    return mix((lamp_glass(rng, 5) * 0.4, 0, 1.0), (kit.whoosh(0.5, rng, 400, 3000, 0.95, weight=1.0)[::-1].copy() * 0.6, 0, 1.0),
               (off_rune(rng, 0.5, 68) * 0.5, 0.5, 1.0), (kit.whoosh(0.3, rng, 600, 4000, 0.4, ring=0.6), 0.75, 1.0))


@nm("lamp_flash", "이레 눈먼 빛: 등이 번쩍 — 높은 유리 울림 고리 + 귀 먹먹함", vol=1)
def _lamp_flash(rng, i):
    d = 1.6
    ring = off_rune(rng, d, 74) * env_exp(d, 0.5)
    return mix((flame(rng, 0.5) * 0.6, 0, 1.0), (ring, 0.1, 1.0), (lp(noise(d, rng, "pink"), 300) * env_exp(d, 0.4) * 0.4, 0.1, 1.0))


# 모르테(재 빚는 자)
@nm("ash_mold", "모르테 재 사람 빚기: 젖은 재를 주무르는 소리 → 재 사람이 일어남")
def _ash_mold(rng, i):
    try:
        s = fs("splash", rng, 0.5, -8)
    except KeyError:
        s = np.zeros(sec(0.2), np.float32)
    return mix((lp(s, 1500) * 0.6, 0, 1.0), (lp(s, 1500) * 0.5, 0.3, 1.0), (ash_puff(rng, 0.8), 0.6, 1.0),
               (kit.creature_vox(rng, "VOXMale_GroanCreepy", semis=-3, hollow=0.9, maxlen=1.2) * 0.5, 0.9, 1.0))


@nm("ash_pool", "모르테 식은 재 웅덩이: 땅 넷이 재로 꺼지며 푸석 가라앉음")
def _ash_pool(rng, i):
    return mix(*[(ash_puff(rng, 0.7) * 0.9, k * 0.3, 1.0) for k in range(4)], (lp(noise(1.8, rng, "brown"), 100) * env_exp(1.8, 0.8) * 0.4, 0, 1.0))


@nm("ash_wall", "모르테 재 벽: 재가 줄지어 솟아 벽이 됨(차례로 일어나는 마른 쓸림)")
def _ash_wall(rng, i):
    return mix(*[(ash_puff(rng, 0.6), k * 0.18, 1.0) for k in range(4)], (kit.stone_scrape(rng, 0.8, -9) * 0.3, 0.1, 1.0))


# 불씨를 삼킨 자
@nm("ember_breath", "불씨 토하기: 그르렁 들이쉼 → 불길을 길게 토함", vol=1)
def _ember_breath(rng, i):
    try:
        br = fs("breath_beast", rng, 1.0, -2)
    except KeyError:
        br = kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.2, 1.0)
    try:
        fire = fs("fire_big", rng, 2.0)
    except KeyError:
        fire = kit.fire_whoosh(rng, 2.0, 0.2)
    fire = dsp.fade(dsp.pad(fire, sec(1.8))[: sec(1.8)], 0.05, 0.5)
    return mix((br * 0.6, 0, 1.0), (flame(rng, 0.6), 0.8, 1.0), (fire * 0.8, 0.85, 1.0))


@nm("ember_steps", "타는 걸음: 몸을 던져 내달림 → 무거운 발이 디딜 때마다 불이 이어 붙음(판정 박자)")
def _ember_steps(rng, i):
    h = _hits("ember_steps")
    parts = [(kit.whoosh(0.6, rng, 150, 1200, 0.5, weight=2.5), max(0.0, h[0][0] - 0.45), 0.8)]
    for t, fx in h:
        if fx == "flare":
            parts += [(resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -7), t - 0.02, 1.0), (kit.ember_burst(rng, 0.5), t, 0.8)]
    return mix(*parts)


@nm("ember_rain", "불티 비: 하늘로 불씨를 뿌림 → 넷이 쉭 떨어져 지글", vol=1)
def _ember_rain(rng, i):
    parts = [(flame(rng, 0.8), 0, 1.0)]
    for k in range(4):
        parts += [(kit.whoosh(0.35, rng, 1500, 6000, 0.7, weight=0.5), 1.0 + k * 0.3, 0.7), (kit.ember_burst(rng, 0.5), 1.3 + k * 0.3, 0.9)]
    return mix(*parts)


@nm("ember_core", "불씨 맥동: 몸속 불씨가 세 번 고동 → 불 고리로 터짐(판정 박자)", vol=2)
def _ember_core(rng, i):
    h = _hits("ember_core")
    beats = [t for t, fx in h if fx != "flare"]
    burst = [t for t, fx in h if fx == "flare"] or [h[-1][0]]
    parts = [(dsp.thump(0.6, 50, 25, 0.3) * (0.6 + 0.2 * k), t, 1.0) for k, t in enumerate(beats)]
    parts += [(dsp.crackle(burst[0] - beats[0] + 0.3, rng, 30) * 0.4, beats[0] - 0.2, 1.0), (flame(rng, 1.2), burst[0] - 0.1, 1.0), (thud(rng, 1.0) * 0.7, burst[0], 1.0)]
    return mix(*parts)


# 무그(돌 깎던 자)
@nm("chisel3", "무그 정질 세 번: 큰 정을 돌에 박는 쇠·돌 울림 셋")
def _chisel3(rng, i):
    parts = []
    for k in range(3):
        parts += [(pick("METLImpt_HammerAnvil_OS", rng) * 0.6, k * 0.7, 1.0), (resample_pitch(pick("impactMining", rng), -3) * 0.8, k * 0.7, 1.0),
                  (rocks(rng, 0.5) * 0.3, k * 0.7 + 0.05, 1.0)]
    return mix(*parts)


@nm("boulder", "무그 바위 던지기: 바위를 떼어 들고 → 던져 떨어지며 부서짐", vol=1)
def _boulder(rng, i):
    return mix((kit.stone_scrape(rng, 0.6, -10) * 0.6, 0, 1.0), (grunt(rng, -5) * 0.6, 0.3, 1.0),
               (kit.whoosh(0.7, rng, 100, 900, 0.5, weight=3), 0.8, 1.0), (thud(rng, 1.5), 1.5, 1.0), (rocks(rng, 1.4) * 0.7, 1.55, 1.0))


@nm("grain_split", "무그 돌결 가르기: 땅이 돌결 따라 넷으로 쩍쩍 갈라짐")
def _grain_split(rng, i):
    parts = []
    for k in range(4):
        parts += [(resample_pitch(pick("impactMining", rng), -6) * 0.8, 0.4 + k * 0.2, 1.0), (kit.stone_scrape(rng, 0.4, -6) * 0.4, 0.4 + k * 0.2, 1.0)]
    parts.append((dsp.thump(1.4, 60, 25, 0.5), 0.4, 0.8))
    return mix(*parts)


@nm("stone_ring", "무그 돌 울타리: 둘레로 돌기둥 넷이 솟아 막음")
def _stone_ring(rng, i):
    parts = []
    for k in range(4):
        parts += [(kit.stone_scrape(rng, 0.5, -9) * 0.6, k * 0.35, 1.0), (dsp.thump(0.6, 75, 28, 0.25), k * 0.35 + 0.35, 1.0)]
    return mix(*parts)


@nm("quarry_fall", "무그 채석장 무너짐: 위에서 돌무더기가 넷 쏟아짐", vol=2)
def _quarry_fall(rng, i):
    parts = [(resample_pitch(pick("WOODFric_CreaksCreepy_OS", rng)[: sec(0.8)], -4) * 0.4, 0, 1.0)]
    for k in range(4):
        parts += [(rocks(rng, 1.4) * 0.8, 0.7 + k * 0.4, 1.0), (dsp.thump(0.8, 60, 25, 0.35), 0.75 + k * 0.4, 0.9)]
    return mix(*parts)


# 우리 스물여섯(한 몸이 된 스물여섯)
def many_voices(rng, n=6, semis=-3, dur=1.4):
    parts = []
    for k in range(n):
        v = kit.creature_vox(rng, "VOXMale_GroanCreepy" if k % 2 else "VOXFem_GroanCreepy", semis=semis + rng.uniform(-2, 2),
                             hollow=0.6, maxlen=dur)
        parts.append((v * 0.35, rng.uniform(0, 0.25), 1.0))
    return mix(*parts)


@nm("many_hands", "스물여섯 여러 손: 손 여럿이 넷으로 뻗어 할큄(겹친 신음 + 할큄)")
def _many_hands(rng, i):
    parts = [(many_voices(rng, 5, -2, 1.0), 0, 0.8)]
    parts += [(kit.whoosh(0.3, rng, 600, 4000, 0.5, ring=0.4), 0.5 + k * 0.2, 0.9) for k in range(4)]
    return mix(*parts)


@nm("chorus", "스물여섯 같은 걸음: 발 여럿이 한 박자로 넷 구름(땅 울림)")
def _chorus(rng, i):
    parts = []
    for k in range(4):
        for j in range(5):
            parts.append((resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), rng.uniform(-6, -2)) * 0.35, k * 0.6 + rng.uniform(0, 0.04), 1.0))
        parts.append((dsp.thump(0.5, 65, 28, 0.2), k * 0.6, 0.9))
    return mix(*parts)


@nm("name_call", "스물여섯 이름 부르기: 여러 목소리가 한 이름을 웅얼대듯 부름 → 굳은 일꾼이 깨어남", vol=1)
def _name_call(rng, i):
    try:
        cw = lp(fs("whisper_crowd", rng, 2.0, -3), 2500)
    except KeyError:
        cw = np.zeros(sec(0.5), np.float32)
    return mix((many_voices(rng, 6, -4, 1.6), 0, 1.0), (cw * 0.4, 0, 1.0), (kit.stone_scrape(rng, 0.6, -8) * 0.4, 1.3, 1.0))


@nm("hush", "스물여섯 숨죽임: 모든 소리가 빨려들듯 사라짐 → 낮은 고리 울림")
def _hush(rng, i):
    inhale = kit.whoosh(1.2, rng, 200, 3000, 0.95, weight=1.2)[::-1].copy()
    return mix((inhale, 0, 0.8), (many_voices(rng, 4, -3, 0.8)[::-1].copy() * 0.6, 0.2, 1.0), (dsp.thump(1.2, 55, 22, 0.5), 1.4, 1.0),
               (off_rune(rng, 1.2, 50) * 0.4, 1.4, 1.0))


@nm("last_name", "스물여섯 마지막 이름: 넷 겹친 비명 같은 신음이 줄지어 지나감", vol=1)
def _last_name(rng, i):
    parts = []
    for k in range(4):
        parts += [(many_voices(rng, 3, -2 + k, 0.7), k * 0.45, 0.8), (kit.whoosh(0.5, rng, 300, 2500, 0.5, weight=1.5), k * 0.45 + 0.2, 0.9)]
    return mix(*parts)


# ================================================================== 적 룬 예고: 어긋난 음이 끊기면 피한다(시험 — 거구 brute)

@snd("tell/rune_hold", n=3, cat="tell", vol=-2, max=4, dist=30,
     desc="적 룬 예고(시험: 거구): 공격 준비 동안 50센트 어긋난 두 음이 맥놀이하며 차오름 — 이 음이 뚝 끊기는 순간이 피할 때")
def _rune_hold(rng, i):
    d = 1.6
    base = [61, 63, 58][i % 3]
    a = kit.glass_hum(d, rng, dsp.mtof(base), 0.3)
    b = kit.glass_hum(d, rng, dsp.mtof(base + 0.5), 0.3)   # 50센트: 반음보다 「틀린 음」으로 들림
    rise = np.linspace(0.35, 1.0, sec(d)) ** 1.5           # 갈수록 커지고 맥놀이가 빨라지는 느낌
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * np.cumsum(np.linspace(4, 11, sec(d))) / dsp.SR)
    low = lp(noise(d, rng, "brown"), 120) * 0.3
    y = (a + b) * 0.5 * rise * trem + low * rise
    return dsp.fade(y, 0.04, 0.02)


@snd("tell/rune_cut", n=3, cat="tell", vol=-4, max=4, dist=30, desc="적 룬 예고가 끊기는 순간: 유리 딸깍 + 숨 멈춤(지금 피하라)")
def _rune_cut(rng, i):
    # 유리 녹음의 첫 딸깍만(뒤따르는 파편 소리까지 넣으면 「끊김」이 여러 번 울려 피할 때를 흐림)
    g = dsp.trim(lamp_glass(rng, 8), -40)[: sec(0.14)]
    g = dsp.fade(g, 0.001, 0.08)
    return mix((hp(g, 2000) * 0.6, 0, 1.0), (hp(noise(0.03, rng), 3000) * env_exp(0.03, 0.006), 0, 0.8))


# 사슬 감독 브렌(g1.3.292)
@nm("bren_whistle", "브렌 휘파람: 손가락 휘파람 둘(짧게 · 길게 올렸다 꺾음)")
def _bren_whistle(rng, i):
    def one(d: float, f0: float, f1: float, f2: float) -> np.ndarray:
        n = sec(d)
        u = np.arange(n) / n
        f = np.where(u < 0.35, f0 + (f1 - f0) * (u / 0.35) ** 0.6, f1 + (f2 - f1) * ((u - 0.35) / 0.65) ** 2.2)
        f = f * (1 + 0.006 * np.sin(2 * np.pi * rng.uniform(17, 23) * u * d) + 0.004 * dsp.lfo_noise(d, 40, rng)[:n])
        ph = 2 * np.pi * np.cumsum(f) / dsp.SR
        air = dsp.sweep_bp_fast(noise(d, rng)[:n], f.astype(np.float32), 9.0)
        x = 0.75 * np.sin(ph) + 0.10 * np.sin(2 * ph) + 0.5 * air
        return (x * env_points(d, [(0, 0), (0.025, 1), (d * 0.8, 0.85), (d, 0)])[:n]).astype(np.float32)
    k = rng.uniform(0.95, 1.05)
    dry = mix((one(0.16, 1650 * k, 2350 * k, 2250 * k), 0, 0.9), (one(0.62, 1500 * k, 2700 * k, 1750 * k), 0.24, 1.0))
    return dsp.reverb(dry, "field", 0.18)
