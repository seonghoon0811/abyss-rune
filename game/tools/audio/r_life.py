"""거점 생활 소리(PR #18) · 수도원 무리 막기(PR #15) · 장비 손보기 — 빛 붓기·룬 깨우기·다시 새기기·룬 돌(PR #12) (g1.3.196).

거점은 「사람이 사는 나라」(12-22 성훈 님: 아포칼립스 아님)라서 바탕이 웅성임·일하는 소리·짐승으로 차 있어야 한다.
대사는 들리지 않게(말소리는 낮게 거름) — 말이 들리면 AI 티·언어 문제가 난다.
장비 손보기의 빛·룬 소리는 주인공 쪽 룬이라 D 단조 5음계(적 룬의 어긋난 음과 반대).
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec
from r_world import EMIT, crow_caw, drip, fs_loop, fs_one, rec_loop, scatter, wood_creak


def murmur(rng, dur: float, lpf: float = 700, semis: float = -2) -> np.ndarray:
    """말이 안 들리는 사람 웅성임(식당 녹음을 낮게 거름)."""
    return rec_loop("CRWDConv_Restaurant_LOOP_01", rng, dur, semis=semis, lpf=lpf).mean(axis=1)


def hammer(rng):
    return pick("METLImpt_HammerAnvil_OS", rng) * rng.uniform(0.3, 0.6)


def _life(dur, rng, bits, rate, gain=(0.2, 0.5)):
    return scatter(dur, rng, lambda r: bits[int(r.integers(len(bits)))](r), rate, gain).mean(axis=1)


# ================================================================== 거점 생활(자리 소리, 마을 가운데에서)

@snd("emit/settle/late_village", n=1, cat="emit", vol=-2, loop=True, max=1, dist=30,
     desc="늦불 마을: 늦게까지 불 켠 마을 — 웅성임·멀리 망치·우물 두레박·닭·개 짖음·문 삐걱·불 탁탁")
def _late(rng, i):
    bits = [lambda r: hammer(r) * 0.6, lambda r: pick("ANMLFarm_Chicken", r)[: sec(0.8)] * 0.4 if dsp.names("ANMLFarm_Chicken") else hammer(r),
            lambda r: lp(resample_pitch(pick("ANMLDog_DogBark", r), -2), 3000) * 0.3, lambda r: wood_creak(r) * 0.5,
            lambda r: pick("DOORWood_", r)[: sec(1.0)] * 0.3, lambda r: lp(pick("WATRPlmb_", r)[: sec(0.6)], 3000) * 0.4]
    return mix((murmur(rng, EMIT) * 0.5, 0, 1.0), (_life(EMIT, rng, bits, 0.35), 0, 1.0),
               (fs_loop("fire_camp", rng, EMIT).mean(axis=1) * 0.3, 0, 1.0))


@snd("emit/settle/hanui_camp", n=1, cat="emit", vol=-2, loop=True, max=1, dist=30,
     desc="하늬재 선발대: 망명 성채에서 온 선발대 막사 — 천막 펄럭·쇠 장비 짤랑·칼 가는 숫돌·말 투레질·낮은 지시 웅얼")
def _hanui(rng, i):
    bits = [lambda r: pick("CLOTHMvmt_MovementWithGear", r) * 0.5, lambda r: kit.chain_rattle(r, 0.4) * 0.3,
            lambda r: resample_pitch(pick("METLFric_", r)[: sec(1.2)], -2) * 0.3,
            lambda r: resample_pitch(pick("ANMLHors_HorseNeighAmbient", r), -2) * 0.4, lambda r: hammer(r) * 0.4]
    return mix((murmur(rng, EMIT, 600, -4) * 0.35, 0, 1.0), (_life(EMIT, rng, bits, 0.3), 0, 1.0),
               (fs_loop("flag", rng, EMIT, lpf=4000).mean(axis=1) * 0.35, 0, 1.0))


@snd("emit/settle/sunken_folk", n=1, cat="emit", vol=-3, loop=True, max=1, dist=26,
     desc="들밑 마을(땅 밑): 동굴에 울리는 낮은 웅성임·물방울·곡괭이 톡톡·작은 화덕·아이 없는 조용한 생활")
def _sunken(rng, i):
    bits = [lambda r: drip(r), lambda r: resample_pitch(pick("impactMining", r), r.uniform(-2, 2)) * 0.3,
            lambda r: pick("CLOTHMvmt_", r)[: sec(0.6)] * 0.3, lambda r: lp(kit.seg("HMNBrth_MaleBreathing", r, -30, 0.25, 1.0), 2000) * 0.3]
    y = mix((murmur(rng, EMIT, 500, -3) * 0.4, 0, 1.0), (_life(EMIT, rng, bits, 0.45), 0, 1.0),
            (fs_loop("fire_torch", rng, EMIT).mean(axis=1) * 0.25, 0, 1.0))
    return dsp.reverb(y, "mine", 0.35).mean(axis=1)


@snd("emit/settle/survey_camp", n=1, cat="emit", vol=-4, loop=True, max=1, dist=24,
     desc="등탑령 측량대(땅 밑): 측량 기구 똑딱·종이 넘김·분필·낮은 말소리·고대 도관 웅")
def _survey(rng, i):
    bits = [lambda r: pick("CLOCKTick_", r)[: sec(1.0)] * 0.3, lambda r: fs_one("paper", r, 0.5) * 0.4,
            lambda r: resample_pitch(pick("metalClick", r), r.uniform(0, 4)) * 0.3, lambda r: pick("OBJBook_", r)[: sec(0.8)] * 0.3]
    y = mix((murmur(rng, EMIT, 500, -3) * 0.3, 0, 1.0), (_life(EMIT, rng, bits, 0.5), 0, 1.0),
            (kit.ancient_hum(EMIT, rng, 43.6, 0.3) * 0.15, 0, 1.0))
    return dsp.reverb(y, "mine", 0.3).mean(axis=1)


@snd("world/settle_enter", n=2, cat="interact", vol=-2, max=1, pos=False, desc="거점에 들어섬: 화덕 불이 훅 일고 따뜻한 룬 두 음(마을 소리가 가까워짐)")
def _settle_enter(rng, i):
    return mix((kit.fire_whoosh(rng, 0.9, 0.2) * 0.4, 0, 1.0), (kit.rune_chime(rng, [62, 69], 1.6, 0.7, 0.18) * 0.5, 0.15, 1.0))


@snd("world/home_set", n=1, cat="interact", max=1, pos=False, desc="이곳을 쉴 곳으로 정함: 등불 심지에 불 옮겨 붙임 + 낮은 룬 화음")
def _home(rng, i):
    m = fs_one("match", rng, 1.0)
    return mix((m * 0.6, 0, 1.0), (kit.rune_chime(rng, [50, 57, 62], 2.0, 0.6, 0.1) * 0.5, 0.3, 1.0))


@snd("world/vigil_start", n=2, cat="interact", vol=1, max=1, pos=False, desc="불 지키기 시작: 낮은 북 둘 + 멀리서 다가오는 신음·바람(적이 몰려옴)")
def _vigil_start(rng, i):
    return mix((dsp.thump(0.8, 55, 22, 0.5), 0, 1.0), (dsp.thump(0.8, 55, 22, 0.5), 0.6, 0.9),
               (lp(kit.creature_vox(rng, "VOXMale_GroanCreepy", semis=-4, hollow=0.6, maxlen=1.5), 1800) * 0.4, 0.8, 1.0),
               (kit.whoosh(1.4, rng, 150, 900, 0.8, weight=1.5) * 0.4, 0.4, 1.0))


@snd("world/vigil_done", n=1, cat="interact", max=1, pos=False, desc="불 지키기 해냄: 불이 크게 살아남 + 숨 돌림 + 룬 세 음")
def _vigil_done(rng, i):
    return mix((kit.fire_whoosh(rng, 1.2, 0.2) * 0.5, 0, 1.0), (kit.rune_chime(rng, [62, 65, 69], 2.2, 0.8, 0.15) * 0.6, 0.2, 1.0))


@snd("world/vigil_fail", n=1, cat="interact", max=1, pos=False, desc="불 지키기 실패: 불이 꺼지는 숨 + 낮게 내려가는 두 음")
def _vigil_fail(rng, i):
    blow = fs_one("match", rng, 0.8, -4)
    return mix((blow * 0.6, 0, 1.0), (kit.rune_chime(rng, [57, 50], 2.0, 0.4, 0.4) * 0.5, 0.3, 1.0))


@snd("world/place_solved", n=2, cat="interact", max=1, pos=False, desc="거점 부탁(곳의 일) 풀림: 돌·나무가 제자리에 딸깍 + 룬 두 음")
def _place_solved(rng, i):
    return mix((pick("impactWood_light", rng) * 0.6, 0, 1.0), (kit.rune_chime(rng, [69, 74], 1.4, 0.8, 0.12) * 0.5, 0.1, 1.0))


@snd("ui/map_mark", n=3, cat="ui", max=2, pos=False, desc="지도에 표시가 새로 생김: 숯 펜이 종이를 긋는 소리")
def _mark(rng, i):
    p = fs_one("paper", rng, 0.4)
    return mix((p * 0.5, 0, 1.0), (hp(bp(noise(0.25, rng, "pink"), 2000, 7000), 1500) * env_points(0.25, [(0, 0), (0.05, 1), (0.25, 0)]) * 0.3, 0.05, 1.0))


# ================================================================== 수도원 무리 막기(PR #15 hordes)

@snd("world/horde_start", n=2, cat="interact", vol=2, max=1, pos=False, desc="무리가 깨어남: 땅 울림 + 여럿의 신음이 겹쳐 일어남 + 낮은 북")
def _horde_start(rng, i):
    from r_abbey import many_voices
    return mix((dsp.thump(1.5, 45, 20, 0.8), 0, 1.0), (many_voices(rng, 6, -4, 1.8), 0.3, 0.9), (kit.debris(rng, 1.4, 0.8) * 0.4, 0.1, 1.0))


@snd("world/horde_wave", n=2, cat="interact", vol=1, max=1, pos=False, desc="다음 물결: 낮은 북 둘")
def _horde_wave(rng, i):
    return mix((dsp.thump(0.7, 60, 25, 0.4), 0, 1.0), (dsp.thump(0.7, 60, 25, 0.4), 0.45, 1.0))


@snd("enemy/rise", n=4, cat="enemy_act", max=3, dist=26, desc="굳은 일꾼이 바닥에서 일어남: 돌·흙 긁힘 + 낮은 신음")
def _rise(rng, i):
    return mix((kit.stone_scrape(rng, 0.6, -8) * 0.6, 0, 1.0), (kit.creature_vox(rng, "VOXMale_GroanCreepy", semis=-3, hollow=0.8, maxlen=1.0) * 0.5, 0.2, 1.0))


@snd("world/horde_done", n=1, cat="interact", vol=1, max=1, pos=False, desc="무리를 다 막음: 마지막 신음이 잦아듦 + 룬 세 음이 풀림")
def _horde_done(rng, i):
    return mix((kit.rune_chime(rng, [62, 69, 74], 2.4, 0.8, 0.2) * 0.6, 0.2, 1.0), (lp(noise(1.0, rng, "brown"), 100) * env_exp(1.0, 0.3) * 0.4, 0, 1.0))


@snd("world/horde_lost", n=1, cat="interact", max=1, pos=False, desc="무리 막기 놓침: 신음이 멀어지며 땅 울림이 꺼짐")
def _horde_lost(rng, i):
    from r_abbey import many_voices
    return mix((lp(many_voices(rng, 4, -5, 1.4), 1200) * 0.6, 0, 1.0), (dsp.thump(1.2, 45, 20, 0.6), 0.5, 0.8))


# ================================================================== 장비 손보기(PR #12): 빛 붓기 · 룬 깨우기 · 다시 새기기 · 룬 돌

def molten(rng, dur=1.2):
    """녹인 빛을 부음: 걸쭉한 물 흐름 + 지글 + 쇠 홈에 닿는 딸깍."""
    try:
        pour = rec_loop("WATRFlow_CreekInWoods_LOOP_01", rng, dur, semis=-7, lpf=2000).mean(axis=1)
    except KeyError:
        pour = lp(noise(dur, rng, "pink"), 1500)
    pour *= env_points(dur, [(0, 0), (0.1, 1), (dur * 0.7, 0.8), (dur, 0)])
    return mix((pour * 0.7, 0, 1.0), (dsp.crackle(dur, rng, 30) * 0.4, 0.1, 1.0), (pick("metalClick", rng) * 0.4, dur * 0.8, 1.0))


@snd("craft/pour", n=5, cat="loot", max=2, pos=False, desc="빛 붓기(강화 한 단): 녹인 빛이 룬 홈에 흘러듦 + 단이 오를 때 룬 한 음(단마다 높아짐은 게임에서 음높이로)")
def _pour(rng, i):
    return mix((molten(rng, 1.0), 0, 1.0), (kit.rune_chime(rng, [62 + [0, 3, 5, 7, 10][i]], 1.4, 0.8), 0.8, 0.8))


@snd("craft/awaken", n=3, cat="ui_big", vol=2, max=1, pos=False, desc="룬 깨우기(+5·+10·+15 단): 빛이 차올라 장비 속 룬이 눈뜸 — 낮은 고동 → 다섯 음이 차례로 열림 + 불꽃")
def _awaken(rng, i):
    notes = [50, 57, 62, 65, 69] if i == 0 else ([57, 62, 65, 69, 74] if i == 1 else [62, 65, 69, 74, 77])
    parts = [(molten(rng, 1.2) * 0.7, 0, 1.0), (dsp.thump(0.8, 55, 25, 0.4), 1.0, 1.0)]
    parts += [(kit.rune_chime(rng, [m], 2.0, 0.9), 1.1 + k * 0.12, 0.6) for k, m in enumerate(notes)]
    parts.append((kit.fire_whoosh(rng, 1.0, 0.1) * 0.4, 1.1, 1.0))
    return mix(*parts)


@snd("craft/fail", n=2, cat="loot", max=1, pos=False, desc="손보기 못 함(재료 모자람): 빈 홈을 긁는 딸깍 + 낮은 숨")
def _cfail(rng, i):
    return mix((resample_pitch(pick("metalClick", rng), -6) * 0.6, 0, 1.0), (lp(noise(0.3, rng, "brown"), 300) * env_exp(0.3, 0.1) * 0.3, 0.05, 1.0))


@snd("craft/rehue", n=2, cat="loot", max=1, pos=False, desc="빛 색 바꾸기: 유리 속 불꽃 빛깔이 바뀜(유리 울림이 미끄러지듯 옮겨 감)")
def _rehue(rng, i):
    a = kit.glass_hum(1.2, rng, dsp.mtof(69), 0.6) * env_points(1.2, [(0, 0), (0.1, 1), (1.2, 0)])
    b = kit.glass_hum(1.2, rng, dsp.mtof(74), 0.6) * env_points(1.2, [(0, 0), (0.3, 1), (1.2, 0)])
    return mix((a * 0.5, 0, 1.0), (b * 0.5, 0.4, 1.0), (kit.fire_whoosh(rng, 0.5, 0.1) * 0.3, 0.3, 1.0))


@snd("craft/fuse", n=2, cat="ui_big", max=1, pos=False, desc="룬 모으기(합치기): 장비 여럿이 화로에서 녹아 하나로 — 망치 셋 + 불 + 한 등급 위 화음")
def _fuse(rng, i):
    parts = [(pick("METLImpt_HammerAnvil_OS", rng) * 0.6, k * 0.35, 1.0) for k in range(3)]
    parts += [(kit.fire_whoosh(rng, 1.0, 0.2) * 0.5, 1.0, 1.0), (kit.rune_chime(rng, [62, 69, 74], 2.0, 1.0, 0.08) * 0.6, 1.2, 1.0)]
    return mix(*parts)


@snd("craft/reread", n=3, cat="loot", max=1, pos=False, desc="해독가 다시 새기기: 낡은 낱장 넘김 + 정으로 룬을 긁어 새김 + 룬 음")
def _reread(rng, i):
    return mix((fs_one("paper", rng, 0.5) * 0.5, 0, 1.0), (resample_pitch(pick("METLFric_ScratchCreepy_", rng)[: sec(0.5)], 3) * 0.4, 0.3, 1.0),
               (kit.rune_chime(rng, None, 1.2, 0.8), 0.7, 0.7))


@snd("craft/pick", n=3, cat="ui", max=2, pos=False, desc="새길 룬 하나 고름: 판에 정 대는 딸깍")
def _rpick(rng, i):
    return mix((resample_pitch(pick("metalClick", rng), 2) * 0.6, 0, 1.0), (kit.rune_chime(rng, None, 0.6, 0.6) * 0.3, 0.02, 1.0))


@snd("craft/move", n=2, cat="loot", max=1, pos=False, desc="룬 옮기기: 한 장비의 룬이 빠져나와(거꾸로 숨) 다른 장비에 박힘(딸깍 + 음)")
def _rmove(rng, i):
    return mix((kit.whoosh(0.6, rng, 400, 3000, 0.95, weight=0.8)[::-1].copy() * 0.5, 0, 1.0), (pick("metalLatch", rng) * 0.5, 0.6, 1.0),
               (kit.rune_chime(rng, None, 1.2, 0.8), 0.62, 0.7))


@snd("craft/socket", n=2, cat="loot", max=1, pos=False, desc="룬 돌 홈 뚫기: 정으로 쪼아 홈이 열림(돌 조각 튐)")
def _socket(rng, i):
    return mix((pick("METLImpt_HammerAnvil_OS", rng) * 0.4, 0, 1.0), (resample_pitch(pick("impactMining", rng), 2) * 0.6, 0.02, 1.0),
               (kit.debris(rng, 0.5, 0.2) * 0.3, 0.05, 1.0))


@snd("craft/stone_set", n=3, cat="loot", max=1, pos=False, desc="룬 돌 끼움: 돌이 홈에 맞아 들어가며 딸깍 + 맑은 한 음")
def _stone_set(rng, i):
    return mix((resample_pitch(pick("impactGlass_light", rng) if dsp.names("impactGlass_light") else pick("metalClick", rng), -3) * 0.5, 0, 1.0),
               (pick("metalLatch", rng) * 0.4, 0.02, 1.0), (kit.rune_chime(rng, None, 1.0, 0.9), 0.05, 0.6))


@snd("craft/stone_take", n=2, cat="loot", max=1, pos=False, desc="룬 돌 빼냄: 홈에서 비틀어 빼는 긁힘 + 빛이 빠지는 숨")
def _stone_take(rng, i):
    return mix((resample_pitch(pick("METLFric_", rng)[: sec(0.4)], 2) * 0.4, 0, 1.0), (kit.whoosh(0.4, rng, 800, 4000, 0.9, weight=0.5)[::-1].copy() * 0.4, 0.1, 1.0))


@snd("craft/stone_fuse", n=2, cat="loot", max=1, pos=False, desc="룬 돌 합치기: 작은 돌 셋이 부딪혀 녹아 한 돌로(짤랑 → 불 → 한 음)")
def _stone_fuse(rng, i):
    return mix((kit.shard_tinkle(rng, 0.6, 5) * 0.6, 0, 1.0), (kit.fire_whoosh(rng, 0.7, 0.1) * 0.4, 0.5, 1.0),
               (kit.rune_chime(rng, [69, 74], 1.4, 0.9, 0.05) * 0.5, 0.8, 1.0))


@snd("loot/stone", n=3, cat="loot", max=2, desc="룬 돌 주움: 작은 돌이 손바닥에 떨어지는 딸깍 + 맑은 한 음")
def _lstone(rng, i):
    return mix((resample_pitch(pick("impactMining", rng), 6) * 0.4, 0, 1.0), (kit.rune_chime(rng, None, 0.9, 0.9) * 0.4, 0.03, 1.0))


@snd("camp/sell", n=3, cat="loot", max=2, pos=False, desc="상점에 팖: 물건 내려놓음 + 빛 조각 셈")
def _sell(rng, i):
    return mix((pick("OBJBag_", rng)[: sec(0.5)] * 0.4, 0, 1.0), (pick("OBJCoin_", rng)[: sec(0.6)] * 0.5, 0.15, 1.0))


@snd("ui/lock", n=2, cat="ui", max=1, pos=False, desc="장비 잠금·풂(실수로 팔지 않게): 작은 쇠 걸쇠")
def _lock(rng, i):
    return pick("MECHLock_", rng)[: sec(0.4)] * 0.6


@snd("ui/bag_sort", n=2, cat="ui", max=1, pos=False, desc="가방 정리: 가죽 가방 속 물건이 우르르 자리 잡음")
def _sort(rng, i):
    return mix((pick("OBJBag_", rng)[: sec(0.8)] * 0.6, 0, 1.0), (pick("CLOTHMvmt_", rng)[: sec(0.5)] * 0.3, 0.1, 1.0))
