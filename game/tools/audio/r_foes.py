"""새 적 20종(g1.3.189~ 몬스터 종류)·적 탄·자폭 · 장비 파밍 · 수도원 · 지하 들판 (g1.3.194).

목소리 결은 r_enemy.py의 원칙을 잇는다:
- 망자 계열(룬 사제·등불지기·녹아든 병사·수비대 궁수·얼굴 없는 방패병·문지기 거인): 속 빈 몸(관 울림) + 각자 지닌 것
  (사제 = 낮게 웅얼대는 거꾸로 숨 — 성가 금지, 등불지기 = 유리 등 + 불꽃, 병사 = 녹슨 갑옷, 방패병 = 얼굴이 없어 입이 막힌 소리).
- 인간 조직(사슬 석궁수·감독관 모르크·사슬 사냥개): 실제 사람 목소리·사슬·쇠.
- 짐승(잿빛 들개·우두머리·시체 까마귀): 개 녹음 + 합성 으르렁, 까마귀는 합성 울음.
- 고대 기계(파수 거상·룬 핵 드론·공명 기계): 목소리 없음 — 서보·유압·고대 장치 울림, 반음 어긋난 룬 음.
- 작은 심연(결정 포식자·공명체·균열의 어미): 링 변조 + 결정 + 거꾸로 감긴 숨.
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec
from r_enemy import growl, ringmod, _rev, vox as base_vox, attack_sfx as base_attack
from r_world import crow_caw, wing_flap

c = kit.creature_vox


def _hum(x, rng, root=41.0, k=0.15):
    return dsp.pad(kit.ancient_hum(len(x) / dsp.SR + 0.01, rng, root, 3), len(x)) * k


def _machine(rng, what: str, size: float = 1.0) -> np.ndarray:
    """고대 기계의 '목소리': 서보 · 유압 · 장치 울림 · 어긋난 룬 음."""
    semis = -6 * size
    if what == "spot":
        return mix((resample_pitch(pick("MOTRSrvo_Servo", rng)[: sec(1.0)], semis), 0, 0.8),
                   (kit.rune_chime(rng, [61, 68], 0.9, 1.0) * 0.4, 0.15, 1.0),
                   (kit.ancient_hum(1.0, rng, 55 / size, 6) * env_exp(1.0, 0.4) * 0.5, 0, 1.0))
    if what == "idle":
        d = 1.6
        return mix((kit.ancient_hum(d, rng, 49 / size, 1.5) * env_points(d, [(0, 0), (0.4, 1), (d, 0)]) * 0.6, 0, 1.0),
                   (resample_pitch(pick("MOTRSrvo_Servo", rng)[: sec(1.0)], semis - 3) * 0.3, rng.uniform(0.2, 0.8), 1.0))
    if what == "attack":
        return mix((resample_pitch(pick("MACHInd_Hydraulic", rng)[: sec(0.9)], semis), 0, 1.0),
                   (kit.glass_hum(0.5, rng, 233.1 / size, 8) * 0.3, 0, 1.0))
    if what == "hurt":
        return mix((kit.impact(rng, "metal", 0.8 * size), 0, 1.0), (kit.rune_chime(rng, [63], 0.5, 1.2) * 0.3, 0, 1.0))
    # death: 장치가 꺼지며 내려앉음
    d = 1.6
    down = osc(dsp.glide(220 / size, 40 / size, d, 2.0), d) * env_points(d, [(0, 0.5), (d, 0)]) * 0.2
    return mix((down, 0, 1.0), (resample_pitch(pick("MACHFan_FanOff", rng)[: sec(1.4)], semis) * 0.5, 0, 1.0),
               (kit.debris(rng, 0.8, 0.6 * size) * 0.5, 0.6, 1.0))


def vox(kind: str, what: str, rng) -> np.ndarray:
    if kind == "husk_priest":
        x = base_vox("husk", what, rng)
        mutter = lp(dsp.pshift(_rev(kit.seg("VOXWhsp_WhispersCreepy_OS", rng, -35, 0.3, 1.5)), -6), 2500) * 0.5
        return mix((x, 0, 1.0), (mutter, 0.05, 1.0), (_hum(x, rng, 46.2, 0.12), 0, 1.0))
    if kind == "lamp_husk":
        x = base_vox("husk", what, rng)
        lamp = mix((resample_pitch(pick("GLASImpt_", rng), 4) * 0.25, 0, 1.0), (dsp.crackle(0.6, rng, 30) * 0.2, 0, 1.0))
        return mix((x, 0, 1.0), (lamp, 0.05, 1.0))
    if kind in ("garrison_husk", "garrison_archer"):
        x = base_vox("husk", what, rng)
        x = dsp.peak_eq(x, 700, 6, 2)
        rust = resample_pitch(pick("impactPlate_light", rng), -7) * 0.25
        return mix((x, 0, 1.0), (rust, 0.03, 1.0), (pick("CLOTHMvmt_MovementWithGear", rng)[: sec(0.5)] * 0.3, 0, 1.0))
    if kind in ("ash_husk", "ash_runner"):
        # 수도원 재 떼(g1.3.2xx #15): 타고 남은 몸이라 목이 말라 쉰 소리, 움직일 때마다 재가 부스스 떨어짐.
        # 떼로 많이 나오니 짧고 작게. 달리는 자는 숨이 거칠고 한 음 높음.
        x = base_vox("husk", what, rng)
        x = hp(dsp.peak_eq(x, 2400, 5, 2), 180)
        if kind == "ash_runner":
            x = dsp.pshift(x, rng.uniform(1, 2.5))
            x = mix((x, 0, 1.0), (lp(kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.15, 0.5), 3000) * 0.35, 0, 1.0))
        cap = {"spot": 0.9, "idle": 1.0, "attack": 0.6, "hurt": 0.45, "death": 1.6}[what]
        x = dsp.fade(x[: sec(cap)], 0.003, 0.08)
        d = 0.5 if what != "death" else 1.2
        ash = lp(hp(noise(d, rng, "pink"), 900), 5000) * env_points(d, [(0, 0), (0.05, 1), (d, 0)]) * 0.12
        ash = mix((ash, 0, 1.0), (dsp.crackle(d, rng, 18) * 0.12, 0, 1.0))
        return mix((x, 0, 1.0), (ash, 0.04, 1.0))
    if kind == "faceless_shield":
        x = base_vox("husk", what, rng)
        x = lp(dsp.peak_eq(x, 400, 8, 3), 1200)   # 얼굴이 없어 입이 막힌 소리
        return mix((x, 0, 1.0), (resample_pitch(pick("impactPlank_medium", rng), -4) * 0.3, 0.02, 1.0))
    if kind == "gatekeeper":
        pre = {"spot": "CREAHmn_GiantLaugh", "idle": "VOXMale_GroanCreepy", "attack": "CREAHmn_GiantEffort", "hurt": "CREAHmn_GiantHurt",
               "death": "CREAHmn_GiantDeathScream"}[what]
        x = c(rng, pre, semis=-9, hollow=0.9, grit=0.3, maxlen=4.5)
        return mix((x, 0, 1.0), (kit.stone_scrape(rng, 0.8, -12) * 0.35, 0.05, 1.0), (_hum(x, rng, 36.7, 0.15), 0, 1.0))
    if kind == "gatebearer":
        pre = {"spot": "CREAHmn_OgreLaugh", "idle": "VOXMale_GroanCreepy", "attack": "CREAHmn_OgreEffort", "hurt": "CREAHmn_OgreHurt",
               "death": "CREAHmn_OgreDeathScream"}[what]
        x = c(rng, pre, semis=-7, grit=0.3, maxlen=4.0)
        x = ringmod(dsp.peak_eq(x, 800, 8, 4), rng.uniform(60, 90), 0.35)   # 투구 속 쇠 울림, 파수병보다 크게
        return mix((x, 0, 1.0), (kit.chain_rattle(rng, 0.9) * 0.4, 0.05, 1.0))
    if kind == "lampkeeper":
        pre = {"spot": "VOXMale_Male01Death_", "idle": "HMNBrth_MaleBreathing", "attack": "VOXEfrt_Male01", "hurt": "VOXMale_Male01Hurt",
               "death": "VOXMale_Male01DeathScream"}[what]
        x = c(rng, pre, semis=-8, hollow=0.4, grit=0.2, maxlen=4.0)
        fire = kit.fire_whoosh(rng, 0.9, 0.2) * 0.35 if what in ("attack", "spot", "death") else dsp.crackle(1.0, rng, 25) * 0.25
        return mix((x, 0, 1.0), (fire, 0.05, 1.0))
    if kind == "xbow":
        x = base_vox("raider", what, rng)
        return mix((dsp.pshift(x, rng.uniform(-2, -1)), 0, 1.0), (kit.chain_rattle(rng, 0.4) * 0.3, 0.05, 1.0))
    if kind == "morc":
        pre = {"spot": "CREAHmn_GiantLaugh", "idle": "CREAHmn_OgreLaugh", "attack": "CREAHmn_GiantEffort", "hurt": "CREAHmn_GiantHurt",
               "death": "CREAHmn_GiantDeath_"}[what]
        x = c(rng, pre, semis=-2, grit=0.25, maxlen=4.0)
        return mix((x, 0, 1.0), (kit.chain_rattle(rng, 0.7) * 0.4, 0.05, 1.0),
                   (resample_pitch(pick("impactMining", rng), -6) * 0.3, rng.uniform(0.1, 0.4), 1.0))
    if kind in ("hound", "chain_hound"):
        semis = 2 if kind == "hound" else -2
        if what == "spot":
            x = mix((resample_pitch(pick("ANMLDog_DogBark", rng), semis), 0, 1.0), (growl(rng, 0.6, 75, 1.0), 0, 0.6))
        elif what == "idle":
            x = mix((growl(rng, 0.9, 70, 0.6) * 0.6, 0, 1.0), (lp(kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.2, 0.8), 1800) * 0.4, 0, 1.0))
        elif what == "attack":
            x = mix((resample_pitch(pick("ANMLDog_DogBark", rng), semis + 1), 0, 1.0), (growl(rng, 0.35, 95, 1.4), 0, 0.7))
        elif what == "hurt":
            x = resample_pitch(pick("ANMLDog_DogAttention", rng)[: sec(0.5)], semis + 4)
        else:
            x = mix((resample_pitch(pick("ANMLDog_DogAttention", rng), semis - 2) * 0.8, 0, 1.0), (growl(rng, 0.7, 55, 0.4), 0.15, 0.5))
        if kind == "chain_hound":
            x = mix((x, 0, 1.0), (kit.chain_rattle(rng, 0.5) * 0.5, 0, 1.0))
        return x
    if kind == "beast_alpha":
        if what == "spot":   # 무리를 부르는 울부짖음
            howl = osc(dsp.glide(260, 420, 1.6, 1.0), 1.6, "saw") * env_points(1.6, [(0, 0), (0.3, 1), (1.3, 0.8), (1.6, 0)]) * 0.15
            howl = dsp.peak_eq(lp(howl, 2000), 600, 8, 3)
            return mix((howl, 0, 1.0), (growl(rng, 1.4, 50, 0.6) * 0.6, 0, 1.0))
        x = base_vox("beast", what, rng)
        return mix((dsp.pshift(x, -3), 0, 1.0), (growl(rng, 0.8, 40, 0.8) * 0.5, 0, 1.0))
    if kind == "carrion_crow":
        if what in ("spot", "attack"):
            return mix((crow_caw(rng), 0, 1.0), (wing_flap(rng) * 0.6, 0.05, 1.0))
        if what == "idle":
            return crow_caw(rng) * 0.6
        if what == "hurt":
            return mix((dsp.pshift(crow_caw(rng), 4)[: sec(0.4)], 0, 1.0), (wing_flap(rng) * 0.5, 0, 1.0))
        return mix((dsp.pshift(crow_caw(rng), -3), 0, 1.0), (wing_flap(rng) * 0.6, 0.1, 1.0), (pick("cloth", rng) * 0.3, 0.5, 1.0))
    if kind == "colossus":
        return _machine(rng, what, 1.8)
    if kind == "drone":
        x = _machine(rng, what, 0.6)
        return hp(x, 150)
    if kind == "resonator":
        if what in ("spot", "idle"):
            return mix((kit.glass_hum(0.8, rng, 196.0 * (1.5 if what == "spot" else 1.0), 5) * env_points(0.8, [(0, 0), (0.2, 1), (0.8, 0)]) * 0.5, 0, 1.0),
                       (resample_pitch(pick("MECHSwtch_SwitchSmallOn", rng), -2) * 0.4, 0, 1.0))
        if what == "attack":   # 떨며 차오름(터지기 전)
            d = 1.2
            return mix((osc(dsp.glide(120, 900, d, 0.7), d) * env_points(d, [(0, 0.2), (d, 1)]) * 0.15, 0, 1.0),
                       (dsp.crackle(d, rng, 50) * env_points(d, [(0, 0), (d, 1)]) * 0.3, 0, 1.0))
        return _machine(rng, what, 0.5)
    if kind == "resonant":
        if what == "attack":
            d = 1.2
            g = kit.glass_hum(d, rng, 311.1, 3) * env_points(d, [(0, 0.2), (d, 1)]) * 0.4
            return mix((g, 0, 1.0), (_rev(kit.shard_tinkle(rng, d, 10)) * 0.4, 0, 1.0))
        x = base_vox("shardling", what, rng)
        return dsp.pshift(x, 3)
    if kind == "crystal_predator":
        x = base_vox("rift_beast", what, rng)
        x = dsp.pshift(x, -5)
        return mix((x, 0, 1.0), (kit.shard_tinkle(rng, 0.8, 8) * 0.4, 0.05, 1.0), (growl(rng, 1.0, 38, 0.8) * 0.4, 0, 1.0))
    if kind == "rift_mother":
        x = base_vox("shardling", what, rng)
        x = dsp.pshift(x, -7)
        deep = c(rng, {"spot": "CREAHmn_GiantLaugh", "idle": "VOXFem_GroanCreepy", "attack": "CREAHmn_GiantEffort",
                       "hurt": "CREAHmn_GiantHurt", "death": "CREAHmn_GiantDeathScream"}[what], semis=-6, grit=0.2, maxlen=3.0)
        return mix((x, 0, 0.8), (ringmod(deep, 55, 0.4), 0, 0.8), (_rev(lp(x, 2000))[: sec(0.6)] * 0.3, 0, 1.0))
    raise ValueError(kind)


def attack_sfx(kind: str, rng) -> np.ndarray:
    if kind in ("husk_priest",):   # 룬 구슬을 빚음
        return mix((kit.glass_hum(0.5, rng, 277.2, 7) * 0.4, 0, 1.0), (kit.whoosh(0.4, rng, 600, 2500, 0.8, weight=0.8), 0.1, 0.6))
    if kind == "xbow":            # 석궁 감기(딸깍 셋)
        return mix(*[(resample_pitch(pick("metalClick", rng), -3) * 0.5, k * 0.08, 1.0) for k in range(3)])
    if kind == "garrison_archer":
        return mix((resample_pitch(pick("WOODFric_CreaksCreepy_OS", rng)[: sec(0.4)], 4) * 0.4, 0, 1.0),)
    if kind == "drone":
        return kit.glass_hum(0.4, rng, 392.0, 10) * env_points(0.4, [(0, 0), (0.35, 1), (0.4, 0)]) * 0.5
    if kind in ("resonator", "resonant"):
        return vox(kind, "attack", rng)
    if kind in ("hound", "chain_hound", "beast_alpha"):
        return base_attack("beast", rng)
    if kind == "crystal_predator":
        return base_attack("rift_beast", rng)
    if kind == "carrion_crow":
        return mix((kit.whoosh(0.4, rng, 800, 3000, 0.7, weight=0.6), 0, 1.0), (wing_flap(rng) * 0.6, 0, 1.0))
    if kind in ("gatekeeper", "gatebearer", "morc", "colossus", "rift_mother", "lampkeeper"):
        return mix((kit.whoosh(0.7, rng, 90, 800, 0.6, weight=3.5), 0, 1.0), (pick("CLOTHMvmt_MovementWithGear", rng), 0, 0.4))
    if kind == "faceless_shield":
        return mix((kit.whoosh(0.4, rng, 150, 900, 0.5, weight=2.5), 0, 1.0), (resample_pitch(pick("impactPlank_medium", rng), -5) * 0.4, 0.2, 1.0))
    return base_attack("husk" if "husk" in kind else "raider", rng)


MATERIAL = {"husk_priest": "husk", "xbow": "flesh", "gatekeeper": "stone", "morc": "flesh", "hound": "flesh", "chain_hound": "flesh",
            "beast_alpha": "flesh", "crystal_predator": "crystal", "carrion_crow": "flesh", "colossus": "metal", "drone": "metal",
            "resonator": "metal", "resonant": "crystal", "rift_mother": "crystal", "lamp_husk": "husk", "lampkeeper": "husk",
            "garrison_husk": "metal", "garrison_archer": "husk", "faceless_shield": "metal", "gatebearer": "metal",
            "ash_husk": "husk", "ash_runner": "husk"}
BIG = {"gatekeeper", "morc", "crystal_predator", "colossus", "rift_mother", "lampkeeper", "gatebearer"}

for _k in MATERIAL:
    def _mk(k=_k):
        big = k in BIG
        for what, n, vol in (("spot", 4, 0), ("idle", 5, -6), ("attack", 5, -1), ("hurt", 6, -3), ("death", 4, 0)):
            def f(rng, i, w=what):
                return vox(k, w, rng)
            snd(f"enemy/{k}/vo_{what}", n=n, cat="enemy_vox", bus="Voice", vol=vol + (2 if big else 0), max=2 if what != "hurt" else 3,
                dist=40 if big else 28, desc=f"{k} 목소리 — {what}")(f)
        snd(f"enemy/{k}/attack", n=4, cat="enemy_act", max=3, dist=34 if big else 28, desc=f"{k} 공격")(lambda rng, i: attack_sfx(k, rng))
        if big:
            def step(rng, i):
                if k == "colossus":
                    return mix((dsp.thump(0.6, 60, 25, 0.2), 0, 1.0), (resample_pitch(pick("MOTRSrvo_Servo", rng)[: sec(0.6)], -10) * 0.4, 0, 1.0),
                               (resample_pitch(pick("impactPlate_heavy", rng), -8) * 0.5, 0.02, 1.0))
                st = resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -8)
                return mix((st, 0, 1.0), (dsp.thump(0.45, 70, 28, 0.14), 0, 1.0), (kit.debris(rng, 0.4, 0.2) * 0.3, 0.02, 1.0))
            snd(f"enemy/{k}/step", n=6, cat="foot", vol=2, max=2, dist=30, desc=f"{k} 무거운 발")(step)
    _mk()


# ------------------------------------------------------------------ 적 탄(쏨·날아감·끝남)·자폭

@snd("enemy/shot/orb_fire", n=4, cat="enemy_act", max=3, dist=30, desc="룬 사제 구슬 던짐: 어긋난 룬 음 + 쉭")
def _orb_fire(rng, i):
    return mix((kit.rune_chime(rng, [61 + i % 2, 66], 0.6, 1.2) * 0.4, 0, 1.0), (kit.whoosh(0.35, rng, 500, 2500, 0.3, weight=0.7), 0, 0.8))


@snd("enemy/shot/orb_end", n=4, cat="enemy_act", max=3, dist=26, desc="룬 구슬 터짐: 유리 같은 퍽 + 낮은 울림")
def _orb_end(rng, i):
    return mix((kit.impact(rng, "crystal", 0.6), 0, 1.0), (dsp.thump(0.3, 160, 70, 0.08) * 0.6, 0, 1.0))


@snd("enemy/shot/bolt_fire", n=5, cat="enemy_act", max=3, dist=34, desc="석궁·수비대 활: 시위 퉁 + 짧은 바람")
def _bolt_fire(rng, i):
    f = rng.uniform(140, 180)
    twang = (osc(f, 0.25) + 0.4 * osc(f * 2.03, 0.25)) * env_exp(0.25, 0.05) * 0.5
    return mix((resample_pitch(pick("impactWood_light", rng), -2) * 0.6, 0, 1.0), (twang, 0, 1.0), (kit.whoosh(0.2, rng, 1500, 5000, 0.2, weight=0.5) * 0.5, 0.02, 1.0))


@snd("enemy/shot/bolt_end", n=5, cat="enemy_act", max=3, dist=24, desc="석궁 볼트가 땅·벽에 박힘")
def _bolt_end(rng, i):
    return mix((resample_pitch(pick("impactWood_light", rng), 2) * 0.6, 0, 1.0), (kit.debris(rng, 0.25, 0.1) * 0.4, 0, 1.0))


@snd("enemy/shot/ray_fire", n=4, cat="enemy_act", max=3, dist=30, desc="룬 핵 드론 빛줄기: 고대 장치가 짧게 쏨(유리 울림 + 쉬익)")
def _ray_fire(rng, i):
    d = 0.5
    zap = osc(dsp.glide(1200, 300, d, 4.0), d) * env_exp(d, 0.12) * 0.15
    return mix((zap, 0, 1.0), (bp(noise(d, rng, "pink"), 1500, 6000) * env_exp(d, 0.08) * 0.4, 0, 1.0), (kit.glass_hum(0.3, rng, 466.2, 14) * 0.25, 0, 1.0))


@snd("enemy/shot/ray_end", n=3, cat="enemy_act", max=3, dist=24, desc="빛줄기가 닿아 지글거림")
def _ray_end(rng, i):
    return mix((dsp.crackle(0.4, rng, 60) * 0.5, 0, 1.0), (bp(noise(0.3, rng), 2000, 8000) * env_exp(0.3, 0.08) * 0.3, 0, 1.0))


@snd("enemy/blast_machine", n=3, cat="enemy_act", vol=3, max=2, dist=40, desc="공명 기계 자폭: 금속 파열 + 둥근 충격")
def _blast_machine(rng, i):
    return mix((dsp.thump(1.0, 90, 30, 0.35), 0, 1.0), (kit.impact(rng, "metal", 1.6), 0, 1.0), (kit.debris(rng, 1.0, 0.8) * 0.5, 0.05, 1.0),
               (lp(noise(1.0, rng, "brown"), 1200) * env_exp(1.0, 0.25) * 0.5, 0, 1.0))


@snd("enemy/blast_crystal", n=3, cat="enemy_act", vol=3, max=2, dist=40, desc="공명체 자폭: 결정 터져 사방으로 흩어짐")
def _blast_crystal(rng, i):
    return mix((pick("GLASBrk_", rng), 0, 1.0), (kit.shard_tinkle(rng, 1.4, 18) * 0.6, 0.02, 1.0), (dsp.thump(0.8, 110, 40, 0.25), 0, 0.9))


@snd("enemy/fly_wings", n=4, cat="foot", vol=-6, max=3, dist=18, desc="까마귀 날갯짓(나는 적 곁)")
def _fly_wings(rng, i):
    return wing_flap(rng)


@snd("enemy/fly_hum", n=1, cat="emit", vol=-10, loop=True, max=4, dist=16, desc="드론 떠 있는 웅웅(되풀이)")
def _fly_hum(rng, i):
    d = 6.0
    return hp(kit.ancient_hum(d, rng, 98.0, 7.0), 120) * 0.6


# ------------------------------------------------------------------ 장비 파밍(줍기·가방·대장간·보관함)

@snd("loot/bag_full", n=2, cat="ui", vol=-3, max=1, pos=False, desc="가방 가득: 가죽 가방이 꽉 눌림 + 막힘")
def _bag_full(rng, i):
    return mix((pick("OBJBag_KnapsackLeatherClose", rng)[: sec(0.6)] * 0.6, 0, 1.0), (dsp.thump(0.3, 110, 70, 0.1) * 0.6, 0.1, 1.0))


@snd("camp/forge", n=4, cat="interact", vol=1, max=1, pos=False, desc="대장간 벼림: 모루 망치 셋 + 불티 + 담금질 김")
def _forge(rng, i):
    parts = [(resample_pitch(pick("METLImpt_HammerAnvil_OS", rng), rng.uniform(-2, 1)), k * 0.32, 1.0 - 0.1 * k) for k in range(3)]
    parts.append((kit.ember_burst(rng, 0.6) * 0.4, 0.05, 1.0))
    steam = bp(noise(1.0, rng, "pink"), 2000, 8000) * env_points(1.0, [(0, 0), (0.05, 1), (1.0, 0)]) * 0.35
    parts.append((steam, 1.05, 1.0))
    parts.append((kit.rune_chime(rng, [62, 69], 1.0, 0.8) * 0.3, 1.2, 1.0))
    return mix(*parts)


@snd("camp/stash", n=3, cat="interact", vol=-3, max=1, pos=False, desc="보관함에 넣고 뺌: 나무 궤 뚜껑 + 물건 놓임")
def _stash(rng, i):
    return mix((pick("DRWRWood_", rng)[: sec(0.7)] * 0.6, 0, 1.0), (pick("handleSmallLeather", rng) * 0.5, 0.25, 1.0))


# ------------------------------------------------------------------ 수도원(지상 던전 1호 「꺼진 등불 수도원」) · 지하 들판

@snd("world/stone_door", n=3, cat="interact", vol=2, max=1, dist=30, desc="무거운 돌문이 열림: 긁히며 미끄러짐 + 마지막 쿵")
def _stone_door(rng, i):
    return mix((kit.stone_scrape(rng, 1.6, -9) * 0.8, 0, 1.0), (dsp.thump(0.6, 70, 30, 0.2), 1.5, 1.0), (kit.debris(rng, 0.6, 0.3) * 0.4, 1.5, 1.0))


@snd("world/locked", n=2, cat="interact", vol=-2, max=1, pos=False, desc="잠겨 있음: 쇠 빗장 덜컥")
def _locked(rng, i):
    return mix((pick("MECHLock_DoorLockKey", rng)[: sec(0.5)] * 0.6, 0, 1.0), (resample_pitch(pick("metalLatch", rng), -4) * 0.5, 0.05, 1.0))


@snd("amb/bed/abbey", n=1, cat="amb", bus="Ambience", loop=True, pos=False, desc="꺼진 등불 수도원: 높은 돌 회랑의 찬 바람·먼 물방울·식은 등의 유리 짤랑(성가·종 없음)")
def _abbey(rng, i):
    from r_world import wind_st, scatter
    d = 50.0
    wind = wind_st(d, rng, strength=0.45, whistle=0.25)
    drips = scatter(d, rng, lambda r: dsp.reverb(lp(resample_pitch(pick("WATRPlmb_", r)[: sec(0.3)], r.uniform(2, 6)), 4000) * 0.3, "crypt", 0.5).mean(axis=1), 0.12, (0.1, 0.3))
    glass = scatter(d, rng, lambda r: kit.shard_tinkle(r, 0.6, 3) * 0.25, 0.05, (0.08, 0.2))
    low = dsp.to_stereo(dsp.drone(d, rng, 55.0, 0.8, 3) * 0.12)
    return mix((wind, 0, 1.0), (drips, 0, 1.0), (glass, 0, 1.0), (low, 0, 1.0))


@snd("amb/bed/under", n=1, cat="amb", bus="Ambience", loop=True, pos=False, desc="꺼진 들판 밑(지하 들판): 위 구멍에서 내려오는 바람 + 먼 고대 도관 맥동 + 흙 부스러기")
def _under(rng, i):
    from r_world import wind_st, scatter
    d = 50.0
    wind = wind_st(d, rng, strength=0.3, whistle=0.2) * 0.7
    pulse = dsp.to_stereo(kit.ancient_hum(d, rng, 41.2, 0.35) * 0.35)
    dirt = scatter(d, rng, lambda r: kit.debris(r, 0.5, 0.1) * 0.25, 0.06, (0.08, 0.2))
    return mix((wind, 0, 1.0), (pulse, 0, 1.0), (dirt, 0, 1.0))
