"""소리 재료 묶음 — 녹음 조각 고르기·휘두름 바람·충격·룬빛 등 여러 목록에서 같이 쓰는 덩어리."""
from __future__ import annotations

from functools import lru_cache

import numpy as np

import dsp
from dsp import (bp, drive, env_exp, env_points, fade, glide, hp, lp, mix, noise, osc, peak_eq, pick,
                 resample_pitch, sec, sweep_bp_fast, t_axis, to_stereo)


# ------------------------------------------------------------------ 녹음 조각

def segments(x: np.ndarray, thr: float = -30, minlen: float = 0.06, gap: float = 0.06) -> list[tuple[int, int]]:
    w = sec(0.01)
    a = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, "same"))
    t = 10 ** (thr / 20) * a.max()
    on = a > t
    out, i, n, g = [], 0, len(x), sec(gap)
    while i < n:
        if on[i]:
            j = i
            while j < n and (on[j] or on[j:j + g].any()):
                j += 1
            if (j - i) / dsp.SR >= minlen:
                out.append((max(0, i - sec(0.005)), min(n, j + sec(0.03))))
            i = j
        else:
            i += 1
    return out


@lru_cache(maxsize=None)
def seg_pool(prefix: str, thr: float = -30, minlen: float = 0.06, maxlen: float = 9.0) -> tuple:
    """접두로 시작하는 녹음들을 소리 덩어리(음절·한 걸음·한 번 두드림)로 잘라 모은다."""
    out = []
    for nm in dsp.names(prefix):
        x = dsp._load(nm)
        for a, b in segments(x, thr, minlen):
            b = min(b, a + sec(maxlen))   # 너무 긴 덩어리는 maxlen에서 끊는다
            out.append(fade(x[a:b].copy(), 0.002, 0.08))
    return tuple(out)


def seg(prefix: str, rng, thr: float = -30, minlen: float = 0.06, maxlen: float = 9.0) -> np.ndarray:
    p = seg_pool(prefix, thr, minlen, maxlen)
    if not p:
        raise KeyError(prefix)
    return p[int(rng.integers(len(p)))].copy()


def seg_i(prefix: str, i: int, thr: float = -30, minlen: float = 0.06, maxlen: float = 9.0) -> np.ndarray:
    p = seg_pool(prefix, thr, minlen, maxlen)
    return p[i % len(p)].copy()


def cut(x: np.ndarray, a: float, b: float | None = None) -> np.ndarray:
    return x[sec(a): (sec(b) if b is not None else len(x))].copy()


# ------------------------------------------------------------------ 바람·휘두름

@lru_cache(maxsize=None)
def _swoosh_src() -> tuple:
    """진짜 휘두름 녹음(Oculus Swoosh·Whoosh + Freesound CC0 swoosh): (소리, 가장 큰 곳 비율)."""
    out = []
    for pre in ("SWSH_Swoosh", "WHSH_Whoosh", "FSswoosh_", "FSwhoosh_real_"):
        for nm in dsp.names(pre):
            x = dsp.trim(dsp._load(nm), -50)
            if len(x) < sec(0.1):
                continue
            x = x[: sec(2.5)]
            w = sec(0.02)
            a = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, "same"))
            out.append((x.astype(np.float32), float(np.argmax(a)) / len(x)))
    return tuple(out)


def whoosh(dur: float, rng, lo: float = 250, hi: float = 2200, peak: float = 0.45, weight: float = 1.0,
           q: float = 1.6, ring: float = 0.0) -> np.ndarray:
    """무기·몸이 공기를 가르는 소리: 진짜 휘두름 녹음을 길이·가장 센 곳(peak)·높낮이(lo~hi)에 맞춰 주로 쓰고,
    합성 띠 잡음(중심이 올라갔다 내려감)은 결만 조금 섞는다(g1.3.216 — 전에는 합성뿐이라 「쉭」이 전자음처럼 들림).
    weight가 크면 낮고 두꺼운 바람(대검), ring > 0이면 날의 쇠 울림이 살짝 섞임."""
    syn = _whoosh_syn(dur, rng, lo, hi, peak, weight, q, ring)
    src = _swoosh_src()
    if not src or dur < 0.08:
        return syn
    x, pk = src[int(rng.integers(len(src)))]
    # 높낮이: 가운데 주파수가 낮을수록(무거울수록) 녹음을 낮춤
    mid = np.sqrt(lo * hi)
    semis = float(np.clip(12 * np.log2(mid / 1200.0), -9, 5)) + rng.uniform(-1, 1)
    x = resample_pitch(x, semis)
    # 길이·가장 센 곳 맞추기: 앞뒤를 늘리거나 잘라 peak 자리에 녹음의 가장 센 곳이 오게
    n = sec(dur)
    xp = int(pk * len(x))
    want = int(peak * n)
    y = np.zeros(n, dtype=np.float32)
    s0 = want - xp
    a, b = max(0, s0), min(n, s0 + len(x))
    if b > a:
        y[a:b] = x[a - s0:b - s0]
    y = hp(lp(y, min(16000, hi * 3.0)), max(30, lo * 0.4))
    y = fade(y, 0.004, min(0.05, dur * 0.2))
    rs = np.sqrt(np.mean(syn ** 2)) + 1e-9
    ry = np.sqrt(np.mean(y ** 2)) + 1e-9
    return (y * (rs / ry) * 0.95 + syn * 0.12).astype(np.float32)   # g1.3.467: 합성 결 0.35 → 0.12


def _whoosh_syn(dur: float, rng, lo: float, hi: float, peak: float, weight: float, q: float, ring: float) -> np.ndarray:
    t = np.linspace(0, 1, 64)
    bell_curve = np.exp(-((t - peak) / 0.22) ** 2)
    fc = lo + (hi - lo) * bell_curve
    body = sweep_bp_fast(noise(dur, rng, "pink"), fc, q=q)
    amp = env_points(dur, [(0, 0), (dur * peak * 0.6, 0.35), (dur * peak, 1.0), (dur * (peak + 0.25), 0.25), (dur, 0)])
    y = body * amp
    if weight > 1.0:
        low = lp(noise(dur, rng, "brown"), 160 * weight ** -0.3) * amp ** 1.5 * 0.6 * (weight - 1)
        y = y + low
    if ring > 0:
        # 날의 쇠 울림: 진짜 칼 녹음(WEAPSwrd)의 높은 결만(전에는 사인파 둘이라 화면에 줄로 보이고 전자음처럼 들림)
        n = sec(dur)
        m = hp(pick("WEAPSwrd_Sword", rng), 2500)[:n]
        m = np.pad(m, (0, n - len(m)))
        r = m * env_points(dur, [(0, 0), (dur * peak, 1), (dur, 0)]) ** 2
        rr = np.sqrt(np.mean(r ** 2)) + 1e-9
        r = r / rr * np.sqrt(np.mean(y ** 2)) * 0.25 * ring
        y = y + r
    return y.astype(np.float32)


def rec_swoosh(rng, semis: float = 0.0, stretch: float = 1.0) -> np.ndarray:
    """녹음된 휘두름(Oculus Swoosh/Whoosh)을 무게에 맞게 낮춤."""
    x = pick("SWSH_Swoosh", rng) if rng.random() < 0.7 else pick("WHSH_WhooshMedium", rng)
    x = resample_pitch(x, semis + rng.uniform(-0.6, 0.6))
    if abs(stretch - 1) > 0.02:
        x = dsp.stretch(x, stretch)
    return x


# ------------------------------------------------------------------ 충격

def impact(rng, material: str = "flesh", heavy: float = 1.0) -> np.ndarray:
    """칼·주먹이 몸에 닿는 순간. material: flesh(마른 살·가죽) · husk(재 껍데기) · metal(쇠 갑옷) ·
    stone(돌·결정 껍질) · wood(방패·나무) · crystal(심연 결정)."""
    base = {"flesh": "FGHTImpt_Punch", "husk": "FGHTImpt_Punch", "metal": "impactPlate_", "stone": "impactMining",
            "wood": "impactWood_heavy", "crystal": "impactGlass_heavy"}[material]
    x = pick(base, rng)
    x = resample_pitch(x, -2 * heavy + rng.uniform(-1, 1))
    layers = [(x, 0, 1.0)]
    if material in ("flesh", "husk"):
        k = pick("FGHTImpt_Kick", rng)
        layers.append((resample_pitch(k, -3 + rng.uniform(-1, 1)), 0.0, 0.7))
        if material == "husk":
            # 재 껍데기가 바스러짐: 마른 잡음 터짐 + 재 흩날림
            d = 0.45
            dust = bp(noise(d, rng, "pink"), 1800, 7000) * env_exp(d, 0.08)
            layers.append((dust, 0.005, 0.5))
            layers.append((dsp.crackle(0.3, rng, 60, 1.2) * 0.4, 0.01, 1.0))
    if material == "metal":
        layers.append((resample_pitch(pick("impactMetal_heavy", rng), -1), 0, 0.5))
    if material == "stone":
        layers.append((resample_pitch(pick("impactPlate_heavy", rng), -6), 0, 0.4))
    if material == "crystal":
        layers.append((shard_tinkle(rng, 0.6), 0.01, 0.4))
        layers.append((resample_pitch(pick("impactMining", rng), -2), 0, 0.6))
    layers.append((dsp.thump(0.35, 140, 42, 0.09 * heavy), 0, 0.55 * heavy))
    return mix(*layers)


def blade_hit(rng, material: str = "flesh", heavy: float = 1.0, crit: bool = False) -> np.ndarray:
    """날이 베고 지나감: 충격 + 날 소리(짧은 쇠 긁힘)."""
    a = impact(rng, material, heavy)
    sl = pick("knifeSlice", rng) if rng.random() < 0.5 else pick("WEAPKnif_KnifeScrape", rng)
    sl = hp(resample_pitch(sl, -3 + rng.uniform(-1, 1)), 300)[: sec(0.35)]
    parts = [(a, 0, 1.0), (fade(sl, 0.001, 0.1), 0.0, 0.45)]
    if crit:
        # 치명: 날이 깊이 박히는 낮은 쿵 + 짧은 쇠 울림
        parts.append((dsp.thump(0.5, 90, 30, 0.2), 0, 0.9))
        parts.append((resample_pitch(pick("impactMetal_heavy", rng), -4), 0.0, 0.35))
        parts.append((ember_burst(rng, 0.4), 0.02, 0.5))
    return mix(*parts)


def debris(rng, dur: float = 1.2, size: float = 1.0) -> np.ndarray:
    """돌·흙 조각이 흩어져 떨어짐."""
    y = np.zeros(sec(dur), dtype=np.float32)
    n = int(6 + 10 * size)
    for _ in range(n):
        t = rng.uniform(0.02, dur * 0.7) ** 1.3
        g = pick("impactMining", rng) if rng.random() < 0.5 else pick("impactWood_light", rng)
        g = resample_pitch(g, rng.uniform(2, 9)) * rng.uniform(0.08, 0.35)
        s = sec(min(t, dur - 0.05))
        e = min(len(y), s + len(g))
        y[s:e] += g[: e - s]
    rumble = lp(noise(dur, rng, "brown"), 200) * env_exp(dur, 0.25 * size) * 0.6 * size
    return y + rumble


def ground_slam(rng, size: float = 1.0, space: str = "field") -> np.ndarray:
    """대검·거구가 땅을 내려찍음: 쿵 + 땅 갈라짐 + 흙 흩어짐."""
    d = 1.6
    boom = dsp.thump(d, 95, 28, 0.32 * size) * 1.2
    crack = resample_pitch(pick("impactMining", rng), -9) * 0.9
    body = resample_pitch(pick("FGHTImpt_PunchHardest", rng), -7) * 0.8
    dust = bp(noise(d, rng, "pink"), 400, 3500) * env_exp(d, 0.35) * 0.5
    return mix((boom, 0, 1.0), (crack, 0, 1.0), (body, 0, 0.8), (dust, 0.02, 1.0), (debris(rng, 1.3, size), 0.04, 0.9))


# ------------------------------------------------------------------ 불·재·룬빛

@lru_cache(maxsize=None)
def _rec_pool(prefixes: tuple, maxlen: float = 3.0) -> tuple:
    """진짜 녹음 묶음: (소리, 가장 센 곳 비율) 목록. 접두가 없으면 빈 묶음."""
    out = []
    for pre in prefixes:
        for nm in dsp.names(pre):
            x = dsp.trim(dsp._load(nm), -45)
            if len(x) < sec(0.08):
                continue
            x = x[: sec(maxlen)]
            w = sec(0.02)
            a = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, "same"))
            out.append((x.astype(np.float32), float(np.argmax(a)) / len(x)))
    return tuple(out)


def fit_rec(x: np.ndarray, pk: float, dur: float, peak: float) -> np.ndarray:
    """녹음의 가장 센 곳을 dur초 안의 peak 비율 자리에 맞춰 놓고 나머지는 자르거나 비움."""
    n = sec(dur)
    y = np.zeros(n, dtype=np.float32)
    s0 = int(peak * n) - int(pk * len(x))
    a, b = max(0, s0), min(n, s0 + len(x))
    if b > a:
        y[a:b] = x[a - s0:b - s0]
    return fade(y, 0.003, min(0.06, dur * 0.25))


def _blend(real: np.ndarray, syn: np.ndarray, k_real: float = 0.95, k_syn: float = 0.12) -> np.ndarray:
    rs = np.sqrt(np.mean(syn ** 2)) + 1e-9
    rr = np.sqrt(np.mean(real ** 2)) + 1e-9
    out = real * (rs / rr) * k_real + syn * k_syn
    # 진짜 녹음은 순간 봉우리가 커서(유리 딸깍 등) 같은 크기라도 튀어 들림 → 봉우리는 합성 때의 1.3배까지만
    cap = float(np.abs(syn).max()) * 1.3 + 1e-6
    pk = float(np.abs(out).max())
    if pk > cap:
        out = out * (cap / pk)
    return out.astype(np.float32)


def ember_burst(rng, dur: float = 0.7) -> np.ndarray:
    """불씨가 확 일며 튐(파수꾼 불씨·잿불 문자). g1.3.234: 진짜 불 붙는 녹음 + 숯 튀는 녹음이 주, 합성은 결만."""
    whoom = bp(noise(dur, rng, "pink"), 200, 1500) * env_points(dur, [(0, 0), (0.03, 1), (dur, 0)]) ** 1.5
    syn = mix((whoom, 0, 0.8), (dsp.crackle(dur, rng, 70, 1.0) * env_exp(dur, dur * 0.4), 0, 1.0),
              (lp(noise(dur, rng, "brown"), 150) * env_exp(dur, 0.12), 0, 0.6))
    syn = dsp.pad(syn, sec(dur))[: sec(dur)]
    pool = _rec_pool(("FSfire_whoosh_",), 2.0)
    emb = _rec_pool(("FSembers_",), 3.0)
    if not pool:
        return syn
    x, pk = pool[int(rng.integers(len(pool)))]
    real = fit_rec(resample_pitch(x, rng.uniform(-2, 2)), pk, dur, 0.06)
    if emb:
        e, _ = emb[int(rng.integers(len(emb)))]
        o = int(rng.integers(0, max(1, len(e) - sec(dur))))
        cr = dsp.pad(e[o:o + sec(dur)], sec(dur)) * env_exp(dur, dur * 0.45)
        real = real + hp(cr, 800) * (np.sqrt(np.mean(real ** 2)) / (np.sqrt(np.mean(cr ** 2)) + 1e-9)) * 0.5
    return _blend(real, syn)


def fire_whoosh(rng, dur: float = 1.0, rise: float = 0.15) -> np.ndarray:
    """불길이 확 붙음(횃불 켬·등불 점화·불 문자). g1.3.234: 진짜 불길 녹음을 rise 자리에 맞춰 주로, 합성은 결만."""
    n = noise(dur, rng, "pink")
    fc = np.concatenate([np.linspace(200, 1400, 16), np.linspace(1400, 500, 48)])
    body = sweep_bp_fast(n, fc, q=0.9) * env_points(dur, [(0, 0), (rise, 1), (rise + 0.2, 0.6), (dur, 0)])
    low = lp(noise(dur, rng, "brown"), 120) * env_points(dur, [(0, 0), (rise, 1), (dur, 0)]) * 0.6
    cr = dsp.crackle(dur, rng, 30, 1.0) * env_points(dur, [(0, 0), (rise, 1), (dur, 0.2)]) * 0.6
    syn = (body + low + cr).astype(np.float32)
    pool = _rec_pool(("FSfire_whoosh_",), 3.0)
    if not pool:
        return syn
    x, pk = pool[int(rng.integers(len(pool)))]
    real = fit_rec(resample_pitch(x, rng.uniform(-2, 1)), pk, dur, min(0.9, rise / max(dur, 1e-3)))
    real = real * env_points(dur, [(0, 1), (dur * 0.85, 1), (dur, 0)])
    return _blend(real, syn)


def rune_chime(rng, notes: list[int] | None = None, dur: float = 1.6, bright: float = 1.0, spread: float = 0.04) -> np.ndarray:
    """룬빛 종(D 단조 5음계)."""
    if notes is None:
        notes = [int(rng.choice(dsp.PENTA_D)) + int(rng.choice([0, 12]))]
    y = np.zeros(sec(dur + spread * len(notes)), dtype=np.float32)
    for k, m in enumerate(notes):
        b = dsp.bell(dsp.mtof(m), dur, rng, bright)
        s = sec(k * spread)
        y[s:s + len(b)] += b * (1.0 - 0.1 * k)
    return y


def shard_tinkle(rng, dur: float = 0.8, n: int = 7) -> np.ndarray:
    """결정 조각 짤랑. g1.3.234: 진짜 유리 부딪힘 녹음의 첫 딸깍들을 높게 흩뿌림 + 룬 음 배음(종)은 결로 조금."""
    y = np.zeros(sec(dur), dtype=np.float32)
    real = np.zeros(sec(dur), dtype=np.float32)
    hits = _rec_pool(("GLASImpt_", "impactGlass_light"), 0.4)
    for _ in range(n):
        f = dsp.mtof(int(rng.choice(dsp.PENTA_D)) + 24 + int(rng.choice([0, 12])))
        d = min(rng.uniform(0.15, 0.5), dur * 0.9)
        b = dsp.bell(f, d, rng, 0.6) * rng.uniform(0.2, 0.6)
        s = sec(rng.uniform(0, dur - d))
        y[s:s + len(b)] += b
        if hits:
            x, _ = hits[int(rng.integers(len(hits)))]
            x = hp(resample_pitch(x[: sec(0.18)], rng.uniform(5, 12)), 2500)
            x = fade(x, 0.001, 0.05)[: len(real) - s]
            real[s:s + len(x)] += x * rng.uniform(0.3, 0.8)
    if not hits:
        return y
    return _blend(real, y, 0.8, 0.45)


@lru_cache(maxsize=None)
def _glass_src() -> tuple:
    """진짜 유리잔·싱잉볼 문지른 녹음(Freesound CC0)과 각 녹음의 기본 음높이(Hz)."""
    out = []
    for nm in dsp.names("FSglass_sing_"):
        x = dsp._load(nm)
        x = x[: dsp.SR * 30]
        spec = np.abs(np.fft.rfft(x * np.hanning(len(x))))
        f = np.fft.rfftfreq(len(x), 1 / dsp.SR)
        band = (f > 150) & (f < 1500)
        f0 = float(f[band][np.argmax(spec[band])])
        out.append((x, f0))
    return tuple(out)


def glass_hum(dur: float, rng, freq: float = 293.66, beat: float = 0.7) -> np.ndarray:
    """등불막·결정의 맑은 웅웅: 진짜 유리잔 문지른 녹음을 그 음높이로 옮겨 이음 + 합성 배음 조금.
    (g1.3.195 전에는 사인파뿐이라 전자음처럼 들렸음.)"""
    y = osc(freq, dur) * 0.6 + osc(freq * 2.0 * 1.002, dur) * 0.25 + osc(freq * 3.01, dur) * 0.08
    y *= 0.75 + 0.25 * osc(beat, dur)
    shimmer = bp(noise(dur, rng, "white"), freq * 6, freq * 9) * 0.04
    syn = (y + shimmer).astype(np.float32)
    src = _glass_src()
    if not src:
        return syn
    n, xf = sec(dur), sec(0.5)
    real = np.zeros(n + xf, dtype=np.float32)
    t = 0
    while t < n:
        x, f0 = src[int(rng.integers(len(src)))]
        semis = float(np.clip(12 * np.log2(freq / f0), -14, 14))
        L = min(sec(rng.uniform(3, 6)), len(x) - 1)
        s0 = int(rng.integers(0, max(1, len(x) - L)))
        c = resample_pitch(x[s0:s0 + L], semis)
        c = c / (np.sqrt(np.mean(c ** 2)) + 1e-6)
        k = min(xf, len(c) // 3)
        w = np.ones(len(c), dtype=np.float32)
        w[:k] = np.sin(np.linspace(0, np.pi / 2, k)) ** 2
        w[-k:] = np.cos(np.linspace(0, np.pi / 2, k)) ** 2
        e = min(len(real), t + len(c))
        real[t:e] += (c * w)[: e - t]
        t += len(c) - k
    real = real[:n]
    real *= np.sqrt(np.mean(syn ** 2)) / (np.sqrt(np.mean(real ** 2)) + 1e-9)
    return (real * 0.97 + syn * 0.03).astype(np.float32)   # g1.3.502: 합성 결 0.1 → 0.03


def ancient_hum(dur: float, rng, root: float = 49.0, pulse: float = 0.5) -> np.ndarray:
    """고대 룬 기관·도관의 맥동(혈관처럼 뛰는 낮은 윙) — g1.3.467부터 실제 콘트라베이스·첼로 떨림 + 문지른 큰북·징 녹음에
    맥박 크기만 입힘(전엔 사인파 셋 + 톱니 윙이라 전자음)."""
    import real
    p = 0.55 + 0.45 * np.clip(osc(pulse, dur), 0, 1) ** 3
    try:
        a = dsp.pad(real.bowed(root, dur, rng, ("cbT", "vcT", "cb")), sec(dur))[: sec(dur)]
        r = real.rumble(dur, rng, -7)
        r = r / (np.sqrt(np.mean(r ** 2)) + 1e-9) * (np.sqrt(np.mean(a ** 2)) + 1e-9) * 0.7
        y = lp(a + r, 1500) * p
        y = y / (np.sqrt(np.mean(y ** 2)) + 1e-9) * 0.35
        air = bp(noise(dur, rng, "pink"), 2000, 6000) * 0.01
        return (y + air).astype(np.float32)
    except KeyError:
        pass
    y = (osc(root, dur) * 0.7 + osc(root * 2.003, dur) * 0.35 + osc(root * 3.98, dur) * 0.12) * p
    return y.astype(np.float32)


def tell_snarl(rng, dur: float = 0.6, pitch: float = 0.0) -> np.ndarray:
    """적 공격 예고 전용 음색(v2 원칙): 거친 으르렁 + 쇠 긁힘 + 날카로운 딸깍. 주인공 소리에 쓰지 않는다.
    g1.3.234: 톱니파 금관만이던 것(전자 경고음처럼 들림) → 진짜 짐승 으르렁(Freesound)과 칼 긁힘 녹음이 주, 금관은 결만."""
    f = dsp.mtof(38 + pitch)
    brass = osc(f * (1 + 0.02 * osc(23, dur)), dur, "saw") + 0.6 * osc(f * 1.5, dur, "saw")
    brass = peak_eq(lp(brass, 1400), 700, 8, 1.5) * env_points(dur, [(0, 0), (dur * 0.6, 1), (dur, 0)]) * 0.35
    rasp = bp(noise(dur, rng, "white"), 1500, 4000) * env_points(dur, [(0, 0), (dur * 0.6, 0.5), (dur, 0)]) * 0.25
    click = hp(noise(0.012, rng), 3000) * env_exp(0.012, 0.003) * 1.2
    syn = mix((drive(brass + rasp, 2.0), 0, 1.0), (click, dur * 0.55, 1.0))
    syn = dsp.pad(syn, sec(dur))[: sec(dur)]
    growl = _rec_pool(("FSgrowl_big_", "FSdog_growl_"), 1.5)
    scr = _rec_pool(("WEAPSwrd_SwordScrape",), 1.0)
    if not growl:
        return syn
    g, pk = growl[int(rng.integers(len(growl)))]
    real = fit_rec(resample_pitch(g, -3 + pitch * 0.3 + rng.uniform(-1, 1)), pk, dur, 0.6)
    real = real * env_points(dur, [(0, 0), (dur * 0.6, 1), (dur, 0)])
    if scr:
        sc, spk = scr[int(rng.integers(len(scr)))]
        real = real + hp(fit_rec(sc, spk, dur, 0.55), 1200) * 0.35 * (np.sqrt(np.mean(real ** 2)) / (np.sqrt(np.mean(sc ** 2)) + 1e-9))
    out = _blend(real, syn, 0.95, 0.08)   # g1.3.467: 합성 금관 0.25 → 0.08
    return mix((out, 0, 1.0), (click * 0.6, dur * 0.55, 1.0))[: sec(dur)]


def creature_vox(rng, prefix: str, semis: float = 0.0, stretch: float = 1.0, grit: float = 0.0,
                 hollow: float = 0.0, maxlen: float = 3.0) -> np.ndarray:
    """녹음된 크리처·사람 목소리를 그 적에 맞게 비틈: 음높이·길이·거칠기·속 빈 울림(망자)."""
    x = seg(prefix, rng, -32, 0.12, maxlen)
    if semis <= -7:
        # 크게 낮출 때: 테이프로 −4까지만(그 이상은 「슬로모션 괴물」처럼 들림) + 나머지는 길이 지키는 음높이로(−3까지),
        # 그 밑에 진짜 크리처 녹음(Freesound CC0)을 깔아 덩치를 냄.
        x = dsp.pshift(resample_pitch(x, -4), max(semis + 4, -3) + rng.uniform(-0.5, 0.5))
        grp = "zombie" if ("Groan" in prefix or "Breath" in prefix or "Male" in prefix) else "growl_big"
        try:
            under = seg(f"FS{grp}_", rng, -30, 0.15, len(x) / dsp.SR + 0.2)
            under = dsp.pad(resample_pitch(under, rng.uniform(-3, -1)), len(x))[: len(x)]
            under *= (np.sqrt(np.mean(x ** 2)) + 1e-9) / (np.sqrt(np.mean(under ** 2)) + 1e-9)
            x = x * 0.75 + under * 0.5
        except KeyError:
            pass
    elif semis:
        x = dsp.pshift(x, semis + rng.uniform(-0.5, 0.5)) if abs(semis) < 7 else resample_pitch(x, semis)
    if abs(stretch - 1) > 0.02:
        x = dsp.stretch(x, stretch)
    if grit > 0:
        x = drive(x * (1 + grit * 4), 1 + grit * 3) * 0.7
    if hollow > 0:
        # 속 빈 몸(굶주린 망자): 빗살 거르개로 관 속 울림
        d = sec(rng.uniform(0.004, 0.009))
        y = x.copy()
        for k in range(1, 5):
            y[d * k:] += x[:-d * k] * (0.55 ** k) * hollow
        x = hp(y, 180)
    return x


def chain_rattle(rng, dur: float = 0.8) -> np.ndarray:
    x = pick("CHAINMvmt_ChainsCreepy", rng)
    s = rng.uniform(0, max(0.01, len(x) / dsp.SR - dur))
    return fade(cut(x, s, s + dur), 0.01, 0.15)


def stone_scrape(rng, dur: float = 0.6, semis: float = -4) -> np.ndarray:
    x = pick("WOODFric_LargeWoodMetalDrag", rng) if rng.random() < 0.5 else pick("METLFric_ScratchCreepy_", rng)
    x = resample_pitch(x, semis + rng.uniform(-1, 1))
    s = rng.uniform(0, max(0.01, len(x) / dsp.SR - dur))
    return fade(cut(x, s, s + dur), 0.01, 0.12)
