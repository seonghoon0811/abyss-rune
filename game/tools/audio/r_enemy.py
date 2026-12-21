"""적 14종(+허수아비) · 보스·네임드 기술 8종 · 공격 예고.

적마다 목소리 결과 몸 재질이 다르다(몬스터-맵-생존자-설정 · 심연-지층-크리처 · 세계관 v0.7):
- 감염자(망자·광부 망자·갈망하는 자·기는 자): 속이 빈 몸 — 녹음 신음을 관 울림(빗살 거르개)으로. 맞으면 재 껍데기가 바스러짐.
- 밤짐승: 개·돼지 녹음을 낮추고 합성 으르렁(진폭 떨림 잡음)과 겹침.
- 인간 적(룬 약탈자·노예상·사슬 노예): 실제 남자 목소리(주인공과 다른 사람·음높이)·사슬·가죽.
- 거구: 오거·거인 녹음을 더 낮춤 + 박힌 룬이 웅.
- 잠식된 파수병: 갑옷 쇠 + 링 변조(목소리가 쇠통 속에서 울리는 듯).
- 작은 심연(뒤틀린·결정에 먹힌): 위 결에 결정 짤랑 + 링 변조 + 거꾸로 감긴 숨.
- 적 공격 예고 음색(금관 으르렁 + 딸깍)은 여기서만 쓴다.
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec


def ringmod(x: np.ndarray, f: float, amt: float = 0.6) -> np.ndarray:
    m = np.sin(2 * np.pi * f * np.arange(len(x)) / dsp.SR).astype(np.float32)
    return (x * (1 - amt) + x * m * amt).astype(np.float32)


def growl(rng, dur: float = 0.9, f0: float = 60, rough: float = 1.0) -> np.ndarray:
    """짐승 목 울림: 성대 떨림(톱니 + 진폭 떨림) → 입 모양 거르개."""
    t = dsp.t_axis(dur)
    f = f0 * (1 + 0.08 * dsp.lfo_noise(dur, 4, rng))
    src = osc(f, dur, "saw") * 0.6 + noise(dur, rng, "pink") * 0.8 * rough
    am = 0.55 + 0.45 * np.sin(2 * np.pi * rng.uniform(22, 38) * t + rng.random() * 6) ** 2
    y = src * am
    y = dsp.peak_eq(dsp.peak_eq(lp(y, 2200), rng.uniform(380, 520), 9, 2.5), rng.uniform(900, 1300), 6, 3)
    return y * env_points(dur, [(0, 0), (0.08, 1), (dur * 0.7, 0.8), (dur, 0)])


def _rev(x):
    return x[::-1].copy()


# ------------------------------------------------------------------ 종류별 목소리

def vox(kind: str, what: str, rng) -> np.ndarray:
    """what: spot(알아챔) · idle(서성임) · attack(공격 힘 줌) · hurt · death."""
    c = kit.creature_vox
    if kind == "husk":
        pre = {"spot": "VOXMale_GroanCreepy", "idle": "VOXMale_GroanCreepy", "attack": "CREAMnstr_CreatureCreepy_",
               "hurt": "VOXMale_Male02Hurt", "death": "VOXMale_Male01Death_"}[what]
        x = c(rng, pre, semis=-5, hollow=0.8, grit=0.2, maxlen=2.5)
        return lp(x, 4500)
    if kind == "miner":
        pre = {"spot": "VOXMale_GroanCreepy", "idle": "VOXFem_GroanCreepy", "attack": "VOXEfrt_Male01", "hurt": "VOXMale_Male01Hurt",
               "death": "VOXMale_Male02Death_"}[what]
        x = c(rng, pre, semis=-6, hollow=0.9, grit=0.3, maxlen=2.5)
        if what in ("idle", "spot"):
            x = mix((x, 0, 1.0), (resample_pitch(pick("impactMining", rng), -4) * 0.3, rng.uniform(0.1, 0.5), 1.0))
        return lp(x, 4000)
    if kind == "lunger":
        pre = {"spot": "VOXScrm_MaleScream", "idle": "HMNBrth_MaleBreathing", "attack": "VOXScrm_MaleScream", "hurt": "VOXMale_Male02Hurt",
               "death": "VOXMale_Male02DeathScream"}[what]
        x = c(rng, pre, semis=-4, hollow=0.6, grit=0.5, maxlen=3.5)
        if what in ("spot", "attack"):
            x = dsp.fade(x[: sec(0.7)], 0.005, 0.2)
        return x
    if kind == "crawler":
        pre = {"spot": "CREAHmn_TrollLaugh", "idle": "CREAMnstr_CreatureCreepy_", "attack": "CREAHmn_TrollEffort", "hurt": "CREAHmn_TrollHurt",
               "death": "CREAHmn_TrollDeath_"}[what]
        x = c(rng, pre, semis=3, hollow=0.7, grit=0.2)
        skitter = kit.debris(rng, 0.5, 0.1) * 0.4
        return mix((x, 0, 1.0), (hp(skitter, 1500), 0, 1.0))
    if kind in ("beast", "rift_beast"):
        if what == "spot":
            x = mix((growl(rng, 0.9, 55), 0, 1.0), (resample_pitch(pick("ANMLDog_DogAttention", rng), -6) * 0.5, 0.1, 1.0))
        elif what == "idle":
            x = mix((growl(rng, 1.2, 48, 0.7) * 0.7, 0, 1.0), (lp(kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.25, 1.2), 1500) * 0.6, 0, 1.0))
        elif what == "attack":
            x = mix((resample_pitch(pick("ANMLDog_DogBark", rng), -7), 0, 1.0), (growl(rng, 0.5, 70, 1.3), 0, 0.8))
        elif what == "hurt":
            x = mix((resample_pitch(pick("ANMLFarm_PigSqueal", rng)[: sec(0.5)], -8), 0, 0.8), (growl(rng, 0.3, 80), 0, 0.6))
        else:
            x = mix((resample_pitch(pick("ANMLFarm_PigSqueal", rng), -10), 0, 0.7), (growl(rng, 1.0, 45, 0.5), 0.1, 0.6))
        if kind == "rift_beast":
            x = mix((ringmod(x, rng.uniform(70, 110), 0.5), 0, 1.0), (kit.shard_tinkle(rng, 0.5, 3) * 0.3, 0, 1.0),
                    (_rev(lp(x, 2000))[: sec(0.4)] * 0.3, 0, 1.0))
        return x
    if kind in ("brute", "rift_brute"):
        pre = {"spot": "CREAHmn_GiantLaugh", "idle": "CREAHmn_OgreEffort", "attack": "CREAHmn_GiantEffort", "hurt": "CREAHmn_OgreHurt",
               "death": "CREAHmn_GiantDeath_"}[what]
        x = c(rng, pre, semis=-4, grit=0.3, maxlen=4.0)
        hum = dsp.pad(kit.ancient_hum(len(x) / dsp.SR + 0.01, rng, 41, 3), len(x)) * 0.15   # 몸에 박힌 룬이 웅
        if kind == "rift_brute":
            x = ringmod(x, rng.uniform(40, 60), 0.4)
            return mix((x, 0, 1.0), (kit.shard_tinkle(rng, 0.8, 5) * 0.3, 0.05, 1.0), (hum, 0, 1.0))
        return mix((x, 0, 1.0), (hum, 0, 1.0))
    if kind == "raider":
        pre = {"spot": "VOXLaff_EvilLaugh", "idle": "VOXLaff_Male0", "attack": "VOXEfrt_Male0", "hurt": "VOXMale_Male0",
               "death": "VOXMale_Male02Death_"}[what]
        if what == "hurt":
            pre = "VOXMale_Male01Hurt" if rng.random() < 0.5 else "VOXMale_Male02Hurt"
        x = c(rng, pre, semis=rng.choice([-3.0, -2.0, 2.0]), grit=0.35, maxlen=3.0)
        if what == "idle":
            x = lp(x, 3000) * 0.7
        return x
    if kind == "slaver":
        pre = {"spot": "CREAHmn_GiantLaugh", "idle": "CREAHmn_GiantLaugh", "attack": "CREAHmn_OgreEffort", "hurt": "CREAHmn_GiantHurt",
               "death": "CREAHmn_GiantDeath_"}[what]
        x = c(rng, pre, semis=1.5, grit=0.2, maxlen=4.0)
        return mix((x, 0, 1.0), (kit.chain_rattle(rng, 0.8) * 0.5, 0.05, 1.0))
    if kind == "thrall":
        pre = {"spot": "VOXMale_GroanCreepy", "idle": "VOXMale_GroanCreepy", "attack": "VOXMale_Male01Hurt", "hurt": "VOXMale_Male01Hurt",
               "death": "VOXMale_Male01Death_"}[what]
        x = c(rng, pre, semis=-1, grit=0.1, maxlen=3.0)
        return mix((lp(x, 3500), 0, 1.0), (kit.chain_rattle(rng, 0.7) * 0.6, 0.0, 1.0))
    if kind == "warden":
        pre = {"spot": "VOXMale_GroanCreepy", "idle": "VOXMale_GroanCreepy", "attack": "CREAHmn_OgreEffort", "hurt": "CREAHmn_OgreHurt",
               "death": "CREAHmn_OgreDeathScream"}[what]
        x = c(rng, pre, semis=-3, grit=0.2, maxlen=3.0)
        x = ringmod(dsp.peak_eq(x, 900, 8, 4), rng.uniform(90, 130), 0.35)   # 투구 속 쇠 울림
        return mix((x, 0, 1.0), (resample_pitch(pick("impactPlate_light", rng), -5) * 0.3, 0.02, 1.0))
    if kind == "shardling":
        pre = {"spot": "VOXScrm_FemaleScream", "idle": "VOXWhsp_WhispersCreepy_", "attack": "VOXScrm_MaleScream", "hurt": "VOXFem_Female01Hurt",
               "death": "VOXFem_Female02DeathScream"}[what]
        x = c(rng, pre, semis=-5, grit=0.2, hollow=0.5, maxlen=3.5)
        if what in ("spot", "attack"):
            x = dsp.fade(x[: sec(0.8)], 0.005, 0.25)
        x = ringmod(x, rng.uniform(150, 260), 0.45)
        return mix((x, 0, 1.0), (kit.shard_tinkle(rng, 0.7, 6) * 0.35, 0, 1.0))
    if kind == "dummy":
        return resample_pitch(pick("creak", rng), -3)
    raise ValueError(kind)


MATERIAL = {"husk": "husk", "beast": "flesh", "lunger": "husk", "brute": "stone", "dummy": "wood", "raider": "flesh",
            "slaver": "metal", "thrall": "flesh", "miner": "husk", "crawler": "husk", "warden": "metal",
            "rift_beast": "crystal", "shardling": "crystal", "rift_brute": "crystal"}

KINDS = list(MATERIAL)
BIG = {"brute", "slaver", "warden", "rift_brute"}


def attack_sfx(kind: str, rng) -> np.ndarray:
    """공격이 휘둘러지는 소리(맞든 안 맞든)."""
    if kind in ("beast", "rift_beast"):
        snap = mix((resample_pitch(pick("knifeSlice", rng), -6) * 0.6, 0, 1.0), (bp(noise(0.06, rng), 1500, 6000) * env_exp(0.06, 0.01), 0.08, 1.0))
        return mix((kit.whoosh(0.3, rng, 300, 1500, 0.5), 0, 0.7), (snap, 0.12, 1.0))   # 이빨 딱
    if kind in ("brute", "rift_brute"):
        return mix((kit.whoosh(0.7, rng, 90, 700, 0.6, weight=3.5), 0, 1.0), (pick("CLOTHMvmt_MovementWithGear", rng), 0, 0.5))
    if kind in ("raider",):
        return mix((kit.rec_swoosh(rng, -2), 0, 1.0), (kit.whoosh(0.35, rng, 300, 2500, 0.5, ring=0.8) * 0.6, 0, 1.0))
    if kind == "slaver":
        return mix((kit.whoosh(0.6, rng, 120, 900, 0.55, weight=2.5), 0, 1.0), (kit.chain_rattle(rng, 0.6), 0.05, 0.8))
    if kind == "warden":
        return mix((kit.whoosh(0.55, rng, 150, 1200, 0.5, weight=2.2, ring=1.0), 0, 1.0), (resample_pitch(pick("impactPlate_light", rng), -6) * 0.4, 0, 1.0))
    if kind == "miner":
        return mix((kit.whoosh(0.4, rng, 200, 1300, 0.6, weight=1.5), 0, 1.0), (resample_pitch(pick("impactMining", rng), -3) * 0.3, 0.3, 1.0))
    if kind == "dummy":
        return kit.whoosh(0.3, rng, 300, 1000, 0.5) * 0.3
    # 망자·갈망하는 자·기는 자·결정에 먹힌 자: 맨손 할퀴기(손톱 긁힘)
    claw = kit.stone_scrape(rng, 0.25, 3) * 0.4
    base = mix((kit.whoosh(0.3, rng, 400, 2000, 0.5), 0, 0.8), (claw, 0.1, 1.0))
    if kind == "shardling":
        base = mix((base, 0, 1.0), (kit.shard_tinkle(rng, 0.4, 3) * 0.4, 0.1, 1.0))
    return base


for _k in KINDS:
    def _mk(k=_k):
        big = k in BIG
        if k != "dummy":
            for what, n, vol in (("spot", 4, 0), ("idle", 5, -6), ("attack", 5, -1), ("hurt", 6, -3), ("death", 4, 0)):
                def f(rng, i, w=what):
                    return vox(k, w, rng)
                snd(f"enemy/{k}/vo_{what}", n=n, cat="enemy_vox", bus="Voice", vol=vol, max=2 if what != "hurt" else 3,
                    dist=34 if big else 28, desc=f"{k} 목소리 — {what}")(f)
            snd(f"enemy/{k}/attack", n=5, cat="enemy_act", max=3, desc=f"{k} 공격 휘두름")(lambda rng, i: attack_sfx(k, rng))
        else:
            snd("enemy/dummy/creak", n=3, cat="enemy_act", max=2, desc="허수아비 맞고 삐걱")(lambda rng, i: vox("dummy", "hurt", rng))
        if big:
            def step(rng, i):
                st = resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -7)
                return mix((st, 0, 1.0), (dsp.thump(0.4, 80, 30, 0.12), 0, 0.9), (kit.debris(rng, 0.4, 0.15) * 0.3, 0.02, 1.0))
            snd(f"enemy/{k}/step", n=6, cat="foot", vol=2, max=2, dist=26, desc=f"{k} 무거운 발")(step)
    _mk()


@snd("enemy/step_light", n=8, cat="foot", vol=-4, max=3, dist=16, desc="사람만 한 적의 발(맨발·넝마 신)")
def _step_light(rng, i):
    return mix((resample_pitch(pick("FEETHmn_ShoeDirtWalk", rng), -2), 0, 1.0), (pick("cloth", rng) * 0.2, 0, 1.0))


@snd("enemy/step_paw", n=8, cat="foot", vol=-6, max=3, dist=16, desc="밤짐승 발톱 디딤")
def _paw(rng, i):
    return mix((hp(resample_pitch(pick("FEETHmn_ShoeGrassRun", rng), 3), 400) * 0.7, 0, 1.0), (kit.stone_scrape(rng, 0.08, 8) * 0.2, 0, 1.0))


@snd("enemy/collapse", n=6, cat="impact", vol=-2, max=3, desc="적이 쓰러져 땅에 닿음(몸 + 무기 떨어짐)")
def _collapse(rng, i):
    body = mix((resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -5), 0, 1.0), (dsp.thump(0.4, 90, 35, 0.12), 0, 0.7))
    if i % 2:
        body = mix((body, 0, 1.0), (resample_pitch(pick("METLImpt_MetalObjDrop", rng), -3) * 0.5, 0.12, 1.0))
    return body


# 처치 연출(피 없음 — v2 팩의 원칙): 바탕 재질에 따라 재·결정·쇠·그림자
@snd("death/ash", n=5, cat="impact", vol=-3, max=4, desc="감염자 처치: 재 껍데기가 무너져 흩날림")
def _d_ash(rng, i):
    d = 1.4
    crumble = kit.debris(rng, 1.0, 0.4) * 0.6
    dust = bp(noise(d, rng, "pink"), 1200, 7000) * env_points(d, [(0, 0), (0.05, 1), (d, 0)]) * 0.45
    return mix((crumble, 0, 1.0), (dust, 0, 1.0), (dsp.crackle(0.8, rng, 40) * 0.4, 0, 1.0))


@snd("death/crystal", n=5, cat="impact", vol=-3, max=4, desc="작은 심연 적 처치: 결정이 깨져 쏟아짐")
def _d_crystal(rng, i):
    return mix((pick("GLASBrk_", rng) * 0.6, 0, 1.0), (kit.shard_tinkle(rng, 1.2, 14) * 0.6, 0, 1.0), (dsp.thump(0.3, 150, 60, 0.06), 0, 0.5))


@snd("death/shadow", n=4, cat="impact", vol=-4, max=4, desc="뒤틀린 것 처치: 그림자 연기가 빨려 사라짐(거꾸로 감긴 숨)")
def _d_shadow(rng, i):
    w = kit.seg("VOXWhsp_WhispersCreepy", rng, -30, 0.3, 3)[: sec(1.0)]
    suck = _rev(dsp.reverb(lp(w, 3000), "rift", 0.6).mean(axis=1)[: sec(1.4)])
    return mix((suck, 0, 0.8), (kit.whoosh(0.8, rng, 2500, 300, 0.8, q=2) * 0.5, 0.3, 1.0))


@snd("death/rune_shard", n=5, cat="rune", vol=-10, max=6, desc="쓰러진 적에게서 룬빛 조각이 주인공에게 흡수됨(5음계)")
def _shard(rng, i):
    return kit.rune_chime(rng, [dsp.PENTA_D[i % 5] + 12], 0.6, 1.0) * 0.6


# ------------------------------------------------------------------ 예고·보스

@snd("tell/ground", n=4, cat="tell", vol=1, max=2, desc="적 땅 공격 예고(장판): 금관 으르렁 + 땅이 차오르는 낮은 울림")
def _tell_ground(rng, i):
    d = 0.9
    rise = lp(noise(d, rng, "brown"), 120) * env_points(d, [(0, 0), (d * 0.9, 1), (d, 0)])
    return mix((kit.tell_snarl(rng, 0.7, i), 0, 1.0), (rise, 0, 0.9))


@snd("tell/charge", n=3, cat="tell", vol=1, max=2, desc="적 돌진 예고(선 장판)")
def _tell_charge(rng, i):
    return mix((kit.tell_snarl(rng, 0.5, 3 + i), 0, 1.0), (kit.whoosh(0.5, rng, 200, 1200, 0.95), 0, 0.6))


@snd("tell/swing", n=4, cat="tell", vol=-3, max=3, desc="적 공격 준비(무기를 들어 올림 — 작은 예고)")
def _tell_swing(rng, i):
    return mix((pick("CLOTHMvmt_MovementWithGear", rng) * 0.7, 0, 1.0), (kit.tell_snarl(rng, 0.35, 7 + i) * 0.45, 0, 1.0))


@snd("tell/named", n=2, cat="tell", vol=2, max=1, pos=False, desc="네임드·보스가 알아챔(화면 밖에서도 들리는 낮은 경고)")
def _tell_named(rng, i):
    d = 1.6
    return mix((kit.tell_snarl(rng, 1.2, -5), 0, 1.0), (dsp.drone(d, rng, 41, 0.7, 4) * env_points(d, [(0, 0), (0.2, 1), (d, 0)]) * 0.6, 0, 1.0))


@snd("boss/move_cleave3", n=3, cat="boss", max=1, dist=40, desc="보스 세 번 베기: 무거운 칼바람 셋")
def _b_cleave(rng, i):
    return mix(*[(kit.whoosh(0.45, rng, 120, 1300, 0.5, weight=3, ring=0.8), k * 0.42, 1.0) for k in range(3)])


@snd("boss/move_smash", n=3, cat="boss", vol=2, max=1, dist=44, desc="보스 내려찍기")
def _b_smash(rng, i):
    return mix((kit.whoosh(0.5, rng, 100, 800, 0.7, weight=3.5), 0, 1.0), (kit.ground_slam(rng, 1.5), 0.35, 1.0))


@snd("boss/move_charge", n=2, cat="boss", max=1, dist=44, desc="보스 돌진: 땅을 울리는 발 여럿 + 바람")
def _b_charge(rng, i):
    parts = [(kit.whoosh(1.0, rng, 100, 900, 0.5, weight=3), 0, 0.8)]
    for k in range(5):
        parts.append((mix((resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -7), 0, 1.0), (dsp.thump(0.3, 70, 30, 0.1), 0, 0.9)), k * 0.18, 1.0))
    return mix(*parts)


@snd("boss/move_leap", n=2, cat="boss", vol=2, max=1, dist=44, desc="보스 도약 강타: 뛰어오름 → 착지 충격")
def _b_leap(rng, i):
    return mix((kit.whoosh(0.6, rng, 200, 1500, 0.4, weight=2.5), 0, 1.0), (kit.ground_slam(rng, 1.7), 0.75, 1.0),
               (kit.debris(rng, 1.6, 1.3) * 0.6, 0.85, 1.0))


@snd("boss/move_whirl", n=2, cat="boss", max=1, dist=40, desc="보스 회전 베기")
def _b_whirl(rng, i):
    return mix(*[(kit.whoosh(0.4, rng, 150, 1400, 0.5, weight=2.8, ring=0.6), k * 0.32, 1.0 - 0.06 * k) for k in range(5)])


@snd("boss/move_quake", n=2, cat="boss", vol=3, max=1, dist=50, desc="보스 충격파 고리: 땅이 둥글게 퍼지며 울림")
def _b_quake(rng, i):
    d = 2.2
    roll = lp(noise(d, rng, "brown"), 140) * env_points(d, [(0, 0), (0.1, 1), (d, 0)])
    return mix((dsp.thump(d, 55, 22, 0.7), 0, 1.2), (roll, 0, 1.0), (kit.debris(rng, 2.0, 1.4) * 0.5, 0.1, 1.0))


@snd("boss/move_erupt", n=2, cat="boss", vol=2, max=1, dist=44, desc="보스 룬 분출: 땅 밑 뒤틀린 룬이 기둥으로 솟음(어긋난 음 — 적 쪽 룬)")
def _b_erupt(rng, i):
    d = 1.8
    # 플레이어 룬빛(5음계)과 다르게 반음 어긋난 음정으로 '뒤틀린 룬'
    off = kit.rune_chime(rng, [61, 62, 68], d, 1.3, 0.01) * 0.5
    burst = bp(noise(d, rng, "pink"), 300, 5000) * env_exp(d, 0.3)
    return mix((dsp.thump(d, 80, 25, 0.4), 0, 1.0), (burst, 0, 0.8), (off, 0.02, 1.0), (kit.debris(rng, 1.4, 0.8) * 0.5, 0.05, 1.0))


@snd("boss/move_roar", n=2, cat="boss", vol=3, max=1, dist=60, desc="보스 포효")
def _b_roar(rng, i):
    a = kit.creature_vox(rng, "CREAHmn_GiantDeathScream", semis=-5, grit=0.3, maxlen=6)
    b = kit.creature_vox(rng, "CREAHmn_TrollDeathScream", semis=-9, grit=0.4, maxlen=4)
    return mix((a, 0, 1.0), (dsp.stretch(b, 1.6), 0.05, 0.6), (dsp.drone(2.5, rng, 36.7, 0.6, 3) * env_exp(2.5, 1.0) * 0.5, 0, 1.0))


@snd("boss/phase2", n=1, cat="boss", vol=3, max=1, pos=False, desc="보스 2단계: 몸의 룬이 깨지며 격노(유리 깨짐 + 포효 + 낮은 굉음)")
def _b_phase2(rng, i):
    return mix((pick("GLASBrk_", rng) * 0.8, 0, 1.0), (kit.shard_tinkle(rng, 1.5, 16) * 0.5, 0, 1.0), (_b_roar(rng, 0), 0.25, 1.0))


@snd("boss/groggy", n=2, cat="boss", max=1, desc="보스 무력화: 무릎 꿇음 + 쇠 울림 + 거친 숨")
def _b_groggy(rng, i):
    ring = (osc(612, 2.0) + 0.5 * osc(1240, 2.0)) * env_exp(2.0, 0.6) * 0.15
    breath = dsp.pshift(kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.25, 1.2), -7)
    return mix((kit.ground_slam(rng, 0.8), 0, 1.0), (ring, 0, 1.0), (breath * 0.6, 0.4, 1.0), (breath * 0.5, 1.2, 1.0))


@snd("boss/strike_land", n=4, cat="boss", max=2, desc="보스 기술이 주인공 자리에 내리꽂힘(맞든 안 맞든)")
def _b_land(rng, i):
    return mix((dsp.thump(0.6, 100, 30, 0.2), 0, 1.0), (resample_pitch(pick("FGHTImpt_PunchHardest", rng), -6), 0, 0.8),
               (kit.debris(rng, 0.8, 0.6) * 0.5, 0.02, 1.0))


@snd("boss/appear", n=1, cat="sting", bus="Music", vol=0, max=1, pos=False, desc="보스·네임드 등장 알림(북 둘 + 낮은 금관 + 사슬)")
def _b_appear(rng, i):
    d = 3.0
    drums = mix((dsp.thump(1.2, 70, 30, 0.5), 0, 1.0), (dsp.thump(1.2, 65, 28, 0.5), 0.55, 1.0))
    brass = kit.tell_snarl(rng, 1.8, -10)
    return mix((drums, 0, 1.0), (brass, 0.5, 0.9), (kit.chain_rattle(rng, 1.2) * 0.4, 0.3, 1.0),
               (dsp.drone(d, rng, 36.7, 0.5, 5) * env_points(d, [(0, 0), (0.6, 1), (d, 0)]) * 0.5, 0, 1.0))
