"""게임 장면 소리를 다시 섞기 (g1.3.475) — tests/sound_scene.gd가 적은 기록(울린 소리·귀 자리)을 게임과 같은 규칙으로 섞어 wav로.

  python3 tools/audio/scene_mix.py /tmp/scene_fight.json /tmp/scene_fight.wav

섞는 규칙(SoundDirector·Godot와 같게): 소리 dB(bank vol + 크기 흔들기·겹침 줄임까지 게임이 정한 값) · 빠르기(음높이) ·
3D 소리는 귀와의 거리로 줄임(Godot 「거리 반비례」: unit_size/거리, max_distance 밖은 안 들림) · 좌우 = 귀 앞 방향 기준 ·
배경음·바탕 = 페이드 인·아웃 · 버스 크기 = BUSES 기본(음악 −5·바탕 −1(475, 옛 기록은 bus_music·bus_amb 칸)·효과 −1·목소리 −2·UI −4 dB) × 설정(음악 0.7·바탕 0.8, 전체 0.8). 잔향 버스 효과는 빠짐.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys

import numpy as np

SR = 48000
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
_cache: dict = {}


def load(path: str) -> np.ndarray:
    if path not in _cache:
        p = os.path.join(ROOT, path.replace("res://", ""))
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                             capture_output=True, check=True).stdout
        _cache[path] = np.frombuffer(raw, np.float32)
    return _cache[path]


def db(x: float) -> float:
    return 10 ** (x / 20.0)


def main(src: str, out: str) -> None:
    d = json.load(open(src, encoding="utf-8"))
    t0, t1 = float(d["t0"]), float(d["t1"])
    n = int((t1 - t0 + 1.5) * SR)
    y = np.zeros((n, 2), np.float32)
    vol = d["vol"]
    # 버스 기본 크기(SoundDirector.BUSES) × 설정 크기
    bus = {"Music": db(d.get("bus_music", -5)) * vol["music"], "Ambience": db(d.get("bus_amb", -1)) * vol["amb"], "SFX": db(-1) * vol["sfx"],
           "Voice": db(-2) * vol["voice"], "UI": db(-4)}
    ear = np.array(d["ear"], np.float64) if d["ear"] else np.zeros((1, 6))

    def ear_at(t: float):
        i = int(np.clip(np.searchsorted(ear[:, 0], t), 0, len(ear) - 1))
        return ear[i]

    def place(x: np.ndarray, t: float, g: float, pos, dist: float, unit: float):
        a = int((t - t0) * SR)
        if a >= n or g <= 0:
            return
        x = x[: n - a]
        if pos is None:
            y[a:a + len(x)] += (x * g)[:, None] * np.array([0.7071, 0.7071], np.float32)
            return
        e = ear_at(t)
        dx, dz = pos[0] - e[1], pos[2] - e[3]
        r = float(np.hypot(dx, dz) + abs(pos[1] - e[2]) * 0.3)
        if dist and r > dist:
            return
        g *= min(1.0, unit / max(r, 0.01))
        # 좌우: 귀 앞 방향(fx,fz)에 대한 옆 성분
        fx, fz = e[4], e[5]
        side = (dx * -fz + dz * fx) / max(r, 0.01)   # +면 오른쪽
        pan = float(np.clip(side, -1, 1)) * 0.8
        lg, rg = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        y[a:a + len(x), 0] += x * g * lg
        y[a:a + len(x), 1] += x * g * rg

    loops: dict = {}   # 버스 → 지금 도는 [시작 때, 파일, dB, 페이드, 시작 자리]
    segs = []
    emits: dict = {}
    for ev in d["trace"]:
        t, kind, sid, path, vdb, ps, b, pos, dist, unit = ev
        if kind == "one":
            x = load(path)
            if abs(ps - 1.0) > 0.002:
                x = np.interp(np.arange(0, len(x) - 1, ps), np.arange(len(x)), x).astype(np.float32)
            place(x, t, db(vdb) * bus.get(b, 1.0), pos, dist, unit)
        elif kind in ("loop", "stop"):
            if b in loops and loops[b] is not None:
                segs.append(loops[b] + [t, dist])   # 끝 때·끝 페이드
                loops[b] = None
            if kind == "loop":
                loops[b] = [t, path, vdb, dist, unit, b]
        elif kind == "emit":
            emits[(sid, tuple(pos))] = [t, path, vdb, pos, dist, unit]
        elif kind == "unemit":
            k = (sid, tuple(pos))
            if k in emits:
                st, p_, v_, po, di, un = emits.pop(k)
                _emit(place, p_, st, t, v_, po, di, un, bus["Ambience"], t0)
    for b, L in loops.items():
        if L is not None:
            segs.append(L + [t1 + 1.0, 1.0])
    for st, path, vdb, fade_in, start, b, en, fade_out in segs:
        x = load(path)
        L = int((en - st) * SR)
        if L <= 0:
            continue
        s0 = int(start * SR) % max(len(x), 1)
        seg = np.resize(np.roll(x, -s0), L)
        env = np.ones(L, np.float32)
        k = min(L, int(max(fade_in, 0.05) * SR))
        env[:k] = np.linspace(db(-60), 1, k) ** 0.5
        k2 = min(L, int(max(fade_out, 0.05) * SR))
        env[-k2:] *= np.linspace(1, 0, k2)
        place(seg * env, st, db(vdb) * bus.get(b, 1.0), None, 0, 0)
    for k, (st, p_, v_, po, di, un) in emits.items():
        _emit(place, p_, st, t1, v_, po, di, un, bus["Ambience"], t0)
    y *= vol["master"]
    y = _master_comp(y)
    pk = float(np.abs(y).max())
    print(f"섞음 {len(d['trace'])}개 · {t1 - t0:.1f}초 · 봉우리 {pk:.2f}(1 넘으면 게임에서도 찌그러짐)")
    import soundfile as sf
    sf.write(out, np.clip(y, -1, 1), SR)


def _master_comp(y: np.ndarray) -> np.ndarray:
    """게임 마스터 버스 압축기와 같게(문턱 −8dB·3:1·잡기 2ms·놓기 180ms), 1ms 조각으로."""
    blk = SR // 1000
    n = len(y) // blk
    lvl = np.abs(y[: n * blk]).max(axis=1).reshape(n, blk).max(axis=1)
    thr = db(-8)
    env = np.zeros(n)
    e = 0.0
    a, r = np.exp(-1 / 2.0), np.exp(-1 / 180.0)
    for i in range(n):
        e = a * e + (1 - a) * lvl[i] if lvl[i] > e else r * e + (1 - r) * lvl[i]
        env[i] = e
    g = np.where(env > thr, (thr * (env / thr) ** (1 / 3.0)) / np.maximum(env, 1e-9), 1.0)
    gs = np.repeat(g, blk)
    out = y.copy()
    out[: n * blk] *= gs[:, None]
    return out


def _emit(place, path, st, en, vdb, pos, dist, unit, busg, t0):
    x = load(path)
    L = int((en - st) * SR)
    if L <= 0:
        return
    seg = np.resize(x, L)
    # 귀가 움직이니 0.5초 조각마다 거리 다시 셈
    step = SR // 2
    for a in range(0, L, step):
        place(seg[a:a + step], st + a / SR, db(vdb) * busg, pos, dist, unit)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
