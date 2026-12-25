"""기관 홀의 이름 있는 적 둘의 뼈대와 몸(g1.3.694).

깨다 만 거상(half_giant): 돌덩이 하나에서 반만 깨어 나온 거상. 왼몸은 아직 자연석이고 오른몸은 다듬어져 있다.
  가운데 = 두 쪽이 만나는 금에 박힌 채 남은 쇠쐐기 줄 · 가슴 = 반만 새긴 큰 룬(나머지 반은 먹줄뿐이다) · 얼굴 = 한쪽 눈만 켜졌다
  아래 = 허리부터 캐낸 돌덩이 그대로. 걷지 못해 두 손으로 바닥을 짚고 제 몸을 끌고 다닌다. 밑에 끌개 쇠띠가 둘
  깨어난 거상(무쇠 짐꾼)·파수 거상(금빛 해 고리)과 멀리서도 다르다: 흰 돌과 검은 바위가 반씩이고 다리가 없다
기름칠하는 기계(grease_unit): 멈춘 기관을 혼자 돌보는 정비 기계. 기름통 몸, 미끄럼발 셋, 긴 솔팔 하나, 목이 긴 등 하나.
본 것: 채석장의 미완성 오벨리스크와 모아이 라노 라라쿠, 미켈란젤로의 「노예」, 증기 기관차의 기름 주전자, 갈색 옷장게의 걸음.
단위 = 뼈대 m(게임 크기는 balance의 scale). 앞 = Blender −Y.

  /tmp/bpy311/bin/python -I tools/assets/creature_kit.py --out assets/characters/creatures --only half_giant,grease_unit
"""
import math
import random

import numpy as np
from mathutils import Vector

import beast_kit as K
import rift_body as R
import stone_giant as S

X, Y, Z = S.X, S.Y, S.Z
PALE, PALE_LOW = (0.40, 0.385, 0.35), (0.27, 0.255, 0.23)      # 다듬은 흰 돌
ROCK = np.array((0.046, 0.045, 0.043))
IRON, RUST = (0.10, 0.10, 0.105), (0.20, 0.115, 0.07)
LIGHT = "half_light"

SH, EL, WR = (0.86, 0.02, 1.78), (1.18, 0.30, 1.08), (1.10, -0.18, 0.40)
PALM, FING, TIP = 0.30, 0.19, 0.17
SPREAD = (-0.19, 0.0, 0.19)


def _m(p, x):
    return Vector((p[0] * x, p[1], p[2]))


def bones() -> list:
    out = [("root", None, (0, 0, 0), (0, 0, 0.2)), ("base", "root", (0, 0.10, 0.02), (0, 0.10, 0.50)), ("body", "base", (0, 0.08, 0.72), (0, 0.06, 1.06)), ("chest", "body", (0, 0.06, 1.06), (0, 0.02, 1.90)),
           ("head", "chest", (0, -0.10, 1.92), (0, -0.14, 2.46))]
    for s, x in (("l", 1), ("r", -1)):
        out += [(f"arm_{s}", "chest", _m(SH, x), _m(EL, x)), (f"fore_{s}", f"arm_{s}", _m(EL, x), _m(WR, x)), (f"hand_{s}", f"fore_{s}", _m(WR, x), _m(WR, x) - Z * PALM)]
        w = _m(WR, x)
        for i, dx in enumerate(SPREAD):
            a = w + Vector((dx, 0, -PALM))
            out += [(f"f{i}a_{s}", f"hand_{s}", a, a - Z * FING), (f"f{i}b_{s}", f"f{i}a_{s}", a - Z * FING, a - Z * (FING + TIP))]
        a = w + Vector((-x * 0.27, -0.04, -0.08))
        b = a + Vector((-x * 0.13, -0.06, -0.15))
        out += [(f"ta_{s}", f"hand_{s}", a, b), (f"tb_{s}", f"ta_{s}", b, b + Vector((-x * 0.03, -0.05, -0.15)))]
    return out


class _Bare:
    """Masonry가 몸에서 쓰는 것 둘(뼈대, 고른 수)."""
    def __init__(self, arm, seed: int):
        self.arm, self.rng = arm, random.Random(seed)


def _chips(seed: int, size: float, amp: float):
    """정으로 떼어 낸 면: 씨앗마다 기운 평면 하나. 칸의 경계가 모서리로 선다."""
    rng = np.random.default_rng(seed)
    n = int(26 / size)
    at = rng.uniform((-1.5, -1.3, -0.2), (1.5, 1.3, 2.7), (n, 3))
    tilt = rng.normal(0, 1, (n, 3))
    tilt /= np.linalg.norm(tilt, axis=1, keepdims=True)
    lift = rng.uniform(-0.5, 0.5, n)

    def f(p):
        q = p.reshape(-1, 3)
        near = np.empty(len(q), int)
        for i in range(0, len(q), 20000):
            near[i:i + 20000] = ((q[i:i + 20000, None] - at[None]) ** 2).sum(-1).argmin(-1)
        d = ((q - at[near]) * tilt[near]).sum(-1) / size
        return (amp * (np.clip(d, -1, 1) + 0.6 * lift[near])).reshape(p.shape[:-1])
    return f


def _hew(f, bone: str, c, r, seed: int, k: float = 0.02, n: int = 15, sharp: float = 0.045) -> None:
    """모난 바위 하나: 타원을 평면 n장으로 깎는다. sharp = 모서리가 닳은 폭(m)."""
    rng = np.random.default_rng(seed)
    c, r = np.array(c, float), np.array(r, float)
    u = np.stack([np.cos(q := np.arange(n) * 2.39996 + rng.uniform(0, 6)) * (h := np.sqrt(1 - (z := 1 - (2 * np.arange(n) + 1) / n) ** 2)), np.sin(q) * h, z], -1) + rng.normal(0, 0.16, (n, 3))
    u = u / r
    size = np.linalg.norm(u, axis=1)
    u, off = u / size[:, None], rng.uniform(0.86, 1.04, n) / size

    def d(p):
        e = (p - c) @ u.T - off
        top = e.max(-1)
        return top + sharp * 0.25 * np.log(np.exp((e - top[..., None]) / (sharp * 0.5)).sum(-1))
    f.parts.append((bone, k, d))


def _rock(arm) -> None:
    f = K.Flesh()
    # 캐낸 밑돌: 넓고 낮게 깎인 덩이. 뒤로 길게 끌린다
    _hew(f, "base", (0.04, 0.14, 0.27), (1.00, 0.92, 0.44), 1, 0.03, 18)
    _hew(f, "base", (0.50, 0.62, 0.34), (0.50, 0.44, 0.44), 2)
    _hew(f, "base", (-0.62, 0.62, 0.24), (0.40, 0.38, 0.30), 5)
    _hew(f, "base", (0.66, -0.40, 0.20), (0.38, 0.36, 0.26), 6)
    # 허리 속: 다듬은 층이 벌어져도 비지 않는다
    f.rod("body", (-0.10, 0.08, 0.60), (-0.08, 0.06, 1.16), 0.30, 0.26, 0.04)
    f.rod("chest", (-0.08, 0.06, 1.10), (-0.05, 0.04, 1.80), 0.27, 0.25, 0.04)
    # 왼몸(+x): 바위인 채로 솟은 옆구리와 어깨
    _hew(f, "body", (0.24, 0.10, 0.88), (0.44, 0.38, 0.34), 11, 0.04)
    _hew(f, "chest", (0.33, 0.10, 1.32), (0.46, 0.42, 0.40), 12, 0.04)
    _hew(f, "chest", (0.52, 0.14, 1.74), (0.48, 0.42, 0.34), 14, 0.03)
    _hew(f, "chest", (0.40, 0.40, 1.98), (0.30, 0.26, 0.32), 15, 0.02)
    _hew(f, "head", (0.15, -0.06, 2.22), (0.21, 0.30, 0.33), 16, 0.02)
    _hew(f, "head", (0.22, 0.06, 2.48), (0.15, 0.18, 0.22), 17, 0.02)
    sh, el, wr = (_m(p, 1) for p in (SH, EL, WR))
    body, f = f, K.Flesh()                                       # 왼팔은 따로 빚는다: 쉬는 자세의 손이 밑돌에 붙지 않게
    _hew(f, "arm_l", tuple(sh + Vector((0.12, 0.0, 0.06))), (0.36, 0.36, 0.35), 21, 0.03)
    f.rod("arm_l", tuple(sh), tuple(el), 0.21, 0.19, 0.03)
    _hew(f, "arm_l", tuple(sh.lerp(el, 0.62) + Vector((0.03, 0.02, 0))), (0.25, 0.25, 0.30), 22, 0.02)
    f.rod("fore_l", tuple(el), tuple(wr), 0.20, 0.21, 0.03)
    _hew(f, "fore_l", tuple(el.lerp(wr, 0.10)), (0.26, 0.27, 0.24), 23, 0.02)
    _hew(f, "fore_l", tuple(el.lerp(wr, 0.62) + Vector((0.05, 0.03, 0))), (0.34, 0.32, 0.36), 24, 0.02)
    # 왼손: 손가락이 갈라지다 만 덩이
    _hew(f, "hand_l", tuple(wr - Z * 0.17), (0.36, 0.20, 0.25), 25, 0.02)
    for i, dx in enumerate(SPREAD):
        c = wr + Vector((dx, 0, -PALM))
        _hew(f, f"f{i}a_l", tuple(c - Z * FING * 0.45), (0.108, 0.115, 0.150), 31 + i, 0.006, 11, 0.02)
        _hew(f, f"f{i}b_l", tuple(c - Z * (FING + TIP * 0.42)), (0.102, 0.100, 0.120), 41 + i, 0.006, 11, 0.02)
    t0 = wr + Vector((-0.27, -0.04, -0.08))
    t1 = t0 + Vector((-0.13, -0.06, -0.15))
    _hew(f, "ta_l", tuple(t0.lerp(t1, 0.5)), (0.115, 0.110, 0.140), 51, 0.01, 11, 0.02)
    _hew(f, "tb_l", tuple(t1 + Vector((-0.01, -0.02, -0.06))), (0.095, 0.095, 0.110), 52, 0.01, 11, 0.02)
    big, small = _chips(3, 0.20, 0.016), _chips(8, 0.085, 0.007)

    def relief(p):
        # 캐낼 때 뚫은 구멍 줄: 밑돌의 옆면을 따라 반쪽 홈이 나란하다
        ang = np.arctan2(p[..., 1] - 0.15, p[..., 0])
        drill = np.clip(np.cos(ang * 26), 0, 1) ** 3 * R._step(p[..., 2], 0.10, 0.20) * (1 - R._step(p[..., 2], 0.46, 0.56))
        far = 1 - R._step(np.linalg.norm(p - np.array(wr), axis=-1), 0.35, 0.55) * 1.0
        return (big(p) * (1 - 0.6 * far) + small(p) + 0.004 * R._noise(p, 4, (6, 13)) - 0.050 * drill)
    body.relief = f.relief = relief

    def color(p, ao):
        n = R._noise(p, 11, (3, 7, 15))[:, None]
        c = ROCK * (1 + 0.55 * n)
        c = c + (np.array((0.085, 0.068, 0.048)) - c) * np.clip(R._noise(p, 23, (4, 9)) * 1.6 - 0.45, 0, 1)[:, None] * 0.45            # 흙물
        edge = np.clip(small(p) * 110, 0, 1)[:, None]
        c = c * (1 + 0.45 * edge)                                                                                                       # 갓 깨진 모서리는 희다
        dust = R._step(p[:, 2], 1.75, 2.3)[:, None] * 0.25
        return (c + np.array((0.10, 0.095, 0.085)) * dust) * ao[:, None]
    for name, g, lo, hi, tris in (("Half_Rock", body, (-1.16, -1.02, -0.02), (1.30, 1.24, 2.84), 11000), ("Half_RockArm", f, (0.40, -0.70, -0.40), (1.66, 0.72, 2.30), 8000)):
        o = R._sculpt(name, g, arm, lo, hi, 0.026, tris, color, 0.02, "boss_marble")
        for q in o.data.polygons:                                # 정으로 뗀 면이 살아 있게
            q.use_smooth = False


def build(arm) -> None:
    _rock(arm)
    b = _Bare(arm, 48)
    st, fe, li = S.Masonry(b), S.Masonry(b), S.Masonry(b)

    def drum(kit, bone, c, axis, r, h, col, bevel=0.010):
        c, n = Vector(c), Vector(axis).normalized()
        u = n.orthogonal().normalized()
        kit.block(bone, [(c - n * h, r * 0.92, r * 0.92), (c - n * h * 0.55, r, r), (c + n * h * 0.55, r, r), (c + n * h, r * 0.92, r * 0.92)], u, n.cross(u), 0.58, bevel, col)

    # 오른몸(−x): 층층이 다듬은 몸통. 안쪽 끝은 자연석 속으로 들어간다
    st.block("body", [((-0.20, 0.05, 0.66), 0.40, 0.34), ((-0.21, 0.05, 0.80), 0.42, 0.36), ((-0.19, 0.05, 0.92), 0.36, 0.32)], X, Y, 0.30, 0.016, PALE_LOW)
    st.block("body", [((-0.17, 0.05, 0.95), 0.33, 0.29), ((-0.17, 0.05, 1.10), 0.36, 0.31)], X, Y, 0.30, 0.012, PALE)
    st.block("chest", [((-0.20, 0.05, 1.14), 0.38, 0.33), ((-0.28, 0.04, 1.36), 0.47, 0.40), ((-0.32, 0.03, 1.50), 0.50, 0.42)], X, Y, 0.28, 0.018, PALE, 0.016)
    st.block("chest", [((-0.32, 0.03, 1.53), 0.50, 0.42), ((-0.34, 0.03, 1.76), 0.52, 0.42), ((-0.30, 0.03, 1.90), 0.40, 0.34)], X, Y, 0.28, 0.018, PALE, 0.016)
    st.block("chest", [((-0.14, -0.03, 1.90), 0.22, 0.24), ((-0.13, -0.05, 2.02), 0.19, 0.21)], X, Y, 0.42, 0.010, PALE_LOW)
    # 머리: 오른쪽 반만 다듬은 투구꼴 얼굴
    st.block("head", [((-0.09, -0.14, 2.02), 0.17, 0.20), ((-0.11, -0.17, 2.14), 0.21, 0.27), ((-0.11, -0.16, 2.36), 0.22, 0.28), ((-0.09, -0.10, 2.50), 0.17, 0.21), ((-0.07, -0.05, 2.56), 0.09, 0.12)], X, Y, 0.40, 0.014, PALE, 0.0)
    st.block("head", [((-0.12, -0.43, 2.375), 0.19, 0.035), ((-0.12, -0.46, 2.365), 0.17, 0.028)], X, Z, 0.30, 0.006, PALE)                                   # 눈썹
    st.block("head", [((-0.02, -0.42, 2.24), 0.040, 0.13), ((-0.02, -0.475, 2.21), 0.030, 0.10)], X, Z, 0.30, 0.006, PALE)                                     # 콧대
    st.block("head", [((-0.10, -0.40, 2.075), 0.13, 0.055), ((-0.10, -0.445, 2.07), 0.11, 0.040)], X, Z, 0.30, 0.006, PALE_LOW)                                 # 턱
    fe.block("head", [((-0.155, -0.425, 2.285), 0.090, 0.045), ((-0.155, -0.440, 2.285), 0.085, 0.040)], X, Z, 0.3, 0, (0.012, 0.012, 0.012))
    li.block("head", [((-0.155, -0.440, 2.285), 0.062, 0.022), ((-0.155, -0.452, 2.285), 0.052, 0.016)], X, Z, 0.5, 0)
    # 가슴의 반쪽 룬: 바퀴 반과 살 셋. 자연석 쪽에는 먹줄 점만 이어진다
    c = Vector((0.0, -0.405, 1.56))
    n = 11
    for i in range(n):
        a0, a1 = (math.radians(90 + 180 * (i + k) / n) for k in (0.05, 0.95))
        p, q = (c + Vector((0.30 * math.cos(a), 0, 0.30 * math.sin(a))) for a in (a0, a1))
        d = (q - p).normalized()
        li.block("chest", [(p, 0.026, 0.020), (q, 0.026, 0.020)], d.cross(Y), Y, 0.3, 0)
        st.block("chest", [(p + (p - c) * 0.20 + Y * 0.004, 0.022, 0.030), (q + (q - c) * 0.20 + Y * 0.004, 0.022, 0.030)], d.cross(Y), Y, 0.3, 0.004, PALE)
    for a, r1 in ((118, 0.26), (180, 0.46), (242, 0.26)):
        d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        li.block("chest", [(c + d * 0.05, 0.022, 0.020), (c + d * r1, 0.018, 0.020)], d.cross(Y), Y, 0.3, 0)
    li.block("chest", [(c - X * 0.01 + Y * 0.01, 0.050, 0.050), (c - X * 0.01 - Y * 0.030, 0.036, 0.036)], X, Z, 0.55, 0)
    # 등의 세로 홈 둘: 뒤에서도 켜진 쪽이 보인다
    for x, z0, z1 in ((-0.46, 1.30, 1.76), (-0.24, 1.22, 1.82)):
        li.block("chest", [((x, 0.452, z0), 0.020, 0.012), ((x, 0.458, z1), 0.020, 0.012)], X, Y, 0.3, 0)
    # 두 쪽이 만나는 금의 쇠쐐기: 앞에 넷, 정수리와 등에 다섯
    for i, (y, z, up) in enumerate(((-0.42, 0.98, 0.2), (-0.40, 1.16, 0.1), (-0.40, 1.86, 0.3), (-0.36, 2.02, 0.4), (0.44, 1.02, 0.1), (0.52, 1.30, 0.1), (0.56, 1.60, 0.2), (0.50, 1.88, 0.5))):
        out = Vector((0.10 * ((i * 5) % 3 - 1), math.copysign(1.0, y), up)).normalized()
        p = Vector((0.05 + 0.02 * ((i * 7) % 3), y, z))
        bone = "body" if z < 1.1 else "chest"
        fe.block(bone, [(p - out * 0.06, 0.020, 0.040), (p + out * 0.09, 0.034, 0.044), (p + out * 0.105, 0.046, 0.052), (p + out * 0.13, 0.044, 0.050)], X, out.cross(X), 0.3, 0.004, RUST if i % 3 else IRON)
    fe.block("head", [((0.05, -0.02, 2.50), 0.018, 0.045), ((0.055, -0.02, 2.66), 0.036, 0.050), ((0.056, -0.02, 2.70), 0.044, 0.056)], X, Y, 0.3, 0.004, IRON)
    # 밑돌의 끌개 쇠띠 둘과 고리, 앞의 끌림쇠
    for y in (-0.42, 0.58):
        w = 0.80 if y < 0 else 0.98
        pts = [Vector((w * 1.02 * math.cos(a), y, max(0.03, 0.02 + 0.70 * math.sin(a)))) for a in (math.pi * k / 14 for k in range(15))]
        for p, q in zip(pts, pts[1:]):
            fe.block("base", [(p, 0.028, 0.075), (q, 0.028, 0.075)], (q - p).cross(Y), Y, 0.2, 0, IRON)
        for k in (2, 5, 9, 12):
            drum(fe, "base", pts[k], (pts[k] - Vector((0, y, 0.1))).normalized(), 0.040, 0.050, RUST, 0.004)
    for x in (0.55, -0.55):
        for k in range(8):
            a0, a1 = math.tau * k / 8, math.tau * (k + 1) / 8
            p, q = (Vector((x + 0.10 * math.cos(a), -0.70, 0.24 + 0.10 * math.sin(a))) for a in (a0, a1))
            fe.block("base", [(p, 0.024, 0.024), (q, 0.024, 0.024)], Y, (q - p).cross(Y), 0.5, 0, RUST)
    _arm(st, fe, li, drum)
    st.done("Half_Stone", "boss_marble")
    fe.done("Half_Iron", "boss_iron")
    li.done("Half_Light", LIGHT)


def _arm(st, fe, li, drum) -> None:
    """다듬은 오른팔: 마디마다 고리 홈이 켜진다."""
    sh, el, wr = (_m(p, -1) for p in (SH, EL, WR))
    drum(st, "arm_r", sh, X, 0.27, 0.17, PALE_LOW, 0.014)
    st.block("arm_r", [(sh + Vector((-0.04, 0, 0.32)), 0.18, 0.24), (sh + Vector((-0.12, 0, 0.18)), 0.27, 0.34), (sh + Vector((-0.17, 0.01, -0.10)), 0.24, 0.32), (sh + Vector((-0.17, 0.02, -0.20)), 0.17, 0.26)], X, Y, 0.34, 0.016, PALE, 0.014)
    drum(li, "arm_r", sh + Vector((-0.34, 0.0, 0.05)), (-1, 0, 0.32), 0.085, 0.020, PALE, 0)
    d = (el - sh).normalized()
    side = d.cross(X).normalized()
    st.block("arm_r", [(sh + d * 0.16, 0.17, 0.17), (sh.lerp(el, 0.55), 0.20, 0.20), (el - d * 0.10, 0.16, 0.16)], X, side, 0.36, 0.012, PALE)
    drum(li, "arm_r", sh.lerp(el, 0.62), d, 0.205, 0.012, PALE, 0)
    f = (wr - el).normalized()
    sd = f.cross(X).normalized()
    drum(st, "fore_r", el, X, 0.165, 0.20, PALE_LOW)
    st.block("fore_r", [(el + f * 0.06, 0.17, 0.17), (el.lerp(wr, 0.32), 0.25, 0.25), (el.lerp(wr, 0.46), 0.26, 0.26)], X, sd, 0.36, 0.014, PALE, 0.014)
    drum(li, "fore_r", el.lerp(wr, 0.50), f, 0.235, 0.022, PALE, 0)
    st.block("fore_r", [(el.lerp(wr, 0.54), 0.27, 0.27), (el.lerp(wr, 0.80), 0.25, 0.24), (wr - f * 0.08, 0.20, 0.19)], X, sd, 0.36, 0.014, PALE, 0.014)
    h = "hand_r"
    drum(st, h, wr, X, 0.13, 0.18, PALE_LOW)
    st.block(h, [(wr + Vector((0, 0.03, -0.03)), 0.20, 0.115), (wr + Vector((0, 0.03, -0.15)), 0.30, 0.125), (wr + Vector((0, 0.03, -PALM)), 0.29, 0.095)], X, Y, 0.30, 0.014, PALE, 0.012)
    drum(li, h, wr + Vector((0, 0.158, -0.16)), Y, 0.085, 0.012, PALE, 0)
    drum(li, h, wr + Vector((0, -0.095, -0.17)), Y, 0.105, 0.014, PALE, 0)
    for i, dx in enumerate(SPREAD):
        c = wr + Vector((dx, 0, -PALM))
        st.block(f"f{i}a_r", [(c + Z * 0.02, 0.082, 0.080), (c - Z * FING * 0.94, 0.075, 0.072)], X, Y, 0.34, 0.010, PALE)
        e = c - Z * FING
        drum(st, f"f{i}b_r", e, X, 0.066, 0.080, PALE_LOW, 0.004)
        st.block(f"f{i}b_r", [(e - Z * 0.02, 0.072, 0.068), (e - Z * TIP * 0.7, 0.064, 0.058), (e - Z * TIP, 0.042, 0.036)], X, Y, 0.36, 0.010, PALE)
    t0 = wr + Vector((0.27, -0.04, -0.08))
    t1 = t0 + Vector((0.13, -0.06, -0.15))
    t2 = t1 + Vector((0.03, -0.05, -0.15))
    st.block("ta_r", [(t0 + (t0 - t1) * 0.25, 0.088, 0.084), (t1, 0.076, 0.074)], X, Y, 0.34, 0.010, PALE)
    st.block("tb_r", [(t1, 0.072, 0.070), (t1.lerp(t2, 0.75), 0.062, 0.058), (t2, 0.040, 0.036)], X, Y, 0.36, 0.010, PALE)
    # 손목의 끊긴 매달이 사슬: 세우려다 만 때의 것
    for k in range(5):
        p = wr + Vector((-0.20, 0.10, 0.10 - 0.085 * k))
        drum(fe, "fore_r", p, X if k % 2 else Y, 0.050, 0.016, RUST, 0)


# ------------------------------------------------------------------ 기름칠하는 기계

BLUE, DEEP = (0.075, 0.125, 0.130), (0.050, 0.075, 0.082)      # 벗겨진 청록 칠
BRASS, STEEL = (0.40, 0.27, 0.12), (0.22, 0.225, 0.23)
FELT, RAG = (0.075, 0.060, 0.045), (0.20, 0.13, 0.085)
OIL = "grease_light"
MAST, ELB, TIPJ, BRUSH = (-0.12, 0.26, 1.16), (-0.12, 0.78, 1.80), (-0.12, -0.34, 1.98), 0.34
LEGS = [((0.30, -0.26, 0.66), (0.66, -0.52, 0.72), (0.66, -0.60, 0.08)), ((-0.30, -0.26, 0.66), (-0.66, -0.52, 0.72), (-0.66, -0.60, 0.08)), ((0.0, 0.42, 0.64), (0.0, 0.86, 0.72), (0.0, 0.92, 0.08))]


def grease_bones() -> list:
    out = [("root", None, (0, 0, 0), (0, 0, 0.2)), ("body", "root", (0, 0, 0.78), (0, 0, 1.10)), ("neck_0", "body", (0.14, -0.44, 0.92), (0.16, -0.66, 1.18)), ("neck_1", "neck_0", (0.16, -0.66, 1.18), (0.12, -0.76, 1.46)),
           ("head", "neck_1", (0.12, -0.76, 1.46), (0.12, -0.98, 1.46)), ("wheel", "body", (0.36, 0.20, 0.86), (0.52, 0.20, 0.86)),
           ("boom_0", "body", MAST, ELB), ("boom_1", "boom_0", ELB, TIPJ), ("brush", "boom_1", TIPJ, (TIPJ[0], TIPJ[1] - BRUSH, TIPJ[2]))]
    for i, (h, k, p) in enumerate(LEGS):
        out += [(f"leg_{i}", "body", h, k), (f"shin_{i}", f"leg_{i}", k, p), (f"pad_{i}", f"shin_{i}", p, (p[0], p[1] - 0.22, p[2]))]
    return out


def shapes(b):
    """쇠와 유리를 짓는 네 모양: 통, 돌려 깎은 것, 막대, 테."""
    def drum(kit, bone, c, axis, r, h, col, bevel=0.006, waist=0.93):
        """열여섯모 통: 팔각 둘을 어긋나게 겹친다."""
        c, n = Vector(c), Vector(axis).normalized()
        u = n.orthogonal().normalized()
        kit.block(bone, [(c - n * h, r * waist, r * waist), (c - n * h * 0.7, r, r), (c + n * h * 0.7, r, r), (c + n * h, r * waist, r * waist)], u, n.cross(u), 0.58, bevel, col)

    def lathe(kit, bone, axis, rows, col, n=18):
        """둥근 것: rows = [(가운데, 반지름)…]을 잇는 열여덟모 통."""
        ax = Vector(axis).normalized()
        u = ax.orthogonal().normalized()
        w = ax.cross(u)
        rings = [[Vector(c) + (u * math.cos(math.tau * k / n) + w * math.sin(math.tau * k / n)) * rr for k in range(n)] for c, rr in rows]
        faces = [(a[k], a[(k + 1) % n], d[(k + 1) % n], d[k]) for a, d in zip(rings, rings[1:]) for k in range(n)] + [tuple(rings[0][::-1]), tuple(rings[-1])]
        for q in faces:
            nz = (q[1] - q[0]).cross(q[2] - q[1])
            t = (0.74 + 0.26 * max(-0.6, nz.z / max(nz.length, 1e-6))) * b.rng.uniform(0.92, 1.08)
            at = len(kit.v)
            kit.v += [x.copy() for x in q]
            kit.f.append(list(range(at, at + len(q))))
            kit.w += [{bone: 1.0}] * len(q)
            kit.c += [np.array(col) * t * b.rng.uniform(0.94, 1.06) for _ in q]

    def rod(kit, bone, p, q, r0, r1, col, n=1):
        p, q = Vector(p), Vector(q)
        d = (q - p).normalized()
        u = d.cross(X if abs(d.x) < 0.8 else Z).normalized()
        kit.block(bone, [(p.lerp(q, k / n), r0 + (r1 - r0) * k / n, r0 + (r1 - r0) * k / n) for k in range(n + 1)], u, d.cross(u), 0.55, 0, col)

    def hoop(kit, bone, c, axis, r, w, th, col, n=16, arc=(0, 360)):
        c, ax = Vector(c), Vector(axis).normalized()
        u = ax.orthogonal().normalized()
        v = ax.cross(u)
        pts = [c + (u * math.cos(a) + v * math.sin(a)) * r for a in (math.radians(arc[0] + (arc[1] - arc[0]) * k / n) for k in range(n + 1))]
        for p, q in zip(pts, pts[1:]):
            kit.block(bone, [(p, w, th), (q, w, th)], ax, (q - p).cross(ax), 0.25, 0, col)
    return drum, lathe, rod, hoop


def build_grease(arm) -> None:
    b = _Bare(arm, 45)
    ir, br, li, ft = S.Masonry(b), S.Masonry(b), S.Masonry(b), S.Masonry(b)

    drum, lathe, rod, hoop = shapes(b)
    # 기름통: 누운 통. 칠한 철판 스무 조각, 놋쇠 테 셋, 앞뒤 마개
    n, r = 20, 0.36
    for k in range(n):
        a = math.tau * k / n
        o = Vector((math.cos(a), 0, math.sin(a)))
        if abs(math.degrees(a) - 0) < 27 or abs(math.degrees(a) - 360) < 27 or abs(math.degrees(a) - 180) < 27:
            continue                                                         # 옆구리의 유리 창 자리
        t = o.cross(Y)
        c = Vector((0, 0, 0.84)) + o * r
        ir.block("body", [(c - Y * 0.46, 0.060, 0.014), (c + Y * 0.46, 0.060, 0.014)], t, o, 0.2, 0.003, BLUE if (k * 7) % 5 else RUST)
    for y in (-0.47, -0.16, 0.16, 0.47):
        hoop(br, "body", (0, y, 0.84), Y, r + 0.012, 0.030, 0.018, BRASS if abs(y) > 0.3 else STEEL, 20)
    for y, s in ((-0.47, -1), (0.47, 1)):
        lathe(ir, "body", (0, s, 0), [((0, y - s * 0.02, 0.84), r * 0.99), ((0, y + s * 0.03, 0.84), r * 0.97), ((0, y + s * 0.08, 0.84), r * 0.84), ((0, y + s * 0.12, 0.84), r * 0.55)], DEEP, 20)
        for k in range(10):
            a = math.tau * k / 10
            drum(br, "body", (0.29 * math.cos(a), y + s * 0.065, 0.84 + 0.29 * math.sin(a)), Y, 0.024, 0.022, BRASS, 0)
    for x in (1, -1):                                                        # 유리 창과 창살: 안에 찬 기름
        li.block("body", [((x * 0.285, -0.44, 0.84), 0.055, 0.155), ((x * 0.300, 0.44, 0.84), 0.055, 0.155)], X, Z, 0.4, 0)
        for y in (-0.32, 0.0, 0.32):
            ir.block("body", [((x * 0.355, y, 0.69), 0.020, 0.012), ((x * 0.375, y, 0.84), 0.020, 0.012), ((x * 0.355, y, 0.99), 0.020, 0.012)], Y, X, 0.2, 0, STEEL)
    # 위: 깔때기, 숨구멍, 매단 기름 주전자와 걸레
    rod(ir, "body", (0.16, 0.02, 1.16), (0.16, 0.02, 1.30), 0.045, 0.045, STEEL)
    lathe(br, "body", Z, [((0.16, 0.02, 1.26), 0.045), ((0.16, 0.02, 1.31), 0.060), ((0.16, 0.02, 1.41), 0.150), ((0.16, 0.02, 1.445), 0.162), ((0.16, 0.02, 1.46), 0.150)], BRASS)
    for y in (-0.26, -0.14):
        rod(br, "body", (-0.10, y, 1.17), (-0.10, y, 1.27), 0.026, 0.026, BRASS)
        drum(br, "body", (-0.10, y, 1.285), Z, 0.042, 0.016, STEEL, 0)
    for x, y in ((0.43, -0.30), (-0.44, 0.10), (-0.44, 0.34)):
        rod(ir, "body", (x * 0.86, y, 1.00), (x, y, 0.98), 0.010, 0.010, STEEL)
        rod(ir, "body", (x, y, 0.98), (x, y, 0.80), 0.006, 0.006, STEEL)
        lathe(ir, "body", Z, [((x, y, 0.58), 0.066), ((x, y, 0.69), 0.066), ((x, y, 0.75), 0.034), ((x, y, 0.80), 0.018)], RUST if y > 0.2 else BRASS, 12)
        rod(br, "body", (x, y - 0.05, 0.71), (x, y - 0.19, 0.80), 0.012, 0.006, BRASS)
    for k in range(4):                                                       # 뒤에 걸친 걸레
        ft.block("body", [((-0.18 + 0.12 * k, 0.40, 1.13), 0.070, 0.010), ((-0.19 + 0.125 * k, 0.55, 1.04), 0.072, 0.010), ((-0.19 + 0.13 * k, 0.62, 0.86 - 0.05 * (k % 2)), 0.066, 0.008), ((-0.18 + 0.125 * k, 0.61, 0.66 - 0.07 * (k % 3)), 0.050, 0.006)], X, (0, 0.4, 1), 0.2, 0, RAG if k % 2 else FELT)
    # 옆의 큰 손바퀴: 솔팔이 돌 때 함께 돈다
    rod(br, "wheel", (0.36, 0.20, 0.86), (0.50, 0.20, 0.86), 0.030, 0.030, STEEL)
    hoop(br, "wheel", (0.47, 0.20, 0.86), X, 0.235, 0.022, 0.018, BRASS, 18)
    for k in range(5):
        a = math.tau * k / 5
        rod(ir, "wheel", (0.47, 0.20, 0.86), (0.47, 0.20 + 0.23 * math.cos(a), 0.86 + 0.23 * math.sin(a)), 0.022, 0.015, STEEL)
    rod(br, "wheel", (0.47, 0.20 + 0.235, 0.86), (0.60, 0.20 + 0.235, 0.86), 0.020, 0.024, BRASS)
    # 목과 등 머리: 갓을 쓴 큰 외눈
    for bone, p, q in (("neck_0", (0.14, -0.44, 0.92), (0.16, -0.66, 1.18)), ("neck_1", (0.16, -0.66, 1.18), (0.12, -0.76, 1.46))):
        p, q = Vector(p), Vector(q)
        for k in range(5):                                                   # 주름관
            c = p.lerp(q, (k + 0.5) / 5)
            drum(ir, bone, c, q - p, 0.052 if k % 2 else 0.062, (q - p).length * 0.10, STEEL if k % 2 else DEEP, 0)
        drum(br, bone, p, X, 0.062, 0.070, BRASS, 0.004)
    lathe(ir, "head", (0, -1, 0), [((0.12, -0.64, 1.48), 0.050), ((0.12, -0.68, 1.48), 0.100), ((0.12, -0.76, 1.48), 0.142), ((0.12, -0.90, 1.48), 0.166), ((0.12, -0.96, 1.48), 0.172)], BLUE)
    hoop(br, "head", (0.12, -0.965, 1.48), Y, 0.160, 0.020, 0.020, BRASS, 16)
    lathe(li, "head", (0, -1, 0), [((0.12, -0.945, 1.48), 0.146), ((0.12, -0.985, 1.48), 0.122), ((0.12, -1.005, 1.48), 0.070)], BRASS)
    for a in (45, 135):
        d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        rod(ir, "head", Vector((0.12, -1.012, 1.48)) - d * 0.165, Vector((0.12, -1.012, 1.48)) + d * 0.165, 0.010, 0.010, STEEL)
    ir.block("head", [((0.12, -0.80, 1.665), 0.175, 0.012), ((0.12, -1.02, 1.655), 0.190, 0.010), ((0.12, -1.12, 1.605), 0.165, 0.008)], X, Z, 0.2, 0.002, RUST)   # 챙
    rod(br, "head", (0.12, -0.72, 1.62), (0.12, -0.72, 1.74), 0.014, 0.010, BRASS)
    # 솔팔: 겹대 두 마디, 도르래, 기름줄, 끝의 넓은 솔
    m, e, t = Vector(MAST), Vector(ELB), Vector(TIPJ)
    drum(ir, "body", m - Z * 0.03, Z, 0.125, 0.045, DEEP)
    drum(br, "boom_0", m, X, 0.085, 0.115, BRASS)
    for bone, p, q, w in (("boom_0", m, e, 0.075), ("boom_1", e, t, 0.060)):
        for x in (w, -w):
            rod(ir, bone, p + X * x, q + X * x, 0.032, 0.026, BLUE)
        for k in range(1, 5):
            c, c2 = p.lerp(q, (k - 0.35) / 5), p.lerp(q, (k + 0.35) / 5)
            rod(ir, bone, c + X * w * (1 if k % 2 else -1), c2 - X * w * (1 if k % 2 else -1), 0.014, 0.014, STEEL)
        up = (q - p).normalized().cross(X)
        up = up if up.z > 0 or bone == "boom_0" else -up
        rod(br, bone, p + up * 0.075, q + up * 0.075, 0.014, 0.014, BRASS)   # 기름줄
    drum(br, "boom_1", e, X, 0.105, 0.045, BRASS)
    drum(ir, "boom_1", e, X, 0.060, 0.125, STEEL)
    drum(br, "brush", t, X, 0.060, 0.105, BRASS)
    rod(ir, "brush", t, t - Y * 0.17, 0.034, 0.030, STEEL)
    ir.block("brush", [(t - Y * 0.15, 0.24, 0.045), (t - Y * 0.21, 0.26, 0.055)], X, Z, 0.25, 0.006, DEEP)
    rng = random.Random(7)
    for k in range(26):                                                      # 기름 먹은 털 다발
        c = t + Vector((-0.235 + 0.47 * ((k % 13) / 12), -0.20, 0.022 if k < 13 else -0.022))
        d = Vector((rng.uniform(-0.05, 0.05), -BRUSH + 0.18 + rng.uniform(-0.03, 0.02), rng.uniform(-0.05, 0.02)))
        ft.block("brush", [(c, 0.022, 0.020), (c + d * 0.6, 0.024, 0.022), (c + d, 0.012, 0.010)], X, Z, 0.4, 0, FELT if k % 4 else (0.13, 0.085, 0.045))
    # 미끄럼발 셋: 꺾인 다리, 용수철, 펠트를 댄 둥근 발
    for i, (h, k, p) in enumerate(LEGS):
        h, k, p = Vector(h), Vector(k), Vector(p)
        ax = (k - h).cross(p - k).normalized()
        drum(br, f"leg_{i}", h, ax, 0.075, 0.070, BRASS, 0.004)
        rod(ir, f"leg_{i}", h, k, 0.052, 0.044, BLUE)
        drum(br, f"shin_{i}", k, ax, 0.066, 0.060, BRASS, 0.004)
        rod(ir, f"shin_{i}", k, p + Z * 0.04, 0.030, 0.026, STEEL)
        for j in range(6):
            c = k.lerp(p, 0.22 + 0.085 * j)
            hoop(ir, f"shin_{i}", c, (p - k) + X * 0.12, 0.055, 0.010, 0.010, RUST, 8)
        drum(br, f"pad_{i}", p + Z * 0.035, Z, 0.085, 0.030, BRASS, 0.004)
        lathe(ir, f"pad_{i}", Z, [(p - Z * 0.025, 0.185), (p + Z * 0.005, 0.190), (p + Z * 0.030, 0.130)], DEEP)
        lathe(ft, f"pad_{i}", -Z, [(p - Z * 0.02, 0.200), (p - Z * 0.055, 0.205), (p - Z * 0.078, 0.180)], FELT)
    ir.done("Grease_Iron", "boss_iron")
    br.done("Grease_Brass", "boss_iron")
    ft.done("Grease_Felt", "boss_cloth")
    li.done("Grease_Light", OIL)
