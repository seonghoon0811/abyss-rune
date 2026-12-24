"""쇠뇌 두 종(쌍석궁·대쇠뇌) 동작 틀 — 몸통·발·두 손을 따로 짜고 손은 IK로 푼다(동작 = crossbow_dual.py · crossbow_heavy.py).

손 한 칸 = (t, (x, y, z), yaw, pitch, cant)
  자리 = 두 어깨 가운데에서(m, 모델 공간 +X 왼쪽 · +Y 위 · +Z 앞) — 몸이 숙거나 내려앉으면 같이 따라간다.
  총구 방향 = yaw(° +왼쪽) · pitch(° +위). cant = 총신 둘레로 윗면을 왼쪽(+)으로 눕힘.
  쥔 자리(원점)는 무기 모델의 원점과 같다(CharacterModel._hand_frame = archery._hand_frame) — rot (0,0,0)·off 0으로 붙는다.
쏘기 = (t, "r"|"l", 세기): 총신이 뒤로 밀리며 들리고(2장면에 최고) 0.12초쯤에 가라앉으며, 어깨도 그쪽이 밀린다.
"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import archery as A  # noqa: E402
import hurt as H  # noqa: E402
import motion_forge as M  # noqa: E402

SPINE3 = ["spine_01", "spine_02", "spine_03"]
FRAME = {"r": (A.R_FWD, A.R_AXIS, A.R_FLAT, A.R_GRIP), "l": (A.BOW_FWD, A.BOW_AXIS, A.BOW_FLAT, A.BOW_GRIP)}
POLE = {"r": (-0.75, -1.0, -0.35), "l": (0.75, -1.0, -0.35)}   ## 팔꿈치 = 바깥 아래


def body(length: float, src: str = "idle", t0: float = 0.0):
    """바탕 몸: 서기의 숨결을 length초만큼(모자라면 이어 붙임)."""
    s = M.load(src)
    c = M.seg(s, t0, min(t0 + length, s.length))
    while c.length < length - 1e-3:
        c = M.cat(c, M.seg(s, 0.0, s.length), blend=0.3)
    return M.seg(c, 0.0, length)


def cv(c, keys, dim):
    return M._keys_curve(c.times, keys, dim)


def kick(t, shots, side=None, rise=0.035, fall=0.075):
    """쏘기마다의 반동 세기 곡선(0 → 세기 → 0)."""
    v = np.zeros_like(t)
    for s in shots:
        if side is None or side in s[1]:
            d = t - s[0]
            v += np.where(d < 0, 0.0, s[2] * np.minimum(d / rise + 0.45, 1.0) * np.exp(-np.maximum(d - rise, 0.0) / fall))
    return v


def dirs(yaw, pitch, cant):
    y, p, a = np.radians(yaw), np.radians(pitch), np.radians(cant)
    f = np.stack([np.sin(y) * np.cos(p), np.sin(p), np.cos(y) * np.cos(p)], -1)
    u0 = np.stack([-np.sin(y) * np.sin(p), np.cos(p), -np.cos(y) * np.sin(p)], -1)
    left = np.cross(u0, f)
    return f, u0 * np.cos(a)[:, None] + left * np.sin(a)[:, None]


def place(c, side, o, f, u, pole=None, wrist=62.0):
    """손을 풀기: 쥔 자리 o(모델 공간), 총신 f, 윗면 u."""
    lf, la, lz, grip = FRAME[side]
    R = np.stack([A._rm(f[i], u[i], lf, la, lz) for i in range(c.T)])
    w = o - np.einsum("tij,j->ti", R, grip)
    T = c.times
    c = M.reach(c, side, [(t, tuple(w[i]), 1.0) for i, t in enumerate(T)], pole=POLE[side] if pole is None else pole, keep_hand=False)
    c = M.orient(c, f"hand_{side}", lf, [(t, tuple(f[i])) for i, t in enumerate(T)], la, [(t, tuple(u[i])) for i, t in enumerate(T)])
    return H.limit_wrist(c, side, wrist) if wrist else c


def center(c):
    _, P = M.fk(c)
    return (P["upperarm_l"] + P["upperarm_r"]) / 2.0


def hands(c, r, l, shots=(), pole_r=None, pole_l=None, back=0.07, up=15.0, spin=()):
    """두 손 칸 + 반동 + 손가락에 걸어 돌리기 spin = [(t0, t1, side, 바퀴)](총신을 옆축으로 돌림 — 손목 대신 모델이 돌아야 해서 게임에서 함)."""
    ctr = center(c)
    for side, keys, pole in (("r", r, pole_r), ("l", l, pole_l)):
        if keys is None:
            continue
        v = cv(c, [(k[0], (*k[1], k[2], k[3], k[4])) for k in keys], 6)
        k = kick(c.times, shots, side)
        f, u = dirs(v[:, 3], v[:, 4] + up * k, v[:, 5])
        f0, _ = dirs(v[:, 3], v[:, 4], v[:, 5])
        pl = pole
        if pole is not None and np.ndim(pole[0]) > 0 and len(pole[0]) == 2:
            pl = cv(c, pole, 3)
        c = place(c, side, ctr + v[:, :3] - f0 * (back * k)[:, None] + np.array((0, 0.02, 0)) * k[:, None], f, u, pl)
    return fingers(c)


def fingers(c):
    c = M.copy_fingers(c, "r", M.load("gs_idle"), 0.1)
    return M.copy_fingers(c, "l", M.load("m_bow_pull"), 1.0)


def torso(c, lean=(), shots=(), head=0.6, kickback=5.0):
    """몸통: lean = [(t, (앞 숙임°, 왼쪽 돌림°, 옆 기울임°))], 쏘기마다 그쪽 어깨가 밀리고 가슴이 젖혀짐. 머리는 head만큼 되돌려 앞을 봄."""
    v = cv(c, list(lean) or [(0.0, (0, 0, 0))], 3)
    kr, kl = kick(c.times, shots, "r"), kick(c.times, shots, "l")
    v = v + np.stack([-kickback * (kr + kl), kickback * 1.3 * (kl - kr) * -1.0, 0 * kr], -1)
    T = c.times
    c = M.turn_spread(c, SPINE3, [(t, tuple(v[i])) for i, t in enumerate(T)])
    return M.turn_spread(c, ["neck_01", "Head"], [(t, tuple(-v[i] * head)) for i, t in enumerate(T)])


def feet(c, pel=None, rot=None, l=None, r=None, **kw):
    """골반·발(archery.legs): 발 칸은 처음 자리에서 옮김(m)."""
    return A.legs(c, pel=pel, rot=rot, l=l, r=r, **kw)


def whole(c, yaw=None, pitch=None, lift=None):
    """몸째 돌리기: 팔다리까지 다 푼 뒤 골반 둘레로. yaw·pitch = [(t, °)] 이어진 각(한 바퀴 넘어도 됨), lift = [(t, m)]."""
    T = c.times
    if pitch:
        v = cv(c, pitch, 1)[:, 0]
        c = M.turn(c, "pelvis", [(t, (float(v[i]), 0, 0)) for i, t in enumerate(T)])
    if yaw:
        v = cv(c, yaw, 1)[:, 0]
        c = M.turn(c, "pelvis", [(t, (0, float(v[i]), 0)) for i, t in enumerate(T)])
    if lift:
        c = M.move(c, "pelvis", [(k[0], (0.0, k[1], 0.0)) for k in lift])
    return c


def floor(c, low=0.0, only=None):
    """발볼·발목이 땅 밑으로 간 장면은 골반을 그만큼 듦."""
    _, P = M.fk(c)
    y = np.minimum(P["ball_l"][:, 1], P["ball_r"][:, 1])
    ref = float(np.minimum(P["ball_l"][0, 1], P["ball_r"][0, 1])) if low == 0.0 else low
    d = np.maximum(ref - 0.015 - y, 0.0)
    return c if d.max() <= 0 else M.move(c, "pelvis", [(t, (0.0, float(d[i]), 0.0)) for i, t in enumerate(c.times)])


def report(name, c, shots=()):
    """재기: 손목 꺾임 · 발 가장 낮은/높은 곳 · 발 가장 빠름 · 쏘는 순간 총구 방향(°)."""
    G, P = M.fk(c)
    out = []
    for s in "rl":
        fa = A._u(P[f"hand_{s}"] - P[f"lowerarm_{s}"])
        hd = M.qrot(G[f"hand_{s}"], np.repeat(np.asarray(A._u(M._rest(f"middle_01_{s}")[1]))[None], c.T, 0))
        out.append(float(np.degrees(np.arccos(np.clip(np.sum(fa * hd, -1), -1, 1))).max()))
    lo = np.minimum(P["ball_l"][:, 1], P["ball_r"][:, 1])
    v = max(float((np.linalg.norm(np.diff(P[b], axis=0), axis=1) * M.FPS).max()) for b in ("foot_l", "foot_r"))
    aim = []
    for t, s, *_ in shots:
        i = int(round(t * M.FPS))
        for q in s:
            f = M.qrot(G[f"hand_{q}"][i:i + 1], np.asarray(FRAME[q][0])[None])[0]
            aim.append(f"{q}{t:.2f}:{np.degrees(np.arctan2(f[0], f[2])):+.0f}/{np.degrees(np.arcsin(f[1])):+.0f}")
    print(f"  {name:12s} {c.length:4.2f}초 손목 R{out[0]:3.0f} L{out[1]:3.0f} · 발 {lo.min():+.2f}~{lo.max():+.2f} · 발 빠름 {v:4.1f} · {' '.join(aim)}")
