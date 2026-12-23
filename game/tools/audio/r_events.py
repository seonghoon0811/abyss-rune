"""게임 소식 가운데 소리가 없던 것들 (g1.3.429, 성훈 님 12-23 「내가 쓴 내용들 말고도 정말 게임 소리들 더 만들어서 추가」).

SoundDirector가 받는 소식을 훑어 보니 퀘스트·무기 바꾸기·룬 변형(얼림·가시·표식·별·덫…)·패시브 발동·던전 규칙(묘소 종·심층 율법·
보스 무대)·외성 망루·불씨 지키기 등 130가지 넘는 소식이 소리 없이 지나가고 있었다. 여기서 그 소리를 만든다.
SoundDirector.EVENT_SND 표가 소식 → 소리 이름·위치 칸·크기·간격을 정한다(새 소식은 표에 한 줄).
녹음(Freesound CC0·Oculus·Kenney)을 바탕으로 하고, 룬 소리만 룬 음계(D–A–C–D) 종을 섞는다.
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
import real
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec
from r_world import fs_one

RUNE = [62, 69, 72, 74]


def _fs(group: str, rng, maxlen: float, semis: float = 0.0, thr: float = -32) -> np.ndarray:
    try:
        x = fs_one(group, rng, maxlen, semis + rng.uniform(-0.8, 0.8), thr)
    except (KeyError, IndexError, ValueError):
        return np.zeros(sec(0.15), np.float32)
    return dsp.fade(x, 0.003, min(0.2, len(x) / dsp.SR * 0.3))


def _whisper(rng, maxlen: float) -> np.ndarray:
    x = kit.seg("VOXWhsp_WhispersCreepy", rng, -30, 0.2, maxlen)
    return dsp.fade(lp(x, 5000), 0.02, 0.15)


def _chime(rng, notes=None, dur=1.0, bright=0.8):
    return kit.rune_chime(rng, notes, dur, bright)


def _ui(name, desc, n=3, vol=-6):
    return snd(name, n=n, cat="ui", bus="UI", vol=vol, max=1, pos=False, desc=desc)


def _w(name, desc, n=5, vol=-3, cat="impact", dist=30, mx=3):
    return snd(name, n=n, cat=cat, vol=vol, max=mx, dist=dist, desc=desc)


# ================================================================== 퀘스트·안내(화면 소리)

@_ui("ui/quest_step", "퀘스트 다음 단계: 수첩 한 장 넘김 + 낮은 룬 음 하나")
def _q_step(rng, i):
    return mix((_fs("paper", rng, 0.5, 0) * 0.7, 0, 1.0), (_chime(rng, [69], 1.0, 0.5) * 0.35, 0.05, 1.0))


@_ui("ui/quest_done", "퀘스트 끝: 룬 동기가 풀려 닫히고 낮은 북 한 번", n=2, vol=-3)
def _q_done(rng, i):
    return mix((_chime(rng, RUNE, 2.2, 0.8) * 0.6, 0, 1.0), (dsp.thump(1.0, 80, 35, 0.3) * 0.6, 0, 1.0))


@_ui("ui/quest_paid", "퀘스트 보상 받음: 룬 조각 꾸러미가 손에 짤랑", n=3, vol=-4)
def _q_paid(rng, i):
    coins = pick("handleCoins", rng)
    return mix((coins, 0, 1.0), (pick("handleSmallLeather", rng) * 0.6, 0.05, 1.0), (_chime(rng, [74, 81], 0.8, 0.6) * 0.25, 0.1, 1.0))


@_ui("ui/quest_line", "퀘스트 대사 한 줄이 뜸: 얇은 종이 스침", n=4, vol=-14)
def _q_line(rng, i):
    return hp(_fs("paper", rng, 0.25, 2), 800) * 0.6


@_ui("ui/glyph_gained", "새 룬 글자를 얻음: 돌에 새긴 획이 빛나며 울림(룬 동기 높게)", n=2, vol=-2)
def _glyph_gained(rng, i):
    scrape = kit.stone_scrape(rng, 0.5, -2) * 0.4
    return mix((scrape, 0, 1.0), (_chime(rng, [74, 81, 84, 86], 2.4, 1.0) * 0.7, 0.2, 1.0), (kit.whoosh(0.8, rng, 400, 3000, 0.6) * 0.3, 0.1, 1.0))


@_ui("ui/threshold_warn", "레벨이 높은 땅에 들어섬: 낮은 경고 울림(먼 뿔피리 + 땅 울림)", n=2, vol=-4)
def _th_warn(rng, i):
    try:
        horn = resample_pitch(kit.seg("FSship_horn_", rng, -30, 0.5, 2.0), -5) * 0.5
    except (KeyError, IndexError):
        horn = dsp.drone(2.0, rng, 55, 0.7) * 0.4
    return mix((lp(horn, 1500), 0, 1.0), (dsp.thump(1.4, 60, 30, 0.5) * 0.5, 0, 1.0))


@_ui("ui/threshold_clear", "높은 땅에서 벗어남: 숨이 풀리듯 낮은 현이 내려앉음", n=2, vol=-8)
def _th_clear(rng, i):
    return mix((_chime(rng, [62, 69], 1.6, 0.4) * 0.4, 0, 1.0), (lp(noise(1.2, rng, "pink"), 800) * env_points(1.2, [(0, 0), (0.3, 1), (1.2, 0)]) * 0.15, 0, 1.0))


@_ui("ui/rune_lit", "룬이 하나 켜짐(룬 돌리기): 맑은 종 한 번", n=4, vol=-6)
def _rune_lit(rng, i):
    return _chime(rng, [RUNE[i % 4] + 12], 1.0, 0.9) * 0.7


@_ui("ui/kindle_step", "불씨 지키기 다음 단계: 불이 한 단 커짐", n=3, vol=-6)
def _kindle_step(rng, i):
    return mix((kit.fire_whoosh(rng, 0.9, 0.3) * 0.6, 0, 1.0), (_chime(rng, [62, 69], 0.9, 0.5) * 0.3, 0.1, 1.0))


@_ui("ui/kindle_bank", "불씨 지키기에서 룬 조각을 쌓음: 조각이 쏟아져 담김", n=3, vol=-6)
def _kindle_bank(rng, i):
    return mix((kit.shard_tinkle(rng, 0.7, 9) * 0.7, 0, 1.0), (pick("handleCoins", rng) * 0.5, 0.05, 1.0))


# ================================================================== 무기 바꾸기

@_w("hero/weapon_swap", "무기 바꾸기 시작: 멜빵 버클을 풀고 무기를 등에서 내림", n=4, vol=-6, cat="cloth", dist=12, mx=1)
def _wswap(rng, i):
    return mix((pick("beltHandle", rng), 0, 1.0), (pick("CLOTHMvmt_", rng)[: sec(0.6)] * 0.6, 0.05, 1.0), (pick("METLHndl_", rng)[: sec(0.4)] * 0.5, 0.3, 1.0))


@_w("hero/weapon_ready", "새 무기를 쥠: 손잡이를 고쳐 쥐고 날·시위가 한 번 울림", n=4, vol=-4, cat="weapon", dist=12, mx=1)
def _wready(rng, i):
    draw = pick("drawKnife", rng)
    return mix((pick("CLOTHMvmt_", rng)[: sec(0.3)] * 0.5, 0, 1.0), (draw, 0.08, 1.0))


@_w("hero/weapon_swap_cut", "무기 바꾸기가 끊김: 버클이 도로 채워짐", n=3, vol=-10, cat="cloth", dist=10, mx=1)
def _wcut(rng, i):
    return pick("beltHandle", rng) * 0.7


# ================================================================== 룬 변형·기술 덧붙음(skill_mods·class_combat)

@_w("mod/freeze", "적이 얼어붙음: 얼음이 빠르게 몸을 덮으며 쩍쩍", n=6, vol=-4)
def _freeze(rng, i):
    ice = _fs("ice_crunch", rng, 0.6, 3)
    return mix((ice, 0, 1.0), (kit.shard_tinkle(rng, 0.5, 5) * 0.4, 0.05, 1.0), (hp(noise(0.4, rng, "pink"), 4000) * env_exp(0.4, 0.15) * 0.2, 0, 1.0))


@_w("mod/frost_burst", "서리가 터져 퍼짐: 찬 바람 + 얼음 조각", n=5, vol=-3)
def _frost_burst(rng, i):
    return mix((kit.whoosh(0.6, rng, 3000, 600, 0.3, q=1.2) * 0.6, 0, 1.0), (_fs("ice_crunch", rng, 0.6, 0), 0.03, 1.0),
               (kit.shard_tinkle(rng, 0.8, 9) * 0.5, 0.06, 1.0))


@_w("mod/ice_ring", "얼음 고리가 둘러 솟음: 바닥을 따라 얼음이 돋아 도는 소리", n=4, vol=-4)
def _ice_ring(rng, i):
    parts = [(_fs("ice_crunch", rng, 0.35, rng.uniform(-1, 4)) * 0.7, k * 0.07, 1.0) for k in range(6)]
    return mix(*parts, (kit.glass_hum(1.0, rng, 587.3, 0.5) * 0.15, 0, 1.0))


@_w("mod/shatter", "얼어붙은 것이 깨짐: 유리·얼음이 와장창", n=6, vol=-2)
def _shatter(rng, i):
    return mix((pick("GLASBrk_", rng) * 0.8, 0, 1.0), (_fs("ice_crunch", rng, 0.4, -2) * 0.6, 0, 1.0), (kit.shard_tinkle(rng, 0.9, 12) * 0.5, 0.05, 1.0))


@_w("mod/melt_burst", "얼음·결정이 녹아 터짐: 쉭 하는 김 + 물 튐", n=4, vol=-4)
def _melt(rng, i):
    return mix((_fs("steam", rng, 0.9, 0) * 0.8, 0, 1.0), (_fs("splash", rng, 0.4, 2) * 0.5, 0.05, 1.0))


@_w("mod/root_burst", "뿌리가 땅을 뚫고 솟음: 흙 들림 + 나무 삐걱", n=5, vol=-3)
def _root(rng, i):
    return mix((_fs("earth", rng, 0.6, -2), 0, 1.0), (_fs("wood_creak", rng, 0.6, -3) * 0.6, 0.05, 1.0), (_fs("twig", rng, 0.3, -2) * 0.5, 0.1, 1.0))


@_w("mod/thorn", "가시가 번짐: 마른 가지가 연달아 뚝뚝", n=5, vol=-6)
def _thorn(rng, i):
    return mix(*[(_fs("twig", rng, 0.25, rng.uniform(-2, 3)) * 0.7, k * 0.08 + rng.uniform(0, 0.03), 1.0) for k in range(4)])


@_w("mod/bind", "묶임: 밧줄·사슬이 확 조여짐", n=5, vol=-4)
def _bind(rng, i):
    return mix((_fs("rope_swish", rng, 0.4, 0) * 0.6, 0, 1.0), (_fs("chain", rng, 0.5, 0) * 0.6, 0.1, 1.0))


@_w("mod/net", "그물이 펼쳐짐: 밧줄이 휘날려 덮침", n=4, vol=-5)
def _net(rng, i):
    return mix((kit.whoosh(0.5, rng, 300, 1800, 0.5) * 0.5, 0, 1.0), (_fs("rope_swish", rng, 0.6, -1), 0.05, 1.0))


@_w("mod/mark_burst", "표식이 터짐: 룬 표식이 깨지며 짧은 종 + 퍽", n=5, vol=-4)
def _mark_burst(rng, i):
    return mix((_chime(rng, [74, 75], 0.6, 1.0) * 0.5, 0, 1.0), (kit.impact(rng, "flesh", 0.6) * 0.6, 0, 1.0))


@_w("mod/mark_spread", "표식이 옆 적에게 옮겨 붙음: 짧은 룬 음이 미끄러짐", n=5, vol=-10)
def _mark_spread(rng, i):
    return _chime(rng, [69, 74], 0.5, 0.8) * 0.5


@_w("mod/wound_burst", "상처가 터짐: 깊게 파고드는 둔탁한 퍽 + 재가 튐", n=5, vol=-4)
def _wound(rng, i):
    return mix((resample_pitch(pick("GORESqsh_", rng), -4)[: sec(0.4)] * 0.4, 0, 1.0), (kit.impact(rng, "husk", 0.8), 0, 1.0))


@_w("mod/weaken", "약해짐: 내려가는 낮은 룬 음 + 숨 빠짐", n=4, vol=-8)
def _weaken(rng, i):
    t = real.glide(330, 180, 0.6, rng) * env_points(0.6, [(0, 0), (0.05, 1), (0.6, 0)]) * 0.25
    return mix((lp(t, 2000), 0, 1.0), (kit.whoosh(0.5, rng, 1800, 300, 0.3) * 0.3, 0, 1.0))


@_w("mod/refund", "룬빛·불씨가 되돌아옴: 작은 빛 알갱이가 올라오는 종", n=4, vol=-12, dist=15)
def _refund(rng, i):
    return _chime(rng, [74, 81], 0.6, 0.8) * 0.5


@_w("mod/ember_burst", "불씨가 터져 흩어짐", n=5, vol=-4)
def _ember_burst(rng, i):
    return mix((kit.ember_burst(rng, 0.8), 0, 1.0), (_fs("fire_whoosh", rng, 0.6, 1) * 0.5, 0, 1.0))


@_w("mod/star_pop", "별빛이 터짐: 맑은 종 + 작은 펑", n=6, vol=-4)
def _star_pop(rng, i):
    return mix((_chime(rng, [81, 86], 0.8, 1.0) * 0.6, 0, 1.0), (dsp.thump(0.3, 200, 80, 0.06) * 0.6, 0, 1.0),
               (hp(noise(0.2, rng, "pink"), 3000) * env_exp(0.2, 0.05) * 0.3, 0, 1.0))


@_w("mod/stars_fall", "별이 쏟아짐: 높은 바람이 내려오며 여러 번 박힘", n=4, vol=-3)
def _stars_fall(rng, i):
    parts = [(kit.whoosh(0.7, rng, 4000, 800, 0.8, q=1.5) * 0.4, 0, 1.0)]
    parts += [(mix((dsp.thump(0.3, 180, 70, 0.07), 0, 0.8), (_chime(rng, [86], 0.4, 1.0) * 0.3, 0, 1.0)), 0.55 + k * 0.12 + rng.uniform(0, 0.05), 1.0) for k in range(4)]
    return mix(*parts)


@_w("mod/grenade", "터지는 덫·폭탄이 이어서 터짐: 작은 쾅", n=6, vol=-3)
def _grenade(rng, i):
    return mix((dsp.thump(0.6, 110, 40, 0.15), 0, 1.0), (kit.debris(rng, 0.6, 0.5) * 0.5, 0.02, 1.0), (kit.ember_burst(rng, 0.5) * 0.4, 0, 1.0))


@_w("mod/trap_snap", "덫이 연달아 물림: 쇠 이빨이 철컥", n=5, vol=-4)
def _trap_snap(rng, i):
    return mix((pick("METLImpt_", rng)[: sec(0.3)] * 0.6, 0, 1.0), (pick("metalLatch", rng), 0, 1.0))


@_w("mod/trap_set", "덫이 다시 펴짐: 용수철 감기는 딸깍", n=4, vol=-8)
def _trap_set(rng, i):
    return mix((pick("metalClick", rng), 0, 1.0), (pick("MECHLock_", rng)[: sec(0.4)] * 0.5, 0.05, 1.0))


@_w("mod/sweep_mark", "쓸어 지날 자리 표시: 낮은 바람이 땅을 긁음", n=4, vol=-8)
def _sweep_mark(rng, i):
    return mix((kit.stone_scrape(rng, 0.4, -6) * 0.4, 0, 1.0), (kit.whoosh(0.4, rng, 200, 900, 0.5) * 0.3, 0, 1.0))


@_w("mod/petal", "꽃잎 같은 빛 조각이 날아감: 부드러운 바람 한 줄", n=5, vol=-10)
def _petal(rng, i):
    return kit.whoosh(0.35, rng, 900, 3500, 0.5, q=2.5) * 0.5


@_w("mod/light_jump", "빛이 다음 적에게 튐: 짧게 뛰는 찌릿 + 종", n=6, vol=-6)
def _light_jump(rng, i):
    z = bp(noise(0.12, rng), 2000, 9000) * env_exp(0.12, 0.03) * 0.5
    return mix((z, 0, 1.0), (_chime(rng, [86], 0.4, 1.0) * 0.3, 0, 1.0))


@_w("mod/split", "쓰러진 적에게서 탄이 갈라져 나감: 부챗살 바람", n=5, vol=-6)
def _split(rng, i):
    return mix(*[(kit.whoosh(0.3, rng, 600, 2800, 0.4) * 0.4, k * 0.04, 1.0) for k in range(3)])


@_w("mod/turn", "기술이 다음 적으로 꺾여 감: 짧은 휙", n=5, vol=-8)
def _turn(rng, i):
    return kit.whoosh(0.25, rng, 800, 2500, 0.4) * 0.6


@_w("mod/link", "기술끼리 이어짐: 두 종이 겹쳐 울림", n=5, vol=-6)
def _link(rng, i):
    return _chime(rng, [69, 76], 0.9, 0.9) * 0.6


@_w("mod/fire_link", "불이 이어 붙음: 불줄기가 쉭 건너감", n=5, vol=-5)
def _fire_link(rng, i):
    return mix((kit.fire_whoosh(rng, 0.6, 0.1) * 0.7, 0, 1.0), (kit.ember_burst(rng, 0.4) * 0.3, 0.3, 1.0))


@_w("mod/orbit_on", "둘레를 도는 빛이 생김: 낮게 감기는 윙", n=3, vol=-8)
def _orbit_on(rng, i):
    hum = kit.glass_hum(1.0, rng, 293.7, 3.0) * env_points(1.0, [(0, 0), (0.4, 1), (1.0, 0.6)]) * 0.35
    return mix((hum, 0, 1.0), (kit.whoosh(0.8, rng, 300, 1500, 0.6) * 0.3, 0, 1.0))


@_w("mod/orbit_end", "도는 빛이 꺼짐: 윙이 잦아듦", n=3, vol=-10)
def _orbit_end(rng, i):
    return kit.glass_hum(0.7, rng, 293.7, 2.0) * env_points(0.7, [(0, 0.6), (0.7, 0)]) * 0.35


@_w("mod/ring_wave", "빛 고리가 퍼져 나감: 넓게 번지는 바람 + 낮은 울림", n=5, vol=-4)
def _ring_wave(rng, i):
    return mix((kit.whoosh(0.9, rng, 200, 1800, 0.35, weight=1.6) * 0.7, 0, 1.0), (dsp.thump(0.8, 90, 40, 0.25) * 0.5, 0, 1.0))


@_w("mod/wall_up", "빛·돌 벽이 솟음: 땅이 갈라져 올라옴", n=4, vol=-3)
def _wall_up(rng, i):
    return mix((kit.stone_scrape(rng, 0.7, -8) * 0.6, 0, 1.0), (_fs("earth", rng, 0.6, -3) * 0.6, 0, 1.0), (dsp.thump(0.5, 80, 35, 0.15) * 0.5, 0.4, 1.0))


@_w("mod/wall_block", "벽이 탄·몸을 막음: 단단한 돌에 퍽", n=6, vol=-4)
def _wall_block(rng, i):
    return kit.impact(rng, "stone", 0.8)


@_w("mod/proj_turn", "탄이 방향을 틀어 쫓음: 짧은 휘파람 같은 바람", n=6, vol=-9)
def _proj_turn(rng, i):
    return kit.whoosh(0.3, rng, 1500, 4000, 0.5, q=3.0) * 0.6


@_w("mod/proj_hold", "탄이 공중에 멈춰 맴돎: 떨리는 윙", n=4, vol=-9)
def _proj_hold(rng, i):
    return kit.glass_hum(0.9, rng, 440, 6.0) * env_points(0.9, [(0, 0), (0.1, 1), (0.9, 0)]) * 0.35


@_w("mod/proj_grind", "탄이 제자리에서 갈아 댐: 거친 쇠 긁힘", n=4, vol=-7)
def _proj_grind(rng, i):
    return _fs("grind", rng, 0.8, 0) * 0.7


@_w("mod/proj_retrace", "탄이 왔던 길을 되감아 돌아옴: 거꾸로 감기는 바람", n=4, vol=-7)
def _proj_retrace(rng, i):
    return kit.whoosh(0.6, rng, 2500, 500, 0.85) * 0.6


@_w("mod/pulse_set", "맥동 자리가 놓임: 낮은 쿵 + 룬 음", n=4, vol=-7)
def _pulse_set(rng, i):
    return mix((dsp.thump(0.5, 100, 50, 0.15) * 0.6, 0, 1.0), (_chime(rng, [62], 0.8, 0.5) * 0.3, 0, 1.0))


@_w("mod/wind_stage", "바람이 한 단 더 거세짐", n=4, vol=-5)
def _wind_stage(rng, i):
    return kit.whoosh(1.0, rng, 200, 1600, 0.6, weight=1.4) * 0.6


@_w("mod/ghost_drop", "그림자 분신이 떨어져 남음: 속삭임이 빨려 듦", n=4, vol=-7)
def _ghost_drop(rng, i):
    return mix((_whisper(rng, 0.6) * 0.5, 0, 1.0), (kit.whoosh(0.5, rng, 2000, 400, 0.7) * 0.4, 0, 1.0))


@_w("mod/ghost_swap", "분신과 자리를 바꿈: 휙 하고 숨이 뒤바뀜", n=4, vol=-6)
def _ghost_swap(rng, i):
    return mix((kit.whoosh(0.3, rng, 400, 3000, 0.5) * 0.5, 0, 1.0), (kit.whoosh(0.3, rng, 3000, 400, 0.5) * 0.5, 0.15, 1.0))


@_w("mod/ghost_volley", "분신들이 한꺼번에 쏨: 여러 갈래 바람", n=4, vol=-5)
def _ghost_volley(rng, i):
    return mix(*[(kit.whoosh(0.35, rng, 700, 3000, 0.4) * 0.35, k * 0.05 + rng.uniform(0, 0.02), 1.0) for k in range(4)])


@_w("mod/glyph", "룬 글자가 이어지거나 뛰거나 겹침: 짧은 룬 종(글자마다 음이 다름)", n=8, vol=-8)
def _glyph(rng, i):
    return mix((_chime(rng, [RUNE[i % 4] + 12], 0.6, 0.9) * 0.6, 0, 1.0), (kit.whoosh(0.2, rng, 1500, 4000, 0.5) * 0.2, 0, 1.0))


@_w("mod/glyph_array", "룬 글자 판이 펼쳐짐: 여러 획이 동시에 새겨지며 울림", n=3, vol=-4)
def _glyph_array(rng, i):
    return mix((_chime(rng, RUNE, 1.6, 0.9) * 0.6, 0, 1.0), (kit.stone_scrape(rng, 0.5, 0) * 0.3, 0, 1.0))


@_w("mod/letters_write", "공중에 글자를 씀: 끌로 긋는 듯한 사각 + 빛", n=5, vol=-8)
def _letters_write(rng, i):
    return mix((hp(kit.stone_scrape(rng, 0.3, 4), 1500) * 0.5, 0, 1.0), (_chime(rng, [81], 0.5, 0.7) * 0.25, 0.05, 1.0))


@_w("mod/sentence_on", "룬 문장이 켜짐: 낮은 합창 같은 울림이 차오름", n=3, vol=-6)
def _sentence_on(rng, i):
    return mix((kit.ancient_hum(1.4, rng, 73.4, 0.6) * env_points(1.4, [(0, 0), (0.6, 1), (1.4, 0.6)]) * 0.5, 0, 1.0),
               (_chime(rng, [62, 69], 1.2, 0.6) * 0.4, 0.2, 1.0))


@_w("mod/sentence_grow", "룬 문장에 글자가 붙음: 음이 한 칸 올라감", n=4, vol=-8)
def _sentence_grow(rng, i):
    return _chime(rng, [RUNE[(i + 1) % 4] + 12], 0.7, 0.9) * 0.5


@_w("mod/sentence_end", "룬 문장이 끝나 터짐: 모은 음이 한꺼번에 깨짐", n=3, vol=-3)
def _sentence_end(rng, i):
    return mix((_chime(rng, [74, 81, 86], 1.2, 1.0) * 0.6, 0, 1.0), (dsp.thump(0.8, 90, 35, 0.25) * 0.7, 0, 1.0), (kit.shard_tinkle(rng, 0.8, 8) * 0.4, 0.05, 1.0))


@_w("mod/lanterns_up", "등불들이 떠오름: 작은 불꽃이 하나씩 켜짐", n=3, vol=-7)
def _lanterns_up(rng, i):
    return mix(*[(mix((_fs("candle_out", rng, 0.3, -6) * 0.4, 0, 1.0), (kit.fire_whoosh(rng, 0.3, 0.2) * 0.3, 0, 1.0)), k * 0.15, 1.0) for k in range(4)])


@_w("mod/beam_on", "빛줄기가 뻗음: 낮게 타오르는 윙이 켜짐", n=3, vol=-4)
def _beam_on(rng, i):
    return mix((kit.fire_whoosh(rng, 0.8, 0.1) * 0.5, 0, 1.0), (kit.glass_hum(0.8, rng, 146.8, 4.0) * env_points(0.8, [(0, 0), (0.15, 1), (0.8, 0.7)]) * 0.5, 0, 1.0))


@_w("mod/beam_off", "빛줄기가 꺼짐", n=3, vol=-8)
def _beam_off(rng, i):
    return kit.glass_hum(0.5, rng, 146.8, 4.0) * env_points(0.5, [(0, 0.7), (0.5, 0)]) * 0.5


@_w("mod/tower_sweep", "빛탑이 한 바퀴 쓸어 돎: 무거운 바람", n=3, vol=-5)
def _tower_sweep(rng, i):
    return kit.whoosh(1.0, rng, 150, 1200, 0.5, weight=2.0, ring=0.4) * 0.7


@_w("mod/catch", "날아온 탄을 받아 냄: 쇠에 맞고 튕김", n=5, vol=-4)
def _catch(rng, i):
    return mix((pick("impactMetal_light", rng), 0, 1.0), (kit.whoosh(0.2, rng, 2000, 600, 0.3) * 0.3, 0.03, 1.0))


@_w("mod/unique", "유물 효과 발동: 밝은 룬 종 + 짧은 빛 바람", n=4, vol=-5)
def _unique(rng, i):
    return mix((_chime(rng, [74, 81, 86], 0.9, 1.0) * 0.6, 0, 1.0), (kit.whoosh(0.4, rng, 1200, 4000, 0.4) * 0.3, 0, 1.0))


# 패시브(등불·나무) 발동 — 자주 나므로 작게
@_w("mod/tree_burst", "패시브 발동: 둘레가 펑 터짐", n=5, vol=-6)
def _tree_burst(rng, i):
    return mix((dsp.thump(0.5, 130, 50, 0.12) * 0.7, 0, 1.0), (kit.ember_burst(rng, 0.4) * 0.4, 0, 1.0))


@_w("mod/tree_shock", "패시브 발동: 찌릿한 번개 줄기", n=5, vol=-7)
def _tree_shock(rng, i):
    z = bp(noise(0.3, rng), 1500, 9000) * env_points(0.3, [(0, 0), (0.01, 1), (0.06, 0.3), (0.1, 0.8), (0.3, 0)]) * 0.5
    return mix((z, 0, 1.0), (dsp.thump(0.2, 200, 80, 0.05) * 0.4, 0, 1.0))


@_w("mod/tree_fire", "패시브 발동: 땅에 불이 붙음", n=4, vol=-7)
def _tree_fire(rng, i):
    return kit.fire_whoosh(rng, 0.8, 0.15) * 0.7


@_w("mod/tree_push", "패시브 발동: 둘레를 밀어내는 바람", n=4, vol=-7)
def _tree_push(rng, i):
    return kit.whoosh(0.5, rng, 200, 1400, 0.3, weight=1.5) * 0.7


@_w("mod/tree_heal", "패시브 발동: 적을 쓰러뜨려 숨이 돌아옴(따뜻한 숨 + 종)", n=4, vol=-9, dist=12)
def _tree_heal(rng, i):
    return mix((lp(noise(0.6, rng, "pink"), 1500) * env_points(0.6, [(0, 0), (0.2, 1), (0.6, 0)]) * 0.2, 0, 1.0), (_chime(rng, [69, 74], 0.8, 0.5) * 0.35, 0, 1.0))


@_w("mod/tree_tick", "패시브 발동: 짧은 빛 신호(겹침·메아리·쌍둥이·남음 등)", n=6, vol=-11)
def _tree_tick(rng, i):
    return _chime(rng, [RUNE[i % 4] + 24], 0.4, 0.8) * 0.5


@_w("mod/tree_cut", "패시브 발동: 피한 자리에 칼바람이 남음", n=4, vol=-7)
def _tree_cut(rng, i):
    return mix((kit.rec_swoosh(rng, 2, 0.8) * 0.6, 0, 1.0), (pick("knifeSlice", rng)[: sec(0.25)] * 0.3, 0.05, 1.0))


# ================================================================== 던전·보스 무대 규칙

@_w("world/bell_warn", "묘소 종이 울리려 함: 먼 데서 종이 한 번 낮게", n=3, vol=-2, dist=60)
def _bell_warn(rng, i):
    return dsp.reverb(dsp.bell(130.8, 4.0, rng, 0.5) * 0.6, "crypt", 0.5).mean(axis=1)


@_w("world/bell_bow", "묘소 종이 울려 망자가 고개 숙임: 무거운 종 셋 + 속삭임", n=2, vol=0, dist=70)
def _bell_bow(rng, i):
    b = dsp.bell(98.0, 5.0, rng, 0.6) * 0.6
    parts = [(b, k * 1.2, 1.0) for k in range(3)] + [(_fs("whisper_crowd", rng, 2.0, -2) * 0.3, 0.5, 1.0)]
    return dsp.reverb(mix(*parts), "crypt", 0.45).mean(axis=1)


@_w("world/coffin_open", "관 뚜껑이 밀려 열림: 돌 긁힘 + 쿵", n=4, vol=-3)
def _coffin(rng, i):
    return mix((_fs("stone_drag", rng, 1.2, -2), 0, 1.0), (dsp.thump(0.5, 90, 40, 0.15) * 0.6, 1.0, 1.0))


@_w("world/crypt_quiet", "묘소 방이 잠잠해짐: 바람이 가라앉고 먼 물방울", n=2, vol=-6, dist=60)
def _crypt_quiet(rng, i):
    return mix((kit.whoosh(1.5, rng, 600, 200, 0.2) * 0.3, 0, 1.0), (_fs("drip", rng, 0.4, 0) * 0.4, 1.2, 1.0))


@_w("world/law_warn", "심층 율법 경고: 땅속에서 차오르는 낮은 울림", n=4, vol=-4, dist=40)
def _law_warn(rng, i):
    return kit.ancient_hum(1.5, rng, 55, 2.0) * env_points(1.5, [(0, 0), (1.3, 1), (1.5, 0)]) * 0.6


@_w("world/law_edict", "새 율법이 곧 내려짐: 깊은 징 한 번", n=2, vol=-3, dist=80)
def _law_edict(rng, i):
    return dsp.reverb(dsp.bell(65.4, 5.0, rng, 0.3, 1.3) * 0.7, "rift", 0.5).mean(axis=1)


@_w("world/law_shadow", "그림자가 남음(율법): 차가운 속삭임", n=3, vol=-8)
def _law_shadow(rng, i):
    return _whisper(rng, 1.0) * 0.6


@_w("world/crack_spread", "땅 균열이 번져 나감: 바위가 쩍쩍 갈라짐", n=4, vol=-3, dist=40)
def _crack(rng, i):
    return mix(*[(resample_pitch(pick("impactMining", rng), rng.uniform(-9, -5)) * 0.6, k * 0.1, 1.0) for k in range(4)], (kit.debris(rng, 0.8, 0.5) * 0.4, 0.1, 1.0))


@_w("world/rune_break", "룬이 깨져 조각이 튐: 결정 깨짐 + 룬 종이 끊김", n=5, vol=-3)
def _rune_break(rng, i):
    return mix((pick("GLASBrk_", rng) * 0.6, 0, 1.0), (_chime(rng, [74, 75], 0.5, 1.0) * 0.5, 0, 1.0), (kit.shard_tinkle(rng, 0.7, 8) * 0.4, 0.05, 1.0))


@_w("world/light_trail", "퀘스트 빛 길이 놓임: 땅을 따라 번지는 가는 종 소리", n=3, vol=-10, dist=25)
def _light_trail(rng, i):
    return mix(*[(_chime(rng, [81 + k * 2], 0.5, 0.7) * 0.3, k * 0.12, 1.0) for k in range(4)])


@_w("boss/edge_fall", "보스 무대 가장자리가 무너져 내림: 큰 바위 붕괴", n=3, vol=0, dist=70)
def _edge_fall(rng, i):
    return mix((_fs("rockfall", rng, 2.0, -3), 0, 1.0), (kit.debris(rng, 1.6, 1.2) * 0.6, 0.1, 1.0), (dsp.thump(1.2, 60, 25, 0.4) * 0.7, 0, 1.0))


@_w("boss/slab_drop", "돌판이 떨어져 박힘", n=4, vol=-1, dist=60)
def _slab(rng, i):
    return kit.ground_slam(rng, 0.9)


@_w("boss/frame_down", "나무 틀이 무너짐: 들보가 꺾여 쿵", n=3, vol=-2, dist=50)
def _frame_down(rng, i):
    return mix((_fs("wood_creak", rng, 0.8, -4) * 0.6, 0, 1.0), (resample_pitch(pick("WOODImpt_", rng), -5), 0.5, 1.0), (dsp.thump(0.6, 80, 35, 0.2) * 0.6, 0.5, 1.0))


@_w("boss/cover_hit", "숨을 곳(돌 가림막)이 맞아 부서짐: 돌 조각 튐", n=5, vol=-4)
def _cover_hit(rng, i):
    return mix((kit.impact(rng, "stone", 1.0), 0, 1.0), (kit.debris(rng, 0.5, 0.3) * 0.5, 0.02, 1.0))


@_w("boss/cover_down", "가림막이 무너짐", n=3, vol=-2, dist=50)
def _cover_down(rng, i):
    return mix((_fs("rockfall", rng, 1.2, 0) * 0.8, 0, 1.0), (dsp.thump(0.7, 80, 30, 0.2) * 0.6, 0, 1.0))


@_w("boss/wax_hard", "흘러내린 밀랍이 굳음: 짜르르 굳는 소리", n=3, vol=-6)
def _wax(rng, i):
    return mix((dsp.crackle(0.9, rng, 30, 0.6) * 0.4, 0, 1.0), (_fs("ice_crunch", rng, 0.4, -6) * 0.4, 0.3, 1.0))


@_w("boss/lamp_spill", "등불이 쏟아짐: 유리 깨짐 + 불이 번짐", n=3, vol=-3)
def _lamp_spill(rng, i):
    return mix((pick("GLASBrk_", rng) * 0.6, 0, 1.0), (kit.fire_whoosh(rng, 0.8, 0.1) * 0.6, 0.05, 1.0))


@_w("boss/leaf_set", "문짝이 땅에 박혀 섬", n=3, vol=-3, dist=50)
def _leaf(rng, i):
    return mix((resample_pitch(pick("WOODImpt_", rng), -6), 0, 1.0), (dsp.thump(0.6, 75, 30, 0.2) * 0.7, 0, 1.0))


@_w("boss/arena_done", "보스 무대가 가라앉음: 먼 땅 울림이 잦아듦", n=2, vol=-4, dist=80)
def _arena_done(rng, i):
    return lp(kit.debris(rng, 2.0, 1.0), 900) * env_points(2.0, [(0, 1), (2.0, 0)]) * 0.7


@_w("boss/plan_cut", "보스의 수가 끊김(룬 한 칸이 깨짐): 끊기는 룬 음", n=3, vol=-4, dist=50)
def _plan_cut(rng, i):
    return mix((_chime(rng, [74, 73], 0.5, 1.0) * 0.6, 0, 1.0), (pick("GLASImpt_", rng)[: sec(0.3)] * 0.4, 0, 1.0))


@_w("boss/away", "보스가 물러남: 무거운 걸음이 멀어지는 바람", n=2, vol=-4, dist=60)
def _boss_away(rng, i):
    return kit.whoosh(1.2, rng, 900, 150, 0.4, weight=2.0) * 0.6


# ================================================================== 적·짐승·외성 망루

@_w("enemy/foe_signal", "적이 서로 부름: 먼 휘파람·뿔 소리", n=4, vol=-4, dist=60)
def _foe_signal(rng, i):
    try:
        x = _fs("voice_call", rng, 1.2, -1)
    except Exception:
        x = np.zeros(sec(0.3), np.float32)
    return dsp.reverb(lp(x, 4000) * 0.6, "field", 0.3).mean(axis=1)


@_w("enemy/beast_dusk", "해 질 녘 짐승 우두머리가 깨어남: 먼 늑대 울음", n=2, vol=-3, dist=90)
def _beast_dusk(rng, i):
    return dsp.reverb(lp(_fs("wolf", rng, 3.0, -2), 5000), "field", 0.4).mean(axis=1)


@_w("enemy/beast_eyes", "어둠 속에서 짐승 눈이 빛남: 낮은 숨 + 서늘한 바람", n=3, vol=-8)
def _beast_eyes(rng, i):
    return mix((_fs("breath_beast", rng, 1.0, -3) * 0.6, 0, 1.0), (kit.whoosh(1.0, rng, 400, 150, 0.6) * 0.2, 0, 1.0))


@_w("enemy/beast_gorge", "짐승이 쓰러진 것을 뜯음: 씹는 소리", n=3, vol=-6)
def _beast_gorge(rng, i):
    return _fs("chew", rng, 1.2, -4) * 0.8


@_w("world/watch_warn", "외성 망루의 경보가 곧 울림: 짧은 나팔 두 번", n=2, vol=-2, dist=90)
def _watch_warn(rng, i):
    try:
        h = resample_pitch(kit.seg("FSship_horn_", rng, -30, 0.4, 0.8), -2)
    except (KeyError, IndexError):
        h = dsp.drone(0.8, rng, 110, 0.4)
    return dsp.reverb(mix((h * 0.6, 0, 1.0), (h * 0.6, 0.9, 1.0)), "field", 0.4).mean(axis=1)


@_w("world/watch_fell", "망루 경비가 쓰러짐: 갑옷이 무너지고 뿔이 굴러감", n=3, vol=-3)
def _watch_fell(rng, i):
    return mix((_fs("metal_fall", rng, 1.2, -2), 0, 1.0), (pick("METLImpt_MetalObjDrop", rng) * 0.4, 0.4, 1.0))


@_w("world/watch_settled", "망루가 잠잠해짐: 바람만 남음", n=2, vol=-10, dist=60)
def _watch_settled(rng, i):
    return lp(kit.whoosh(1.6, rng, 500, 200, 0.3), 1200) * 0.4


@_w("world/watch_tangle", "망루 병사들이 서로 엉킴: 사슬·방패 부딪침", n=3, vol=-5)
def _watch_tangle(rng, i):
    return mix((_fs("chain", rng, 0.6, 0), 0, 1.0), (pick("impactMetal_heavy", rng) * 0.5, 0.2, 1.0))


@_w("world/watch_truce", "망루와 잠시 휴전: 무기를 내리는 쇠 소리", n=2, vol=-8)
def _watch_truce(rng, i):
    return mix((pick("METLHndl_", rng)[: sec(0.5)] * 0.6, 0, 1.0), (pick("CLOTHMvmt_", rng)[: sec(0.4)] * 0.4, 0.2, 1.0))


@_w("world/horde_hush", "무리가 잠시 멎음: 숨죽인 바람", n=2, vol=-8, dist=60)
def _horde_hush(rng, i):
    return lp(noise(2.0, rng, "pink"), 600) * env_points(2.0, [(0, 0), (0.5, 1), (2.0, 0)]) * 0.3


@_w("hero/lamp_pool", "심지가 자리를 지키는 빛 웅덩이를 놓음: 따뜻한 윙 + 불꽃", n=3, vol=-6, dist=15)
def _lamp_pool(rng, i):
    return mix((kit.fire_whoosh(rng, 0.7, 0.3) * 0.5, 0, 1.0), (kit.glass_hum(1.0, rng, 220, 1.0) * env_points(1.0, [(0, 0), (0.3, 1), (1.0, 0)]) * 0.3, 0, 1.0))


@_w("hero/lamp_push", "숨등을 부어 둘레를 밀어냄: 빛 바람이 확", n=3, vol=-4, dist=15)
def _lamp_push(rng, i):
    return mix((kit.whoosh(0.6, rng, 300, 2500, 0.25, weight=1.4) * 0.7, 0, 1.0), (_chime(rng, [69, 74], 0.8, 0.6) * 0.3, 0, 1.0))


# ================================================================== 직업 장치·모두 깨어남(g1.3.518, 본판 517의 새 소식)

@_w("device/ember_flare", "파수꾼 불꽃 고리: 몸에서 불길이 둥글게 확 퍼짐(실제 불 녹음) + 낮은 쿵 + 흩어지는 불씨", n=4, vol=-3, mx=2)
def _dev_ember_flare(rng, i):
    ring = kit.fire_whoosh(rng, 0.7, 0.08)
    return mix((dsp.thump(0.5, 95, 38, 0.14) * 0.7, 0, 1.0), (ring, 0, 1.0), (kit.ember_burst(rng, 0.9) * 0.6, 0.12, 1.0),
               (dsp.crackle(0.8, rng, 40, 1.0) * 0.35, 0.15, 1.0))


@_w("device/chase_line", "길잡이 이어 쫓기: 표식 사이를 바람 칼날이 날카롭게 그음(실제 휘두름 녹음, 높고 짧게)", n=6, vol=-5, mx=3)
def _dev_chase_line(rng, i):
    cut = kit.whoosh(0.32, rng, 1800, 6500, 0.35, q=2.2, ring=0.6)
    tail = kit.whoosh(0.5, rng, 900, 2500, 0.2, q=1.4) * 0.35
    return mix((cut, 0, 1.0), (tail, 0.12, 1.0), (resample_pitch(pick("impactWood_light", rng), 6)[: sec(0.08)] * 0.25, 0.1, 1.0))


@_w("device/glyph_link", "점등사 글자 잇기: 새긴 글자끼리 빛줄이 차례로 이어지며 맑은 종이 오름(실제 종·유리 녹음)", n=5, vol=-5, mx=2)
def _dev_glyph_link(rng, i):
    notes = [RUNE[(i + k) % 4] + 12 for k in range(3)]
    out = [(_chime(rng, [m], 0.7, 0.9) * (0.5 - 0.08 * k), 0.09 * k, 1.0) for k, m in enumerate(notes)]
    out.append((kit.glass_hum(0.6, rng, dsp.mtof(notes[-1]), 3.0) * env_points(0.6, [(0, 0), (0.1, 1), (0.6, 0)]) * 0.25, 0.05, 1.0))
    out.append((kit.whoosh(0.35, rng, 2500, 7000, 0.4, q=3.0) * 0.2, 0, 1.0))
    return mix(*out)


@_w("device/auto_rush", "모두 깨어남: 몸에 붙은 룬들이 한꺼번에 깨어남 — 낮은 현이 차오르고 종 여럿이 겹쳐 울린 뒤 쿵", n=3, vol=-2, mx=1, dist=40)
def _dev_auto_rush(rng, i):
    d = 1.2
    rise = real.glide(90, 180, d, rng) * env_points(d, [(0, 0), (d * 0.85, 1), (d, 0.2)]) * 0.45
    bells = _chime(rng, RUNE, 1.4, 1.0) * 0.5
    return mix((rise, 0, 1.0), (bells, d * 0.7, 1.0), (dsp.thump(0.8, 110, 35, 0.25) * 0.8, d * 0.85, 1.0),
               (kit.whoosh(0.9, rng, 300, 2500, 0.8, weight=1.3) * 0.4, 0.3, 1.0))
