"""징발군 여섯(g1.3.434~442)의 제 목소리·공격 소리와 조로 싸우는 소식 소리 (g1.3.463).

전에는 여섯 모두 다른 적의 목소리를 빌려 썼고(VOICE_AS: 방패병 = 얼굴 없는 방패, 쇠뇌병 = 쇠뇌꾼, 나머지 = 약탈자·노예상),
부름·물러남·약병 꺼내기·늦게 터지는 살·연쇄 끝 벼락은 뜻이 비슷한 다른 소리를 임시로 쓰고 있었다.
- 사람마다 다른 배우(Freesound CC0 남자 기합·아픔 녹음, 한 병사 = 한 녹음). 말(낱말)이 든 녹음은 쓰지 않는다.
  방패병 = 굵은 기합 / 쇠뇌병 = 일꾼 기합 / 사슬잡이 = 거친 숨 / 약병잡이 = 차분한 기합 / 조장 = 외치는 기합 / 서기 = 짧고 가벼운 기합.
- enemy/troop_called(먼 나팔 + 달려오는 갑옷 발) · enemy/troop_fall(짧은 호루라기 같은 휘파람 + 방패 들고 물러나는 쇠 소리) ·
  enemy/troop_draw(약병 마개 + 무릎 꿇는 옷 소리) · proj/stick(살이 땅에 박히고 심지가 타들어감) · mod/end_bolt(가지 끝 벼락).
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, pick, resample_pitch, sec

# 병사 → (기합 녹음, 아픔 녹음들, 음 높이, 설명)
LEVY = {
    "levy_shield": ("FSvo_m_effort_511023", ["FSvo_m_hurt_256603"], -1.5, "징발군 방패병"),
    "levy_bow": ("FSvo_m_effort_517858", ["FSvo_m_hurt_257709", "FSvo_m_hurt_257710"], 0.0, "징발군 쇠뇌병"),
    "levy_catch": ("FSvo_m_effort_218895", ["FSvo_m_hurt_218895"], -0.5, "징발군 사슬잡이"),
    "levy_draw": ("FSvo_m_effort_467132", ["FSvo_m_hurt_528732"], 0.5, "징발군 약병잡이"),
    "levy_chief": ("FSvo_m_effort_718967", ["FSvo_m_hurt_770124"], -1.0, "징발군 조장"),
    "levy_clerk": ("FSvo_m_effort_517848", ["FSvo_m_hurt_547209", "FSvo_m_hurt_719053"], 1.0, "징발군 서기"),
}


def _seg(pre: str, rng, maxlen: float, take: float | None = None, semis: float = 0.0) -> np.ndarray:
    try:
        x = kit.seg(pre, rng, -30, 0.08, maxlen)
    except (KeyError, IndexError):
        return np.zeros(sec(0.2), np.float32)
    if take is not None:
        x = dsp.fade(x[: sec(take)], 0.003, take * 0.35)
    return dsp.pshift(x, semis + rng.uniform(-0.4, 0.4)) if semis else x


def _vox(kind: str, what: str, rng) -> np.ndarray:
    eff, hurts, semis, _ = LEVY[kind]
    if what == "attack":
        return hp(_seg(eff, rng, 0.6, rng.uniform(0.25, 0.4), semis), 100)
    if what == "spot":   # 알아챔: 힘 준 짧은 외침 두 번(낱말 없음)
        a = _seg(eff, rng, 0.5, 0.3, semis + 1)
        return mix((a, 0, 1.0), (_seg(eff, rng, 0.5, 0.3, semis + 1) * 0.8, 0.32, 1.0))
    if what == "idle":   # 서성임: 낮게 숨을 고르는 소리
        x = _seg("HMNBrth_MaleBreathing", rng, 1.2, rng.uniform(0.6, 1.0), semis * 0.5)
        return lp(x, 3000) * 0.6
    if what == "hurt":
        return hp(_seg(str(rng.choice(hurts)), rng, 0.9, None, semis), 100)
    # death: 아픔 녹음을 길게 + 숨이 빠짐
    x = _seg(str(rng.choice(hurts)), rng, 1.4, None, semis - 0.5)
    br = lp(_seg("HMNBrth_MaleBreathing", rng, 1.0, 0.7, -1), 2000) * 0.4
    return mix((x, 0, 1.0), (br, len(x) / dsp.SR * 0.8, 1.0))


def _attack(kind: str, rng) -> np.ndarray:
    if kind == "levy_shield":   # 방패로 밀치기
        return mix((kit.whoosh(0.4, rng, 150, 900, 0.5, weight=2.0), 0, 0.8), (resample_pitch(pick("impactWood_heavy", rng), -4) * 0.6, 0.25, 1.0),
                   (pick("CLOTHMvmt_MovementWithGear", rng)[: sec(0.4)] * 0.4, 0, 1.0))
    if kind == "levy_bow":      # 쇠뇌 시위를 걸고 방아쇠
        return mix((pick("metalClick", rng), 0, 1.0), (pick("MECHLock_", rng)[: sec(0.3)] * 0.5, 0.05, 1.0))
    if kind == "levy_catch":    # 사슬 그물을 던짐
        return mix((kit.whoosh(0.5, rng, 250, 1500, 0.5), 0, 0.8), (kit.chain_rattle(rng, 0.6) * 0.6, 0.05, 1.0))
    if kind == "levy_chief":    # 무거운 칼 내려침 + 장비
        return mix((kit.rec_swoosh(rng, -4, 1.1), 0, 1.0), (pick("CLOTHMvmt_MovementWithGear", rng)[: sec(0.5)] * 0.4, 0, 1.0))
    # 약병잡이·서기: 짧은 단검·곤봉
    return mix((kit.rec_swoosh(rng, 1, 0.8), 0, 1.0), (kit.whoosh(0.25, rng, 500, 2500, 0.5) * 0.4, 0, 1.0))


for _k in LEVY:
    def _mk(k=_k):
        who = LEVY[k][3]
        for what, n, vol in (("spot", 5, 0), ("idle", 6, -6), ("attack", 8, -1), ("hurt", 8, -3), ("death", 5, 0)):
            snd(f"enemy/{k}/vo_{what}", n=n, cat="enemy_vox", bus="Voice", vol=vol, max=2 if what != "hurt" else 3, dist=28,
                desc=f"{who} 목소리 — {what}")(lambda rng, i, w=what: _vox(k, w, rng))
        snd(f"enemy/{k}/attack", n=5, cat="enemy_act", max=3, desc=f"{who} 공격")(lambda rng, i: _attack(k, rng))
    _mk()


# ------------------------------------------------------------------ 조로 싸우는 소식

def _horn(rng, dur: float, semis: float) -> np.ndarray:
    try:
        h = resample_pitch(kit.seg("FSship_horn_", rng, -30, 0.4, dur), semis)
    except (KeyError, IndexError):
        h = dsp.drone(dur, rng, 110, 0.4)
    return lp(h, 3500)


@snd("enemy/troop_called", n=3, cat="enemy_act", vol=-2, max=2, dist=80, desc="징발군이 다른 조를 부름: 먼 나팔 한 번 + 달려오는 갑옷 발소리")
def _called(rng, i):
    horn = dsp.reverb(_horn(rng, 1.4, -3) * 0.6, "field", 0.4).mean(axis=1)
    steps = mix(*[(lp(resample_pitch(pick("FEETHmn_ShoeDirtRun", rng), -2), 3000) * 0.35, 1.0 + k * 0.17 + rng.uniform(0, 0.05), 1.0) for k in range(8)],
                *[(kit.seg("CHAINMvmt_", rng, -32, 0.1, 0.3) * 0.15, 1.1 + k * 0.34, 1.0) for k in range(4)])
    return mix((horn, 0, 1.0), (steps, 0, 1.0))


@snd("enemy/troop_fall", n=3, cat="enemy_act", vol=-3, max=2, dist=60, desc="징발군 조가 물러나 다시 모임: 짧은 나팔 둘 + 방패를 들고 뒤로 뛰는 쇠 소리")
def _fall(rng, i):
    h = _horn(rng, 0.5, 0)
    return mix((h * 0.5, 0, 1.0), (h * 0.5, 0.35, 1.0),
               *[(resample_pitch(pick("impactPlate_light", rng), -3) * 0.2, 0.7 + k * 0.2 + rng.uniform(0, 0.05), 1.0) for k in range(4)])


@snd("enemy/troop_draw", n=4, cat="enemy_act", vol=-5, max=2, dist=20, desc="약병잡이가 쓰러진 동료 곁에 무릎 꿇고 약병 마개를 땀")
def _draw(rng, i):
    kneel = pick("CLOTHMvmt_", rng)[: sec(0.5)] * 0.6
    cork = mix((pick("GLASImpt_", rng)[: sec(0.15)] * 0.3, 0, 1.0), (bp(noise(0.05, rng), 800, 4000) * env_exp(0.05, 0.01) * 0.6, 0.02, 1.0))
    return mix((kneel, 0, 1.0), (cork, 0.45, 1.0))


@snd("proj/stick", n=6, cat="impact", vol=-3, max=4, dist=25, desc="늦게 터지는 살이 땅에 박힘: 퍽 꽂힘 + 심지가 치직 타들어감")
def _stick(rng, i):
    thunk = resample_pitch(pick("impactWood_light", rng), rng.uniform(-4, -2))
    try:
        fuse = kit.seg("FSfuse_", rng, -32, 0.3, 1.0)
    except (KeyError, IndexError):
        fuse = dsp.crackle(0.8, rng, 60) * 0.5
    return mix((thunk, 0, 1.0), (kit.impact(rng, "wood", 0.4) * 0.4, 0, 1.0), (dsp.fade(fuse, 0.02, 0.2) * 0.4, 0.06, 1.0))


@snd("mod/end_bolt", n=6, cat="impact", vol=-3, max=4, dist=30, desc="연쇄가 끝난 자리에 벼락: 쩍 갈라지는 번개 + 땅 울림")
def _end_bolt(rng, i):
    crack = bp(noise(0.35, rng), 1200, 10000) * env_points(0.35, [(0, 0), (0.005, 1), (0.04, 0.3), (0.07, 0.9), (0.35, 0)]) * 0.7
    return mix((crack, 0, 1.0), (dsp.thump(0.7, 110, 35, 0.2) * 0.8, 0.01, 1.0), (kit.ember_burst(rng, 0.4) * 0.3, 0.02, 1.0))
