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
import real
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec


def ringmod(x: np.ndarray, f: float, amt: float = 0.6) -> np.ndarray:
    m = np.sin(2 * np.pi * f * np.arange(len(x)) / dsp.SR).astype(np.float32)
    return (x * (1 - amt) + x * m * amt).astype(np.float32)


def growl(rng, dur: float = 0.9, f0: float = 60, rough: float = 1.0) -> np.ndarray:
    """짐승 목 울림: 진짜 개·크리처 으르렁 녹음(Freesound CC0)이 주, 합성 성대 떨림은 두께만 조금.
    (g1.3.195 전에는 합성뿐이라 「부르르」 기계음처럼 들렸음.)"""
    syn = _growl_syn(rng, dur, f0, rough)
    grp = "dog_growl" if f0 >= 65 else "growl_big"
    try:
        x = kit.seg(f"FS{grp}_", rng, -30, 0.15, max(dur * 1.5, 1.0))
    except KeyError:
        return syn
    x = resample_pitch(x, float(np.clip(12 * np.log2(f0 / 60), -4, 4)) + rng.uniform(-1, 1))
    x = dsp.pad(x, sec(dur))[: sec(dur)]
    x = x * env_points(dur, [(0, 0), (0.03, 1), (dur * 0.75, 0.85), (dur, 0)])
    x *= (np.sqrt(np.mean(syn ** 2)) + 1e-9) / (np.sqrt(np.mean(x ** 2)) + 1e-9)
    return x * 0.95 + syn * 0.08   # g1.3.466: 합성 0.2 → 0.08


def _growl_syn(rng, dur: float, f0: float, rough: float) -> np.ndarray:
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
            x = mix((growl(rng, 0.9, 55), 0, 1.0), (kit.seg("FSroar_big_", rng, -30, 0.2, 1.5) * 0.6, 0.1, 1.0))
        elif what == "idle":
            x = mix((growl(rng, 1.2, 48, 0.7) * 0.7, 0, 1.0), (lp(kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.25, 1.2), 1500) * 0.6, 0, 1.0))
        elif what == "attack":
            x = mix((kit.seg("FSroar_big_", rng, -30, 0.15, 1.0), 0, 0.8), (growl(rng, 0.5, 70, 1.3), 0, 0.8))
        elif what == "hurt":
            x = mix((dsp.fade(kit.seg("FSscreech_", rng, -30, 0.1, 0.6)[: sec(0.5)], 0.005, 0.15), 0, 0.6), (growl(rng, 0.3, 80), 0, 0.6))
        else:
            x = mix((resample_pitch(kit.seg("FSroar_big_", rng, -32, 0.3, 2.5), -2), 0, 0.8), (growl(rng, 1.0, 45, 0.5), 0.1, 0.6))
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
            for what, n, vol in (("spot", 5, 0), ("idle", 8, -6), ("attack", 8, -1), ("hurt", 10, -3), ("death", 6, 0)):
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


@snd("enemy/step_light", n=12, cat="foot", vol=-4, max=3, dist=16, desc="사람만 한 적의 발(맨발·넝마 신)")
def _step_light(rng, i):
    return mix((resample_pitch(pick("FEETHmn_ShoeDirtWalk", rng), -2), 0, 1.0), (pick("cloth", rng) * 0.2, 0, 1.0))


@snd("enemy/step_paw", n=12, cat="foot", vol=-6, max=3, dist=16, desc="밤짐승 발톱 디딤")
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
    # g1.3.234: 땅이 차오르는 결에 진짜 흙·돌 갈림 녹음을 깔음(합성 우르릉뿐이던 것)
    grit = dsp.pad(kit.seg("FSearth_", rng, -36, 0.2, d) if dsp.names("FSearth_") else np.zeros(sec(d), np.float32), sec(d))[: sec(d)]
    grit = lp(grit, 2500) * env_points(d, [(0, 0), (d * 0.9, 1), (d, 0)])
    return mix((kit.tell_snarl(rng, 0.7, i), 0, 1.0), (rise, 0, 0.7), (grit * 0.5, 0, 1.0))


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


# ---- 지도별 보스 고유 기술(main g1.3.140~ 보스 패턴 31종에 맞춤, g1.3.182) ----

def _vox_low(rng, semis=-6, maxlen=3.0):
    return kit.creature_vox(rng, "CREAHmn_", semis=semis, grit=0.3, maxlen=maxlen)


@snd("boss/move_lash3", n=3, cat="boss", max=1, dist=40, desc="네임드 세 번 휘두르기: 짧고 빠른 칼바람 셋 + 쇠 끝음")
def _b_lash3(rng, i):
    parts = []
    for k in range(3):
        parts.append((kit.whoosh(0.3, rng, 200, 1800, 0.45, weight=2.2, ring=0.7), k * 0.3, 1.0))
    return mix(*parts)


@snd("boss/move_smash_s", n=3, cat="boss", max=1, dist=40, desc="네임드 내려찍기(작은 보스): 휘두름 → 땅 울림")
def _b_smash_s(rng, i):
    return mix((kit.whoosh(0.4, rng, 140, 1000, 0.7, weight=2.6), 0, 1.0), (kit.ground_slam(rng, 1.1), 0.3, 0.9))


@snd("boss/move_charge_s", n=2, cat="boss", max=1, dist=40, desc="네임드 어깨 들이받기: 발 셋 + 숨 + 몸 부딪힘")
def _b_charge_s(rng, i):
    parts = [(kit.whoosh(0.6, rng, 120, 1000, 0.5, weight=2.4), 0, 0.8)]
    for k in range(3):
        parts.append((resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -5), k * 0.15, 0.9))
    parts.append((kit.impact(rng, "flesh", 1.6), 0.5, 1.0))
    return mix(*parts)


@snd("boss/move_grave_call", n=2, cat="boss", vol=2, max=1, dist=50, desc="묘소 보스 망자 부르기: 땅속 긁는 소리 + 거꾸로 감긴 속삭임 + 흙 갈라짐")
def _b_grave_call(rng, i):
    d = 2.4
    wh = kit.seg("VOXWhsp_WhispersCreepy_OS", rng, -35, 0.4, 2.0)
    wh = lp(dsp.pshift(wh[::-1].copy(), -5), 3000)
    scrape = kit.stone_scrape(rng, 1.6, -9)
    return mix((scrape * 0.7, 0, 1.0), (wh * 0.6, 0.2, 1.0), (kit.debris(rng, 1.5, 0.8) * 0.5, 0.9, 1.0),
               (dsp.drone(d, rng, 41.2, 0.4, 3) * env_points(d, [(0, 0), (0.8, 1), (d, 0)]) * 0.4, 0, 1.0))


@snd("boss/move_bone_lances", n=2, cat="boss", max=1, dist=44, desc="뼈 창 부채: 마른 뼈 부러지며 솟는 다섯 줄기")
def _b_bone_lances(rng, i):
    parts = []
    for k in range(5):
        crack = resample_pitch(kit.seg("GOREBone_BonesBreaking", rng, -30, 0.05, 0.4), rng.uniform(-3, 2))
        parts.append((crack, k * 0.07, 0.9 - 0.08 * k))
        parts.append((kit.whoosh(0.25, rng, 600, 3000, 0.3, weight=0.8), k * 0.07, 0.5))
    return mix(*parts)


@snd("boss/move_death_bell", n=2, cat="boss", vol=2, max=1, dist=60, desc="죽음의 종: 성당 종이 아닌 고대 룬 공명판 — 어긋난 배음이 낮게 울리고 길게 맥놀이")
def _b_death_bell(rng, i):
    d = 3.2
    t = np.arange(sec(d)) / dsp.SR
    partials = [(73.4, 1.0, 2.2), (73.4 * 2.41, 0.6, 1.4), (73.4 * 3.87, 0.4, 0.9), (73.4 * 5.12, 0.25, 0.6), (77.8, 0.5, 2.6)]
    x = sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / tau) for f, a, tau in partials)
    x = x * (1 - np.exp(-t / 0.004)) * 0.3
    return mix((x, 0, 1.0), (dsp.thump(0.8, 60, 30, 0.3), 0, 0.8), (kit.ancient_hum(d, rng, 36.7, 0.8) * 0.3, 0, 1.0))


@snd("boss/move_chain_hook", n=2, cat="boss", max=1, dist=44, desc="사슬 갈고리: 사슬 풀려 날아감 → 쇠 걸림 → 당김")
def _b_chain_hook(rng, i):
    return mix((kit.chain_rattle(rng, 0.7), 0, 1.0), (kit.whoosh(0.5, rng, 400, 2600, 0.4, weight=1.4, ring=0.4), 0.05, 0.8),
               (kit.impact(rng, "metal", 1.0), 0.5, 0.9), (kit.chain_rattle(rng, 0.6) * 0.8, 0.6, 1.0))


@snd("boss/move_cart_charge", n=2, cat="boss", max=1, dist=50, desc="광산 보스 두 번 돌진: 광차 바퀴 덜컹 + 쇠 긁힘 둘")
def _b_cart_charge(rng, i):
    parts = []
    for run in range(2):
        t0 = run * 1.1
        for k in range(6):
            parts.append((kit.impact(rng, "metal", 0.5) * 0.5, t0 + k * 0.12, 1.0))
        parts.append((kit.stone_scrape(rng, 0.7, -2) * 0.7, t0, 1.0))
        parts.append((kit.whoosh(0.8, rng, 100, 700, 0.5, weight=3), t0, 0.7))
    return mix(*parts)


@snd("boss/move_cave_in", n=2, cat="boss", vol=3, max=1, dist=60, desc="무너지는 갱도: 버팀목 삐걱 → 돌 쏟아짐")
def _b_cave_in(rng, i):
    creak = resample_pitch(kit.seg("WOODFric_CreaksCreepy_OS", rng, -32, 0.2, 1.2), -5)
    return mix((creak * 0.7, 0, 1.0), (kit.debris(rng, 2.2, 1.8), 0.5, 1.0), (dsp.thump(1.5, 50, 25, 0.6), 0.5, 1.0),
               (kit.debris(rng, 1.4, 1.2) * 0.6, 1.1, 1.0))


@snd("boss/move_dynamite", n=2, cat="boss", vol=2, max=1, dist=60, desc="화약 줄: 심지 타들어감 → 터짐 둘")
def _b_dynamite(rng, i):
    d = 1.0
    fuse = hp(noise(d, rng), 2500) * (0.5 + 0.5 * dsp.lfo_noise(d, 18, rng)) * 0.25
    boom = mix((dsp.thump(1.2, 70, 25, 0.5), 0, 1.0), (lp(noise(1.2, rng, "brown"), 900) * env_exp(1.2, 0.35), 0, 0.9),
               (kit.debris(rng, 1.0, 1.0) * 0.5, 0.05, 1.0))
    return mix((fuse, 0, 1.0), (boom, d, 1.0), (boom * 0.8, d + 0.35, 1.0))


@snd("boss/move_rune_beam", n=2, cat="boss", vol=1, max=1, dist=50, desc="공방 보스 도는 룬 빛줄기: 고대 장치가 켜지는 윙 → 높은 음 쓸고 지나감(어긋난 음)")
def _b_rune_beam(rng, i):
    d = 2.6
    up = real.glide(110, 440, d, rng) * env_points(d, [(0, 0), (0.3, 0.6), (2.2, 0.8), (d, 0)]) * 0.2
    sweep = dsp.sweep_bp_fast(noise(d, rng, "pink"), np.geomspace(400, 3000, sec(d)), 3.0)
    return mix((kit.ancient_hum(d, rng, 55.0, 4.0) * 0.6, 0, 1.0), (up, 0, 1.0),
               (sweep * env_points(d, [(0, 0), (0.4, 0.7), (d, 0)]) * 0.4, 0, 1.0), (kit.rune_chime(rng, [61, 66, 68], 1.6, 1.2) * 0.3, 0.3, 1.0))


@snd("boss/move_core_pulse", n=2, cat="boss", vol=2, max=1, dist=50, desc="룬 핵 맥동: 낮은 고동 셋, 점점 세짐")
def _b_core_pulse(rng, i):
    parts = []
    for k in range(3):
        g = 0.6 + 0.2 * k
        parts.append((dsp.thump(0.7, 48, 28, 0.4) * g, k * 0.6, 1.0))
        parts.append((kit.glass_hum(0.6, rng, 146.8, 6.0) * 0.25 * g, k * 0.6, 1.0))
    return mix(*parts)


@snd("boss/move_cross_slam", n=2, cat="boss", vol=2, max=1, dist=50, desc="십자 내려찍기: 두 번 찍고 땅이 십자로 갈라짐")
def _b_cross_slam(rng, i):
    return mix((kit.ground_slam(rng, 1.3), 0, 1.0), (kit.ground_slam(rng, 1.3), 0.45, 1.0),
               (kit.stone_scrape(rng, 0.9, -7) * 0.6, 0.55, 1.0), (kit.debris(rng, 1.2, 1.0) * 0.5, 0.6, 1.0))


@snd("boss/move_overload", n=2, cat="boss", vol=3, max=1, dist=60, desc="룬 핵 폭주: 높아지는 윙윙 → 유리 터짐 + 큰 울림")
def _b_overload(rng, i):
    d = 2.0
    rise = real.glide(80, 900, d, rng) * env_points(d, [(0, 0), (d - 0.05, 1), (d, 0)]) * 0.2
    crackle = dsp.crackle(d, rng, 30) * env_points(d, [(0, 0), (d, 1)]) * 0.3
    blast = mix((pick("GLASBrk_", rng) * 0.7, 0, 1.0), (dsp.thump(1.5, 60, 25, 0.6), 0, 1.0),
                (kit.shard_tinkle(rng, 1.2, 14) * 0.5, 0.05, 1.0))
    return mix((rise, 0, 1.0), (crackle, 0, 1.0), (blast, d, 1.0))


@snd("boss/move_spawn_brood", n=2, cat="boss", max=1, dist=44, desc="새끼 낳기: 질척한 껍질 찢김 + 작은 울음 여럿")
def _b_spawn_brood(rng, i):
    parts = [(lp(noise(0.8, rng, "pink"), 1500) * env_exp(0.8, 0.3) * 0.4, 0, 1.0)]
    for k in range(4):
        parts.append((kit.creature_vox(rng, "CREAHmn_", semis=rng.uniform(5, 10), maxlen=0.5) * 0.5, 0.3 + k * 0.16, 1.0))
    return mix(*parts)


@snd("boss/move_void_pool", n=2, cat="boss", max=1, dist=44, desc="공허 웅덩이: 빨아들이는 거꾸로 숨 + 낮은 물 거품")
def _b_void_pool(rng, i):
    d = 2.0
    suck = lp(noise(d, rng, "brown"), 600) * env_points(d, [(0, 0), (1.6, 1), (d, 0)]) * 0.6
    return mix((suck, 0, 1.0), (dsp.drone(d, rng, 30.9, 0.5, 4) * env_points(d, [(0, 0), (1, 1), (d, 0)]) * 0.4, 0, 1.0),
               (kit.whoosh(1.2, rng, 150, 900, 0.85, weight=2)[::-1].copy() * 0.6, 0.4, 1.0))


@snd("boss/move_rift_blink", n=2, cat="boss", max=1, dist=44, desc="균열 넘어 베기: 공간 찢김(거꾸로 바람) → 바로 칼")
def _b_rift_blink(rng, i):
    tear = kit.whoosh(0.5, rng, 300, 4000, 0.9, weight=1.2)[::-1].copy()
    return mix((tear * 0.8, 0, 1.0), (kit.glass_hum(0.4, rng, 277.2, 9.0) * 0.3, 0.3, 1.0),
               (kit.whoosh(0.35, rng, 200, 2000, 0.4, weight=2.5, ring=0.7), 0.5, 1.0))


@snd("boss/move_tendrils", n=2, cat="boss", max=1, dist=44, desc="촉수 부채: 젖은 채찍질 넷 + 낮은 숨")
def _b_tendrils(rng, i):
    parts = [(_vox_low(rng, -10, 1.5) * 0.4, 0, 1.0)]
    for k in range(4):
        w = kit.whoosh(0.35, rng, 150, 1200, 0.5, weight=1.8)
        parts.append((w, 0.15 + k * 0.12, 0.9))
        parts.append((lp(noise(0.15, rng, "pink"), 1200) * env_exp(0.15, 0.04) * 0.5, 0.3 + k * 0.12, 1.0))
    return mix(*parts)


@snd("boss/move_abyss_gaze", n=2, cat="boss", vol=2, max=1, dist=60, desc="심연의 눈길: 귀를 누르는 낮은 압력 → 바깥으로 퍼지는 쉬는 소리")
def _b_abyss_gaze(rng, i):
    d = 3.0
    press = dsp.drone(d, rng, 27.5, 0.7, 6) * env_points(d, [(0, 0), (1.2, 1), (d, 0)]) * 0.6
    hiss = bp(noise(d, rng, "pink"), 800, 5000) * env_points(d, [(0, 0), (1.2, 0), (1.6, 0.6), (d, 0)]) * 0.4
    wh = lp(kit.seg("VOXWhsp_WhispersCreepy_OS", rng, -35, 0.4, 2.0), 3500) * 0.4
    return mix((press, 0, 1.0), (hiss, 0, 1.0), (wh, 0.3, 1.0))


@snd("boss/move_crystal_spine", n=2, cat="boss", max=1, dist=50, desc="결정 가시 세 줄: 땅에서 결정이 차례로 솟는 깨짐 셋")
def _b_crystal_spine(rng, i):
    parts = []
    for k in range(3):
        parts.append((kit.impact(rng, "crystal", 1.2), k * 0.28, 1.0))
        parts.append((kit.shard_tinkle(rng, 0.6, 6) * 0.4, k * 0.28 + 0.03, 1.0))
        parts.append((dsp.thump(0.4, 90, 40, 0.2) * 0.6, k * 0.28, 1.0))
    return mix(*parts)


@snd("boss/move_burrow", n=2, cat="boss", vol=2, max=1, dist=50, desc="파고들어 솟기: 땅속을 긁고 지나감 → 흙 터지며 솟음")
def _b_burrow(rng, i):
    d = 1.8
    dig = lp(noise(d, rng, "brown"), 400) * env_points(d, [(0, 0), (0.3, 1), (1.4, 1), (d, 0)]) * 0.6
    return mix((dig, 0, 1.0), (kit.stone_scrape(rng, 1.2, -10) * 0.5, 0.2, 1.0),
               (kit.ground_slam(rng, 1.4), d, 1.0), (kit.debris(rng, 1.4, 1.2) * 0.6, d + 0.05, 1.0))


@snd("boss/move_shard_nova", n=2, cat="boss", vol=2, max=1, dist=55, desc="결정 터뜨리기: 모여드는 높은 울림 → 사방으로 깨져 흩어짐")
def _b_shard_nova(rng, i):
    d = 0.9
    gather = kit.glass_hum(d, rng, 587.3, 12.0) * env_points(d, [(0, 0), (d, 1)]) * 0.3
    burst = mix((pick("GLASBrk_", rng), 0, 1.0), (kit.shard_tinkle(rng, 1.4, 20) * 0.6, 0.02, 1.0), (dsp.thump(0.6, 110, 40, 0.2), 0, 0.8))
    return mix((gather, 0, 1.0), (burst, d, 1.0))


@snd("boss/move_crystal_prison", n=2, cat="boss", max=1, dist=50, desc="결정 감옥: 결정이 둘레로 자라며 닫히는 긁힘 + 맑은 잠김")
def _b_crystal_prison(rng, i):
    d = 1.4
    grow = kit.glass_hum(d, rng, 392.0, 3.0) * env_points(d, [(0, 0), (1.1, 1), (d, 0)]) * 0.3
    return mix((grow, 0, 1.0), (kit.stone_scrape(rng, 1.0, 5) * 0.4, 0.1, 1.0), (kit.impact(rng, "crystal", 1.0), 1.1, 1.0),
               (kit.rune_chime(rng, [66, 73], 1.2, 1.4) * 0.3, 1.15, 1.0))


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
    ring = dsp.bell(612, 2.0, rng, 0.8) * 0.12   # g1.3.466: 실제 종 녹음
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
