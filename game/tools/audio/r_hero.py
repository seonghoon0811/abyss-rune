"""주인공: 발소리(바닥 7종) · 옷·멜빵 · 목소리 추임새(직업 3) · 피하기 · 숨등 · 맞음·쓰러짐 · 평타(직업 3) · 불씨."""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from r_world import fire_real
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec

# ------------------------------------------------------------------ 발소리
# 바닥: ash(잿빛 흙·들판) · grass(마른 풀) · stone(돌 포장·묘소) · gravel(갱도 자갈) · wood(나무 발판·집 안)
#       ancient(고대 검은 석재·합금 — 맑게 울림) · crystal(작은 심연 결정 바닥)

def _boot(rng) -> np.ndarray:
    """가죽 장화 밑창 소리(Kenney RPG 발소리)."""
    return resample_pitch(pick("footstep0", rng), rng.uniform(-2, 0))


def _gear(rng) -> np.ndarray:
    """등불 멜빵·버클이 걸음마다 아주 작게 짤랑."""
    x = pick("beltHandle", rng) if rng.random() < 0.6 else pick("metalClick", rng)
    return resample_pitch(x, rng.uniform(2, 6)) * 0.12


def _step(rng, surface: str, run: bool) -> np.ndarray:
    gait = "Run" if run else "Walk"
    if surface == "ash":
        a = pick(f"FEETHmn_ShoeDirt{gait}", rng)
        b = lp(pick(f"FEETHmn_ShoeSnow{gait}", rng), 3500) * 0.35   # 재가 사각 눌림
        parts = [(a, 0, 1.0), (b, 0.0, 1.0), (_boot(rng), 0.0, 0.35)]
    elif surface == "grass":
        a = pick(f"FEETHmn_ShoeGrass{gait}", rng)
        b = pick("footstep_grass", rng)
        parts = [(a, 0, 1.0), (resample_pitch(b, -2) * 0.4, 0, 1.0)]
    elif surface == "stone":
        a = pick(f"FEETHmn_ShoeConcrete{gait}", rng)
        parts = [(resample_pitch(a, -1.5), 0, 1.0), (_boot(rng), 0, 0.45), (pick("footstep_concrete", rng) * 0.3, 0, 1.0)]
    elif surface == "gravel":
        a = pick(f"FEETHmn_ShoeDirt{gait}", rng)
        g = resample_pitch(pick(f"FEETHmn_ShoeSnow{gait}", rng), -3)
        peb = kit.debris(rng, 0.35, 0.15) * 0.35
        parts = [(a, 0, 0.9), (hp(g, 600) * 0.6, 0, 1.0), (peb, 0.01, 1.0)]
    elif surface == "wood":
        a = pick(f"FEETHmn_ShoeWood{gait}", rng)
        parts = [(resample_pitch(a, -2), 0, 1.0), (pick("footstep_wood", rng) * 0.5, 0, 1.0)]
        if rng.random() < 0.35:
            parts.append((resample_pitch(pick("creak", rng), rng.uniform(0, 4)) * 0.12, 0.02, 1.0))
    elif surface == "ancient":
        a = pick(f"FEETHmn_ShoeConcrete{gait}", rng)
        m = pick(f"FEETHmn_ShoeMetal{gait}", rng)
        ring = dsp.bell(rng.uniform(180, 240), 0.8, rng, 0.35) * 0.05   # 이음매 없는 검은 석재가 낮게 울림
        parts = [(resample_pitch(a, -2), 0, 0.9), (lp(m, 2500) * 0.35, 0, 1.0), (ring, 0, 1.0)]
    elif surface == "crystal":
        a = pick(f"FEETHmn_ShoeConcrete{gait}", rng)
        t = kit.shard_tinkle(rng, 0.35, 2) * 0.12
        c = resample_pitch(pick("impactGlass_light", rng), rng.uniform(2, 6)) * 0.15
        parts = [(a, 0, 0.9), (t, 0.0, 1.0), (c, 0, 1.0)]
    else:
        raise ValueError(surface)
    if rng.random() < 0.4:
        parts.append((_gear(rng), rng.uniform(0.0, 0.03), 1.0))
    # g1.3.235 자주 들리는 소리 다듬기: 걸음마다 무게·밝기가 조금씩 다르게(같은 녹음이 되풀이되는 티 줄임)
    y = mix(*parts)
    y = lp(y, rng.uniform(5500, 11000)) if rng.random() < 0.6 else y
    return y * rng.uniform(0.8, 1.05)


for _s in ("ash", "grass", "stone", "gravel", "wood", "ancient", "crystal"):
    for _run in (False, True):
        def _mk(s=_s, r=_run):
            snd(f"hero/step_{s}_{'run' if r else 'walk'}", n=14, cat="foot", pitch=0.05, max=3, dist=18,
                desc=f"주인공 발소리 — {s} {'뛰기' if r else '걷기'}")(lambda rng, i: _step(rng, s, r))
        _mk()

for _s in ("ash", "stone", "wood", "ancient", "crystal", "gravel"):
    def _mk_land(s=_s):
        def f(rng, i):
            land = {"ash": "FEETHmn_ShoeDirtLand", "stone": "FEETHmn_ShoeConcreteLand", "wood": "FEETHmn_ShoeWoodLand",
                    "ancient": "FEETHmn_ShoeMetalLand", "crystal": "FEETHmn_ShoeConcreteLand", "gravel": "FEETHmn_ShoeDirtLand"}[s]
            return mix((resample_pitch(pick(land, rng), -2), 0, 1.0), (dsp.thump(0.3, 110, 45, 0.07), 0, 0.5),
                       (_step(rng, s, True), 0.05, 0.6))
        snd(f"hero/land_{s}", n=3, cat="foot", vol=3, max=2, desc=f"도약·구르기 끝 착지 — {s}")(f)
    _mk_land()


@snd("hero/cloth", n=8, cat="cloth", max=2, dist=12, desc="겹친 두건 망토·가죽 옷 스침(몸을 돌리거나 멈출 때)")
def _cloth(rng, i):
    x = pick("CLOTHMvmt_", rng) if rng.random() < 0.6 else pick("cloth", rng)
    return resample_pitch(x, rng.uniform(-3, 0))


@snd("hero/gear_rattle", n=5, cat="cloth", max=2, dist=12, desc="등불 멜빵·버클·칼집이 흔들리는 소리(뛰기 시작·멈춤)")
def _gear_rattle(rng, i):
    return mix((pick("CLOTHMvmt_MovementWithGear", rng), 0, 1.0), (_gear(rng) * 3, 0.02, 1.0))


# ------------------------------------------------------------------ 목소리(추임새)
# 직업·성별마다 목소리 = 한 사람(같은 배우 녹음 묶음에서만 고름 — 섞으면 한 사람 같지 않다). 20~30대, 음높이는 ±1반음 안에서만 다듬고
# 거칠게 비틀지 않는다(성훈 님 12-23 「20~30대 남성 여성 목소리로, 이상하게 말고」).
#   파수꾼 남 = Oculus 남1(낮고 두꺼움) · 길잡이 남 = Oculus 남2(날렵) · 점등사 남 = Freesound R21-14 남자(차분)
#   파수꾼 여 = Oculus 여1(단단함) · 길잡이 여 = Freesound R21-15 여자 싸움 기합(날렵) · 점등사 여 = Oculus 여2(맑고 차분)
VOICES = {
    ("berserker", "m"): {"effort": ["VOXEfrt_Male01Effort"], "hurt": ["VOXMale_Male01Hurt"], "death": ["VOXMale_Male01Death_"],
                         "scream": ["VOXMale_Male01DeathScream"], "breath": "HMNBrth_MaleBreathing", "semis": -1.0},
    ("hunter", "m"): {"effort": ["VOXEfrt_Male02Effort"], "hurt": ["VOXMale_Male02Hurt"], "death": ["VOXMale_Male02Death_"],
                      "scream": ["VOXMale_Male02DeathScream"], "breath": "HMNBrth_MaleBreathing", "semis": -0.2},
    ("mage", "m"): {"effort": ["FSvo_m_effort_481753"], "hurt": ["FSvo_m_effort_481753"], "death": ["VOXMale_Male02Death_"],
                    "scream": ["VOXScrm_MaleScream"], "breath": "HMNBrth_MaleBreathing", "semis": 0.3},
    ("berserker", "f"): {"effort": ["VOXEfrt_Female01Effort"], "hurt": ["VOXFem_Female01Hurt"], "death": ["VOXFem_Female01Death_"],
                         "scream": ["VOXFem_Female01DeathScream"], "breath": "HMNBrth_FemaleBreathing", "semis": -0.6},
    ("hunter", "f"): {"effort": ["FSvo_f_effort_482814"], "hurt": ["FSvo_f_effort_482814"], "death": ["VOXFem_Female02Death_"],
                      "scream": ["VOXFem_Female02DeathScream"], "breath": "FSvo_f_breath_435468", "semis": 0.0},
    ("mage", "f"): {"effort": ["VOXEfrt_Female02Effort"], "hurt": ["VOXFem_Female02Hurt"], "death": ["VOXFem_Female02Death_"],
                    "scream": ["VOXFem_Female02DeathScream"], "breath": "HMNBrth_FemaleBreathing", "semis": 0.3},
}
VOICE = {"berserker": None, "hunter": None, "mage": None}   # 직업 목록(옛 이름 — 다른 모듈이 씀)


def _vox(rng, cls: str, what: str, maxlen: float = 3.0, take: float | None = None, g: str = "m") -> np.ndarray:
    v = VOICES[(cls, g)]
    x = kit.seg(str(rng.choice(v[what])), rng, -32, 0.1, maxlen)
    if take is not None:
        x = dsp.fade(x[: sec(take)], 0.002, take * 0.35)
    x = dsp.pshift(x, v["semis"] + rng.uniform(-0.3, 0.3))
    return dsp.peak_eq(hp(x, 90 if g == "m" else 140), 2800, -2, 0.8)


def _breath(rng, cls: str, kind: str, g: str = "m") -> np.ndarray:
    """숨(그 사람의 숨소리 녹음 조각): out = 내쉼(힘 준 뒤) · in = 들이쉼(준비)."""
    v = VOICES[(cls, g)]
    x = kit.seg(v["breath"], rng, -30, 0.25, 1.2)
    x = dsp.pshift(x, v["semis"] * 0.5 + rng.uniform(-0.3, 0.3))
    return lp(x, 6000)


for (_c, _g) in VOICES:
    def _mk_voice(c=_c, g=_g):
        pre = f"hero/{c}/" if g == "m" else f"hero/{c}/f/"
        who = f"{c} {'남' if g == 'm' else '여'}"
        snd(f"{pre}vo_attack", n=8, cat="voice", bus="Voice", vol=-4, max=1, pos=False,
            desc=f"{who} 평타·짧은 힘 줌(헙·핫)")(lambda rng, i: _vox(rng, c, "effort", take=rng.uniform(0.16, 0.26), g=g))
        snd(f"{pre}vo_heavy", n=6, cat="voice", bus="Voice", vol=-2, max=1, pos=False,
            desc=f"{who} 큰 기술 힘 줌(흐읍 — 하!)")(lambda rng, i: mix((_breath(rng, c, "in", g) * 0.35, 0, 1.0),
                                                              (_vox(rng, c, "effort", take=rng.uniform(0.3, 0.45), g=g), 0.18, 1.0)))
        snd(f"{pre}vo_shout", n=4, cat="voice", bus="Voice", vol=0, max=1, pos=False,
            desc=f"{who} 궁극기 외침(짧게 끊은 함성)")(lambda rng, i: dsp.fade(_vox(rng, c, "scream", 4.0, g=g)[: sec(rng.uniform(0.6, 0.9))], 0.005, 0.25))
        snd(f"{pre}vo_hurt", n=8, cat="voice", bus="Voice", vol=1, max=1, pos=False,
            desc=f"{who} 맞음(윽·크)")(lambda rng, i: _vox(rng, c, "hurt", 0.9, g=g))
        snd(f"{pre}vo_hurt_big", n=4, cat="voice", bus="Voice", vol=3, max=1, pos=False,
            desc=f"{who} 크게 맞음(생명 많이 깎임)")(lambda rng, i: _vox(rng, c, "death", 1.0, take=0.55, g=g))
        snd(f"{pre}vo_down", n=3, cat="voice", bus="Voice", vol=0, max=1, pos=False,
            desc=f"{who} 쓰러짐")(lambda rng, i: _vox(rng, c, "death", 2.5, g=g))
        snd(f"{pre}vo_dash", n=6, cat="voice", bus="Voice", vol=-8, max=1, pos=False,
            desc=f"{who} 피하기 숨(훅)")(lambda rng, i: dsp.fade(_breath(rng, c, "out", g)[: sec(0.3)], 0.003, 0.12))
        snd(f"{pre}vo_breath_tired", n=4, cat="voice", bus="Voice", vol=-10, max=1, pos=False,
            desc=f"{who} 생명 적을 때 거친 숨")(lambda rng, i: mix(*[(_breath(rng, c, "out", g), k * 0.75, 1.0) for k in range(3)]))
        snd(f"{pre}vo_revive", n=2, cat="voice", bus="Voice", vol=-4, max=1, pos=False,
            desc=f"{who} 다시 일어남(깊은 들숨)")(lambda rng, i: mix((_breath(rng, c, "in", g), 0, 1.0), (_breath(rng, c, "out", g) * 0.7, 0.7, 1.0)))
        snd(f"{pre}vo_drink", n=3, cat="voice", bus="Voice", vol=-8, max=1, pos=False,
            desc=f"{who} 숨등을 부은 뒤 숨 돌림(하아)")(lambda rng, i: dsp.fade(_breath(rng, c, "out", g)[: sec(0.6)], 0.01, 0.3))
    _mk_voice()


# ------------------------------------------------------------------ 피하기(직업 3)

@snd("hero/berserker/dash", n=8, cat="weapon", max=2, desc="파수꾼 돌진 피하기: 무거운 발 디딤 + 망토 펄럭 + 대검 끌리는 바람")
def _dash_b(rng, i):
    d = 0.5
    return mix((kit.whoosh(d, rng, 150, 900, 0.35, weight=2.2), 0, 1.0), (_step(rng, "ash", True), 0, 0.9),
               (pick("CLOTHMvmt_", rng), 0.02, 0.8), (_step(rng, "ash", True), 0.28, 0.7))


@snd("hero/hunter/dash", n=8, cat="weapon", max=2, desc="길잡이 파고드는 돌진: 가벼운 발 두 번 + 바람 가르는 소리")
def _dash_h(rng, i):
    return mix((kit.whoosh(0.35, rng, 400, 2600, 0.4), 0, 1.0), (_step(rng, "grass", True), 0, 0.7),
               (_step(rng, "ash", True), 0.16, 0.6), (pick("cloth", rng), 0.03, 0.6))


@snd("hero/mage/blink", n=4, cat="skill", max=2, desc="점등사 점멸: 등불이 꺼졌다 켜지듯 빛이 빨려들었다가 터짐(유리 숨)")
def _blink(rng, i):
    d = 0.6
    suck = kit.whoosh(0.25, rng, 3000, 600, 0.8, q=3) * 0.8
    pop = kit.rune_chime(rng, [74, 81], 0.6, 0.8, 0.015) * 0.35
    air = bp(noise(d, rng), 2500, 9000) * env_points(d, [(0, 0), (0.22, 1), (0.3, 0), (d, 0)]) * 0.3
    lamp = kit.fire_whoosh(rng, 0.4, 0.05) * 0.25
    return mix((suck, 0, 1.0), (air, 0, 1.0), (pop, 0.22, 1.0), (lamp, 0.22, 1.0))


@snd("hero/dash_ready", n=1, cat="ui", bus="UI", vol=-12, pos=False, desc="피하기 다시 쓸 수 있음(아주 작은 딸깍)")
def _dash_ready(rng, i):
    return resample_pitch(pick("metalClick", rng), 3) * 0.5


# ------------------------------------------------------------------ 숨등·생명
# g1.3.274: 병(마개·꿀꺽·유리)이 아니라 돌 두 쪽이 벌어지며 빛이 쏟아지는 소리

@snd("hero/breath_pour", n=3, cat="interact", max=1, pos=False, desc="숨등 붓기: 돌 두 쪽이 맞물림에서 풀림 → 빛이 숨처럼 쏟아짐 → 몸속에서 따뜻하게 울림")
def _breath_pour(rng, i):
    d = 1.5
    part = resample_pitch(pick("impactGlass_light", rng), -9) * 0.25
    stone = lp(resample_pitch(pick("footstep_concrete", rng), -5), 1800) * 0.6
    air = bp(noise(d, rng, "pink"), 500, 5200) * env_points(d, [(0, 0), (0.12, 0.2), (0.3, 1), (0.75, 0.3), (d, 0)]) * 0.45
    warm = kit.rune_chime(rng, [50, 57, 62, 69], 1.5, 0.35, 0.05) * 0.38
    body = lp(noise(d, rng, "brown"), 260) * env_points(d, [(0, 0), (0.35, 1), (d, 0)]) * 0.5
    return dsp.fade(mix((stone, 0, 1.0), (part, 0.01, 1.0), (air, 0.04, 1.0), (warm, 0.14, 1.0), (body, 0.1, 1.0)), 0.002, 0.3)


@snd("hero/breath_empty", n=1, cat="ui", bus="UI", vol=-4, pos=False, desc="숨등 바닥: 돌 두 쪽이 헛돌고 가는 숨만")
def _breath_empty(rng, i):
    air = bp(noise(0.35, rng, "pink"), 700, 3000) * env_points(0.35, [(0, 0), (0.05, 1), (0.35, 0)]) * 0.2
    return mix((lp(resample_pitch(pick("footstep_concrete", rng), -3), 2200) * 0.6, 0, 1.0), (air, 0.04, 1.0))


@snd("hero/breath_gain", n=2, cat="ui", bus="UI", vol=-12, pos=False, desc="숨등에 한 번 부을 만큼 빛이 다시 참(낮고 맑은 울림 하나)")
def _breath_gain(rng, i):
    return kit.rune_chime(rng, [69 + i * 2, 76 + i * 2], 0.7, 0.4, 0.03) * 0.5


@snd("hero/heartbeat", n=1, cat="voice", bus="SFX", vol=-6, pos=False, loop=True, desc="생명 30% 아래: 낮은 심장 박동(반복)")
def _heart(rng, i):
    d = 0.86 * 9   # 박동 수가 딱 맞아야 반복 이음매에서 박자가 안 튐
    y = np.zeros(sec(d), dtype=np.float32)
    for k in range(int(d / 0.86)):
        t = k * 0.86
        for j, (o, g) in enumerate(((0, 1.0), (0.17, 0.6))):
            b = dsp.thump(0.25, 70, 35, 0.06) * g
            s = sec(t + o)
            y[s:s + len(b)] += b[: len(y) - s]
    return lp(y, 200)


# ------------------------------------------------------------------ 맞음·쓰러짐(몸)

@snd("hero/hurt_body", n=10, cat="impact", vol=5, max=2, pos=False, desc="주인공이 맞음: 가죽 옷 위로 둔탁한 타격(목소리와 따로)")
def _hurt_body(rng, i):
    return mix((resample_pitch(pick("impactPunch_medium", rng), -3), 0, 1.0), (pick("cloth", rng) * 0.5, 0, 1.0),
               (dsp.thump(0.3, 120, 45, 0.08), 0, 0.7))


@snd("hero/down", n=1, cat="impact", vol=2, max=1, pos=False, desc="쓰러짐: 무릎 꿇고 칼이 땅에 떨어짐 + 빛이 꺼짐")
def _down(rng, i):
    fall = mix((resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -4), 0, 1.0), (dsp.thump(0.5, 90, 30, 0.15), 0, 0.8))
    sword = resample_pitch(pick("METLImpt_MetalObjDrop", rng), -5)
    fade_out = lp(noise(2.5, rng, "brown"), 200) * env_points(2.5, [(0, 0), (0.3, 1), (2.5, 0)]) * 0.5
    low = osc(dsp.glide(110, 40, 2.5, 1.2), 2.5) * env_points(2.5, [(0, 0), (0.4, 0.4), (2.5, 0)]) * 0.3
    return mix((fall, 0, 1.0), (sword, 0.35, 0.9), (fade_out, 0.4, 1.0), (low, 0.4, 1.0))


@snd("hero/revive", n=1, cat="rune", vol=0, max=1, pos=False, desc="귀환 지점에서 일어남: 등불이 다시 켜짐")
def _revive(rng, i):
    return mix((kit.fire_whoosh(rng, 1.4, 0.35), 0, 0.9), (kit.rune_chime(rng, [62, 69, 74, 77], 2.0, 0.6, 0.12) * 0.5, 0.3, 1.0))


# ------------------------------------------------------------------ 평타: 파수꾼(대검)

def _gs_swing(rng, heavy: float) -> np.ndarray:
    d = 0.42 + 0.12 * heavy
    w = kit.whoosh(d, rng, 160, 1200 + 300 * heavy, 0.5, weight=1.6 + heavy, ring=0.6)
    r = kit.rec_swoosh(rng, -5 - 2 * heavy, 1.0 + 0.15 * heavy) * 0.7
    grip = pick("cloth", rng) * 0.35   # 두 손이 자루를 다시 쥠·망토
    return mix((w, 0, 1.0), (r, 0.03, 1.0), (grip, 0, 1.0))


@snd("hero/berserker/swing1", n=10, cat="weapon", max=2, desc="파수꾼 평타 1타: 한 손 대각 베기 바람")
def _b_sw1(rng, i):
    return _gs_swing(rng, 0.0)


@snd("hero/berserker/swing2", n=10, cat="weapon", max=2, desc="파수꾼 평타 2타: 되베기(조금 더 무거움)")
def _b_sw2(rng, i):
    return _gs_swing(rng, 0.4)


@snd("hero/berserker/swing3", n=10, cat="weapon", vol=2, max=2, desc="파수꾼 평타 3타: 제자리 두 손 내려찍기(감는 바람 + 쿵)")
def _b_sw3(rng, i):
    wind = kit.whoosh(0.55, rng, 120, 900, 0.7, weight=3.0, ring=0.8)
    return mix((wind, 0, 1.0), (kit.rec_swoosh(rng, -8, 1.3) * 0.6, 0.12, 1.0))


@snd("hero/berserker/slam3", n=5, cat="impact", vol=1, max=2, desc="3타 칼끝이 땅에 박힘: 쿵 + 흙 튐 + 불씨")
def _b_slam3(rng, i):
    return mix((kit.ground_slam(rng, 0.7), 0, 1.0), (kit.ember_burst(rng, 0.6) * 0.5, 0.01, 1.0))


# 맞힘(바탕 재질별 — 적 종류가 고름)
for _m in ("flesh", "husk", "metal", "stone", "crystal", "wood"):
    def _mk_hit(m=_m):
        snd(f"hit/blade_{m}", n=12, cat="impact", max=5, pitch=0.06, desc=f"대검·칼이 {m} 몸에 맞음")(
            lambda rng, i: kit.blade_hit(rng, m, 1.0 + 0.3 * (i % 3) / 2))
        snd(f"hit/blade_{m}_crit", n=5, cat="impact", vol=3, max=3, desc=f"치명타 — {m}")(
            lambda rng, i: kit.blade_hit(rng, m, 1.4, crit=True))
        snd(f"hit/arrow_{m}", n=10, cat="impact", vol=-1, max=5, pitch=0.06, desc=f"화살이 {m} 몸에 박힘")(
            lambda rng, i: _arrow_hit(rng, m))
        snd(f"hit/rune_{m}", n=10, cat="impact", vol=-1, max=5, pitch=0.06, desc=f"룬 탄·룬빛이 {m} 몸에 터짐")(
            lambda rng, i: _rune_hit(rng, m))
    _mk_hit()


def _arrow_hit(rng, m: str) -> np.ndarray:
    thunk = resample_pitch(pick("impactWood_light", rng), rng.uniform(-2, 2))
    body = kit.impact(rng, m, 0.5) * 0.7
    quiver = osc(rng.uniform(140, 200), 0.25) * env_exp(0.25, 0.06) * osc(28, 0.25) * 0.15  # 깃대 떨림
    return mix((thunk, 0, 0.8), (body, 0, 1.0), (quiver, 0.01, 1.0))


def _rune_hit(rng, m: str) -> np.ndarray:
    burst = bp(noise(0.3, rng, "pink"), 600, 5000) * env_exp(0.3, 0.05)
    tone = kit.rune_chime(rng, None, 0.5, 0.7) * 0.35
    body = kit.impact(rng, m, 0.5) * 0.6
    return mix((burst, 0, 0.8), (tone, 0, 1.0), (body, 0, 1.0))


# ------------------------------------------------------------------ 평타: 길잡이(활)

def _bow_draw(rng, dur: float = 0.25) -> np.ndarray:
    """활 당김: 나무 활대가 휘며 삐걱 + 시위 당김."""
    cr = resample_pitch(pick("creak", rng), rng.uniform(3, 7))
    cr = dsp.fade(cr[: sec(dur)], 0.01, 0.05) * 0.5
    st = bp(noise(dur, rng, "pink"), 1500, 5000) * env_points(dur, [(0, 0), (dur, 1)]) * 0.12
    return mix((cr, 0, 1.0), (st, 0, 1.0))


def _bow_release(rng, power: float = 1.0) -> np.ndarray:
    """시위 놓음: 둔탁한 퉁 + 시위 떨림 + 화살 떠남."""
    f = rng.uniform(90, 120) / power ** 0.3
    twang = (osc(f, 0.35) + 0.4 * osc(f * 2.02, 0.35) + 0.2 * osc(f * 3.1, 0.35)) * env_exp(0.35, 0.07) * 0.5
    snap = bp(noise(0.05, rng), 800, 4000) * env_exp(0.05, 0.008) * 1.2
    thump = dsp.thump(0.2, 160, 70, 0.04) * 0.6
    leave = kit.whoosh(0.22, rng, 1500, 5000, 0.25, q=2.5) * 0.6
    return mix((snap, 0, 1.0), (twang, 0, 1.0), (thump, 0, 1.0), (leave, 0.01, 1.0))


@snd("hero/hunter/shot", n=12, cat="weapon", max=3, desc="길잡이 평타 화살: 당김 → 놓음")
def _h_shot(rng, i):
    return mix((_bow_draw(rng, 0.14) * 0.6, 0, 1.0), (_bow_release(rng), 0.12, 1.0))


@snd("hero/hunter/shot_pierce", n=4, cat="weapon", vol=2, max=2, desc="길잡이 3타 꿰는 화살: 끝까지 당겨 세게 놓음")
def _h_shot3(rng, i):
    return mix((_bow_draw(rng, 0.2), 0, 1.0), (_bow_release(rng, 1.6), 0.18, 1.2),
               (kit.whoosh(0.4, rng, 900, 3800, 0.2, q=2) * 0.7, 0.2, 1.0))


@snd("proj/arrow_fly", n=6, cat="weapon", vol=-8, max=4, pitch=0.08, dist=22, desc="화살이 지나가는 바람(깃이 우는 소리)")
def _arrow_fly(rng, i):
    d = 0.45
    w = kit.whoosh(d, rng, 1200, 4200, 0.35, q=4)
    flutter = w * (0.7 + 0.3 * osc(rng.uniform(40, 70), d))
    return flutter


@snd("proj/arrow_ground", n=6, cat="impact", vol=-4, max=4, desc="빗나간 화살이 땅·돌에 박힘")
def _arrow_ground(rng, i):
    return mix((resample_pitch(pick("impactWood_light", rng), rng.uniform(-1, 3)), 0, 0.7),
               (resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), 4) * 0.5, 0, 1.0))


# ------------------------------------------------------------------ 평타: 점등사(룬 탄)

@snd("hero/mage/bolt_cast", n=8, cat="skill", max=3, desc="점등사 룬 탄 쏨: 지팡이 끝 등불이 톡 튀며 빛 덩이가 떠남")
def _m_bolt(rng, i):
    note = int(rng.choice(dsp.PENTA_D)) + 12
    tone = kit.rune_chime(rng, [note], 0.5, 0.9) * 0.45
    puff = kit.fire_whoosh(rng, 0.3, 0.03) * 0.5
    leave = kit.whoosh(0.3, rng, 600, 3000, 0.3, q=2.5) * 0.6
    tap = resample_pitch(pick("impactWood_light", rng), 2) * 0.3   # 지팡이 끝을 튕김
    return mix((tap, 0, 1.0), (puff, 0.0, 1.0), (tone, 0.01, 1.0), (leave, 0.02, 1.0))


@snd("proj/bolt_fly", n=4, cat="skill", vol=-10, max=4, dist=22, desc="룬 탄이 나는 소리(작은 불꽃 덩이가 웅)")
def _bolt_fly(rng, i):
    d = 0.6
    return mix((fire_real(d, rng, 0.3) * env_points(d, [(0, 0), (0.1, 1), (d, 0)]), 0, 1.0),
               (kit.glass_hum(d, rng, dsp.mtof(74)) * env_points(d, [(0, 0), (0.1, 0.3), (d, 0)]), 0, 1.0))


@snd("proj/bolt_burst", n=6, cat="skill", max=4, desc="룬 탄이 터짐(작은 둘레 폭발)")
def _bolt_burst(rng, i):
    return mix((kit.ember_burst(rng, 0.6), 0, 1.0), (dsp.thump(0.3, 160, 60, 0.06), 0, 0.6),
               (kit.rune_chime(rng, None, 0.5, 0.8) * 0.3, 0, 1.0))


# ------------------------------------------------------------------ 불씨(파수꾼 장치)

@snd("hero/berserker/ember_gain", n=5, cat="rune", vol=-6, max=2, pos=False, desc="불씨 하나 참(맞힐 때마다): 숯이 톡 붙음, 칸마다 음이 오름")
def _ember_gain(rng, i):
    note = dsp.PENTA_D[i % 5]
    return mix((kit.ember_burst(rng, 0.35) * 0.6, 0, 1.0), (kit.rune_chime(rng, [note], 0.5, 0.5) * 0.25, 0, 1.0))


@snd("hero/berserker/ember_burn", n=3, cat="skill", vol=0, max=1, pos=False, desc="불씨를 모두 태움(W·R·F): 몸에서 불길이 확 일어 칼로 빨려듦")
def _ember_burn(rng, i):
    return mix((kit.fire_whoosh(rng, 0.9, 0.2), 0, 1.0), (dsp.thump(0.5, 80, 35, 0.15), 0.2, 0.6))


@snd("hero/berserker/ember_full", n=1, cat="rune", vol=-4, max=1, pos=False, desc="불씨 가득(5): 낮게 타오르는 화음")
def _ember_full(rng, i):
    return mix((kit.rune_chime(rng, [50, 57, 62, 65], 1.6, 0.5, 0.05) * 0.5, 0, 1.0), (kit.fire_whoosh(rng, 1.0, 0.1) * 0.6, 0, 1.0))


@snd("hero/berserker/ember_fade", n=2, cat="rune", vol=-10, max=1, pos=False, desc="불씨가 식어 하나 꺼짐")
def _ember_fade(rng, i):
    hiss = bp(noise(0.5, rng), 2000, 8000) * env_points(0.5, [(0, 0), (0.05, 1), (0.5, 0)]) * 0.4
    return mix((hiss, 0, 1.0), (dsp.crackle(0.3, rng, 20) * 0.3, 0, 1.0))
