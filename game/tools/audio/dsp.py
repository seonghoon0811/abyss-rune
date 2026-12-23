"""심연의 룬 소리 가공 도구 — 실제 녹음 원재료를 겹치고 다듬고, 모자란 결(불·바람·룬빛·저음)은 합성으로 채운다.

원칙(사운드 팩 v2에서 이어받음, knowledge/claude/사운드-팩-v2.md §2):
- 세상은 잿빛 → 세계·지형·적은 마르고 낮은 소리(돌·재·나무·가죽). 색은 빛에게만 → 룬·스킬·보상만 맑은 배음.
- 룬·빛 음높이는 D 단조 5음계(D F G A C) 안에서만 고른다(겹쳐도 어울리게).
- 적 공격 예고 음색(거친 금관성 으르렁 + 날카로운 딸깍)은 적 공격에만 쓴다.
- 피 없음: 처치는 재·불씨·돌·그림자 연기 결. 살·피 터지는 소리 없음.
- 공간: 들판(짧은 반사), 나무 집, 돌 묘소, 광산 갱도, 고대 공방(쇠·석재 긴 잔향), 작은 심연(어둡고 거대함).
"""
from __future__ import annotations

import glob
import os
from functools import lru_cache

import numpy as np
import soundfile as sf
from scipy import signal

SR = 48000
SRC = os.environ.get("AUDIO_SRC", "/tmp/audio_src")

# ------------------------------------------------------------------ 원재료

@lru_cache(maxsize=None)
def _index() -> dict:
    """원재료 이름(확장자 없는 파일 이름) → 경로."""
    out = {}
    for pat in ("meta/corpora/oculus-audio-pack/ogg/*.ogg", "meta/systems/instruments/*/ogg/*.ogg",
                "kenney/*/Audio/*.ogg", "kenney_rpg/Audio*/*/*.ogg", "freesound/*/*.ogg", "vsco/*/*.ogg"):
        for p in glob.glob(os.path.join(SRC, pat)):
            out[os.path.splitext(os.path.basename(p))[0]] = p
    return out


def names(prefix: str) -> list[str]:
    return sorted(k for k in _index() if k.startswith(prefix))


@lru_cache(maxsize=None)
def _load(name: str) -> np.ndarray:
    p = _index()[name]
    x, sr = sf.read(p, dtype="float32", always_2d=True)
    x = x.mean(axis=1)
    if sr != SR:
        x = signal.resample_poly(x, SR, sr).astype(np.float32)
    return x


def load(name: str) -> np.ndarray:
    """원재료 한 개(모노, 48k). 앞쪽 무음은 잘라 둔다."""
    return trim(_load(name).copy())


def pick(prefix: str, rng: np.random.Generator) -> np.ndarray:
    ns = names(prefix)
    if not ns:
        raise KeyError(prefix)
    return load(ns[int(rng.integers(len(ns)))])


# ------------------------------------------------------------------ 기본

def sec(n: float) -> int:
    return int(n * SR)


def t_axis(dur: float) -> np.ndarray:
    return np.arange(sec(dur), dtype=np.float32) / SR


def trim(x: np.ndarray, thr_db: float = -50.0) -> np.ndarray:
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    thr = 10 ** (thr_db / 20) * max(a.max(), 1e-9)
    idx = np.where(a > thr)[0]
    if len(idx) == 0:
        return x
    s = max(0, idx[0] - sec(0.002))
    e = min(len(x), idx[-1] + sec(0.02))
    return x[s:e]


def pad(x: np.ndarray, n: int) -> np.ndarray:
    if len(x) >= n:
        return x[:n]
    shp = (n - len(x),) + x.shape[1:]
    return np.concatenate([x, np.zeros(shp, dtype=x.dtype)])


def fade(x: np.ndarray, fin: float = 0.002, fout: float = 0.02) -> np.ndarray:
    x = x.copy()
    a, b = min(sec(fin), len(x)), min(sec(fout), len(x))
    if a > 0:
        r = np.linspace(0, 1, a, dtype=np.float32)
        x[:a] *= r if x.ndim == 1 else r[:, None]
    if b > 0:
        r = np.linspace(1, 0, b, dtype=np.float32) ** 2
        x[-b:] *= r if x.ndim == 1 else r[:, None]
    return x


def mix(*parts, length: float | None = None) -> np.ndarray:
    """parts = (소리, 시작 초, 크기) 또는 소리. 모노·스테레오 섞여도 됨(스테레오로)."""
    items = []
    for p in parts:
        if p is None:
            continue
        if isinstance(p, tuple):
            x, at, g = (p + (1.0,))[:3] if len(p) == 2 else p
        else:
            x, at, g = p, 0.0, 1.0
        items.append((np.asarray(x, dtype=np.float32), sec(at), g))
    st = any(x.ndim == 2 for x, _, _ in items)
    n = max(o + len(x) for x, o, _ in items) if length is None else sec(length)
    out = np.zeros((n, 2) if st else n, dtype=np.float32)
    for x, o, g in items:
        if st and x.ndim == 1:
            x = np.stack([x, x], axis=1)
        e = min(n, o + len(x))
        if e > o:
            out[o:e] += x[: e - o] * g
    return out


def gain_db(x: np.ndarray, db: float) -> np.ndarray:
    return x * np.float32(10 ** (db / 20))


def peak_norm(x: np.ndarray, db: float = -1.0) -> np.ndarray:
    m = float(np.abs(x).max())
    return x if m < 1e-9 else x * np.float32(10 ** (db / 20) / m)


def rms_db(x: np.ndarray) -> float:
    a = x if x.ndim == 1 else x.mean(axis=1)
    # 소리가 있는 부분만(앞뒤 꼬리 무시): 크기 상위 50% 창
    w = sec(0.05)
    if len(a) < w * 2:
        return 20 * np.log10(np.sqrt(np.mean(a ** 2)) + 1e-9)
    frames = np.sqrt(np.mean(a[: len(a) // w * w].reshape(-1, w) ** 2, axis=1))
    frames = np.sort(frames)[len(frames) // 2:]
    return float(20 * np.log10(np.mean(frames) + 1e-9))


def loud_norm(x: np.ndarray, target: float = -18.0, ceil: float = -1.0) -> np.ndarray:
    """활성 구간 RMS를 target dB로, 피크는 ceil 아래로(살짝 눌러 붙임)."""
    x = gain_db(x, target - rms_db(x))
    m = float(np.abs(x).max())
    c = 10 ** (ceil / 20)
    if m > c:
        x = soft_clip(x / m * 1.15) * np.float32(c / np.tanh(1.15))
    return x.astype(np.float32)


def soft_clip(x: np.ndarray) -> np.ndarray:
    return np.tanh(x).astype(np.float32)


def drive(x: np.ndarray, amt: float = 2.0) -> np.ndarray:
    return (np.tanh(x * amt) / np.tanh(amt)).astype(np.float32)


# ------------------------------------------------------------------ 잡음·오실레이터

def noise(dur: float, rng: np.random.Generator, color: str = "white") -> np.ndarray:
    n = sec(dur)
    w = rng.standard_normal(n).astype(np.float32)
    if color == "white":
        return w * 0.3
    if color == "brown":
        b = np.cumsum(w)
        b = signal.sosfilt(signal.butter(1, 15, "hp", fs=SR, output="sos"), b)
        return (b / (np.abs(b).max() + 1e-9) * 0.5).astype(np.float32)
    # pink (Voss 근사: 필터)
    b, a = [0.049922035, -0.095993537, 0.050612699, -0.004408786], [1, -2.494956002, 2.017265875, -0.522189400]
    p = signal.lfilter(b, a, w)
    return (p / (np.abs(p).max() + 1e-9) * 0.5).astype(np.float32)


def osc(freq, dur: float, kind: str = "sine", phase: float = 0.0) -> np.ndarray:
    """freq: 숫자 또는 시간마다의 배열."""
    n = sec(dur)
    f = np.full(n, freq, dtype=np.float64) if np.isscalar(freq) else np.asarray(freq, dtype=np.float64)[:n]
    ph = 2 * np.pi * np.cumsum(f) / SR + phase
    if kind == "sine":
        y = np.sin(ph)
    elif kind == "saw":
        y = 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    elif kind == "square":
        y = np.sign(np.sin(ph))
    elif kind == "tri":
        y = 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1.0) - 1) - 1
    else:
        raise ValueError(kind)
    return y.astype(np.float32)


def glide(f0: float, f1: float, dur: float, curve: float = 3.0) -> np.ndarray:
    t = np.linspace(0, 1, sec(dur))
    return f1 + (f0 - f1) * np.exp(-curve * t)


def env_exp(dur: float, decay: float, attack: float = 0.002) -> np.ndarray:
    t = t_axis(dur)
    e = np.exp(-t / max(decay, 1e-4))
    a = np.clip(t / max(attack, 1e-5), 0, 1)
    # 끝에서 0까지 내려 닫는다(덜 줄어든 채 잘리면 '틱' 소리)
    k = min(len(t), max(8, sec(min(0.04, dur * 0.25))))
    tail = np.ones(len(t), dtype=np.float32)
    tail[-k:] = np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    return (e * a * tail).astype(np.float32)


def env_ad(dur: float, attack: float, release_shape: float = 2.0) -> np.ndarray:
    t = t_axis(dur)
    a = np.clip(t / max(attack, 1e-5), 0, 1)
    r = np.clip(1 - (t - attack) / max(dur - attack, 1e-5), 0, 1) ** release_shape
    return np.where(t < attack, a, r).astype(np.float32)


def env_points(dur: float, pts: list[tuple[float, float]]) -> np.ndarray:
    t = t_axis(dur)
    xs, ys = zip(*pts)
    return np.interp(t, xs, ys).astype(np.float32)


def lfo_noise(dur: float, rate: float, rng: np.random.Generator, smooth: int = 3) -> np.ndarray:
    """느리게 들쭉날쭉한 0~1 곡선(돌풍·불길 세기). 낮은 표본률에서 다듬은 뒤 늘린다(빠름)."""
    n = max(6, int(dur * rate) + 6)
    pts = rng.random(n)
    ctrl = 200  # 제어 표본률(Hz)
    m = max(8, int(dur * ctrl))
    y = np.interp(np.linspace(0, n - 4, m), np.arange(n), pts)
    k = max(3, int(ctrl / rate / 3))
    for _ in range(smooth):
        y = np.convolve(np.pad(y, k, mode="edge"), np.ones(k) / k, mode="same")[k:-k]
    y = np.interp(np.linspace(0, m - 1, sec(dur)), np.arange(m), y)
    y = (y - y.min()) / (y.max() - y.min() + 1e-9)
    return y.astype(np.float32)


# ------------------------------------------------------------------ 거르개

def _sos(kind: str, f, order: int = 2):
    nyq = SR / 2 * 0.999
    if isinstance(f, (list, tuple)):
        f = [min(max(v, 10), nyq) for v in f]
    else:
        f = min(max(f, 10), nyq)
    return signal.butter(order, f, kind, fs=SR, output="sos")


def lp(x, f, order=2):
    return signal.sosfilt(_sos("lowpass", f, order), x, axis=0).astype(np.float32)


def hp(x, f, order=2):
    return signal.sosfilt(_sos("highpass", f, order), x, axis=0).astype(np.float32)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(_sos("bandpass", [lo, hi], order), x, axis=0).astype(np.float32)


def peak_eq(x, f, db, q=1.0):
    """봉우리 EQ(RBJ)."""
    A = 10 ** (db / 40)
    w = 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    b = [1 + al * A, -2 * np.cos(w), 1 - al * A]
    a = [1 + al / A, -2 * np.cos(w), 1 - al / A]
    return signal.lfilter(b, a, x, axis=0).astype(np.float32)


def shelf_low(x, f, db):
    A = 10 ** (db / 40)
    w = 2 * np.pi * f / SR
    al = np.sin(w) / 2 * np.sqrt(2)
    c = np.cos(w)
    b = [A * ((A + 1) - (A - 1) * c + 2 * np.sqrt(A) * al), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - 2 * np.sqrt(A) * al)]
    a = [(A + 1) + (A - 1) * c + 2 * np.sqrt(A) * al, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - 2 * np.sqrt(A) * al]
    return signal.lfilter(b, a, x, axis=0).astype(np.float32)


def sweep_bp_fast(x: np.ndarray, f_curve: np.ndarray, q: float = 2.0, block: int = 512) -> np.ndarray:
    """중심 주파수가 움직이는 띠 거르개(바람결·휘두름 바람). 블록마다 RBJ 띠 거르개 계수를 바꾼다(상태는 이어짐)."""
    n = len(x)
    out = np.zeros(n, dtype=np.float32)
    f = np.interp(np.arange(0, n, block), np.linspace(0, n, len(f_curve)), f_curve)
    zi = np.zeros(2)
    for k, i0 in enumerate(range(0, n, block)):
        fc = float(np.clip(f[k], 30, SR * 0.45))
        w = 2 * np.pi * fc / SR
        al = np.sin(w) / (2 * q)
        a0 = 1 + al
        b = np.array([al, 0.0, -al]) / a0
        a = np.array([1.0, -2 * np.cos(w) / a0, (1 - al) / a0])
        seg, zi = signal.lfilter(b, a, x[i0:i0 + block], zi=zi)
        out[i0:i0 + block] = seg
    return out


# ------------------------------------------------------------------ 음높이·길이

def resample_pitch(x: np.ndarray, semis: float) -> np.ndarray:
    """테이프식 음높이(길이도 같이 변함) — 충격음·물건 소리에 자연스럽다."""
    if abs(semis) < 1e-3:
        return x
    r = 2 ** (semis / 12)
    n = max(8, int(len(x) / r))
    idx = np.linspace(0, len(x) - 1, n)
    if x.ndim == 1:
        return np.interp(idx, np.arange(len(x)), x).astype(np.float32)
    return np.stack([np.interp(idx, np.arange(len(x)), x[:, c]) for c in range(x.shape[1])], axis=1).astype(np.float32)


def pshift(x: np.ndarray, semis: float) -> np.ndarray:
    """길이는 두고 음높이만(목소리) — pedalboard."""
    if abs(semis) < 1e-3:
        return x
    import pedalboard as pb
    y = pb.Pedalboard([pb.PitchShift(semitones=semis)])(x.astype(np.float32), SR)
    return y.astype(np.float32)


def stretch(x: np.ndarray, k: float) -> np.ndarray:
    """길이만 k배(음높이 그대로)."""
    if abs(k - 1) < 1e-3:
        return x
    import pedalboard as pb
    y = pb.time_stretch(x.astype(np.float32)[None, :] if x.ndim == 1 else x.T.astype(np.float32), SR, stretch_factor=1 / k)
    return (y[0] if x.ndim == 1 else y.T).astype(np.float32)


# ------------------------------------------------------------------ 공간(잔향)

_IR = {}

# 이름: (잔향 길이 s, 고역 감쇠 Hz, 초기 반사 수, 젖음 기본값)
SPACES = {
    "dry": (0.0, 0, 0, 0.0),
    "field": (0.7, 3500, 5, 0.12),        # 들판: 짧고 마른 반사
    "camp": (0.9, 4500, 8, 0.16),         # 야영지: 돌담·천막 사이
    "wood_room": (0.5, 5000, 10, 0.2),    # 나무 집 안
    "crypt": (2.2, 3200, 14, 0.3),        # 돌 묘소
    "mine": (1.6, 2600, 18, 0.28),        # 좁은 갱도
    "foundry": (3.4, 5200, 16, 0.32),     # 고대 공방(쇠·석재 큰 공간)
    "rift": (5.5, 1800, 6, 0.38),         # 작은 심연(어둡고 거대)
    "hall": (2.8, 4000, 12, 0.3),
}


def _make_ir(kind: str, seed: int = 7) -> np.ndarray:
    t60, damp, er, _ = SPACES[kind]
    rng = np.random.default_rng(seed + hash(kind) % 1000)
    n = sec(t60 * 1.1)
    t = np.arange(n) / SR
    out = np.zeros((n, 2), dtype=np.float32)
    for ch in range(2):
        tail = rng.standard_normal(n).astype(np.float32) * np.exp(-6.91 * t / t60).astype(np.float32)
        # 시간이 갈수록 고역이 먼저 죽게: 두 대역을 시간 따라 섞음
        dark = lp(tail, damp * 0.35)
        bright = lp(tail, damp)
        k = np.exp(-t / (t60 * 0.25)).astype(np.float32)
        tail = bright * k + dark * (1 - k) * 1.6
        pre = sec(0.008 + 0.004 * ch)
        tail[:pre] = 0
        for i in range(er):
            d = sec(0.006 + rng.random() * 0.06 * (1 + t60 / 3))
            if d < n:
                tail[d] += (rng.random() * 0.6 + 0.2) * (1 if rng.random() > 0.5 else -1) * (1 - d / n)
        out[:, ch] = tail
    out /= np.sqrt(np.sum(out ** 2) / 2) + 1e-9
    return out


def reverb(x: np.ndarray, kind: str = "field", wet: float | None = None, predelay: float = 0.0) -> np.ndarray:
    """합성 공간 응답으로 컨볼루션. 결과는 스테레오."""
    if kind == "dry":
        return to_stereo(x)
    if kind not in _IR:
        _IR[kind] = _make_ir(kind)
    ir = _IR[kind]
    w = SPACES[kind][3] if wet is None else wet
    mono = x if x.ndim == 1 else x.mean(axis=1)
    mono = np.concatenate([np.zeros(sec(predelay), dtype=np.float32), mono]) if predelay > 0 else mono
    wl = signal.fftconvolve(mono, ir[:, 0])[: len(mono) + len(ir)]
    wr = signal.fftconvolve(mono, ir[:, 1])[: len(mono) + len(ir)]
    wetsig = np.stack([wl, wr], axis=1).astype(np.float32) * 0.18
    dry = to_stereo(x)
    out = mix((dry, 0, 1.0), (wetsig, 0, w))
    # 꼬리 정리
    return trim(fade(out, 0, 0.08), -70)


def to_stereo(x: np.ndarray, width: float = 0.0, rng: np.random.Generator | None = None) -> np.ndarray:
    if x.ndim == 2:
        return x
    if width <= 0:
        return np.stack([x, x], axis=1)
    d = sec(0.0004 + 0.012 * width)
    l = x
    r = np.concatenate([np.zeros(d, dtype=np.float32), x[:-d]]) if d < len(x) else x
    m = (l + r) * 0.5
    s = (l - r) * 0.5 * width
    return np.stack([m + s, m - s], axis=1).astype(np.float32)


# ------------------------------------------------------------------ 합성 재료(녹음으로 못 채우는 결)

PENTA_D = [62, 65, 67, 69, 72]  # D4 F4 G4 A4 C5 (MIDI)


def mtof(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


def _rms(x):
    return float(np.sqrt(np.mean(np.asarray(x, np.float64) ** 2))) + 1e-9


def _with_real(real, syn, keep: float):
    """실제 녹음(real)을 합성(syn) 크기에 맞추고 합성은 keep만큼만 남김 (g1.3.467)."""
    if real is None:
        return syn
    real = pad(real, len(syn))[: len(syn)]
    real = real * (_rms(syn) / _rms(real)) * (1 - keep * 0.5)
    cap = float(np.abs(syn).max()) * 1.3 + 1e-6
    pk = float(np.abs(real).max()) + 1e-9
    if pk > cap:   # 짧게 튀는 녹음을 합성 크기(rms)에 맞추다 봉우리가 너무 커지지 않게
        real = real * (cap / pk)
    return (real + syn * keep).astype(np.float32)


def bell(freq: float, dur: float, rng: np.random.Generator, bright: float = 1.0, inharm: float = 1.0) -> np.ndarray:
    """룬 종·유리 한 번 — g1.3.467부터 실제 녹음(글로켄슈필·종·하프·싱잉볼·차임·유리잔, real.bell)이 주, 합성 배음은 15%만."""
    import real
    return _with_real(real.bell(freq, dur, rng, bright), _bell_syn(freq, dur, rng, bright, inharm), 0.15)


def _bell_syn(freq: float, dur: float, rng: np.random.Generator, bright: float = 1.0, inharm: float = 1.0) -> np.ndarray:
    """(옛) 합성 종 배음."""
    ratios = [1.0, 2.0 * (1 + 0.003 * inharm), 2.76 * (1 + 0.01 * inharm), 4.07, 5.43 * inharm ** 0.2, 6.8]
    amps = [1.0, 0.5, 0.35 * bright, 0.2 * bright, 0.12 * bright, 0.06 * bright]
    decs = [1.0, 0.7, 0.45, 0.3, 0.2, 0.12]
    y = np.zeros(sec(dur), dtype=np.float32)
    for r, a, d in zip(ratios, amps, decs):
        f = freq * r * (1 + rng.normal(0, 0.0008))
        if f > SR * 0.45:
            continue
        y += osc(f, dur, "sine", rng.random() * 6.28) * a * env_exp(dur, dur * d * 0.5, 0.001)
    # 살짝 맥놀이
    y *= 1 + 0.05 * osc(rng.uniform(3, 6), dur)
    return fade(y, 0.001, min(0.05, dur * 0.3))


def thump(dur: float, f0: float = 120, f1: float = 38, decay: float = 0.18, rng=None) -> np.ndarray:
    """몸으로 느끼는 저음 쿵 — g1.3.467부터 실제 큰북·팀파니·태고 녹음(real.thump)이 주, 합성 밑울림은 무게로 30%."""
    import real
    return _with_real(real.thump(dur, f0, f1, decay, rng), _thump_syn(dur, f0, f1, decay), 0.3)


def _thump_syn(dur: float, f0: float = 120, f1: float = 38, decay: float = 0.18) -> np.ndarray:
    """(옛) 합성 쿵."""
    y = osc(glide(f0, f1, dur, 9), dur) * env_exp(dur, decay, 0.001)
    return drive(y, 1.5)


def crackle(dur: float, rng: np.random.Generator, rate: float = 25.0, bright: float = 1.0) -> np.ndarray:
    """불씨 튀는 딱딱 — g1.3.502부터 실제 모닥불·불씨 녹음(real.crackle)이 주, 합성은 15%."""
    import real
    return _with_real(real.crackle(dur, rng, rate, bright), _crackle_syn(dur, rng, rate, bright), 0.15)


def _crackle_syn(dur: float, rng: np.random.Generator, rate: float = 25.0, bright: float = 1.0) -> np.ndarray:
    """(옛) 합성 딱딱."""
    n = sec(dur)
    y = np.zeros(n, dtype=np.float32)
    t = 0.0
    while True:
        t += rng.exponential(1.0 / rate)
        if t >= dur:
            break
        i = int(t * SR)
        L = int(rng.uniform(0.0015, 0.012) * SR)
        if i + L >= n:
            break
        c = rng.standard_normal(L).astype(np.float32) * np.exp(-np.arange(L) / (L * rng.uniform(0.15, 0.4))).astype(np.float32)
        c = bp(c, rng.uniform(900, 2500) * bright, rng.uniform(4000, 11000) * bright) if L > 32 else c
        amp = rng.pareto(2.2) * 0.25 + 0.05
        y[i:i + L] += c * min(amp, 1.5)
    return y


def fire_bed(dur: float, rng: np.random.Generator, size: float = 1.0) -> np.ndarray:
    """불길 — g1.3.502부터 실제 횃불·모닥불·큰 불 녹음(real.fire_bed)이 주, 합성은 10%."""
    import real
    return _with_real(real.fire_bed(dur, rng, size), _fire_bed_syn(dur, rng, size), 0.1)


def _fire_bed_syn(dur: float, rng: np.random.Generator, size: float = 1.0) -> np.ndarray:
    """(옛) 합성 불길: 낮은 숨소리(일렁임) + 쉿 + 딱딱."""
    roar = lp(noise(dur, rng, "brown"), 180 + 120 * size) * (0.6 + 0.4 * lfo_noise(dur, 1.3, rng)) * (0.5 * size)
    hiss = bp(noise(dur, rng, "pink"), 1500, 7000) * (0.35 + 0.65 * lfo_noise(dur, 2.2, rng)) * 0.12
    lick = bp(noise(dur, rng, "pink"), 250, 900) * lfo_noise(dur, 3.0, rng) ** 2 * 0.3 * size
    cr = _crackle_syn(dur, rng, rate=6 + 14 / max(size, 0.4), bright=1.0) * (0.55 if size < 1.2 else 0.75)
    return roar + hiss + lick + cr


def wind_bed(dur: float, rng: np.random.Generator, strength: float = 0.5, whistle: float = 0.0,
             lo: float = 200, hi: float = 1400) -> np.ndarray:
    """바람: 돌풍 곡선으로 대역이 오르내리는 분홍 잡음 + (높은 곳) 휘파람."""
    g = lfo_noise(dur, 0.18, rng) * 0.65 + lfo_noise(dur, 0.6, rng) * 0.35
    base = noise(dur, rng, "pink")
    fc = lo + (hi - lo) * (g ** 1.3) * (0.4 + strength)
    body = sweep_bp_fast(base, fc[:: 512], q=1.4)
    rumble = lp(noise(dur, rng, "brown"), 90) * (0.3 + g) * 0.5 * strength
    out = body * (0.25 + 0.75 * g) * (0.6 + strength) + rumble
    if whistle > 0:
        wf = 700 + 900 * lfo_noise(dur, 0.12, rng)
        w = sweep_bp_fast(noise(dur, rng, "white"), wf[::512], q=40) * (g ** 2) * whistle * 3
        out = out + w
    return out.astype(np.float32)


def drone(dur: float, rng: np.random.Generator, root: float = 55.0, dark: float = 0.5, voices: int = 5,
          kind: str = "saw") -> np.ndarray:
    """어두운 지속음 — g1.3.467부터 실제 첼로·콘트라베이스·문지른 큰북·징(real.drone)이 주, 합성은 10%."""
    import real
    try:
        r = real.drone(dur, rng, root, dark)
    except KeyError:
        r = None
    return _with_real(r, _drone_syn(dur, rng, root, dark, voices, kind), 0.1)


def _drone_syn(dur: float, rng: np.random.Generator, root: float = 55.0, dark: float = 0.5, voices: int = 5,
               kind: str = "saw") -> np.ndarray:
    """(옛) 합성 지속음."""
    y = np.zeros(sec(dur), dtype=np.float32)
    for v in range(voices):
        det = 1 + rng.normal(0, 0.004)
        ratio = [1, 1, 1.5, 2, 3][v % 5]
        y += osc(root * ratio * det, dur, kind, rng.random() * 6.28) * (0.6 if ratio <= 1.5 else 0.25)
    cut = 180 + 900 * (1 - dark) * (0.4 + 0.6 * lfo_noise(dur, 0.07, rng))
    y = sweep_bp_fast(y, cut[::512] + 40, q=0.7) * 0.6 + lp(y, 120) * 0.4
    return y.astype(np.float32)


def write_ogg(path: str, x: np.ndarray, quality: float = 0.5) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    x = np.clip(x, -1, 1).astype(np.float32)
    sf.write(path, x, SR, format="OGG", subtype="VORBIS")


def to_rate(x: np.ndarray, sr: int) -> np.ndarray:
    if sr == SR:
        return x
    return signal.resample_poly(x, sr, SR, axis=0).astype(np.float32)
