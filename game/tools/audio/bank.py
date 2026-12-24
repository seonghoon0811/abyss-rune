"""소리 목록 등록·굽기.

각 소리 id 하나 = 게임 안 사건 하나. 변형(n개)을 구워 재생할 때마다 하나를 고르고(같은 것 연달아 X) 음높이를 조금 흔든다.
결과: game/assets/audio/<id>/<i>.ogg + game/data/sound_bank.json(목록·버스·크기·위치 소리 여부).

사용: python3 -I game/tools/audio/build.py [--only 접두] [--jobs 4]
"""
from __future__ import annotations

import hashlib
import json
import os
from dataclasses import dataclass, field
from typing import Callable

import numpy as np

import dsp

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "audio")
BANK_JSON = os.path.join(ROOT, "data", "sound_bank.json")

# 분류별 목표 크기(활성 구간 RMS dB) — 믹스 기준. 게임 안 버스 크기로 다시 맞춘다.
LOUD = {
    "foot": -26, "cloth": -28, "voice": -19, "weapon": -17, "impact": -16, "skill": -16, "skill_big": -14,
    "enemy_vox": -19, "enemy_act": -18, "tell": -17, "boss": -14, "amb": -24, "emit": -24, "sweet": -25,
    "interact": -19, "ui": -22, "ui_big": -17, "music": -20, "sting": -17, "loot": -19, "rune": -19,
}


@dataclass
class Snd:
    id: str
    fn: Callable
    n: int = 3
    cat: str = "impact"
    bus: str = "SFX"          # Music · Ambience · SFX · Voice · UI
    vol: float = 0.0          # 게임 안 추가 크기(dB)
    pitch: float = 0.03       # 재생할 때 음높이 흔들기(비율)
    max: int = 4              # 동시에 울리는 최대 수
    pos: bool = True          # 위치 소리(3D)인가
    loop: bool = False
    dist: float = 30.0        # 들리는 거리(m, 3D)
    desc: str = ""
    rate: int = 48000
    norm: bool = True
    tags: list = field(default_factory=list)


REG: dict[str, Snd] = {}


def snd(id: str, **kw):
    def deco(fn):
        REG[id] = Snd(id=id, fn=fn, **kw)
        return fn
    return deco


def seed_of(sid: str, i: int) -> int:
    return int(hashlib.md5(f"{sid}#{i}".encode()).hexdigest()[:8], 16)


def _trim_end(x: np.ndarray, thr_db: float) -> np.ndarray:
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    k = np.nonzero(a > a.max() * 10 ** (thr_db / 20))[0]
    return x[: k[-1] + 1] if len(k) else x


def render_one(s: Snd, i: int) -> str:
    rng = np.random.default_rng(seed_of(s.id, i))
    x = s.fn(rng, i)
    x = np.asarray(x, dtype=np.float32)
    if x.ndim == 2 and s.pos:
        x = x.mean(axis=1)        # 위치 소리는 모노(엔진이 자리로 좌우를 정함)
    if s.norm:
        x = dsp.loud_norm(x, LOUD.get(s.cat, -18), -1.6)
    if not s.loop:
        # 「timed」: 판정 박자에 맞춘 소리(보스 기술 등) — 앞의 조용한 데를 깎으면 박자가 어긋나므로 뒤만 깎는다
        x = dsp.fade(dsp.trim(x, -60) if "timed" not in s.tags else _trim_end(x, -60), 0.001, 0.03)
    else:
        x = loop_seam(x)
    if s.rate != dsp.SR:
        x = dsp.to_rate(x, s.rate)
    path = os.path.join(OUT_DIR, s.id, f"{i}.ogg")
    write_ogg(path, x, s.rate, 6 if s.loop or s.bus == "Music" else 5)
    return os.path.relpath(path, ROOT)


def write_ogg(path: str, x: np.ndarray, rate: int, q: int = 5) -> None:
    """ffmpeg(libvorbis)로 OGG를 쓴다 — libsndfile의 vorbis 쓰기는 긴 스테레오에서 죽는 일이 있어 쓰지 않는다."""
    import subprocess
    import tempfile
    import soundfile as sf
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as t:
        tmp = t.name
    try:
        sf.write(tmp, np.clip(x, -1, 1), rate, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q), path], check=True)
    finally:
        os.unlink(tmp)


def loop_seam(x: np.ndarray, xf: float = 1.5) -> np.ndarray:
    """끝 xf초를 처음에 겹쳐 녹여 이음매 없는 반복으로(길이는 xf만큼 줄어듦)."""
    n = dsp.sec(xf)
    if len(x) < n * 3:
        return x
    head, body, tail = x[:n], x[n:-n], x[-n:]
    r = np.linspace(0, 1, n, dtype=np.float32)
    r = np.sqrt(r) if x.ndim == 1 else np.sqrt(r)[:, None]
    seam = tail * np.sqrt(1 - r ** 2) + head * r
    # 앞쪽: 꼬리→머리로 녹은 부분이 처음에 오고, 그다음 몸통
    return np.concatenate([seam, body]).astype(np.float32)


def bank_entry(s: Snd, files: list[str]) -> dict:
    return {"files": ["res://" + f.replace(os.sep, "/") for f in files], "bus": s.bus, "vol": s.vol,
            "pitch": s.pitch, "max": s.max, "pos": s.pos, "loop": s.loop, "dist": s.dist, "cat": s.cat,
            "desc": s.desc}
