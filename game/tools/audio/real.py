"""합성 기본 소리를 실제 녹음으로 바꾸는 곳 (g1.3.467, 성훈 님 12-23 「너무 인위적이야… 싹 다 수정해」).

dsp.bell / dsp.thump / dsp.drone / kit.ancient_hum 은 전에는 사인파·톱니파 합성이었다. 이제 같은 이름·같은 인자로
실제 녹음을 쓰고, 합성은 아주 조금(음 높이 또렷하게·저음 무게)만 남긴다. 그래서 이 함수들을 부르는 소리 1,200여 개가
다시 구우면 한꺼번에 녹음 소리로 바뀐다.

녹음: VSCO 2 CE(CC0 — 글로켄슈필·하프·종·팀파니·큰북·징·첼로·콘트라베이스), Freesound CC0(싱잉볼·차임·유리잔·태고·쿵).
"""
from __future__ import annotations

from functools import lru_cache

import numpy as np

import dsp
from dsp import SR, sec

_RNG = np.random.default_rng(464)


def _f0(x: np.ndarray, lo: float, hi: float) -> float:
    """녹음의 가장 센 음 높이(Hz) — 첫 0.05~1.5초의 스펙트럼 봉우리."""
    seg = x[sec(0.05): sec(1.5)]
    if len(seg) < 2048:
        seg = x
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg))))
    f = np.fft.rfftfreq(len(seg), 1 / SR)
    band = (f > lo) & (f < hi)
    return float(f[band][np.argmax(spec[band])]) if band.any() else 0.0


@lru_cache(maxsize=None)
def _bell_pool() -> tuple:
    """(소리, 기본 음 Hz, 결) — 맑게 울리는 녹음."""
    out = []
    groups = (("VSglock_", "glock"), ("VSnbell_", "bell"), ("VSharp_", "harp"), ("FSsinging_bowl_", "bowl"),
              ("FSchime_", "chime"), ("FSglass_ping_", "glass"), ("FSmagic_bell_", "bell"))
    for pre, kind in groups:
        for nm in dsp.names(pre):
            x = dsp.trim(dsp._load(nm), -55)[: sec(8)]
            if len(x) < sec(0.15):
                continue
            f = _f0(x, 150, 4000)
            if f > 0:
                out.append((x.astype(np.float32), f, kind))
    return tuple(out)


def bell(freq: float, dur: float, rng, bright: float = 1.0) -> np.ndarray | None:
    """종·유리 한 번: 가까운 음 높이의 실제 녹음 가운데 하나를 골라 그 음으로 옮김(±7반음 안)."""
    pool = _bell_pool()
    if not pool:
        return None
    rng = rng if rng is not None else _RNG
    d = np.array([abs(12 * np.log2(freq / p[1])) for p in pool])
    near = np.where(d <= max(7.0, d.min() + 0.5))[0]
    k = int(near[int(rng.integers(len(near)))])
    x, f0, _ = pool[k]
    semis = float(np.clip(12 * np.log2(freq / f0), -12, 12))
    y = dsp.resample_pitch(x, semis)[: sec(dur)]
    y = dsp.pad(y, sec(dur))[: sec(dur)]
    if bright < 0.7:
        y = dsp.lp(y, 3000 + 6000 * bright)
    env = np.exp(-np.linspace(0, 3.0, len(y))).astype(np.float32)   # 주어진 길이 안에서 잦아듦
    return dsp.fade(y * env, 0.001, min(0.05, dur * 0.3)).astype(np.float32)


@lru_cache(maxsize=None)
def _thump_pool() -> tuple:
    out = []
    for pre in ("VSbd_", "VStimp_", "FStaiko_", "FSthud_", "FSdeep_boom_", "FSboom_"):
        for nm in dsp.names(pre):
            x = dsp.trim(dsp._load(nm), -50)[: sec(3)]
            if len(x) >= sec(0.08):
                out.append(dsp.lp(x, 2500).astype(np.float32))
    return tuple(out)


def thump(dur: float, f0: float = 120, f1: float = 38, decay: float = 0.18, rng=None) -> np.ndarray | None:
    """몸으로 느끼는 쿵: 실제 큰북·팀파니·태고·쿵 녹음을 높낮이(f0)에 맞춰 낮추고 decay 만큼 잦아들게."""
    pool = _thump_pool()
    if not pool:
        return None
    rng = rng if rng is not None else _RNG
    x = pool[int(rng.integers(len(pool)))]
    semis = float(np.clip(12 * np.log2(max(f0, 30) / 110.0), -10, 6)) + rng.uniform(-1, 1)
    y = dsp.resample_pitch(x, semis)
    n = sec(dur)
    y = dsp.pad(y, n)[:n]
    env = np.exp(-np.arange(n) / (SR * max(decay * 1.6, 0.04))).astype(np.float32)
    y = y * env
    pk = np.abs(y).max() + 1e-9
    return (y / pk * 0.9).astype(np.float32)


def bowed(root: float, dur: float, rng, insts=("cbT", "vcT", "cb", "vc")) -> np.ndarray:
    """활로 긁는 낮은 지속음(현) — root가 너무 낮으면 옥타브 올림."""
    import orch
    f = float(root)
    while f < 42:
        f *= 2
    for inst in insts:
        if orch.has(inst):
            return orch.note(inst, f, dur, rng, vel=1, attack=min(1.5, dur * 0.3), release=min(1.0, dur * 0.2))[: sec(dur)]
    raise KeyError("no bowed strings")


@lru_cache(maxsize=None)
def _rumble_pool() -> tuple:
    out = []
    for pre in ("VSbdrub_", "VSgongS_", "VStimpR_", "FSbowl_rub_"):
        for nm in dsp.names(pre):
            x = dsp.trim(dsp._load(nm), -55)
            if len(x) >= sec(1.0):
                out.append(x.astype(np.float32))
    return tuple(out)


def rumble(dur: float, rng, semis: float = -5.0) -> np.ndarray:
    """큰북·징을 문질러 낸 낮은 웅웅(진짜 녹음)을 이어 붙여 dur초."""
    pool = _rumble_pool()
    n, xf = sec(dur), sec(0.6)
    y = np.zeros(n + xf, np.float32)
    t = 0
    while t < n:
        x = pool[int(rng.integers(len(pool)))]
        c = dsp.resample_pitch(x, semis + rng.uniform(-1, 1))
        c = c[int(len(c) * 0.1):][: sec(rng.uniform(4, 8))]
        c = c / (np.sqrt(np.mean(c ** 2)) + 1e-6)
        k = min(xf, len(c) // 3)
        w = np.ones(len(c), np.float32)
        w[:k] = np.sin(np.linspace(0, np.pi / 2, k)) ** 2
        w[-k:] = np.cos(np.linspace(0, np.pi / 2, k)) ** 2
        e = min(len(y), t + len(c))
        y[t:e] += (c * w)[: e - t]
        t += len(c) - k
    return y[:n]


def drone(dur: float, rng, root: float = 55.0, dark: float = 0.5) -> np.ndarray:
    """어두운 지속음: 실제 첼로·콘트라베이스 떨림 합주(으뜸음 + 5도) + 문지른 큰북·징."""
    rng = rng if rng is not None else _RNG
    a = bowed(root, dur, rng)
    b = bowed(root * 1.5, dur, rng) * 0.45
    r = rumble(dur, rng)
    ra = np.sqrt(np.mean(a ** 2)) + 1e-9
    r = r / (np.sqrt(np.mean(r ** 2)) + 1e-9) * ra * 0.6
    y = dsp.pad(a, sec(dur))[: sec(dur)] + dsp.pad(b, sec(dur))[: sec(dur)] + r
    return dsp.lp(y, 400 + 3000 * (1 - dark)).astype(np.float32)


def _varispeed(x: np.ndarray, ratio: np.ndarray) -> np.ndarray:
    """테이프처럼 빠르기(=음 높이)를 바꿔 가며 읽음. ratio = 표본마다 몇 배 빠르기."""
    pos = np.cumsum(ratio)
    pos = np.clip(pos, 0, len(x) - 1)
    return np.interp(pos, np.arange(len(x)), x).astype(np.float32)


def glide(f0: float, f1: float, dur: float, rng, src: str = "") -> np.ndarray:
    """음이 미끄러지는 지속음(올라감·내려감) — 사인파 대신 실제 녹음(낮으면 첼로·콘트라베이스 활, 높으면 유리잔·싱잉볼
    문지른 소리)을 테이프처럼 빠르기를 바꿔 읽음. 길이 sec(dur), 크기 rms ≈ 0.5(사인파 osc와 비슷)."""
    import kit
    import orch
    rng = rng if rng is not None else _RNG
    n = sec(dur)
    curve = np.geomspace(max(f0, 20), max(f1, 20), n)
    mid = float(np.sqrt(f0 * f1))
    if not src:
        src = "string" if mid < 260 else "glass"
    if src == "glass" and kit._glass_src():
        x, fr = kit._glass_src()[int(rng.integers(len(kit._glass_src())))]
        x = x[sec(0.3):]
    else:
        fr = float(np.clip(mid, 45, 600))
        inst = "vcT" if fr > 70 else "cbT"
        if not orch.has(inst):
            inst = "vc" if fr > 70 else "cb"
        need = float(np.sum(curve / fr)) / SR + 0.5
        x = orch.note(inst, fr, need, rng, vel=2, attack=0.05, release=0.1)
    ratio = curve / fr
    while float(np.sum(ratio)) >= len(x) - 2:
        x = np.concatenate([x, x[::-1]])
    y = _varispeed(x, ratio)[:n]
    y = dsp.pad(y, n)[:n]
    return (y / (np.sqrt(np.mean(y ** 2)) + 1e-9) * 0.5).astype(np.float32)


@lru_cache(maxsize=None)
def _pluck_pool() -> tuple:
    out = []
    for nm in dsp.names("INSGuitarNylon_StringLowE_") + dsp.names("INSGuitarNylon_StringA_"):
        x = dsp.trim(dsp._load(nm), -50)[: sec(1.5)]
        if len(x) > sec(0.2):
            out.append((x.astype(np.float32), _f0(x, 60, 400)))
    return tuple(out)


def twang(f: float, dur: float, rng, decay: float = 0.08) -> np.ndarray:
    """활·석궁 시위 퉁: 실제 나일론 줄 뜯는 녹음을 시위 높이(f)로 옮기고 짧게 죽임(사인파 배음 대신)."""
    pool = _pluck_pool()
    rng = rng if rng is not None else _RNG
    n = sec(dur)
    if not pool:
        return np.zeros(n, np.float32)
    x, fr = pool[int(rng.integers(len(pool)))]
    y = dsp.resample_pitch(x, float(np.clip(12 * np.log2(f / max(fr, 1)), -14, 12)))
    y = dsp.pad(y, n)[:n] * np.exp(-np.arange(n) / (SR * decay * 1.5)).astype(np.float32)
    y = dsp.lp(y, 3500)
    return (y / (np.abs(y).max() + 1e-9) * 0.9).astype(np.float32)


@lru_cache(maxsize=None)
def _fire_src(kind: str) -> tuple:
    pre = {"crack": ("FSembers_", "FSfire_camp_"), "small": ("FSfire_torch_", "FSfire_camp_"),
           "mid": ("FSfire_camp_",), "big": ("FSfire_big_", "FSfire_camp_")}[kind]
    out = []
    for p in pre:
        for nm in dsp.names(p):
            x = dsp._load(nm)
            if len(x) > sec(2):
                out.append(x.astype(np.float32))
    return tuple(out)


def _window(pool: tuple, n: int, rng) -> np.ndarray:
    x = pool[int(rng.integers(len(pool)))]
    if len(x) <= n:
        x = np.tile(x, n // len(x) + 2)
    s = int(rng.integers(0, len(x) - n))
    return x[s:s + n].copy()


def crackle(dur: float, rng, rate: float = 25.0, bright: float = 1.0) -> np.ndarray | None:
    """불씨 튀는 딱딱: 실제 모닥불·불씨 녹음의 높은 결(딱딱만 남게 거름). rate가 크면 여러 겹."""
    pool = _fire_src("crack")
    if not pool:
        return None
    rng = rng if rng is not None else _RNG
    n = sec(dur)
    layers = int(np.clip(round(rate / 25.0), 1, 3))
    y = np.zeros(n, np.float32)
    for _ in range(layers):
        y += dsp.hp(_window(pool, n, rng), 900 * bright)
    return dsp.fade(y, 0.005, min(0.05, dur * 0.2))


def fire_bed(dur: float, rng, size: float = 1.0) -> np.ndarray | None:
    """불길 바탕: 크기(size 0.3 횃불 ~ 2 큰 화로)에 맞는 실제 불 녹음."""
    kind = "small" if size < 0.6 else ("mid" if size < 1.5 else "big")
    pool = _fire_src(kind)
    if not pool:
        return None
    rng = rng if rng is not None else _RNG
    y = _window(pool, sec(dur), rng)
    if size < 0.6:
        y = dsp.hp(y, 200)
    return dsp.fade(y, 0.02, min(0.2, dur * 0.2))
