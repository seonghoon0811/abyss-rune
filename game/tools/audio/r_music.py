"""배경음 — 곳마다 다른 곡(끊김 없는 반복) + 짧은 알림 곡.

악기(g1.3.467부터 전부 실제 녹음): 피아노·나일론 기타(Meta CC0) + 현악 합주·콘트라베이스·호른·트롬본·튜바·목관·팀파니·큰북(VSCO 2 CE, CC0, orch.py)
+ 손북·태고·흔들개(Freesound CC0). 합성은 쓰지 않는다(성훈 님 12-23 「너무 인위적」).
조성: 룬 동기(D–A–C–D)를 모든 곡이 나눠 가짐. 지상은 D 에올리안, 지하는 D 프리지안(E♭), 작은 심연은 음이 반음씩 어긋남.
분위기 대조(바이블·아트 규칙): 잿빛 세계 = 낮고 성긴 소리, 빛 = 맑은 높은 음 몇 개. 영웅 행진·밝은 장조 없음.
야영지는 유일하게 따뜻함(모닥불 곁 외줄 기타 — v2 팩 결정 「빛 단계마다 악기가 늘어남」의 1단계).
"""
from __future__ import annotations

import os
import re
from functools import lru_cache

import numpy as np

import dsp
import kit
import orch
from bank import snd
from dsp import SR, bp, env_exp, env_points, hp, lp, mix, noise, osc, sec, to_stereo

NOTE = {"C": 0, "Cs": 1, "D": 2, "Ds": 3, "E": 4, "F": 5, "Fs": 6, "G": 7, "Gs": 8, "A": 9, "As": 10, "B": 11}


def midi_of(name: str) -> int:
    m = re.match(r"([A-G]s?)(\d)", name)
    return 12 * (int(m.group(2)) + 1) + NOTE[m.group(1)]


@lru_cache(maxsize=None)
def _piano_map():
    out = {}
    for n in dsp.names("INSPiano_Vel"):
        m = re.match(r"INSPiano_Vel(\d+)_([A-G]s?\d)_", n)
        if m:
            out[(int(m.group(1)), midi_of(m.group(2)))] = n
    return out


@lru_cache(maxsize=None)
def _guitar_map():
    out = {}
    for n in dsp.names("INSGuitarNylon_"):
        m = re.match(r"INSGuitarNylon_String\w+_Vel(\d+)(\w+?)_([A-G]s?\d)_", n)
        if m:
            out.setdefault((int(m.group(1)), midi_of(m.group(3))), n)
    return out


@lru_cache(maxsize=512)
def _sample(kind: str, vel: int, midi: int) -> np.ndarray:
    mp = _piano_map() if kind == "piano" else _guitar_map()
    keys = [k for k in mp if k[0] == vel] or list(mp)
    best = min(keys, key=lambda k: abs(k[1] - midi))
    x = dsp._load(mp[best]).copy()
    if best[1] != midi:
        x = dsp.resample_pitch(x, midi - best[1])
    return x


def piano(midi: int, vel: float, dur: float, rng) -> np.ndarray:
    v = int(np.clip(round(1 + vel * 3), 1, 4))
    x = _sample("piano", v, midi)
    n = min(len(x), sec(dur + 1.5))   # 페달: 다음 음까지 + 여운
    y = x[:n].copy()
    y[-sec(0.4):] *= np.linspace(1, 0, sec(0.4)) ** 2 if n > sec(0.4) else 1
    return y * (0.4 + 0.6 * vel)


def guitar(midi: int, vel: float, dur: float, rng) -> np.ndarray:
    v = 1 if vel < 0.5 else 2
    x = _sample("guitar", v, midi)
    n = min(len(x), sec(dur + 2.0))
    y = x[:n].copy()
    if n > sec(0.3):
        y[-sec(0.3):] *= np.linspace(1, 0, sec(0.3))
    return y * (0.5 + 0.5 * vel)


def strings(freqs, dur: float, rng, bright: float = 0.5, attack: float = 1.2, vib: float = 0.004) -> np.ndarray:
    """현악 합주 — 실제 녹음(VSCO 2 CE: 바이올린·비올라·첼로 합주, 콘트라베이스). g1.3.467 전에는 톱니파 합성이었다.
    짧고 빠른 음(attack < 0.05, 0.6초 아래) = 스피카토, vib = 0이면 떨림(트레몰로) 합주."""
    short = attack < 0.05 and dur < 0.6
    kind = "S" if short else ("T" if vib == 0.0 and dur > 1.0 else "")
    y = np.zeros(sec(dur + (0.3 if short else 0.8)), dtype=np.float32)
    for f in np.atleast_1d(freqs):
        inst = orch.string_inst(float(f), kind)
        if not orch.has(inst):
            inst = orch.string_inst(float(f), "")
        x = orch.note(inst, float(f), dur, rng, vel=3 if bright > 0.55 else 2, attack=0.0 if short else min(attack, dur * 0.5),
                      release=0.3 if short else 0.8)
        n = min(len(y), len(x))
        y[:n] += x[:n] * 0.5
    y = lp(y, 2500 + 6000 * bright)
    return y.astype(np.float32)


def choir(freqs, dur: float, rng, vowel: str = "ah", attack: float = 1.5) -> np.ndarray:
    """(옛 이름 유지) 말 없는 「합창 결」 자리 — 합성 대신 실제 녹음 호른(여리게) + 목관(클라리넷·바순·플루트)을 겹친 긴 화음.
    ah = 호른 + 트롬본(어둡고 넓게), oh = 호른 + 클라리넷, oo = 플루트·클라리넷(가늘고 멀게)."""
    y = np.zeros(sec(dur + 1.0), dtype=np.float32)
    for f in np.atleast_1d(freqs):
        f = float(f)
        if vowel == "oo":
            layers = [("fl" if f > 260 else "cla", 0.45), ("cla" if f > 150 else "bsn", 0.3)]
        elif vowel == "oh":
            layers = [("hn", 0.4), ("cla" if f > 150 else "bsn", 0.35)]
        else:
            layers = [("hn", 0.45), ("tbn" if f < 400 else "hn", 0.3)]
        for inst, g in layers:
            if not orch.has(inst):
                continue
            x = orch.note(inst, f, dur, rng, vel=1, attack=min(attack, dur * 0.5), release=1.0)
            n = min(len(y), len(x))
            y[:n] += x[:n] * g
    return lp(y, 5000).astype(np.float32)


def bass(f: float, dur: float, rng, cut: float = 300) -> np.ndarray:
    """낮은 바탕음 — 실제 콘트라베이스(아주 낮으면 튜바를 여리게 겹침)."""
    x = orch.note("cb", float(f) if f >= 41 else float(f) * 2, dur, rng, vel=2, attack=0.3, release=0.6)
    if f < 70 and orch.has("tuba"):
        t = orch.note("tuba", float(f) * (2 if f < 29 else 1), dur, rng, vel=1, attack=0.4, release=0.6) * 0.35
        n = min(len(x), len(t))
        x = x.copy()
        x[:n] += t[:n]
    return lp(x, max(cut * 3, 600))


def drum(kind: str, rng) -> np.ndarray:
    """북 — 전부 실제 녹음: boom(큰북·태고) · tom(팀파니) · frame(손북) · metal(모루·쇠 브레이크 드럼) · shaker(마른 씨앗 흔들개)."""
    def fs(pre, semis=0.0, maxlen=3.0):
        try:
            x = kit.seg(pre, rng, -34, 0.05, maxlen)
        except (KeyError, IndexError):
            return None
        return dsp.resample_pitch(x, semis) if semis else x
    if kind == "boom":
        x = fs("FStaiko_", rng.uniform(-3, -1), 2.0) if rng.random() < 0.5 else None
        return x if x is not None else orch.hit("bd", rng, rng.uniform(-2, 0), 2.5) * 1.2
    if kind == "tom":
        return orch.hit("timp", rng, rng.uniform(-1, 1), 1.5)
    if kind == "frame":
        x = fs("FSframe_drum_", rng.uniform(-1, 1), 0.6)
        return (x * 0.8) if x is not None else orch.hit("bd", rng, 5, 0.5) * 0.5
    if kind == "metal":
        return orch.hit("anvil" if rng.random() < 0.5 else "brake", rng, -5, 1.5) * 0.6
    if kind == "shaker":
        x = fs("FSshaker_", 0, 0.3)
        return (x * 0.5) if x is not None else hp(noise(0.12, rng), 4000) * 0.1
    raise ValueError(kind)


def brass_snarl(rng, dur: float = 1.2, semis: float = 0.0) -> np.ndarray:
    """적 쪽 금관(곡 안의 위협): 트롬본·튜바 실제 녹음이 반음 부딪는 화음으로 부풀었다 끊김(전엔 합성 으르렁)."""
    f = dsp.mtof(50 + semis)
    y = np.zeros(sec(dur + 0.5), np.float32)
    for inst, ff, g in (("tbn", f, 0.5), ("tbn", f * 2 ** (1 / 12), 0.35), ("tuba", f / 2, 0.5)):
        if orch.has(inst):
            x = orch.note(inst, ff, dur, rng, vel=3, attack=dur * 0.6, release=0.15)
            n = min(len(y), len(x))
            y[:n] += x[:n] * g
    return y


class Track:
    """곡 하나(스테레오). add(소리, 초, 크기, 좌우)."""

    def __init__(self, dur: float):
        self.dur = dur
        self.y = np.zeros((sec(dur) + sec(8), 2), dtype=np.float32)

    def add(self, x, at: float, g: float = 1.0, pan: float = 0.0):
        if x.ndim == 1:
            x = np.stack([x * (1 - pan) * 0.75, x * (1 + pan) * 0.75], axis=1)
        s = sec(at)
        e = min(len(self.y), s + len(x))
        if e > s:
            self.y[s:e] += x[: e - s] * g

    def wrap(self) -> np.ndarray:
        """곡 끝을 넘친 여운을 처음에 겹쳐(반복 이음매에서 끊기지 않게) dur 길이로."""
        n = sec(self.dur)
        out = self.y[:n].copy()
        tail = self.y[n:]
        k = min(len(tail), n)
        out[:k] += tail[:k]
        return out


def humanize(t: float, rng, amt: float = 0.012) -> float:
    return max(0.0, t + rng.normal(0, amt))


def deg(scale: list[int], root: int, d: int) -> int:
    """음계 단계 → MIDI(d는 0부터, 옥타브 넘어감)."""
    o, k = divmod(d, len(scale))
    return root + 12 * o + scale[k]


AEOL = [0, 2, 3, 5, 7, 8, 10]   # D 에올리안
PHRY = [0, 1, 3, 5, 7, 8, 10]   # D 프리지안
PENTA = [0, 3, 5, 7, 10]
RUNE = [62, 69, 72, 74]          # 룬 동기 D–A–C–D

# 화음 진행(근음 MIDI, 음계 단계들)
PROG_FIELD = [(38, [0, 3, 7]), (34, [0, 4, 7]), (41, [0, 4, 7]), (36, [0, 4, 7])]          # Dm–B♭–F–C
PROG_DARK = [(38, [0, 3, 7]), (39, [0, 4, 7]), (38, [0, 3, 7]), (36, [0, 3, 7])]           # Dm–E♭–Dm–Cm(프리지안)
PROG_CAMP = [(38, [0, 3, 7, 10]), (34, [0, 4, 7, 11]), (43, [0, 3, 7]), (45, [0, 3, 7])]   # Dm7–B♭maj7–Gm–Am


def mtof(m):
    return dsp.mtof(m)


def finish(tr: Track, space: str, wet: float, lpf: float | None = None, loop: bool = True) -> np.ndarray:
    if not loop:
        y = dsp.reverb(dsp.trim(tr.y, -70), space, wet)
        return lp(y, lpf) if lpf else y
    y = tr.wrap()
    y = dsp.reverb(y, space, wet)
    y = y[: sec(tr.dur) + sec(4)]
    # 여운을 처음으로 다시 접음
    n = sec(tr.dur)
    out = y[:n].copy()
    out[: len(y) - n] += y[n:]
    if lpf:
        out = lp(out, lpf)
    return out


# ================================================================== 곡

def m_title(rng) -> np.ndarray:
    """제목: 룬 동기를 낮은 피아노가 천천히, 현이 밑을 받치고 마지막에 합창 결."""
    bpm, bars = 60, 24
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    for b in range(bars):
        root, ch = PROG_FIELD[(b // 2) % 4]
        t0 = b * 4 * beat
        if b % 2 == 0:
            tr.add(strings([mtof(root + 12 + c) for c in ch], 8 * beat + 1, rng, 0.35, 2.5), t0, 0.5)
            tr.add(bass(mtof(root), 8 * beat, rng), t0, 0.5)
        # 피아노: 룬 동기(두 마디에 한 번), 나머지는 성긴 화음 음
        if b % 4 == 0:
            for k, m in enumerate(RUNE):
                tr.add(piano(m - 12 + (12 if b >= 12 else 0), 0.45, beat * 2, rng), humanize(t0 + k * beat, rng), 0.9, -0.2)
        else:
            for k in range(2):
                m = root + 24 + ch[int(rng.integers(len(ch)))]
                tr.add(piano(m, 0.3 + 0.15 * rng.random(), beat * 2, rng), humanize(t0 + k * 2 * beat + beat * 0.5, rng), 0.7, 0.2)
        if b >= 16 and b % 2 == 0:
            tr.add(choir([mtof(root + 24 + c) for c in ch[:2]], 8 * beat, rng, "oh"), t0, 0.35)
        if b % 4 == 0:
            tr.add(drum("boom", rng), t0, 0.4)
    return finish(tr, "hall", 0.45)


def m_camp(rng) -> np.ndarray:
    """잿불 야영지: 모닥불 곁 나일론 기타 아르페지오(느슨하게) + 아주 옅은 현. 따뜻하지만 쓸쓸."""
    bpm, bars = 72, 32
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    pattern = [0, 2, 1, 3, 2, 1]   # 화음 안 음 순서(6/8 느낌으로 흘림)
    for b in range(bars):
        root, ch = PROG_CAMP[(b // 2) % 4]
        t0 = b * 4 * beat
        notes = [root + 12 + c for c in ch] + [root + 24 + ch[0]]
        for k, p in enumerate(pattern):
            if rng.random() < 0.12 and k > 0:
                continue   # 가끔 한 음 쉼(사람이 치는 느슨함)
            m = notes[p % len(notes)]
            tr.add(guitar(m, 0.35 + 0.25 * rng.random(), beat * 1.2, rng), humanize(t0 + k * (4 * beat / 6), rng, 0.018), 0.8,
                   rng.uniform(-0.3, 0.3))
        if b % 2 == 0:
            tr.add(guitar(root, 0.6, beat * 4, rng), humanize(t0, rng), 0.6, 0)   # 낮은 근음
        if b % 8 == 4:
            # 가끔 위에서 짧은 선율(5음계)
            for k in range(3):
                m = deg(PENTA, 62, int(rng.integers(0, 6)))
                tr.add(guitar(m + 12, 0.5, beat * 2, rng), humanize(t0 + k * beat * 1.3, rng), 0.6, 0.35)
        if b >= 8 and b % 4 == 0:
            tr.add(strings([mtof(root + 12), mtof(root + 19)], 16 * beat, rng, 0.25, 4.0), t0, 0.18)
    return finish(tr, "camp", 0.3)


def m_field(rng, dark: float = 0.0) -> np.ndarray:
    """잿빛 들판: 성긴 낮은 피아노 + 긴 현 지속음 + 바람 같은 합창 결. dark가 크면 더 낮고 불안하게."""
    bpm, bars = 54, 24
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    prog = PROG_FIELD if dark < 0.5 else PROG_DARK
    for b in range(bars):
        root, ch = prog[(b // 3) % 4]
        t0 = b * 4 * beat
        if b % 3 == 0:
            tr.add(strings([mtof(root + 12), mtof(root + 12 + ch[1]), mtof(root + 19)], 12 * beat + 1, rng, 0.25 - 0.1 * dark, 3.0), t0, 0.45)
            tr.add(bass(mtof(root - 12 * dark), 12 * beat, rng, 220), t0, 0.35)
        # 피아노: 한 마디에 0~2음, 높은 음은 아주 가끔(빛 한 방울)
        for k in range(int(rng.integers(0, 3))):
            m = root + 12 + ch[int(rng.integers(len(ch)))] + (12 if rng.random() < 0.4 else 0)
            tr.add(piano(m, 0.25 + 0.2 * rng.random(), beat * 3, rng), humanize(t0 + rng.uniform(0, 3.5) * beat, rng), 0.75, rng.uniform(-0.4, 0.4))
        if b % 6 == 5:
            for k, m in enumerate(RUNE):
                tr.add(piano(m + 12, 0.25, beat * 2, rng), humanize(t0 + k * beat * 0.75, rng), 0.45, 0.3)
        if b % 6 == 3:
            tr.add(choir([mtof(root + 24)], 8 * beat, rng, "oo", 3.0), t0, 0.22)
    return finish(tr, "hall", 0.5, 7000)


def m_crypt(rng) -> np.ndarray:
    """잊힌 지하 묘소: 낮은 합창 결 + 먼 피아노 덩이(낮은 음 뭉치) + 프리지안 반음."""
    bpm, bars = 48, 20
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    for b in range(bars):
        t0 = b * 4 * beat
        root = [38, 39, 38, 36][(b // 4) % 4]
        if b % 4 == 0:
            tr.add(choir([mtof(root), mtof(root + 7)], 16 * beat, rng, "oo", 4.0), t0, 0.5)
            tr.add(bass(mtof(root - 12), 16 * beat, rng, 150), t0, 0.4)
        if rng.random() < 0.6:
            cl = [root + 12, root + 13, root + 19] if rng.random() < 0.5 else [root + 12, root + 15]
            for m in cl:
                tr.add(piano(m, 0.3, beat * 4, rng), humanize(t0 + 1.5 * beat, rng, 0.02), 0.5, -0.3)
        if b % 5 == 2:
            tr.add(piano(deg(PHRY, 74, int(rng.integers(0, 5))), 0.2, beat * 4, rng), t0 + 2.5 * beat, 0.35, 0.4)
        if b % 4 == 3:
            tr.add(drum("boom", rng), t0, 0.3)
    return finish(tr, "crypt", 0.6, 5000)


def m_mine(rng) -> np.ndarray:
    """무너진 룬 광산: 고대 도관 맥동이 박자(느린 쇠 두드림) + 낮은 현 + 먼 곡괭이 같은 쇠."""
    bpm, bars = 66, 24
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    for b in range(bars):
        t0 = b * 4 * beat
        root = [38, 36, 34, 36][(b // 4) % 4]
        if b % 4 == 0:
            tr.add(strings([mtof(root), mtof(root + 7)], 16 * beat + 1, rng, 0.2, 3.0), t0, 0.45)
            tr.add(to_stereo(kit.ancient_hum(16 * beat, rng, mtof(root - 12), bpm / 60 / 2)), t0, 0.25)
        for k in (0, 2.5):
            tr.add(drum("tom", rng), humanize(t0 + k * beat, rng, 0.01), 0.35)
        if rng.random() < 0.4:
            tr.add(drum("metal", rng), t0 + rng.choice([1.0, 3.0]) * beat, 0.18, rng.uniform(-0.6, 0.6))
        if b % 6 == 5:
            for k, m in enumerate(RUNE):
                tr.add(piano(m, 0.22, beat * 2, rng), humanize(t0 + k * beat, rng), 0.35, 0.3)
    return finish(tr, "mine", 0.5, 6000)


def m_foundry(rng) -> np.ndarray:
    """가라앉은 룬 공방: 고대 기관의 7박 맥동(쇠·저음) + 유리 같은 높은 화음 + 넓은 공간."""
    bpm, bars = 84, 24
    beat = 60 / bpm
    tr = Track(bars * 3.5 * beat)
    for b in range(bars):
        t0 = b * 3.5 * beat
        root = [38, 38, 36, 39][(b // 4) % 4]
        for k, (dk, g) in enumerate((("boom", 0.4), ("tom", 0.25), ("tom", 0.2), ("metal", 0.12))):
            if k == 3 and rng.random() < 0.5:
                continue
            tr.add(drum(dk, rng), t0 + [0, 1.0, 2.0, 2.5][k] * beat, g, [0, -0.3, 0.3, 0.5][k])
        if b % 4 == 0:
            tr.add(bass(mtof(root), 14 * beat, rng, 200), t0, 0.45)
            tr.add(to_stereo(kit.glass_hum(14 * beat, rng, mtof(root + 36), 0.3) * env_points(14 * beat, [(0, 0), (3, 1), (14 * beat, 0)])), t0, 0.1)
            tr.add(strings([mtof(root + 12), mtof(root + 19), mtof(root + 24)], 14 * beat, rng, 0.45, 3.0), t0, 0.3)
        if b % 8 == 6:
            for k, m in enumerate(RUNE):
                tr.add(piano(m + 12, 0.3, beat * 2, rng), humanize(t0 + k * beat * 0.5, rng), 0.35, -0.3)
    return finish(tr, "foundry", 0.5)


def m_rift(rng, crystal: bool = False) -> np.ndarray:
    """작은 심연: 반음씩 어긋난 지속음 + 거꾸로 감긴 피아노 + (결정 균열) 유리 화음."""
    dur = 72.0
    tr = Track(dur)
    roots = [37.5, 38.0, 36.7] if not crystal else [38.0, 38.5]
    for k in range(6):
        t0 = k * 12.0
        r = roots[k % len(roots)]
        tr.add(choir([mtof(r), mtof(r + 6.5)], 14.0, rng, "oo", 5.0), t0, 0.45)
        tr.add(bass(mtof(r - 12), 13.0, rng, 120), t0, 0.35)
        for j in range(3):
            m = int(rng.choice([62, 63, 68, 69, 74, 75]))
            p = piano(m, 0.4, 3.0, rng)[::-1].copy()   # 거꾸로 — 소리가 빨려듦
            tr.add(p, t0 + rng.uniform(1, 10), 0.35, rng.uniform(-0.6, 0.6))
        if crystal:
            tr.add(to_stereo(kit.glass_hum(10.0, rng, mtof(int(rng.choice([86, 87, 93]))), rng.uniform(0.2, 1.0))
                             * env_points(10.0, [(0, 0), (4, 1), (10, 0)])), t0 + 1, 0.12)
    return finish(tr, "rift", 0.6, 6000)


def m_boss(rng) -> np.ndarray:
    """보스·네임드 싸움: 큰북·손북 되풀이 + 낮은 현 리프(프리지안) + 적 예고 음색 금관 + 합창."""
    bpm, bars = 132, 32
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    riff = [0, 0, 1, 0, 3, 0, 1, -2]   # 프리지안 반음 리프(8분)
    for b in range(bars):
        t0 = b * 4 * beat
        root = [38, 38, 39, 36][(b // 4) % 4]
        # 북: 쿵 . 쿵쿵 . / 손북 8분
        for k, at in enumerate((0, 1.5, 2.0, 3.0)):
            tr.add(drum("boom" if k != 2 else "tom", rng), humanize(t0 + at * beat, rng, 0.005), 0.45 if k == 0 else 0.3)
        for k in range(8):
            if rng.random() < 0.85:
                tr.add(drum("frame", rng), humanize(t0 + k * beat / 2, rng, 0.006), 0.12 + 0.06 * (k % 2 == 0), 0.3)
        # 현 리프
        for k, d in enumerate(riff):
            f = mtof(root + 12 + d)
            tr.add(strings([f, f * 2], beat * 0.48, rng, 0.6, 0.02, 0.0) * 1.4, t0 + k * beat / 2, 0.35, -0.2)
        if b % 4 == 0:
            tr.add(bass(mtof(root - 12), 16 * beat, rng, 260), t0, 0.5)
            tr.add(choir([mtof(root + 12), mtof(root + 19)], 16 * beat, rng, "ah", 1.0), t0, 0.3)
        if b % 8 == 7:
            tr.add(brass_snarl(rng, 1.4, root - 38 - 2), t0 + 2 * beat, 0.5)   # 적 쪽 금관
        if b % 8 == 4:
            tr.add(drum("metal", rng), t0, 0.3)
    return finish(tr, "hall", 0.3)


def m_boss_named(rng) -> np.ndarray:
    """네임드(우두머리) 싸움: 짧고 날 선 — 손북·톰 16분 + 낮은 현 스타카토 + 금관 예고. 합창 없음(보스보다 작게)."""
    bpm, bars = 120, 24
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    riff = [0, 0, 3, 0, 1, 0, 5, 3]
    for b in range(bars):
        t0 = b * 4 * beat
        root = [38, 41, 39, 36][(b // 4) % 4]
        for k in range(16):
            if k % 4 == 0:
                tr.add(drum("tom", rng), humanize(t0 + k * beat / 4, rng, 0.004), 0.32)
            elif rng.random() < 0.55:
                tr.add(drum("frame", rng), humanize(t0 + k * beat / 4, rng, 0.004), 0.08 + 0.05 * (k % 2 == 0), rng.uniform(-0.3, 0.3))
        for k, d in enumerate(riff):
            f = mtof(root + d)
            tr.add(strings([f, f * 2], beat * 0.3, rng, 0.5, 0.01, 0.0) * 1.5, t0 + k * beat / 2, 0.32, -0.25)
        if b % 4 == 0:
            tr.add(bass(mtof(root - 12), 16 * beat, rng, 220), t0, 0.45)
        if b % 8 == 6:
            tr.add(brass_snarl(rng, 1.0, root - 38), t0 + 2 * beat, 0.4)
    return finish(tr, "hall", 0.25)


def m_boss_great(rng) -> np.ndarray:
    """막 끝 보스: 느리고 무거운 — 큰북 둘이 엇박으로 + 낮은 합창 + 현 옥타브 + 룬 동기를 금관처럼 크게(D 프리지안 장3도)."""
    bpm, bars = 92, 32
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    prog = [38, 39, 38, 34, 38, 39, 41, 37]
    for b in range(bars):
        t0 = b * 4 * beat
        root = prog[(b // 2) % 8]
        for at, g in ((0, 0.6), (0.75, 0.3), (2.0, 0.5), (3.5, 0.3)):
            tr.add(drum("boom", rng), humanize(t0 + at * beat, rng, 0.006), g)
        for k in range(4):
            tr.add(drum("tom", rng), humanize(t0 + (k + 0.5) * beat, rng, 0.006), 0.14, 0.4)
        if b % 2 == 0:
            tr.add(choir([mtof(root), mtof(root + 7), mtof(root + 12)], 8 * beat, rng, "ah", 0.8), t0, 0.42)
            tr.add(strings([mtof(root + 12), mtof(root + 16), mtof(root + 24)], 8 * beat, rng, 0.55, 0.4), t0, 0.32)
            tr.add(bass(mtof(root - 12), 8 * beat, rng, 200), t0, 0.55)
        if b % 8 == 4:
            for k, m in enumerate(RUNE):
                tr.add(strings([mtof(m), mtof(m - 12)], beat * 1.4, rng, 0.8, 0.05), t0 + k * beat, 0.4, 0.15)
        if b % 4 == 3:
            tr.add(drum("metal", rng), t0 + 3 * beat, 0.35)
    return finish(tr, "hall", 0.38)


def m_boss_p2(rng) -> np.ndarray:
    """보스 2단계(체력이 꺾인 뒤): 같은 프리지안 리프를 더 빠르고 빽빽하게 — 큰북 8분 + 현 떨림 + 높은 합창 + 쇠 두드림."""
    bpm, bars = 148, 32
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    riff = [0, 1, 0, 3, 0, 1, 5, 3]
    for b in range(bars):
        t0 = b * 4 * beat
        root = [38, 39, 41, 39][(b // 4) % 4]
        for k in range(8):
            tr.add(drum("boom" if k % 2 == 0 else "tom", rng), humanize(t0 + k * beat / 2, rng, 0.004), 0.38 if k % 4 == 0 else 0.2)
        for k in range(16):
            if rng.random() < 0.7:
                tr.add(drum("frame", rng), humanize(t0 + k * beat / 4, rng, 0.004), 0.07, rng.uniform(-0.4, 0.4))
        for k, d in enumerate(riff):
            f = mtof(root + 12 + d)
            tr.add(strings([f, f * 2], beat * 0.45, rng, 0.7, 0.01, 0.012) * 1.4, t0 + k * beat / 2, 0.36, -0.2)
        if b % 4 == 0:
            tr.add(bass(mtof(root - 12), 16 * beat, rng, 300), t0, 0.5)
            tr.add(choir([mtof(root + 19), mtof(root + 24)], 16 * beat, rng, "ah", 0.6), t0, 0.3)
        if b % 2 == 1:
            tr.add(drum("metal", rng), t0 + 3.5 * beat, 0.22)
        if b % 8 == 7:
            tr.add(brass_snarl(rng, 1.4, root - 38), t0 + 2 * beat, 0.5)
    return finish(tr, "hall", 0.28)


def m_boss_rift(rng) -> np.ndarray:
    """균열·대심연 쪽 보스: 결정 울림(유리 노래) + 속삭이는 합창 + 낮은 맥동 북 — 사람 쪽 악기는 줄이고 낯설게."""
    bpm, bars = 110, 28
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    for b in range(bars):
        t0 = b * 4 * beat
        root = [38, 39, 44, 39][(b // 4) % 4]
        for at in (0, 1.5, 2.5):
            tr.add(drum("boom", rng), humanize(t0 + at * beat, rng, 0.006), 0.36 if at == 0 else 0.22)
        for k in range(8):
            if rng.random() < 0.6:
                tr.add(drum("shaker", rng), humanize(t0 + k * beat / 2, rng, 0.006), 0.5, rng.uniform(-0.6, 0.6))
        if b % 4 == 0:
            tr.add(choir([mtof(root + 12), mtof(root + 18)], 16 * beat, rng, "oo", 2.0), t0, 0.32)
            tr.add(bass(mtof(root - 12), 16 * beat, rng, 180), t0, 0.5)
        if b % 2 == 0:
            tr.add(kit.shard_tinkle(rng, 1.6, 6) * 0.5, t0 + rng.uniform(0, 2) * beat, 0.5, rng.uniform(-0.5, 0.5))
        for k in range(4):
            m = root + 24 + [0, 1, 6, 7][(b + k) % 4]
            tr.add(piano(m, 0.22, beat * 1.5, rng), humanize(t0 + k * beat, rng), 0.3, 0.35)
        if b % 8 == 7:
            tr.add(brass_snarl(rng, 1.2, root - 38 + 1), t0 + 2 * beat, 0.45)
    return finish(tr, "rift", 0.45)


def m_fight(rng, deep: bool = False) -> np.ndarray:
    """보통 싸움(무리에 붙었을 때만, 끝나면 꺼짐): 낮은 맥동 현 8분 + 톰 + 손북. 들판 = D 에올리안, 지하(deep) = 프리지안·더 어둡게."""
    bpm, bars = 104 if not deep else 96, 24
    beat = 60 / bpm
    tr = Track(bars * 4 * beat)
    prog = PROG_FIELD if not deep else PROG_DARK
    for b in range(bars):
        t0 = b * 4 * beat
        root, ch = prog[(b // 2) % 4]
        for k in range(8):
            f = mtof(root + 12 + (ch[1] if k in (3, 7) else 0))
            tr.add(strings([f], beat * 0.42, rng, 0.35, 0.02, 0.0) * 1.3, humanize(t0 + k * beat / 2, rng, 0.004), 0.26, -0.15)
        for at, g in ((0, 0.3), (1.5, 0.18), (2.0, 0.25), (3.0, 0.18)):
            tr.add(drum("tom", rng), humanize(t0 + at * beat, rng, 0.005), g)
        for k in range(8):
            if rng.random() < 0.5:
                tr.add(drum("frame", rng), humanize(t0 + k * beat / 2, rng, 0.006), 0.07, 0.3)
        if b % 2 == 0:
            tr.add(bass(mtof(root - 12 * deep), 8 * beat, rng, 200), t0, 0.4)
        if b % 4 == 3:
            tr.add(drum("boom", rng), t0, 0.35)
        if b % 8 == 6:
            tr.add(strings([mtof(root + 24 + ch[2])], 6 * beat, rng, 0.3, 1.0), t0, 0.15, 0.3)
    return finish(tr, "hall" if not deep else "crypt", 0.3 if not deep else 0.4)


def m_abyss_edge(rng) -> np.ndarray:
    """대심연 가장자리: 아주 낮은 합창 + 먼 북 한 번 + 룬 동기가 깨져서(어긋나게)."""
    dur = 64.0
    tr = Track(dur)
    for k in range(4):
        t0 = k * 16.0
        tr.add(choir([mtof(26), mtof(33)], 18.0, rng, "oh", 6.0), t0, 0.55)
        tr.add(drum("boom", rng), t0 + 2.0, 0.35)
        for j, m in enumerate([62, 69, 71 if k % 2 else 72, 74]):
            tr.add(piano(m, 0.22, 3.0, rng), humanize(t0 + 8 + j * 1.1, rng), 0.35, 0.3)
    return finish(tr, "rift", 0.55, 5000)


TRACKS = {
    "title": (m_title, "제목·직업 고르기: 룬 동기 피아노 + 현 + 합창 결"),
    "camp": (m_camp, "잿불 야영지: 모닥불 곁 나일론 기타"),
    "field": (lambda r: m_field(r, 0.0), "잿빛 들판(야영지 둘레·밭·농가): 성긴 피아노 + 긴 현"),
    "field_dark": (lambda r: m_field(r, 1.0), "들판 깊은 곳(약탈단·성·광산 입구·발굴지): 더 낮고 불안"),
    "abyss_edge": (m_abyss_edge, "대심연 가장자리"),
    "crypt": (m_crypt, "잊힌 지하 묘소"),
    "mine": (m_mine, "무너진 룬 광산"),
    "foundry": (m_foundry, "가라앉은 룬 공방(고대 기관 7박)"),
    "rift_whisper": (lambda r: m_rift(r, False), "속삭이는 균열"),
    "rift_crystal": (lambda r: m_rift(r, True), "결정 균열"),
    "boss": (m_boss, "보스 싸움(중간 보스·던전 보스)"),
    "boss_named": (m_boss_named, "네임드(우두머리) 싸움 — 짧고 날 선"),
    "boss_great": (m_boss_great, "막 끝 보스 — 느리고 무거운 큰북·합창"),
    "boss_p2": (m_boss_p2, "보스 2단계 — 더 빠르고 빽빽하게"),
    "boss_rift": (m_boss_rift, "균열 쪽 보스 — 결정 울림·속삭이는 합창"),
    "fight": (lambda r: m_fight(r, False), "보통 싸움(들판, 무리에 붙었을 때만)"),
    "fight_deep": (lambda r: m_fight(r, True), "보통 싸움(지하·던전)"),
}

for _k, (_fn, _d) in TRACKS.items():
    def _mk(k=_k, fn=_fn, d=_d):
        snd(f"music/{k}", n=1, cat="music", bus="Music", pos=False, loop=True, max=1, desc=f"배경음 — {d}")(lambda rng, i: fn(rng))
    _mk()


# ------------------------------------------------------------------ 짧은 알림 곡

@snd("music/sting_death", n=1, cat="sting", bus="Music", pos=False, max=1, desc="쓰러짐: 낮은 피아노 덩이 + 현이 꺼짐")
def _st_death(rng, i):
    tr = Track(6.0)
    for m in (38, 45, 50, 53):
        tr.add(piano(m, 0.5, 5.0, rng), humanize(0.05, rng, 0.01), 0.7)
    tr.add(strings([mtof(50), mtof(53), mtof(57)], 5.0, rng, 0.2, 0.3), 0, 0.4)
    return finish(tr, "hall", 0.5, loop=False)


@snd("music/sting_discover", n=1, cat="sting", bus="Music", pos=False, max=1, desc="새 곳 발견·기록 조각: 룬 동기 한 번(피아노 높게)")
def _st_disc(rng, i):
    tr = Track(5.0)
    for k, m in enumerate(RUNE):
        tr.add(piano(m + 12, 0.35, 2.0, rng), humanize(k * 0.45, rng, 0.01), 0.8, 0.2)
    tr.add(strings([mtof(62), mtof(69)], 4.0, rng, 0.3, 1.0), 0, 0.25)
    return finish(tr, "hall", 0.5, loop=False)


@snd("music/sting_victory", n=1, cat="sting", bus="Music", pos=False, max=1, desc="보스·네임드 쓰러뜨림: 북 셋 + 현이 D로 풀림")
def _st_vic(rng, i):
    tr = Track(7.0)
    for k in range(3):
        tr.add(drum("boom", rng), k * 0.45, 0.6)
    tr.add(strings([mtof(50), mtof(57), mtof(62), mtof(66)], 5.5, rng, 0.45, 0.6), 1.35, 0.5)   # 마지막만 장3도(피카르디)
    tr.add(choir([mtof(62), mtof(69)], 5.5, rng, "ah", 1.0), 1.35, 0.3)
    for k, m in enumerate(RUNE):
        tr.add(piano(m + 12, 0.45, 2.5, rng), humanize(1.35 + k * 0.4, rng, 0.01), 0.7)
    return finish(tr, "hall", 0.45, loop=False)


@snd("music/sting_dungeon", n=1, cat="sting", bus="Music", pos=False, max=1, desc="지하·던전에 들어섬: 낮은 북 + 프리지안 반음 현")
def _st_dun(rng, i):
    tr = Track(6.0)
    tr.add(drum("boom", rng), 0, 0.6)
    tr.add(strings([mtof(38), mtof(39)], 5.0, rng, 0.2, 1.0), 0.1, 0.5)
    tr.add(piano(50, 0.4, 4.0, rng), 0.3, 0.5)
    tr.add(piano(51, 0.35, 4.0, rng), 1.4, 0.45)
    return finish(tr, "crypt", 0.55, loop=False)
