"""실제 악기 녹음으로 음을 내는 샘플러 (g1.3.466) — VSCO 2 CE(CC0) 녹음, fetch_vsco.py가 받아 둔 것.

전에는 r_music의 현·합창·저음이 톱니파 합성이라 「인위적」이었다(성훈 님 12-23). 여기서는 녹음된 음 가운데 가장 가까운 것을
골라 조금만 옮겨(±6반음 안) 쓰고, 녹음보다 긴 음은 지속 부분을 겹쳐 이어 붙인다.
"""
from __future__ import annotations

import json
import os
from functools import lru_cache

import numpy as np

import dsp
from dsp import SR, sec

HERE = os.path.dirname(os.path.abspath(__file__))


@lru_cache(maxsize=None)
def _notes() -> dict:
    with open(os.path.join(HERE, "vsco_notes.json")) as f:
        d = json.load(f)
    idx = dsp._index()
    out: dict[str, list] = {}
    for k, v in d.items():
        if k in idx:
            out.setdefault(v["inst"], []).append((k, float(v["f0"]), int(v["vel"])))
    return out


def has(inst: str) -> bool:
    return bool(_notes().get(inst))


def _pick(inst: str, f: float, vel: int, rng) -> tuple[str, float]:
    cands = _notes()[inst]
    pitched = [c for c in cands if c[1] > 0]
    if not pitched:
        c = cands[int(rng.integers(len(cands)))]
        return c[0], 0.0
    best = min(pitched, key=lambda c: (abs(12 * np.log2(f / c[1])), abs(c[2] - vel), rng.random()))
    return best[0], 12 * np.log2(f / best[1])


def _sustain(x: np.ndarray, n: int) -> np.ndarray:
    """녹음보다 긴 음: 가운데 지속 부분을 0.4초씩 겹쳐 이어 붙임."""
    if len(x) >= n:
        return x[:n]
    a, b = int(len(x) * 0.3), int(len(x) * 0.8)
    body = x[a:b]
    xf = min(sec(0.4), len(body) // 3)
    out = list(x[:b])
    y = np.array(out, dtype=np.float32)
    while len(y) < n:
        ramp = np.linspace(0, 1, xf, dtype=np.float32)
        tail = y[-xf:] * (1 - ramp) + body[:xf] * ramp
        y = np.concatenate([y[:-xf], tail, body[xf:]])
    return y[:n]


def note(inst: str, f: float, dur: float, rng, vel: int = 2, attack: float = 0.0, release: float = 0.6) -> np.ndarray:
    """악기 inst로 주파수 f를 dur초(뒤에 release 여운)."""
    name, semis = _pick(inst, f, vel, rng)
    x = dsp._load(name).copy()
    x = dsp.trim(x, -60)
    if abs(semis) > 0.05:
        x = dsp.resample_pitch(x, float(np.clip(semis, -7, 7)))
    n = sec(dur + release)
    y = _sustain(x, n)
    env = np.ones(len(y), np.float32)
    if attack > 0:
        k = min(len(y), sec(attack))
        env[:k] = np.linspace(0, 1, k) ** 1.5
    r = min(len(y), sec(release))
    env[-r:] *= np.linspace(1, 0, r) ** 2
    return (y * env).astype(np.float32)


def hit(inst: str, rng, semis: float = 0.0, maxlen: float = 6.0) -> np.ndarray:
    """음 높이 없는 타악기(팀파니·큰북·징·심벌·종) 한 번."""
    cands = _notes()[inst]
    c = cands[int(rng.integers(len(cands)))]
    x = dsp.trim(dsp._load(c[0]).copy(), -60)[: sec(maxlen)]
    if semis:
        x = dsp.resample_pitch(x, semis)
    return dsp.fade(x, 0.001, min(0.5, len(x) / SR * 0.3))


# 음역 → 악기(현악 합주): 콘트라베이스 < 첼로 < 비올라 < 바이올린
def string_inst(f: float, kind: str = "") -> str:
    if f < 70:
        return "cb" + kind
    if f < 190:
        return "vc" + kind
    if f < 300:
        return ("vla" + kind) if has("vla" + kind) else "vc" + kind
    return ("vln" + kind) if has("vln" + kind) else "vla" + kind
