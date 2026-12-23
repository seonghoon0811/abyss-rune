"""맵·구역마다 다른 바탕 소리와 가끔 들리는 소리 (g1.3.423, 성훈 님 12-23 「맵별로 소리, 바람·스산함·까마귀·새·귀뚜라미·벌레·
먼 짐승·물방울·자갈 구르는 소리 등 모든 소리」).

- 바탕(amb/bed/*): 그 자리의 공기. 반복(50초)이라 튀는 소리는 아주 작게만 섞는다.
- 가끔(amb/one/*): SoundDirector가 그 자리 목록(SPICE)에서 4~12초마다 하나 골라 주인공 둘레 10~30m 어딘가에서 울린다(위치 소리).
  같은 소리가 같은 자리에서 되풀이되지 않게, 어디서 났는지 귀로 알 수 있게.
- 전부 진짜 녹음(Freesound CC0·Meta·Kenney)을 고르고 자르고 거른 것. 합성은 바람 바닥에만.
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_points, hp, lp, mix, noise, resample_pitch, sec
from r_world import BED, crow_caw, fs_loop, fs_one, scatter, stone_tumble, wind_st, wood_creak


def _one(group: str, rng, maxlen: float, semis: float = 0.0, thr: float = -30, far: float = 0.0) -> np.ndarray:
    """녹음 묶음에서 한 덩어리. far(0~1) = 멀리서 — 높은 데를 깎고 작게 잔향."""
    try:
        x = fs_one(group, rng, maxlen, semis + rng.uniform(-0.6, 0.6), thr)
    except (KeyError, IndexError, ValueError):
        return np.zeros(sec(0.2), np.float32)
    x = dsp.fade(x, 0.005, min(0.25, len(x) / dsp.SR * 0.3))
    if far > 0:
        x = lp(x, 9000 - 6500 * far)
        x = dsp.reverb(x, "field", 0.15 + 0.25 * far).mean(axis=1)
    return x


def _loop(group: str, rng, dur: float, **k) -> np.ndarray:
    try:
        return fs_loop(group, rng, dur, **k)
    except (KeyError, IndexError, ValueError):
        return np.zeros((sec(dur), 2), np.float32)


# ================================================================== 바탕(맵·구역마다)

def _place_bed(p: str, rng) -> np.ndarray:
    d = BED
    if p == "meadow":
        # 풀밭·목초지: 낮은 바람 + 풀벌레·귀뚜라미가 깔림 + 먼 새
        wind = wind_st(d, rng, strength=0.35, lo=160, hi=1200) * 0.7
        bugs = _loop("insect", rng, d, lpf=9000, hpf=1500) * 0.35
        crick = _loop("cricket", rng, d, hpf=2500) * 0.25
        return mix((wind, 0, 1.0), (bugs, 0, 1.0), (crick, 0, 1.0),
                   (scatter(d, rng, lambda r: _one("songbird", r, 1.2, far=0.6), 0.05, (0.05, 0.12)), 0, 1.0))
    if p == "night_field":
        # 어두운 들판: 귀뚜라미 + 아주 낮은 바람 + 드문 올빼미
        wind = wind_st(d, rng, strength=0.3, lo=120, hi=800) * 0.6
        crick = _loop("cricket", rng, d, hpf=2000) * 0.45
        return mix((wind, 0, 1.0), (crick, 0, 1.0), (scatter(d, rng, lambda r: _one("owl", r, 2.0, far=0.7), 0.02, (0.05, 0.1)), 0, 1.0))
    if p == "lake":
        # 호숫가·나루: 물이 기슭을 핥음 + 갈대 쓸림 + 개구리
        water = _loop("water_lap", rng, d, lpf=6000) * 0.55
        reeds = _loop("reeds", rng, d, hpf=900) * 0.25
        frogs = _loop("frog", rng, d, hpf=300) * 0.18
        return mix((water, 0, 1.0), (reeds, 0, 1.0), (frogs, 0, 1.0), (wind_st(d, rng, strength=0.25) * 0.4, 0, 1.0))
    if p == "river":
        # 여울·강·다리: 흐르는 물 + 바람
        water = _loop("stream", rng, d, lpf=8000) * 0.6
        return mix((water, 0, 1.0), (wind_st(d, rng, strength=0.3) * 0.5, 0, 1.0),
                   (scatter(d, rng, lambda r: _one("songbird", r, 1.0, far=0.5), 0.04, (0.04, 0.1)), 0, 1.0))
    if p == "town":
        # 사람 사는 마을·여관: 벽 너머 웅성임 + 먼 망치 + 개 + 바람
        crowd = kit.cut(dsp.load("CRWDConv_Restaurant_LOOP_01"), 0) if dsp.names("CRWDConv_Restaurant_LOOP_01") else np.zeros(sec(d), np.float32)
        crowd = lp(np.tile(crowd, int(np.ceil(sec(d) / max(len(crowd), 1))) + 1)[: sec(d)], 900) * 0.2
        ham = scatter(d, rng, lambda r: lp(resample_pitch(dsp.pick("METLImpt_HammerAnvil_OS", r) if dsp.names("METLImpt_HammerAnvil_OS") else kit.impact(r, "metal", 0.5), -2), 3000), 0.18, (0.03, 0.07))
        return mix((wind_st(d, rng, strength=0.3) * 0.5, 0, 1.0), (crowd, 0, 1.0), (ham, 0, 1.0),
                   (scatter(d, rng, lambda r: _one("dog_bark", r, 1.5, far=0.7), 0.02, (0.04, 0.09)), 0, 1.0),
                   (scatter(d, rng, wood_creak, 0.05, (0.04, 0.1)), 0, 1.0))
    if p == "fort":
        # 병영·성채·초소: 깃발 펄럭 + 쇠사슬 + 먼 망치 + 담 위 바람
        flag = _loop("flag", rng, d, hpf=300) * 0.3
        return mix((wind_st(d, rng, strength=0.6, whistle=0.15) * 0.7, 0, 1.0), (flag, 0, 1.0),
                   (scatter(d, rng, lambda r: lp(kit.chain_rattle(r, 0.6), 3000), 0.05, (0.04, 0.1)), 0, 1.0),
                   (scatter(d, rng, lambda r: lp(kit.impact(r, "metal", 0.4), 2500), 0.08, (0.02, 0.05)), 0, 1.0))
    if p == "burnt":
        # 불탄 자리: 꺼져 가는 숯이 틱틱 + 재 바람
        emb = _loop("embers", rng, d, lpf=7000) * 0.35
        return mix((wind_st(d, rng, strength=0.5, lo=150, hi=1100) * 0.7, 0, 1.0), (emb, 0, 1.0),
                   (scatter(d, rng, crow_caw, 0.03, (0.04, 0.1)), 0, 1.0))
    if p == "quarry":
        # 채석장·광맥·굴 입구: 높은 바람 + 자갈이 굴러 떨어짐
        return mix((wind_st(d, rng, strength=0.7, whistle=0.2, lo=200, hi=1700) * 0.8, 0, 1.0),
                   (scatter(d, rng, lambda r: _one("pebble", r, 2.0, far=0.4), 0.06, (0.05, 0.14)), 0, 1.0),
                   (scatter(d, rng, stone_tumble, 0.03, (0.04, 0.1)), 0, 1.0))
    if p == "heights":
        # 고개·언덕·벼랑: 세찬 바람 + 먼 매
        return mix((wind_st(d, rng, strength=1.0, whistle=0.35, lo=230, hi=2200), 0, 1.0),
                   (scatter(d, rng, lambda r: _one("hawk", r, 2.0, far=0.8), 0.015, (0.04, 0.08)), 0, 1.0))
    if p == "salt":
        # 소금 벌판: 가늘고 마른 바람이 끝없이 쓸고, 고운 결정이 사락
        thin = np.stack([hp(dsp.wind_bed(d, rng, 0.5, 0.2, 1500, 7000), 1800) for _ in range(2)], axis=1) * 0.35
        return mix((wind_st(d, rng, strength=0.55, lo=200, hi=1400) * 0.7, 0, 1.0), (thin, 0, 1.0),
                   (scatter(d, rng, lambda r: kit.shard_tinkle(r, 0.4, 3) * 0.3, 0.05, (0.02, 0.05)), 0, 1.0))
    if p == "pasture":
        # 목초지·우리: 먼 양·염소 + 풀벌레 + 바람
        return mix((wind_st(d, rng, strength=0.4) * 0.7, 0, 1.0), (_loop("insect", rng, d, hpf=1800) * 0.25, 0, 1.0),
                   (scatter(d, rng, lambda r: _one("goat", r, 1.5, far=0.7), 0.04, (0.05, 0.12)), 0, 1.0))
    if p == "dark_wood":
        # 어두운 숲: 아주 낮은 바람 + 나뭇가지 꺾임 + 올빼미 + 덤불
        return mix((wind_st(d, rng, strength=0.35, lo=100, hi=700) * 0.7, 0, 1.0),
                   (scatter(d, rng, lambda r: _one("twig", r, 0.6, far=0.5), 0.04, (0.04, 0.1)), 0, 1.0),
                   (scatter(d, rng, lambda r: _one("owl", r, 2.0, far=0.6), 0.025, (0.05, 0.1)), 0, 1.0),
                   (_loop("cricket", rng, d, hpf=3000) * 0.12, 0, 1.0))
    if p == "hold":
        # 하늬재 망명 성채: 사람이 사는 성 — 먼 웅성임·깃발·망치·발소리·바람
        return mix((_place_bed("fort", rng), 0, 0.8), (_place_bed("town", rng), 0, 0.6))
    if p == "tower_in":
        # 등탑·보루 안: 틈으로 새는 바람 휘파람 + 나무 계단 삐걱 + 비둘기 날갯짓 드문
        wind = lp(wind_st(d, rng, strength=0.8, whistle=0.5, lo=300, hi=2000), 2500) * 0.6
        return mix((wind, 0, 1.0), (scatter(d, rng, wood_creak, 0.08, (0.06, 0.14)), 0, 1.0),
                   (scatter(d, rng, lambda r: lp(kit.whoosh(0.6, r, 400, 2500, 0.3), 4000) * 0.4, 0.03, (0.04, 0.08)), 0, 1.0))
    raise ValueError(p)


PLACE_BEDS = {"meadow": "풀밭·과수원(풀벌레·귀뚜라미)", "night_field": "어두운 들판(귀뚜라미·올빼미)", "lake": "호숫가·나루·갈대밭(물결·개구리)",
              "river": "여울·강·다리(흐르는 물)", "town": "사람 사는 마을·여관(웅성임·망치·개)", "fort": "병영·초소·성채 담(깃발·쇠사슬)",
              "burnt": "불탄 자리(꺼져 가는 숯)", "quarry": "채석장·광맥·굴 입구(자갈 구름)", "heights": "고개·언덕·벼랑(세찬 바람·매)",
              "salt": "소금 벌판(마른 바람·결정 사락)", "pasture": "목초지·우리(먼 양·염소)", "dark_wood": "어두운 숲(가지 꺾임·올빼미)",
              "hold": "하늬재 망명 성채", "tower_in": "등탑·보루 안(틈바람·삐걱)"}

for _p, _d in PLACE_BEDS.items():
    def _mk(p=_p, d=_d):
        snd(f"amb/bed/{p}", n=1, cat="amb", bus="Ambience", pos=False, loop=True, desc=f"바탕 소리(반복) — {d}")(lambda rng, i: _place_bed(p, rng))
    _mk()


# ================================================================== 가끔(위치 소리)

def _crickets(rng):
    x = _one("cricket", rng, 2.5, thr=-34)
    return hp(x[: sec(2.5)], 1800)


def _insect(rng):
    return hp(_one("insect", rng, 3.0, thr=-34)[: sec(3.0)], 900)


def _frog(rng):
    return _one("frog", rng, 1.8, thr=-28)


def _drip_cave(rng):
    x = _one("drip", rng, 0.6, rng.uniform(-3, 2), thr=-24)
    return dsp.reverb(x, "crypt", 0.35).mean(axis=1)


def _pebble(rng):
    return _one("pebble", rng, 2.2, rng.uniform(-3, 1))


def _rockfall_far(rng):
    return _one("rockfall", rng, 2.5, -3, far=0.7)


ONES = {
    "cricket": (_crickets, "귀뚜라미 몇 번", 6),
    "insect": (_insect, "풀벌레·매미가 잠깐 욺", 5),
    "songbird": (lambda r: _one("songbird", r, 1.5, far=0.2), "작은 새가 짹짹", 8),
    "owl": (lambda r: _one("owl", r, 2.2, far=0.4), "올빼미 우우", 5),
    "hawk": (lambda r: _one("hawk", r, 2.0, far=0.6), "높은 데서 매가 욺", 4),
    "frog": (_frog, "개구리 개굴", 5),
    "duck": (lambda r: _one("duck", r, 1.5, far=0.5), "물새가 꽥", 3),
    "goat": (lambda r: _one("goat", r, 1.6, far=0.5), "먼 양·염소가 메에", 5),
    "dog_far": (lambda r: _one("dog_bark", r, 1.6, far=0.7), "먼 개 짖음", 4),
    "twig": (lambda r: _one("twig", r, 0.7, far=0.3), "어딘가 나뭇가지 꺾임(뭔가 지나감)", 6),
    "rustle": (lambda r: _one("rustle", r, 1.2, far=0.3), "덤불이 바스락(뭔가 움직임)", 6),
    "rat": (lambda r: _one("rat", r, 0.8, far=0.2), "쥐가 찍찍", 5),
    "pebble": (_pebble, "자갈이 굴러 떨어짐", 8),
    "rockfall_far": (_rockfall_far, "먼 데서 돌무더기 무너짐", 4),
    "drip_cave": (_drip_cave, "동굴 물방울(울림)", 8),
    "elk": (lambda r: _one("elk", r, 2.5, -2, far=0.8), "먼 데서 큰 짐승이 길게 욺", 3),
    "wood_creak": (lambda r: _one("wood_creak", r, 1.4), "낡은 나무 삐걱", 6),
    "water_plop": (lambda r: _one("splash", r, 0.6, 4, far=0.3) * 0.6, "물에 뭔가 퐁(물고기·돌)", 5),
}

for _k, (_fn, _d, _n) in ONES.items():
    def _mk1(k=_k, fn=_fn, d=_d, n=_n):
        snd(f"amb/one/{k}", n=n, cat="sweet", bus="Ambience", max=2, dist=55, desc=f"가끔 — {d}")(lambda rng, i: fn(rng))
    _mk1()
