"""환경: 곳마다 깔리는 바탕 소리(반복) · 자리에서 나는 소리(불·물·등불·짐승·사람) · 가끔 들리는 스산한 소리 · 상호작용.

컨셉 대조:
- 해가 진 뒤 800년(대일몰) — 낮새·풀벌레 같은 '평화로운 낮' 소리 없음. 바람·재·불·까마귀·먼 굉음이 바탕.
- 지상 → 지하 → 작은 심연으로 갈수록 바람이 사라지고 압력(낮은 웅·속삭임)이 커진다.
- 지하 컨셉(기준서 v1): 고대 = 초고도 룬 공학. 도관이 혈관처럼 맥동하는 낮은 소리, 사람 것(나무 발판·밧줄)은 삐걱.
- 중세 성당 종·교회 성가 같은 소리는 쓰지 않는다(중세 느낌 금지).
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec, to_stereo


def scatter(dur: float, rng, maker, rate: float, gain=(0.2, 0.6), stereo: bool = True) -> np.ndarray:
    """dur초 안에 maker(rng)로 만든 소리를 평균 rate/초로 흩뿌림(좌우·크기 제각각)."""
    y = np.zeros((sec(dur), 2), dtype=np.float32)
    t = rng.exponential(1 / rate)
    while t < dur - 0.2:
        x = maker(rng)
        x = x.mean(axis=1) if x.ndim == 2 else x
        g = rng.uniform(*gain)
        pan = rng.uniform(-0.8, 0.8) if stereo else 0.0
        s = sec(t)
        e = min(len(y), s + len(x))
        y[s:e, 0] += x[: e - s] * g * (1 - pan) * 0.7
        y[s:e, 1] += x[: e - s] * g * (1 + pan) * 0.7
        t += rng.exponential(1 / rate)
    return y


def st(x, rng=None, w=0.6):
    """모노 → 넓은 스테레오(좌우 다른 잡음이면 자연스러움: 두 번 만들어 쓰는 게 제일 좋다)."""
    return to_stereo(x, w)


def wide(fn, rng, *a, **k):
    """같은 합성을 좌우 따로 두 번(자연스러운 넓이)."""
    l = fn(*a, rng=rng, **k) if "rng" in fn.__code__.co_varnames else fn(*a, **k)
    return l


def _rms(x):
    return float(np.sqrt(np.mean(np.asarray(x, dtype=np.float64) ** 2))) + 1e-9


def wind_st(dur, rng, **k):
    """바람 바탕: 진짜 바람 녹음(Freesound CC0, 여러 조각 이음)을 주로 + 합성 바람은 결(높낮이·휘파람)만 조금.
    g1.3.195 전에는 합성뿐이라 「쉬이」 하는 소음처럼 들렸음."""
    syn = np.stack([dsp.wind_bed(dur, rng, **k), dsp.wind_bed(dur, rng, **k)], axis=1)
    lo, hi = k.get("lo", 150), k.get("hi", 1500)
    try:
        real = fs_loop("wind_howl", rng, dur, lpf=min(12000, hi * 2.5), hpf=max(40, lo * 0.5), chunk=(8, 16))
    except KeyError:
        return syn
    real *= _rms(syn) / _rms(real)
    return real * 0.85 + syn * 0.3


def rec_loop(name: str, rng, dur: float, semis: float = 0.0, lpf: float | None = None, hpf: float | None = None):
    """녹음된 반복 소리에서 dur초를 떼어(필요하면 이어 붙임) 스테레오로."""
    x, sr = dsp._load(name), dsp.SR
    import soundfile as sf
    p = dsp._index()[name]
    raw, r0 = sf.read(p, dtype="float32", always_2d=True)
    if r0 != sr:
        from scipy import signal
        raw = signal.resample_poly(raw, sr, r0, axis=0).astype(np.float32)
    if raw.shape[1] == 1:
        raw = np.concatenate([raw, np.roll(raw, sec(0.37), axis=0)], axis=1)
    if semis:
        raw = resample_pitch(raw, semis)
    n = sec(dur)
    while len(raw) < n + sec(2):
        raw = np.concatenate([raw, raw[::-1] if False else raw])
    s = int(rng.integers(0, max(1, len(raw) - n)))
    y = raw[s:s + n].copy()
    if lpf:
        y = lp(y, lpf)
    if hpf:
        y = hp(y, hpf)
    return y


def fs_loop(group: str, rng, dur: float, lpf: float | None = None, hpf: float | None = None, semis: float = 0.0,
            chunk: tuple[float, float] = (6.0, 12.0)) -> np.ndarray:
    """Freesound CC0 녹음 묶음(fetch_freesound.py)에서 여러 파일의 조각을 골라 겹쳐 이어 dur초 스테레오로.
    조각마다 크기를 맞추고 0.8초씩 겹쳐 이어서, 한 녹음을 통째로 되풀이하는 티가 안 나게."""
    import soundfile as sf
    names = dsp.names(f"FS{group}_")
    if not names:
        raise KeyError(group)
    n, xf = sec(dur), sec(0.8)
    out = np.zeros((n + xf, 2), dtype=np.float32)
    t = 0
    while t < n:
        nm = names[int(rng.integers(len(names)))]
        raw, r0 = sf.read(dsp._index()[nm], dtype="float32", always_2d=True)
        if r0 != dsp.SR:
            from scipy import signal
            raw = signal.resample_poly(raw, dsp.SR, r0, axis=0).astype(np.float32)
        if raw.shape[1] == 1:
            raw = np.concatenate([raw, np.roll(raw, sec(0.37), axis=0)], axis=1)
        raw = raw[:, :2]
        if semis:
            raw = resample_pitch(raw, semis)
        L = min(len(raw) - 1, sec(rng.uniform(*chunk)))
        s0 = int(rng.integers(0, max(1, len(raw) - L)))
        c = raw[s0:s0 + L].copy()
        c /= np.sqrt(np.mean(c ** 2)) + 1e-6          # 조각 크기 맞춤
        w = np.ones(len(c), dtype=np.float32)
        k = min(xf, len(c) // 3)
        w[:k] = np.sin(np.linspace(0, np.pi / 2, k)) ** 2
        w[-k:] = np.cos(np.linspace(0, np.pi / 2, k)) ** 2
        e = min(len(out), t + len(c))
        out[t:e] += (c * w[:, None])[: e - t]
        t += len(c) - k
    y = out[:n] * 0.12
    if lpf:
        y = lp(y, lpf)
    if hpf:
        y = hp(y, hpf)
    return y


def fire_real(d: float, rng, size: float = 1.0) -> np.ndarray:
    """불 타는 소리(모노) d초: 진짜 불 녹음(크기에 따라 횃불·모닥불·큰 불)이 주, 합성 불은 결만 0.3(g1.3.234 — 기술 불길이 합성뿐이었음)."""
    grp = "fire_torch" if size < 0.5 else ("fire_camp" if size < 1.5 else "fire_big")
    syn = dsp.fire_bed(d, rng, size)
    try:
        real = fs_loop(grp, rng, max(d, 2.0)).mean(axis=1)[: sec(d)]
        real = dsp.pad(real, sec(d))[: sec(d)]
    except (KeyError, IndexError, ValueError):
        return syn
    return (real * (_rms(syn) / _rms(real)) * 0.85 + syn * 0.3).astype(np.float32)


def fs_one(group: str, rng, maxlen: float = 4.0, semis: float = 0.0, thr: float = -32) -> np.ndarray:
    """Freesound 묶음에서 소리 덩어리 하나(울음 한 번·물방울 하나 등)."""
    x = kit.seg(f"FS{group}_", rng, thr, 0.08, maxlen)
    return resample_pitch(x, semis) if semis else x


# ================================================================== 가끔 들리는 소리(재료)

def crow_caw(rng):
    """까마귀: 진짜 까마귀 녹음(Freesound CC0) 한두 번 까악."""
    try:
        x = fs_one("crow", rng, 0.7, rng.uniform(-1.5, 0.5), thr=-22)   # 까악 한 번씩만(녹음 뒤 바람 소리는 안 따라오게)
        return dsp.fade(hp(lp(x, 7000), 350), 0.005, 0.12) * 0.8
    except KeyError:
        pass
    src = pick("BIRDFowl_Duck", rng) if rng.random() < 0.5 else pick("BIRDFowl_Chicken", rng)
    x = kit.cut(src, 0, 0.5)
    x = dsp.drive(resample_pitch(x, rng.uniform(-6, -3)) * 1.5, 2.5)
    x = dsp.peak_eq(bp(x, 500, 3500), 1400, 6, 2)
    n = int(rng.integers(1, 4))
    return mix(*[(dsp.fade(x[: sec(rng.uniform(0.18, 0.3))], 0.005, 0.08), k * rng.uniform(0.3, 0.45), 1.0) for k in range(n)])


def wing_flap(rng):
    x = resample_pitch(pick("CLOTHFlp_FlagFlapping", rng), 4)
    s = rng.uniform(0, 10)
    return dsp.fade(kit.cut(x, s, s + rng.uniform(0.5, 1.0)), 0.02, 0.2)


def distant_howl(rng):
    """먼 데서 우는 밤짐승: 진짜 늑대 울음(Freesound CC0)을 멀리 둠(높은 소리 깎고 잔향)."""
    try:
        x = fs_one("wolf", rng, 4.0, rng.uniform(-3, 0), thr=-36)
        return dsp.reverb(lp(x, 2200), "field", 0.6).mean(axis=1) * 0.5
    except KeyError:
        pass
    d = rng.uniform(1.6, 2.6)
    f = dsp.glide(rng.uniform(330, 420), rng.uniform(220, 280), d, 1.5)
    howl = osc(f, d) * 0.5 + osc(f * 2, d) * 0.15
    howl *= env_points(d, [(0, 0), (0.3, 1), (d * 0.7, 0.8), (d, 0)]) * (1 + 0.04 * osc(5, d))
    howl = lp(howl + bp(noise(d, rng), 300, 1500) * 0.15, 1800)
    return dsp.reverb(howl, "field", 0.6).mean(axis=1) * 0.6


def stone_tumble(rng):
    return lp(kit.debris(rng, 1.4, 0.4), 2500)


def wood_creak(rng):
    x = pick("WOODFric_CreaksCreepy_", rng) if rng.random() < 0.6 else pick("creak", rng)
    return resample_pitch(x, rng.uniform(-3, 1))


def whisper(rng):
    x = kit.seg("VOXWhsp_WhispersCreepy", rng, -30, 0.3, 3.0)
    return dsp.pshift(x, rng.uniform(-4, -1))


def abyss_rumble(rng):
    d = rng.uniform(3, 5)
    env = env_points(d, [(0, 0), (d * 0.4, 1), (d, 0)])
    grind = bp(noise(d, rng, "brown"), 80, 400) * env * 0.8          # 먼 바위가 갈리는 결(작은 스피커에서도 들리게)
    return (lp(noise(d, rng, "brown"), 70) * env * 1.2 + grind + lp(kit.debris(rng, d, 0.3), 900) * 0.3
            + osc(rng.uniform(28, 36), d) * env_points(d, [(0, 0), (d * 0.5, 0.4), (d, 0)]))


def drip(rng):
    try:
        if rng.random() < 0.7:
            return fs_one("drip", rng, 0.5, rng.uniform(-3, 2), thr=-30) * 0.7
    except KeyError:
        pass
    f = rng.uniform(900, 2200)
    d = 0.25
    plop = osc(dsp.glide(f * 0.6, f * 1.6, d, -6), d) * env_exp(d, 0.03) * 0.6
    return mix((plop, 0, 1.0), (hp(noise(0.01, rng), 2000), 0, 0.2))


def metal_tick(rng):
    return resample_pitch(pick("impactMetal_light", rng), rng.uniform(2, 8)) * 0.5


def steam_hiss(rng):
    try:
        x = fs_one("steam", rng, 2.0, rng.uniform(-2, 0), thr=-30)
        return dsp.fade(x, 0.03, 0.3) * 0.6
    except KeyError:
        pass
    d = rng.uniform(0.8, 2.0)
    fc = 3500 + 2500 * dsp.lfo_noise(d, 6, rng)[::480]
    hiss = dsp.sweep_bp_fast(noise(d, rng), fc, q=1.2) * (0.6 + 0.4 * dsp.lfo_noise(d, 9, rng))
    return lp(hiss, 9000) * env_points(d, [(0, 0), (0.06, 1), (d * 0.5, 0.6), (d, 0)]) * 0.6


def chain_far(rng):
    return lp(kit.chain_rattle(rng, rng.uniform(0.6, 1.4)), 3000)


def pick_far(rng):
    """멀리서 곡괭이로 돌 쪼는 소리(망자 광부)."""
    x = resample_pitch(pick("impactMining", rng), rng.uniform(-3, 0))
    n = int(rng.integers(2, 5))
    return lp(mix(*[(x, k * rng.uniform(0.7, 1.1), 1.0) for k in range(n)]), 3000)


def crystal_sing(rng):
    d = rng.uniform(2.0, 3.5)
    f = dsp.mtof(int(rng.choice(dsp.PENTA_D)) + 12)
    return kit.glass_hum(d, rng, f, rng.uniform(0.3, 1.2)) * env_points(d, [(0, 0), (d * 0.3, 1), (d, 0)]) * 0.5


def far_scream(rng):
    x = kit.seg("VOXScrm_", rng, -30, 0.3, 2.0)
    return lp(dsp.pshift(x, rng.uniform(-5, -2)), 2000) * 0.6


SWEET = {
    "crow": (crow_caw, "까마귀 까악(멀리·가까이)"), "wings": (wing_flap, "새 날갯짓"), "howl": (distant_howl, "먼 밤짐승 울음"),
    "stone": (stone_tumble, "돌 굴러떨어짐"), "creak": (wood_creak, "나무 삐걱"), "whisper": (whisper, "속삭임"),
    "rumble": (abyss_rumble, "땅 밑 먼 굉음(대심연)"), "drip": (drip, "물방울"), "tick": (metal_tick, "식는 쇠 똑딱"),
    "steam": (steam_hiss, "틈에서 새는 김"), "chain": (chain_far, "먼 사슬"), "pick": (pick_far, "먼 곡괭이질"),
    "crystal": (crystal_sing, "결정이 우는 소리"), "scream": (far_scream, "먼 비명"),
}

for _k, (_fn, _d) in SWEET.items():
    def _mk(k=_k, fn=_fn, d=_d):
        snd(f"amb/one/{k}", n=6, cat="sweet", bus="Ambience", max=2, dist=60, desc=f"가끔 — {d}")(lambda rng, i: fn(rng))
    _mk()


# ================================================================== 곳마다 바탕(반복, 스테레오, 위치 없음)

BED = 50.0


def _bed(place: str, rng) -> np.ndarray:
    d = BED
    if place == "camp":
        # 야영지: 낮은 바람 + 먼 웅성임(말소리 안 들리게 거름) + 담 밖 까마귀·삐걱 아주 가끔
        wind = wind_st(d, rng, strength=0.25, lo=150, hi=700) * 0.6
        crowd = rec_loop("CRWDConv_Restaurant_LOOP_01", rng, d, semis=-2, lpf=700) * 0.18
        return mix((wind, 0, 1.0), (crowd, 0, 1.0), (scatter(d, rng, wood_creak, 0.04, (0.05, 0.12)), 0, 1.0),
                   (scatter(d, rng, crow_caw, 0.025, (0.03, 0.08)), 0, 1.0))
    if place == "field":
        # 잿빛 들판: 마른 바람 돌풍 + 마른 풀 쓸림 + 먼 까마귀
        wind = wind_st(d, rng, strength=0.6, lo=180, hi=1500)
        grass = np.stack([hp(dsp.wind_bed(d, rng, 0.3, 0, 2000, 6000), 2500) for _ in range(2)], axis=1) * 0.3
        return mix((wind, 0, 1.0), (grass, 0, 1.0), (scatter(d, rng, crow_caw, 0.05, (0.04, 0.12)), 0, 1.0),
                   (scatter(d, rng, wing_flap, 0.02, (0.04, 0.08)), 0, 1.0))
    if place == "farm":
        wind = wind_st(d, rng, strength=0.45, lo=160, hi=1200)
        return mix((wind, 0, 1.0), (scatter(d, rng, wood_creak, 0.12, (0.12, 0.3)), 0, 1.0),
                   (scatter(d, rng, crow_caw, 0.06, (0.05, 0.14)), 0, 1.0))
    if place == "ruin_wall":
        # 무너진 성벽·감시탑: 돌 틈 휘파람 바람
        wind = wind_st(d, rng, strength=0.8, whistle=0.25, lo=200, hi=1800)
        return mix((wind, 0, 1.0), (scatter(d, rng, stone_tumble, 0.04, (0.05, 0.15)), 0, 1.0))
    if place == "brazier":
        # 거대 화로 고원: 멀리서도 들리는 큰 불의 숨 + 높은 바람
        syn = np.stack([lp(dsp.fire_bed(d, rng, 2.0), 1500) for _ in range(2)], axis=1) * 0.35
        real = lp(fs_loop("fire_big", rng, d), 1500)
        fire = real * (_rms(syn) / _rms(real)) + syn * 0.25
        return mix((wind_st(d, rng, strength=0.7, lo=200, hi=1600), 0, 0.8), (fire, 0, 1.0))
    if place == "forest":
        # 숲 어귀: 마른 가지 삐걱·잎 쓸림(빛 결정 숲 가는 길)
        leaves = rec_loop("WINDVege_LightWindTreesBirds_LOOP_01", rng, d, semis=-3, lpf=4000, hpf=200) * 0.5
        return mix((wind_st(d, rng, strength=0.4, lo=150, hi=900), 0, 0.7), (leaves, 0, 1.0),
                   (scatter(d, rng, wood_creak, 0.08, (0.08, 0.2)), 0, 1.0), (scatter(d, rng, distant_howl, 0.015, (0.05, 0.12)), 0, 1.0))
    if place == "sunken":
        # 가라앉은 마을: 고인 물 찰랑 + 물방울 + 썩은 나무 삐걱
        water = rec_loop("WATRLap_WaterLapping_LOOP_01", rng, d, lpf=3000) * 0.45
        return mix((wind_st(d, rng, strength=0.3, lo=120, hi=700), 0, 0.6), (water, 0, 1.0),
                   (scatter(d, rng, drip, 0.4, (0.05, 0.15)), 0, 1.0), (scatter(d, rng, wood_creak, 0.06, (0.06, 0.15)), 0, 1.0))
    if place == "raider":
        # 사슬 약탈단 목책: 깃발 펄럭 + 먼 사슬 + 거친 웃음 아주 가끔
        flags = rec_loop("CLOTHFlp_FlagFlapping_LOOP_01", rng, d, semis=-2, lpf=3000) * 0.35
        laugh = lambda r: lp(kit.seg("VOXLaff_Male0", r, -30, 0.3, 2), 1500)
        return mix((wind_st(d, rng, strength=0.55, lo=180, hi=1300), 0, 0.8), (flags, 0, 1.0),
                   (scatter(d, rng, chain_far, 0.1, (0.08, 0.2)), 0, 1.0), (scatter(d, rng, laugh, 0.02, (0.04, 0.08)), 0, 1.0))
    if place == "mine_mouth":
        # 무너진 룬 광산 입구: 갱도에서 빨려 나오는 바람 + 먼 곡괭이
        draft = np.stack([lp(dsp.wind_bed(d, rng, 0.5, 0.1, 80, 500), 900) for _ in range(2)], axis=1)
        return mix((draft, 0, 1.0), (scatter(d, rng, pick_far, 0.04, (0.04, 0.1)), 0, 1.0),
                   (scatter(d, rng, stone_tumble, 0.03, (0.04, 0.1)), 0, 1.0))
    if place == "dig":
        # 고대 유적 발굴지: 바람 + 땅 밑 고대 기관의 낮은 맥동(발굴된 도관)
        hum = to_stereo(kit.ancient_hum(d, rng, 41.2, 0.4), 0.5) * 0.25
        return mix((wind_st(d, rng, strength=0.5, lo=160, hi=1200), 0, 0.9), (hum, 0, 1.0),
                   (scatter(d, rng, stone_tumble, 0.03, (0.04, 0.1)), 0, 1.0))
    if place == "abyss_edge":
        # 대심연 가장자리: 밑에서 올라오는 깊은 바람 + 먼 굉음 + 안개 바다
        deep = np.stack([lp(dsp.wind_bed(d, rng, 0.9, 0.0, 60, 400), 700) for _ in range(2)], axis=1) * 1.2
        return mix((deep, 0, 1.0), (wind_st(d, rng, strength=0.5, whistle=0.15), 0, 0.5),
                   (scatter(d, rng, abyss_rumble, 0.05, (0.2, 0.4)), 0, 1.0), (scatter(d, rng, whisper, 0.015, (0.03, 0.06)), 0, 1.0))
    if place == "crypt":
        # 잊힌 지하 묘소: 돌 방 공기(낮은 웅) + 물방울 + 아주 먼 속삭임·돌 쓸림
        air = np.stack([lp(noise(d, rng, "brown"), 120) * 0.4 + bp(noise(d, rng, "pink"), 300, 900) * 0.05 for _ in range(2)], axis=1)
        drips = dsp.reverb(scatter(d, rng, drip, 0.35, (0.05, 0.14)), "crypt", 0.5)
        return mix((air, 0, 1.0), (drips, 0, 1.0), (dsp.reverb(scatter(d, rng, whisper, 0.03, (0.03, 0.07)), "crypt", 0.6), 0, 1.0),
                   (scatter(d, rng, stone_tumble, 0.03, (0.03, 0.08)), 0, 1.0))
    if place == "mine":
        # 무너진 룬 광산: 버팀목 삐걱 + 먼 낙석 + 갱도가 파먹은 고대 도관의 맥동
        hum = to_stereo(kit.ancient_hum(d, rng, 46.2, 0.7), 0.5) * 0.18
        draft = np.stack([lp(dsp.wind_bed(d, rng, 0.3, 0.05, 60, 300), 500) for _ in range(2)], axis=1) * 0.6
        return mix((draft, 0, 1.0), (hum, 0, 1.0), (dsp.reverb(scatter(d, rng, wood_creak, 0.1, (0.06, 0.16)), "mine", 0.4), 0, 1.0),
                   (dsp.reverb(scatter(d, rng, stone_tumble, 0.05, (0.06, 0.14)), "mine", 0.4), 0, 1.0),
                   (scatter(d, rng, drip, 0.2, (0.04, 0.1)), 0, 1.0))
    if place == "foundry":
        # 가라앉은 룬 공방: 거의 온전한 고대 시설 — 기관 웅웅 + 도관 맥동 + 김 + 식는 쇠
        hum = np.stack([kit.ancient_hum(d, rng, 36.7, 0.5), kit.ancient_hum(d, rng, 36.9, 0.5)], axis=1) * 0.3
        machine = rec_loop("MACHMisc_MachineHum_LOOP_01", rng, d, semis=-7, lpf=600) * 0.25
        return mix((hum, 0, 1.0), (machine, 0, 1.0), (dsp.reverb(scatter(d, rng, steam_hiss, 0.06, (0.04, 0.1)), "foundry", 0.4), 0, 1.0),
                   (dsp.reverb(scatter(d, rng, metal_tick, 0.2, (0.04, 0.12)), "foundry", 0.5), 0, 1.0))
    if place == "rift_whisper":
        # 속삭이는 균열: 압력(아주 낮은 울림) + 여러 겹 속삭임 + 거꾸로 감긴 숨
        press = np.stack([dsp.drone(d, rng, 27.5, 0.85, 4), dsp.drone(d, rng, 27.6, 0.85, 4)], axis=1) * 0.5
        wh = dsp.reverb(scatter(d, rng, whisper, 0.15, (0.04, 0.1)), "rift", 0.7)
        return mix((press, 0, 1.0), (wh, 0, 1.0), (scatter(d, rng, abyss_rumble, 0.04, (0.15, 0.3)), 0, 1.0))
    if place == "rift_crystal":
        # 결정 균열: 결정이 서로 울리는 맑은 화음(어긋남) + 낮은 압력
        press = np.stack([dsp.drone(d, rng, 30.9, 0.8, 3) for _ in range(2)], axis=1) * 0.4
        sing = dsp.reverb(scatter(d, rng, crystal_sing, 0.2, (0.05, 0.12)), "rift", 0.6)
        return mix((press, 0, 1.0), (sing, 0, 1.0), (scatter(d, rng, kit.shard_tinkle, 0.3, (0.02, 0.06)), 0, 1.0))
    if place == "house":
        # 들어가는 집 안: 바깥바람이 벽 너머로 먹먹 + 나무 삐걱
        return mix((lp(wind_st(d, rng, strength=0.5), 400), 0, 0.7), (scatter(d, rng, wood_creak, 0.08, (0.05, 0.12)), 0, 1.0))
    raise ValueError(place)


BEDS = {"camp": "잿불 야영지", "field": "잿빛 들판(열린 곳)", "farm": "버려진 농가", "ruin_wall": "무너진 성벽·감시탑·성",
        "brazier": "거대 화로 고원", "forest": "숲 어귀", "sunken": "가라앉은 마을", "raider": "사슬 약탈단 목책",
        "mine_mouth": "무너진 룬 광산 입구", "dig": "고대 유적 발굴지", "abyss_edge": "대심연 가장자리",
        "crypt": "잊힌 지하 묘소", "mine": "무너진 룬 광산(지하)", "foundry": "가라앉은 룬 공방",
        "rift_whisper": "속삭이는 균열", "rift_crystal": "결정 균열", "house": "집 안"}

for _p, _d in BEDS.items():
    def _mk_bed(p=_p, d=_d):
        snd(f"amb/bed/{p}", n=1, cat="amb", bus="Ambience", pos=False, loop=True, desc=f"바탕 소리(반복) — {d}")(lambda rng, i: _bed(p, rng))
    _mk_bed()


@snd("amb/bed/wind_high", n=1, cat="amb", bus="Ambience", pos=False, loop=True, desc="높은 곳·벼랑 바람(바탕에 겹침)")
def _wind_high(rng, i):
    return wind_st(BED, rng, strength=1.0, whistle=0.4, lo=250, hi=2200)


@snd("amb/bed/taint", n=1, cat="amb", bus="Ambience", vol=-4, pos=False, loop=True, desc="어둠 잠식이 차는 동안 겹치는 압력(심장 아래 낮은 웅 + 속삭임)")
def _taint_bed(rng, i):
    d = 30.0
    return mix((np.stack([dsp.drone(d, rng, 32.7, 0.9, 4) for _ in range(2)], axis=1) * 0.6, 0, 1.0),
               (dsp.reverb(scatter(d, rng, whisper, 0.4, (0.05, 0.12)), "rift", 0.6), 0, 1.0))


# ================================================================== 자리에서 나는 소리(위치·반복)

EMIT = 24.0


@snd("emit/fire_torch", n=2, cat="emit", vol=-6, loop=True, max=6, dist=12, desc="횃불·등불 불꽃(작은 불)")
def _torch(rng, i):
    real = fs_loop("fire_torch", rng, EMIT, lpf=9000).mean(axis=1)
    return real * 0.8 + dsp.fire_bed(EMIT, rng, 0.35) * 0.25


@snd("emit/fire_camp", n=2, cat="emit", vol=-2, loop=True, max=4, dist=20, desc="모닥불·화덕(중간 불)")
def _campfire(rng, i):
    real = fs_loop("fire_camp", rng, EMIT).mean(axis=1)   # 진짜 모닥불 녹음(Freesound CC0)
    syn = dsp.fire_bed(EMIT, rng, 1.0)
    return real * (_rms(syn) / _rms(real)) * 1.1 + syn * 0.2


@snd("emit/fire_big", n=1, cat="emit", vol=2, loop=True, max=2, dist=40, desc="큰 화로·야영지 큰 화덕(큰 불)")
def _bigfire(rng, i):
    syn = dsp.fire_bed(EMIT, rng, 2.2)
    real = fs_loop("fire_big", rng, EMIT).mean(axis=1)
    return real * (_rms(syn) / _rms(real)) * 1.1 + syn * 0.2 + lp(noise(EMIT, rng, "brown"), 90) * 0.3


@snd("emit/embers", n=1, cat="emit", vol=-8, loop=True, max=4, dist=10, desc="숯불(화로·솥 밑·대장간 숯): 낮게 지글")
def _embers(rng, i):
    syn = dsp.crackle(EMIT, rng, 9, 0.8) * 0.5
    real = fs_loop("embers", rng, EMIT, hpf=300).mean(axis=1)
    return real * (_rms(syn) / _rms(real)) + syn * 0.3
    return dsp.crackle(EMIT, rng, 9, 0.8) * 0.5 + bp(noise(EMIT, rng, "pink"), 2000, 7000) * 0.03 * (0.5 + dsp.lfo_noise(EMIT, 0.5, rng))


@snd("emit/cauldron", n=1, cat="emit", vol=-6, loop=True, max=2, dist=10, desc="솥이 끓음(보글보글)")
def _cauldron(rng, i):
    bub = rec_loop("WATRBubl_WaterBubbles_LOOP_01", rng, EMIT, semis=-4, lpf=2500).mean(axis=1)
    pot = fs_loop("boil", rng, EMIT, lpf=6000).mean(axis=1)
    return bub * 0.4 + pot * (_rms(bub) / _rms(pot)) * 0.8 + dsp.crackle(EMIT, rng, 5) * 0.2


@snd("emit/forge", n=1, cat="emit", vol=-2, loop=True, max=1, dist=30, desc="대장간: 모루 두드림(간격 두고) + 풀무 숨 + 숯")
def _forge(rng, i):
    hits = kit.seg_pool("METLImpt_HammerAnvilAmbient", -30, 0.06, 0.6)
    y = np.zeros(sec(EMIT), dtype=np.float32)
    t = 0.5
    while t < EMIT - 1:
        burst = int(rng.integers(3, 7))
        for k in range(burst):
            h = hits[int(rng.integers(len(hits)))] * rng.uniform(0.6, 1.0)
            s = sec(t)
            y[s:s + len(h)] += h[: len(y) - s]
            t += rng.uniform(0.45, 0.6)
        t += rng.uniform(2.5, 5.0)
        # 풀무
        if t < EMIT - 2:
            bl = lp(noise(1.2, rng, "brown"), 300) * env_points(1.2, [(0, 0), (0.5, 1), (1.2, 0)]) * 0.6
            s = sec(t - 1.5)
            y[s:s + len(bl)] += bl[: len(y) - s]
    return y + dsp.crackle(EMIT, rng, 6) * 0.25


@snd("emit/rune_lamp", n=1, cat="emit", vol=-12, loop=True, max=6, dist=9, desc="룬 등불: 유리 속 불꽃 + 낮은 룬 웅")
def _rlamp(rng, i):
    return kit.glass_hum(EMIT, rng, dsp.mtof(50), 0.25) * 0.3 + dsp.fire_bed(EMIT, rng, 0.2) * 0.4


@snd("emit/crystal", n=2, cat="emit", vol=-12, loop=True, max=4, dist=10, desc="빛 결정 무더기: 맑게 우는 소리")
def _crystal(rng, i):
    return kit.glass_hum(EMIT, rng, dsp.mtof(int(rng.choice(dsp.PENTA_D)) + 12), 0.4) * 0.25 + scatter(EMIT, rng, kit.shard_tinkle, 0.15, (0.03, 0.08)).mean(axis=1)


@snd("emit/conduit", n=1, cat="emit", vol=-6, loop=True, max=4, dist=16, desc="고대 도관·룬 기관 조각: 혈관처럼 맥동")
def _conduit(rng, i):
    return kit.ancient_hum(EMIT, rng, 43.6, 0.6)


@snd("emit/rune_gate", n=1, cat="emit", vol=-4, loop=True, max=2, dist=24, desc="고대 룬 고리 문·귀환문: 큰 고리가 웅웅 돌며 빛이 흐름")
def _gate(rng, i):
    hum = kit.ancient_hum(EMIT, rng, 55, 0.25) * 0.7
    shimmer = kit.glass_hum(EMIT, rng, dsp.mtof(74), 0.25) * 0.15
    air = sum(dsp.wind_bed(EMIT, rng, 0.2, 0, 600, 2400) for _ in range(1)) * 0.3
    return hum + shimmer + air


@snd("emit/water_pool", n=1, cat="emit", vol=-8, loop=True, max=3, dist=12, desc="고인 물·룬 샘 찰랑")
def _pool(rng, i):
    return rec_loop("WATRLap_WaterLapping_LOOP_01", rng, EMIT, semis=1, lpf=5000).mean(axis=1) * 0.6


@snd("emit/creek", n=1, cat="emit", vol=-6, loop=True, max=2, dist=20, desc="흐르는 물(도랑·지하 물길)")
def _creek(rng, i):
    return rec_loop("WATRFlow_CreekInWoods_LOOP_01", rng, EMIT, lpf=6000).mean(axis=1)


@snd("emit/flag", n=2, cat="emit", vol=-8, loop=True, max=4, dist=14, desc="깃발·빨래·천막 자락 펄럭")
def _flag(rng, i):
    return rec_loop("CLOTHFlp_FlagFlapping_LOOP_01", rng, EMIT, semis=rng.uniform(-3, 0), lpf=4000).mean(axis=1)


@snd("emit/cage", n=1, cat="emit", vol=-10, loop=True, max=3, dist=12, desc="빈 우리·매달린 쇠사슬이 바람에 삐걱·짤랑")
def _cage(rng, i):
    return scatter(EMIT, rng, lambda r: mix((wood_creak(r) * 0.6, 0, 1.0), (kit.chain_rattle(r, 0.5) * 0.5, 0.1, 1.0)), 0.25, (0.3, 0.7)).mean(axis=1)


@snd("emit/mule", n=1, cat="emit", vol=-6, loop=True, max=1, dist=16, desc="노새: 가끔 콧김·투레질·발 구름")
def _mule(rng, i):
    def snort(r):
        a = resample_pitch(pick("ANMLHors_HorseNeighAmbient", r), r.uniform(-4, -2))
        b = bp(noise(0.5, r, "pink"), 300, 2500) * env_points(0.5, [(0, 0), (0.05, 1), (0.5, 0)]) * 0.5   # 콧김
        stomp = resample_pitch(pick("FEETHmn_ShoeDirtLand", r), -4) * 0.4
        return [a * 0.6, b, stomp][int(r.integers(3))]
    return scatter(EMIT, rng, snort, 0.25, (0.4, 0.9)).mean(axis=1)


@snd("emit/crows", n=1, cat="emit", vol=-6, loop=True, max=2, dist=22, desc="앉은 까마귀 몇 마리(가끔 까악·푸드덕)")
def _crows(rng, i):
    return scatter(EMIT, rng, lambda r: crow_caw(r) if r.random() < 0.7 else wing_flap(r) * 0.5, 0.3, (0.3, 0.8)).mean(axis=1)


@snd("emit/npc_murmur", n=4, cat="emit", vol=-12, loop=True, max=4, dist=8, desc="야영지 사람 곁: 낮은 혼잣말 웅얼·기침·한숨(말 안 들리게)")
def _npc(rng, i):
    def bit(r):
        c = r.random()
        if c < 0.45:
            x = kit.seg("VOXLaff_Male0", r, -30, 0.3, 1.2)
            return lp(dsp.pshift(x, r.uniform(-4, 0)), 900) * 0.6   # 먹먹한 웅얼
        if c < 0.75:
            return lp(kit.seg("HMNBrth_MaleBreathing", r, -30, 0.25, 1.2), 2500) * 0.5   # 한숨
        return pick("cloth", r) * 0.5
    return scatter(EMIT, rng, bit, 0.35, (0.4, 0.9)).mean(axis=1)


@snd("emit/shrooms", n=1, cat="emit", vol=-14, loop=True, max=3, dist=7, desc="빛 버섯: 아주 작은 보글거림")
def _shroom(rng, i):
    return scatter(EMIT, rng, lambda r: drip(r) * 0.4, 1.2, (0.2, 0.5)).mean(axis=1)


@snd("emit/wind_ruin", n=1, cat="emit", vol=-8, loop=True, max=2, dist=20, desc="무너진 탑·성 틈 휘파람 바람")
def _ruinwind(rng, i):
    return wind_st(EMIT, rng, strength=0.7, whistle=0.6, lo=300, hi=1600).mean(axis=1)


@snd("emit/abyss_mist", n=1, cat="emit", vol=-4, loop=True, max=1, dist=40, desc="낭떠러지 아래 안개 바다에서 올라오는 깊은 바람")
def _mist(rng, i):
    return lp(wind_st(EMIT, rng, strength=0.9, lo=50, hi=350).mean(axis=1), 600) * 1.2


# ================================================================== 상호작용·세계 사건(한 번)

@snd("world/lamp_lit", n=3, cat="interact", vol=2, max=1, desc="귀환 등불(룬 등불) 밝힘: 심지가 확 붙고 유리 속에서 룬 화음")
def _lamp(rng, i):
    return mix((kit.fire_whoosh(rng, 1.4, 0.12), 0, 1.0), (kit.rune_chime(rng, [50, 62, 69, 74], 2.4, 0.8, 0.09) * 0.6, 0.12, 1.0),
               (resample_pitch(pick("metalLatch", rng), -2) * 0.4, 0, 1.0))


@snd("world/record_read", n=3, cat="interact", max=1, pos=False, desc="기록 조각 읽음: 돌판·가죽 두루마리 펼침 + 낮은 발견 음")
def _record(rng, i):
    page = pick("PAPRHndl_BookPageTurns", rng) if i == 0 else pick("OBJBook_BookOpen", rng)
    return mix((page[: sec(1.2)] * 0.8, 0, 1.0), (kit.rune_chime(rng, [57, 62, 65], 2.0, 0.5, 0.15) * 0.4, 0.2, 1.0))


@snd("world/hold_progress", n=3, cat="interact", max=1, pos=False, desc="거점 무리 하나 남김없이 줄어듦(북 한 번 + 낮은 현)")
def _hold_prog(rng, i):
    return mix((dsp.thump(1.0, 75, 32, 0.3), 0, 1.0), (dsp.drone(1.4, rng, 73.4, 0.6, 3) * env_exp(1.4, 0.5) * 0.4, 0, 1.0))


@snd("world/hold_locked", n=1, cat="interact", vol=-2, max=1, pos=False, desc="아직 해방 안 된 거점의 등불에 다가감(꺼진 심지·막힘)")
def _hold_lock(rng, i):
    return mix((resample_pitch(pick("doorClose_", rng), -4) * 0.6, 0, 1.0), (bp(noise(0.4, rng), 400, 2000) * env_exp(0.4, 0.1) * 0.3, 0, 1.0))


@snd("world/zone_enter", n=3, cat="interact", vol=-6, max=1, pos=False, desc="새 구역에 들어섬(이름이 뜰 때): 바람이 한 번 스치며 낮은 음")
def _zone(rng, i):
    return mix((kit.whoosh(1.6, rng, 200, 1000, 0.4, q=1.0) * 0.6, 0, 1.0), (kit.rune_chime(rng, [50, 57], 2.5, 0.3, 0.3) * 0.35, 0.3, 1.0))


@snd("world/exit_use", n=2, cat="interact", max=1, pos=False, desc="지하·밖으로 나가는 길에 들어섬(발소리 + 공간이 바뀌는 바람)")
def _exit(rng, i):
    from r_hero import _step
    return mix((_step(rng, "stone", False), 0, 1.0), (_step(rng, "gravel", False), 0.4, 0.9),
               (kit.whoosh(1.5, rng, 100, 700, 0.6, q=0.8), 0.2, 1.0))


@snd("world/gate_open", n=1, cat="interact", vol=2, max=1, desc="귀환문(룬 고리) 열림: 고리가 돌며 빛이 차오름")
def _gate_open(rng, i):
    d = 2.2
    rise = kit.ancient_hum(d, rng, 55, 1.0) * env_points(d, [(0, 0), (d, 1)]) * 0.6
    return mix((rise, 0, 1.0), (kit.whoosh(d, rng, 200, 2500, 0.85, q=1.5) * 0.7, 0, 1.0),
               (kit.rune_chime(rng, [50, 57, 62, 69, 74], 2.0, 1.0, 0.12) * 0.5, 1.2, 1.0))


@snd("world/gate_enter", n=2, cat="interact", vol=1, max=1, pos=False, desc="귀환문에 들어감: 빛에 빨려듦 → 다른 곳 공기")
def _gate_enter(rng, i):
    return mix((kit.whoosh(1.0, rng, 400, 5000, 0.8, q=2) * 0.8, 0, 1.0), (dsp.thump(0.8, 90, 30, 0.3), 0.85, 0.7),
               (kit.rune_chime(rng, [74, 69, 62], 1.5, 0.7, 0.06) * 0.4, 0.8, 1.0))


@snd("world/recall_cast", n=1, cat="interact", vol=-2, loop=True, max=1, pos=False, desc="귀환 시전 중(룬이 모이는 소리 — 반복)")
def _recall_cast(rng, i):
    d = 8.0
    return mix((kit.glass_hum(d, rng, dsp.mtof(62), 0.7) * 0.4, 0, 1.0), (kit.ancient_hum(d, rng, 49, 1.4) * 0.3, 0, 1.0),
               (bp(noise(d, rng, "pink"), 1500, 6000) * 0.05, 0, 1.0))


@snd("world/recall_cancel", n=1, cat="interact", vol=-4, max=1, pos=False, desc="귀환 끊김(맞거나 움직임): 빛이 흩어짐")
def _recall_cancel(rng, i):
    return mix((kit.whoosh(0.5, rng, 2500, 400, 0.2, q=2) * 0.6, 0, 1.0), (kit.rune_chime(rng, [65, 60], 0.6, 0.6, 0.05) * 0.3, 0, 1.0))


@snd("world/recall_arrive", n=1, cat="interact", vol=1, max=1, pos=False, desc="귀환 도착: 빛 기둥에서 내려섬 + 야영지 불빛")
def _recall_arrive(rng, i):
    return mix((kit.whoosh(1.0, rng, 5000, 300, 0.3, q=2) * 0.6, 0, 1.0), (dsp.thump(0.6, 110, 40, 0.15), 0.25, 0.8),
               (kit.rune_chime(rng, [62, 69, 74], 1.8, 0.8, 0.08) * 0.45, 0.2, 1.0), (kit.fire_whoosh(rng, 1.0, 0.1) * 0.3, 0.3, 1.0))


@snd("world/denied", n=2, cat="ui", bus="UI", vol=-4, pos=False, desc="할 수 없음(귀환 못 함 등): 낮은 둔탁 두 번")
def _denied(rng, i):
    t = resample_pitch(pick("impactWood_light", rng), -6) * 0.6
    return mix((t, 0, 1.0), (t, 0.11, 0.7))


@snd("world/taint_warn", n=1, cat="interact", vol=-2, max=1, pos=False, desc="어둠 잠식 경고: 빛이 줄며 속삭임이 다가옴")
def _taint_warn(rng, i):
    d = 2.4
    return mix((dsp.drone(d, rng, 34.6, 0.8, 4) * env_points(d, [(0, 0), (d * 0.6, 1), (d, 0)]) * 0.6, 0, 1.0),
               (dsp.reverb(whisper(rng), "rift", 0.6).mean(axis=1) * 0.5, 0.3, 1.0))


@snd("world/taint_full", n=1, cat="interact", vol=1, max=1, pos=False, desc="어둠이 다 참: 낮은 쿵 + 숨 막히는 압력")
def _taint_full(rng, i):
    return mix((dsp.thump(1.5, 60, 25, 0.6), 0, 1.0), (abyss_rumble(rng) * 0.6, 0, 1.0), (whisper(rng) * 0.5, 0.2, 1.0))


@snd("world/taint_hurt", n=4, cat="sweet", vol=1, max=1, pos=False, desc="어둠이 살을 깎음(차가운 바늘 + 속삭임 숨)")
def _taint_hurt(rng, i):
    burst = lp(hp(noise(0.25, rng), 3000), 8000) * env_exp(0.25, 0.05) * np.minimum(1.0, np.arange(sec(0.25)) / sec(0.008))
    return mix((burst * 0.5, 0, 1.0), (_rev(lp(whisper(rng)[: sec(0.6)], 2500)) * 0.5, 0, 1.0))


def _rev(x):
    return x[::-1].copy()


@snd("world/taint_clear", n=1, cat="interact", vol=-2, max=1, pos=False, desc="빛 안으로 돌아옴: 숨 돌림 + 따뜻한 화음")
def _taint_clear(rng, i):
    return mix((kit.rune_chime(rng, [62, 69, 74, 77], 2.0, 0.6, 0.1) * 0.5, 0, 1.0), (kit.fire_whoosh(rng, 0.8, 0.1) * 0.3, 0, 1.0))


@snd("world/pack_wake", n=3, cat="interact", vol=-4, max=1, desc="근처 무리가 다시 일어남(먼 데서 겹친 신음)")
def _pack(rng, i):
    from r_enemy import vox
    return lp(mix((vox("husk", "spot", rng), 0, 1.0), (vox("husk", "idle", rng), 0.3, 0.6)), 2500)


@snd("world/door_open", n=3, cat="interact", max=2, dist=14, desc="집 문 열림(무거운 나무문 + 경첩 삐걱)")
def _door_open(rng, i):
    return mix((pick("doorOpen_", rng), 0, 1.0), (resample_pitch(pick("creak", rng), -2) * 0.5, 0.05, 1.0))


@snd("world/door_close", n=3, cat="interact", max=2, dist=14, desc="집 문 닫힘")
def _door_close(rng, i):
    return mix((pick("doorClose_", rng), 0, 1.0), (dsp.thump(0.3, 110, 50, 0.06), 0, 0.4))


@snd("world/chest_open", n=3, cat="interact", vol=2, max=1, desc="보물 상자 열림: 걸쇠 → 무거운 뚜껑 삐걱 → 안의 빛")
def _chest(rng, i):
    return mix((pick("metalLatch", rng), 0, 1.0), (resample_pitch(pick("WOODFric_CreaksCreepy_", rng)[: sec(0.9)], 1) * 0.7, 0.15, 1.0),
               (resample_pitch(pick("WOODImpt_LargeWoodDrop", rng), -2) * 0.5, 1.0, 1.0),
               (kit.rune_chime(rng, [62, 69, 74], 1.5, 0.8, 0.06) * 0.35, 1.0, 1.0))


@snd("world/npc_greet", n=6, cat="interact", bus="Voice", vol=-6, max=1, dist=10, desc="야영지 사람에게 말 걺(짧은 흠·응 같은 추임새)")
def _greet(rng, i):
    x = kit.seg("VOXEfrt_Male0", rng, -30, 0.1, 0.4) if i % 2 else kit.seg("VOXLaff_Male0", rng, -30, 0.2, 0.5)
    return lp(dsp.pshift(x[: sec(0.35)], rng.uniform(-5, -1)), 3000)


@snd("world/rune_stone_touch", n=3, cat="interact", vol=-4, max=1, desc="룬 돌·비석에 손 댐(손바닥 + 낮은 룬 응답)")
def _stone_touch(rng, i):
    return mix((resample_pitch(pick("impactSoft_medium", rng), -3) * 0.5, 0, 1.0), (kit.rune_chime(rng, [50, 57], 1.8, 0.4, 0.2) * 0.4, 0.05, 1.0))


@snd("world/hold_freed", n=1, cat="sting", bus="Music", vol=0, max=1, pos=False, desc="거점 해방: 등불이 다시 켜지는 짧은 곡(북 + 현 + 룬 화음)")
def _freed(rng, i):
    d = 4.5
    drums = mix((dsp.thump(1.2, 80, 32, 0.4), 0, 1.0), (dsp.thump(1.2, 80, 32, 0.4), 0.42, 0.8), (dsp.thump(1.5, 70, 28, 0.6), 0.84, 1.2))
    swell = dsp.drone(d, rng, 73.4, 0.3, 5) * env_points(d, [(0, 0), (1.0, 1), (d, 0)]) * 0.5
    ch = kit.rune_chime(rng, [50, 57, 62, 65, 69, 74], 3.0, 0.9, 0.12) * 0.5
    return mix((drums, 0, 1.0), (swell, 0, 1.0), (ch, 0.84, 1.0), (kit.fire_whoosh(rng, 1.6, 0.2) * 0.5, 0.8, 1.0))


# ---- 탐험 상호작용(g1.3.128~166: 그릇·주검·비석·제단·잔해·우리)·야영지 시설·새 적 동작 (g1.3.182) ----

@snd("interact/cache_start", n=4, cat="interact", vol=-2, max=1, dist=14, desc="그릇 열기 시작: 돌 뚜껑을 밀어 긁음")
def _cache_start(rng, i):
    return mix((kit.stone_scrape(rng, 0.7, rng.uniform(-3, 1)) * 0.8, 0, 1.0), (resample_pitch(pick("impactSoft_medium", rng), -4) * 0.4, 0.6, 1.0))


@snd("interact/rummage_loop", n=1, cat="interact", vol=-8, loop=True, max=1, dist=12, desc="손으로 안을 뒤짐(천·가죽·잡동사니 달그락, 되풀이)")
def _rummage(rng, i):
    d = 6.0
    parts = []
    t = 0.0
    while t < d - 0.5:
        src = pick("cloth", rng) if rng.random() < 0.5 else pick("CLOTHMvmt_ClothingMovement", rng)[: sec(0.5)]
        parts.append((src * rng.uniform(0.4, 0.8), t, 1.0))
        if rng.random() < 0.35:
            parts.append((resample_pitch(pick("METLImpt_MetalObjDrop", rng)[: sec(0.3)], rng.uniform(2, 6)) * 0.25, t + 0.1, 1.0))
        t += rng.uniform(0.3, 0.7)
    return mix(*parts, length=d)


@snd("interact/cache_done", n=3, cat="interact", max=1, dist=14, desc="그릇 다 뒤짐: 안에서 무언가 집어 듦 + 작은 룬 반짝")
def _cache_done(rng, i):
    return mix((pick("handleSmallLeather", rng) * 0.7, 0, 1.0), (kit.rune_chime(rng, [69, 74], 1.0, 0.8, 0.05) * 0.35, 0.1, 1.0))


@snd("interact/remains_start", n=3, cat="interact", vol=-2, max=1, dist=12, desc="주검 뒤지기 시작: 무릎 꿇음 + 마른 천 들춤")
def _remains_start(rng, i):
    return mix((pick("FEETHmn_ShoeDirtLand", rng) * 0.5, 0, 1.0), (pick("CLOTHMvmt_MovementWithGear", rng)[: sec(0.8)] * 0.7, 0.15, 1.0))


@snd("interact/remains_done", n=3, cat="interact", max=1, dist=12, desc="주검에서 찾음: 마른 뼈 달그락 + 가죽 주머니 풀림")
def _remains_done(rng, i):
    bone = resample_pitch(kit.seg("GOREBone_BonesBreaking", rng, -30, 0.05, 0.3), 5) * 0.3
    return mix((bone, 0, 1.0), (pick("OBJBag_KnapsackLeatherOpen", rng)[: sec(0.9)] * 0.7, 0.1, 1.0))


@snd("interact/stele_start", n=2, cat="interact", vol=-2, max=1, dist=12, desc="비석 탁본 시작: 가죽 종이를 돌에 펴 붙임")
def _stele_start(rng, i):
    return mix((pick("PAPRHndl_PaperCrumple", rng)[: sec(0.5)] * 0.5, 0, 1.0), (resample_pitch(pick("impactSoft_medium", rng), -5) * 0.4, 0.4, 1.0))


@snd("interact/rub_loop", n=1, cat="interact", vol=-8, loop=True, max=1, dist=10, desc="숯으로 문지름(종이 위 거친 쓸림, 되풀이)")
def _rub_loop(rng, i):
    d = 6.0
    parts = []
    t = 0.0
    while t < d - 0.4:
        L = rng.uniform(0.25, 0.4)
        stroke = bp(noise(L, rng, "pink"), 1800, 6000) * env_points(L, [(0, 0), (0.05, 1), (L - 0.05, 0.8), (L, 0)]) * 0.35
        parts.append((stroke, t, 1.0))
        t += L + rng.uniform(0.02, 0.08)
    return mix(*parts, length=d)


@snd("interact/stele_done", n=2, cat="interact", max=1, dist=12, desc="탁본 떼어 냄: 종이 벗김 + 글자가 읽히는 낮은 룬 음")
def _stele_done(rng, i):
    peel = pick("PAPRRip_PaperTear", rng)[: sec(0.6)] * 0.35
    return mix((peel, 0, 1.0), (kit.rune_chime(rng, [57, 62, 64], 2.0, 0.5, 0.18) * 0.45, 0.25, 1.0))


@snd("interact/altar_start", n=2, cat="interact", vol=-2, max=1, dist=14, desc="제단에 손 얹음: 돌이 낮게 답함")
def _altar_start(rng, i):
    return mix((resample_pitch(pick("impactSoft_heavy", rng), -6) * 0.5, 0, 1.0), (kit.ancient_hum(1.5, rng, 55.0, 0.8) * env_exp(1.5, 0.6) * 0.5, 0, 1.0))


@snd("interact/hum_loop", n=1, cat="interact", vol=-9, loop=True, max=1, dist=14, desc="제단이 차오름(고대 장치 낮은 웅웅, 되풀이)")
def _hum_loop(rng, i):
    return kit.ancient_hum(8.0, rng, 55.0, 0.9) * 0.7


@snd("interact/altar_done", n=2, cat="interact", vol=1, max=1, pos=False, desc="제단 축복: 몸에 룬빛이 스며드는 상승 화음")
def _altar_done(rng, i):
    d = 2.2
    swell = dsp.drone(d, rng, 73.4, 0.4, 4) * env_points(d, [(0, 0), (0.6, 1), (d, 0)]) * 0.35
    return mix((swell, 0, 1.0), (kit.rune_chime(rng, [62, 67, 69, 74], 2.0, 1.0, 0.12) * 0.5, 0.2, 1.0))


@snd("interact/strain_loop", n=1, cat="interact", vol=-8, loop=True, max=1, dist=14, desc="돌 치우기·빗장 비틀기(힘주는 숨 + 긁힘, 되풀이)")
def _strain_loop(rng, i):
    d = 6.0
    parts = []
    t = 0.0
    while t < d - 0.8:
        parts.append((kit.stone_scrape(rng, 0.6, rng.uniform(-6, -2)) * 0.5, t, 1.0))
        if rng.random() < 0.5:
            parts.append((lp(dsp.pshift(kit.seg("VOXEfrt_Male0", rng, -30, 0.1, 0.4), -2), 2500) * 0.35, t + 0.1, 1.0))
        t += rng.uniform(0.7, 1.1)
    return mix(*parts, length=d)


@snd("interact/rubble_hit", n=4, cat="interact", max=2, dist=18, desc="잔해를 침: 돌덩이 쿵 + 부스러기")
def _rubble_hit(rng, i):
    return mix((kit.impact(rng, "stone", 1.0), 0, 1.0), (kit.debris(rng, 0.6, 0.6) * 0.5, 0.03, 1.0))


@snd("interact/rubble_break", n=3, cat="interact", vol=2, max=1, dist=24, desc="잔해 무너져 길이 열림: 돌 쏟아짐 + 먼지")
def _rubble_break(rng, i):
    return mix((kit.debris(rng, 1.6, 1.4), 0, 1.0), (dsp.thump(0.9, 70, 30, 0.3), 0, 0.8), (bp(noise(1.5, rng, "pink"), 300, 2500) * env_exp(1.5, 0.6) * 0.25, 0.2, 1.0))


@snd("interact/cage_hit", n=4, cat="interact", max=2, dist=18, desc="우리 빗장을 침: 쇠창살 울림 + 사슬 흔들림")
def _cage_hit(rng, i):
    return mix((kit.impact(rng, "metal", 0.9), 0, 1.0), (kit.chain_rattle(rng, 0.5) * 0.5, 0.05, 1.0))


@snd("interact/cage_break", n=2, cat="interact", vol=2, max=1, dist=24, desc="우리 부서짐: 빗장 부러짐 → 쇠문 넘어감 + 사슬 떨어짐")
def _cage_break(rng, i):
    return mix((kit.impact(rng, "metal", 1.4), 0, 1.0), (pick("METLFric_ScratchCreepy_OS", rng)[: sec(0.8)] * 0.4, 0.1, 1.0),
               (pick("METLImpt_MetalObjDrop", rng) * 0.6, 0.6, 1.0), (kit.chain_rattle(rng, 0.8) * 0.5, 0.65, 1.0))


@snd("interact/cancel", n=2, cat="ui", vol=-4, max=1, pos=False, desc="상호작용 끊김(손 뗌: 짧은 천 스침)")
def _icancel(rng, i):
    return pick("cloth", rng)[: sec(0.3)] * 0.6


@snd("interact/guarded", n=2, cat="interact", vol=-3, max=1, pos=False, desc="지키는 적이 남아 손댈 수 없음(낮은 막힘 + 경고 숨)")
def _iguard(rng, i):
    return mix((dsp.thump(0.4, 90, 60, 0.15) * 0.7, 0, 1.0), (kit.tell_snarl(rng, 0.4, -14) * 0.25, 0.05, 1.0))


@snd("camp/ember_offer", n=3, cat="interact", vol=1, max=1, dist=18, desc="세라에게 잿불 바침: 불씨를 화로에 쏟음(확 이는 불 + 불티)")
def _ember_offer(rng, i):
    return mix((kit.fire_whoosh(rng, 1.0, 0.1), 0, 1.0), (kit.ember_burst(rng, 0.9) * 0.6, 0.15, 1.0), (dsp.crackle(1.5, rng, 40) * 0.25, 0.2, 1.0))


@snd("camp/light_up", n=1, cat="sting", bus="Music", vol=0, max=1, pos=False, desc="야영지 빛 단계 오름: 큰 불 일어남 + 따뜻한 룬 화음")
def _light_up(rng, i):
    d = 3.5
    roar = kit.fire_whoosh(rng, 2.0, 0.4)
    chord = kit.rune_chime(rng, [50, 57, 62, 65, 69], 3.0, 0.7, 0.18) * 0.5
    pad = dsp.drone(d, rng, 73.4, 0.3, 5) * env_points(d, [(0, 0), (0.8, 1), (d, 0)]) * 0.3
    return mix((roar, 0, 1.0), (chord, 0.3, 1.0), (pad, 0, 1.0))


@snd("camp/oath_on", n=2, cat="interact", vol=-2, max=2, pos=False, desc="맹세 켬: 불씨 칸에 불이 붙는 짧은 화음")
def _oath_on(rng, i):
    return mix((kit.ember_burst(rng, 0.5) * 0.5, 0, 1.0), (kit.rune_chime(rng, [62, 69] if i == 0 else [65, 72], 1.2, 0.8) * 0.45, 0.02, 1.0))


@snd("camp/oath_off", n=2, cat="interact", vol=-4, max=2, pos=False, desc="맹세 끔: 불이 사그라드는 숨")
def _oath_off(rng, i):
    return mix((lp(noise(0.6, rng, "pink"), 1200) * env_points(0.6, [(0, 0.6), (0.6, 0)]) * 0.4, 0, 1.0), (kit.rune_chime(rng, [57], 0.8, 0.3) * 0.25, 0, 1.0))


@snd("camp/buy", n=3, cat="loot", max=1, pos=False, desc="행상인에게 삼: 빛 조각 건넴(결정 달그락) + 가죽 포장 풀림 + 새 룬 울림")
def _buy(rng, i):
    return mix((kit.shard_tinkle(rng, 0.5, 6) * 0.6, 0, 1.0), (pick("OBJBag_KnapsackLeatherOpen", rng)[: sec(0.6)] * 0.5, 0.25, 1.0),
               (kit.rune_chime(rng, [62, 67, 74], 1.4, 0.9) * 0.4, 0.5, 1.0))


@snd("loot/shards", n=4, cat="loot", vol=-3, max=2, pos=False, desc="빛 조각 얻음: 작은 결정들이 손에 모임")
def _shards(rng, i):
    return kit.shard_tinkle(rng, 0.6, int(rng.integers(4, 8))) * 0.8


@snd("world/rune_gained", n=1, cat="sting", bus="Music", vol=0, max=1, pos=False, desc="새 그릇 룬 얻음: 몸에 새겨지는 룬 — 오르는 다섯 음 + 낮은 북")
def _rune_gained(rng, i):
    return mix((kit.rune_chime(rng, [62, 65, 67, 69, 74], 2.5, 1.0, 0.11) * 0.6, 0, 1.0), (dsp.thump(1.0, 80, 35, 0.3) * 0.6, 0, 1.0),
               (dsp.drone(3.0, rng, 73.4, 0.4, 4) * env_points(3.0, [(0, 0), (0.6, 1), (3.0, 0)]) * 0.3, 0, 1.0))


@snd("enemy/blink", n=3, cat="enemy_act", max=2, dist=36, desc="적 순간이동(균열 넘기): 공간 찢김 거꾸로 숨 + 맑은 금")
def _eblink(rng, i):
    tear = kit.whoosh(0.4, rng, 300, 4000, 0.85, weight=1.0)[::-1].copy()
    return mix((tear * 0.8, 0, 1.0), (kit.glass_hum(0.35, rng, 311.1, 10.0) * 0.3, 0.25, 1.0))


@snd("enemy/summon", n=3, cat="enemy_act", max=2, dist=36, desc="부하 부름: 땅 갈라지며 무언가 기어 나옴")
def _esummon(rng, i):
    return mix((kit.stone_scrape(rng, 0.6, -8) * 0.6, 0, 1.0), (kit.debris(rng, 0.7, 0.6) * 0.5, 0.2, 1.0),
               (kit.creature_vox(rng, "CREAHmn_", semis=rng.uniform(2, 6), maxlen=0.6) * 0.4, 0.35, 1.0))


@snd("hero/pulled", n=3, cat="impact", max=1, pos=False, desc="주인공이 끌려감: 사슬 당김 + 몸이 땅에 끌림")
def _pulled(rng, i):
    drag = lp(noise(0.6, rng, "brown"), 900) * env_points(0.6, [(0, 0), (0.1, 1), (0.6, 0)]) * 0.5
    return mix((kit.chain_rattle(rng, 0.5), 0, 1.0), (drag, 0.1, 1.0), (pick("FEETHmn_ShoeDirtLand", rng) * 0.4, 0.55, 1.0))
