"""묘지의 군주 바르곤(g1.3.681): 백성을 다 묻고 저만 눕지 못한 왕.

다른 보스와 한눈에 갈리게: 어깨부터 발끝까지 백성의 이름돌 백몇십 장을 비늘처럼 꿰어 걸쳤다. 걸을 때마다 돌이 부딪친다.
왕관은 금이 아니라 둥글게 둘러선 작은 묘비들이고, 목 뒤로는 큰 묘비가 부채처럼 섰다. 얼굴은 턱을 천으로 동여맨 해골,
손에는 이름돌 일곱 장을 쇠 심에 꿴 큰 칼. 돌마다 새긴 획 속에 풀빛 도는 흰 불이 산다(등불도 금빛도 아닌, 무덤의 빛).

  /tmp/bpy311/bin/python tools/assets/bargon.py --chars assets/characters
→ foe_bargon.glb(뼈대 = foe_gatebearer.glb 그대로), env/bg_name.glb(떨어지고 솟는 이름돌), env/bg_coffin.glb · env/bg_lid.glb(신하의 관과 뚜껑)
"""
import argparse
import math
import os
import random
import sys

import bpy  # noqa: F401  (mathutils보다 먼저)
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fort_lord as L  # noqa: E402
import giant_body as G  # noqa: E402
import stone_giant as S  # noqa: E402

K, F, R = G.K, G.F, G.R
X, Y, Z = S.X, S.Y, S.Z
LINEN = np.array((0.270, 0.232, 0.168))
OLD = np.array((0.105, 0.078, 0.052))
BONE = np.array((0.420, 0.370, 0.280))
SLATE = np.array((0.150, 0.160, 0.156))       # 이름돌: 이끼 낀 검푸른 돌
PALE = np.array((0.400, 0.390, 0.350))        # 오래 만져 바랜 돌
IRON = np.array((0.105, 0.092, 0.078))
GLOW = "foe_glow_bargon"
EYE = "foe_glow_bargon_eye"


def tone(rng) -> tuple:
    c = SLATE + (PALE - SLATE) * rng.random() ** 2.2
    return tuple(c + np.array((-0.012, 0.022, -0.012)) * max(0.0, rng.uniform(-0.6, 1.0)))


def slab(st, li, bone, top, down, out, wide: float, long: float, thick: float, rng, lit: bool, square: bool = False) -> None:
    """이름돌 한 장. top = 매달린 곳, down = 늘어지는 쪽, out = 겉이 보는 쪽, square = 어깨를 각지게 깎은 비석(세워 두는 것)."""
    top, d, o = Vector(top), Vector(down).normalized(), Vector(out).normalized()
    s = d.cross(o).normalized()
    o = s.cross(d).normalized()
    at = lambda t: top + d * long * t   # noqa: E731
    n = len(st.c)
    if square:
        lean = rng.uniform(-0.22, 0.22) * wide                             # 위 모서리가 깨져 비스듬하다
        secs = [(at(0.0) + s * lean, wide * 0.62, thick * 0.8), (at(0.045), wide * 0.95, thick), (at(0.09), wide, thick), (at(1.0), wide * 0.90, thick)]
    else:
        secs = [(at(0.0), wide * 0.62, thick * 0.8), (at(0.07), wide * 0.94, thick), (at(0.15), wide, thick), (at(0.95), wide * 0.97, thick), (at(1.0), wide * 0.88, thick * 0.7)]
    st.block(bone, secs, s, o, 0.18, 0.004 if thick > 0.016 else 0, tone(rng))
    if not square:                                                         # 윗장에 덮인 자리는 어둡고 아랫단은 닳아 밝다: 겹친 비늘이 한 장씩 읽힌다
        for q in range(n, len(st.c)):
            t = min(max((st.v[q] - top).dot(d) / long, 0.0), 1.0)
            st.c[q] = st.c[q] * (0.22 + 0.95 * t ** 1.3 + 0.55 * max(0.0, t - 0.88) / 0.12)
    if lit:                                                                # 새긴 이름: 곧은 획 하나에 짧은 획 두셋
        f = lambda t, x: at(t) + s * x * wide + o * (thick + 0.0006)       # noqa: E731
        w = max(0.0040, wide * 0.085)
        li.block(bone, [(f(0.26, 0), w, 0.0016), (f(0.86, 0), w, 0.0016)], s, o, bevel=0)
        for k in range(rng.choice((2, 2, 3))):
            t, x = 0.34 + 0.18 * k + rng.uniform(-0.03, 0.03), rng.choice((-1, 1))
            li.block(bone, [(f(t, 0), w * 0.9, 0.0016), (f(t + rng.uniform(-0.10, 0.12), x * 0.55), w * 0.9, 0.0016)], d, o, bevel=0)


def body(b: G.Body) -> None:
    rng = random.Random(77)
    # ── 동여맨 주검: 키 크고 여윈 몸
    f = K.Flesh()
    f.ball("spine_03", (0, 0.045, 1.395), (0.176, 0.108, 0.140), 0.06)
    f.ball("spine_02", (0, 0.030, 1.235), (0.116, 0.086, 0.115), 0.06)
    f.ball("spine_01", (0, 0.030, 1.105), (0.098, 0.074, 0.095), 0.05)
    f.ball("pelvis", (0, 0.030, 0.985), (0.132, 0.098, 0.090), 0.05)
    for x in (1, -1):
        f.rod("spine_03", (x * 0.05, 0.055, 1.52), (x * 0.18, 0.065, 1.490), 0.050, 0.046, 0.04)
    f.rod("neck_01", (0, 0.05, 1.50), (0, 0.02, 1.66), 0.050, 0.044, 0.03)
    b.limbs(f, 0.047, 0.066, 1.22)
    f.ball("spine_03", (0, -0.075, 1.365), (0.088, 0.070, 0.110), 0.02)                               # 열린 가슴
    f.cut()
    wrap = G.wrapped(f, LINEN, 92, 20, 0.007)

    def skin(p, ao):
        c = wrap(p, ao)
        stain = np.clip(R._noise(p, 9, (5, 11, 23)) * 1.3 + (0.55 - p[:, 2]) * 1.1, 0, 1)[:, None]    # 아래로 갈수록 흙물이 배었다
        c = c + (OLD * 0.8 - c) * stain * 0.75
        hollow = np.clip(1.0 - np.linalg.norm((p - np.array((0, -0.055, 1.365))) / np.array((0.105, 0.085, 0.125)), axis=1), 0, 1)[:, None]
        return c * (1 - np.clip(hollow * 3.0, 0, 0.94))
    b.skin("Bg_Body", f, (-0.98, -0.28, -0.02), (0.98, 0.28, 1.76), 0.0135, 9500, skin, "boss_cloth", 0.016)

    f = K.Flesh()                                                                                      # 드러난 갈비뼈와 목뼈
    for x in (1, -1):
        for k in range(5):
            z = 1.455 - 0.044 * k
            w = 0.120 + 0.012 * math.sin(k * 0.9)
            p = [(x * w, 0.010, z + 0.018), (x * (w * 0.92), -0.052, z + 0.006), (x * w * 0.58, -0.098, z - 0.008), (x * 0.016, -0.112, z - 0.004 - 0.006 * k)]
            for i in range(3):
                if not (x == 1 and k == 3 and i == 2):                                                 # 하나는 부러졌다
                    f.rod("spine_03", p[i], p[i + 1], 0.0125 - 0.0014 * i, 0.0118 - 0.0014 * i, 0.010)
        f.rod("spine_03", (x * 0.02, -0.092, 1.492), (x * 0.165, -0.010, 1.520), 0.014, 0.015, 0.012)  # 빗장뼈
    f.rod("spine_03", (0, -0.112, 1.480), (0, -0.108, 1.275), 0.013, 0.009, 0.012)
    f.relief = lambda p: 0.0016 * R._noise(p, 4, (40, 90))
    b.skin("Bg_Ribs", f, (-0.22, -0.16, 1.22), (0.22, 0.06, 1.56), 0.0065, 3200, lambda p, ao: BONE * (0.75 + 0.5 * R._noise(p, 5, (20, 44))[:, None]) * ao[:, None] ** 1.4, "boss_skin", 0.010)

    # ── 해골: 깊은 눈구멍, 턱을 동여맨 천
    f = K.Flesh()
    f.ball("Head", (0, 0.022, 1.790), (0.082, 0.102, 0.086), 0.02)
    f.ball("Head", (0, -0.048, 1.738), (0.060, 0.050, 0.060), 0.02)
    for x in (1, -1):
        f.ball("Head", (x * 0.052, -0.058, 1.728), (0.020, 0.030, 0.014), 0.012)                       # 광대
        f.ball("Head", (x * 0.032, -0.082, 1.792), (0.032, 0.018, 0.011), 0.012)                       # 눈두덩
    f.ball("Head", (0, -0.070, 1.680), (0.036, 0.032, 0.024), 0.018)                                   # 윗니 자리
    f.ball("Head", (0, -0.052, 1.636), (0.040, 0.044, 0.018), 0.018)                                   # 턱
    for x in (1, -1):
        f.rod("Head", (x * 0.058, 0.005, 1.705), (x * 0.034, -0.050, 1.640), 0.014, 0.014, 0.012)
        f.ball("Head", (x * 0.031, -0.098, 1.762), (0.021, 0.034, 0.017), 0.006)
        f.cut()
    f.ball("Head", (0, -0.108, 1.722), (0.009, 0.024, 0.016), 0.004)
    f.cut()
    f.relief = lambda p: 0.0012 * R._noise(p, 5, (45, 90)) + 0.0020 * np.abs(np.sin(p[..., 0] * 260)) * (np.abs(p[..., 2] - 1.665) < 0.016) * (p[..., 1] < -0.06)

    def skull(p, ao):
        c = BONE * (0.85 + 0.45 * R._noise(p, 6, (18, 40))[:, None])
        gap = ((np.abs(p[:, 2] - 1.657) < 0.0045) & (p[:, 1] < -0.05))[:, None]
        return np.where(gap, c * 0.15, c) * ao[:, None] ** 2.0
    b.skin("Bg_Skull", f, (-0.13, -0.16, 1.59), (0.13, 0.16, 1.90), 0.0058, 5200, skull, "boss_skin", 0.010)
    rows, ws, cs = [], [], []                                                                          # 정수리에서 턱 밑으로 동여맨 띠
    for i in range(29):
        a = math.tau * i / 28
        c = Vector((math.sin(a) * 0.087, -0.012 - 0.030 * (1 - math.cos(a)) * 0.5, 1.748 + math.cos(a) * 0.134))
        rows.append([c + Y * y + Vector((math.sin(a), 0, math.cos(a))) * (0.004 * math.sin(j * 2.2 + i)) for j, y in enumerate((-0.022, -0.008, 0.008, 0.022))])
        ws.append([{"Head": 1.0}] * 4)
        cs.append([LINEN * (0.7 + 0.35 * ((i * 7 + j) % 3) / 2) for j in range(4)])
    b.cloth("Bg_Jaw", rows, ws, cs, "boss_cloth", 0.006)

    st, li, eye, ir = (S.Masonry(b) for _ in range(4))
    for x in (0.031, -0.031):
        eye.block("Head", [((x, -0.066, 1.762), 0.0100, 0.0088), ((x, -0.076, 1.762), 0.0072, 0.0064)], X, Z, 0.5, 0)

    # ── 왕관: 이마를 두른 쇠 테 위에 작은 묘비 열하나. 앞이 높고 둘은 부러졌다
    for k in range(20):
        a = math.tau * k / 20
        d = Vector((math.sin(a), -math.cos(a), 0))
        c = Vector((d.x * 0.094, 0.014 + d.y * 0.112, 1.832 + 0.014 * d.y))
        ir.block("Head", [(c - Z * 0.016, 0.019, 0.007), (c + Z * 0.016, 0.019, 0.007)], d.cross(Z), d, 0.3, 0.002, IRON * 1.5)
    for k in range(9):
        a = math.tau * k / 9
        d = Vector((math.sin(a), -math.cos(a), 0))
        c = Vector((d.x * 0.100, 0.014 + d.y * 0.118, 1.836 + 0.014 * d.y))
        h = (0.150 + 0.120 * (0.5 + 0.5 * math.cos(a)) + 0.028 * ((k * 5) % 3)) * (0.45 if k in (3, 7) else 1.0)
        up = (Z + d * 0.10).normalized()
        slab(st, li, "Head", c + up * h, -up, d, 0.0335, h, 0.011, rng, k in (0, 1, 2, 5, 8), True)

    # ── 등에 진 비석 일곱: 곧게 선 네모난 돌들. 멀리서는 묘지 한 자리를 지고 걷는 것처럼 보인다
    for x, y, h, w, tx, ty in ((0.0, 0.205, 0.60, 0.098, 0.02, 0.16), (-0.150, 0.185, 0.47, 0.080, -0.13, 0.20), (0.158, 0.185, 0.40, 0.084, 0.10, 0.15), (-0.262, 0.130, 0.33, 0.066, -0.24, 0.12), (0.272, 0.130, 0.37, 0.064, 0.27, 0.16),
            (-0.075, 0.265, 0.36, 0.076, -0.05, 0.34), (0.090, 0.268, 0.30, 0.070, 0.09, 0.40)):
        up = Vector((tx, ty, 1)).normalized()
        c = Vector((x, y, 1.42 + (0.06 if abs(x) > 0.2 else 0)))
        for o, off, lit in ((-1, -0.021, True), (1, 0.021, True)):
            slab(st, li, "spine_03", c + up * h + Y * off, -up, Vector((0, o, 0)), w, h, 0.021, rng, lit, True)

    # ── 이름돌 망토: 어깨에서 발목까지 겹겹이. 앞은 열려 여윈 몸이 보인다
    ring = [(1.545, 0.150, 0.118, 0.150, 13), (1.455, 0.205, 0.158, 0.165, 15), (1.340, 0.222, 0.180, 0.175, 17), (1.215, 0.226, 0.190, 0.180, 17), (1.085, 0.232, 0.202, 0.185, 19), (0.950, 0.250, 0.222, 0.190, 19),
            (0.810, 0.276, 0.250, 0.195, 21), (0.665, 0.302, 0.280, 0.200, 21), (0.515, 0.326, 0.308, 0.205, 23), (0.360, 0.350, 0.334, 0.210, 23)]
    for r, (z, rx, ry, ln, n) in enumerate(ring):
        open_a = 0.95 if r < 2 else 1.02 + 0.03 * r
        for k in range(n):
            a = open_a + (math.tau - 2 * open_a) * (k + 0.5 * (r % 2) * 0.9) / (n - 1 + 0.45)
            if (r * 31 + k * 17) % 13 == 0 and r > 2:                                                  # 떨어져 나간 자리
                continue
            d = Vector((math.sin(a), -math.cos(a), 0))
            c = Vector((d.x * rx, 0.045 + d.y * ry, z + rng.uniform(-0.012, 0.012)))
            if r < 2 and abs(d.x) > 0.80:                                                              # 어깨 끝은 팔을 따라간다
                bone = "clavicle_l" if d.x > 0 else "clavicle_r"
            elif z > 1.28:
                bone = "spine_03"
            elif z > 1.16:
                bone = "spine_02"
            elif z > 1.03:
                bone = "spine_01"
            else:
                bone = max(b.skirt_weight(a, z - ln * 0.5).items(), key=lambda q: q[1])[0]
            flare = 0.30 if r == 0 else 0.13
            wide = 0.5 * (math.tau - 2 * open_a) * (rx + ry) * 0.5 / n * 1.20
            slab(st, li, bone, c, Vector((d.x * flare + rng.uniform(-0.05, 0.05), d.y * flare, -1)), d + Z * 0.05, wide, ln * rng.uniform(0.92, 1.12), 0.0085, rng, (r * 7 + k * 5) % 8 == 0)
            if (r + k) % 2 == 0:
                ir.block(bone, [(c + Z * 0.012 + d * 0.002, 0.004, 0.004), (c - Z * 0.022 + d * 0.012, 0.004, 0.004)], X, Y, 0.4, 0, IRON * 1.4)
    for s, x in (("l", 1), ("r", -1)):                                                                 # 위팔과 아래팔에 늘어진 이름돌
        up, lo = f"upperarm_{s}", f"lowerarm_{s}"
        for k in range(5):
            c = Vector((x * (0.235 + 0.042 * k), 0.07, 1.512 - 0.004 * k))
            for y, o in ((-0.052, -1), (0.052, 1)):
                slab(st, li, up, c + Y * y, Vector((x * 0.10, o * 0.28, -1)), Vector((0, o, 0.25)), 0.0255, 0.120 - 0.006 * k, 0.0075, rng, (k + (o > 0) * 2) % 4 == 1)
        for k in range(4):
            c = Vector((x * (0.500 + 0.044 * k), 0.07, 1.430))
            slab(st, li, lo, c, Vector((x * 0.05, 0.05 * (-1) ** k, -1)), Vector((0, -1, 0)), 0.0215, 0.115 + 0.022 * ((k * 2) % 3), 0.0065, rng, k == 2)
        for t in (0.485, 0.565, 0.660):
            ir.block(lo, [((x * (t - 0.010), 0.07, 1.462), 0.050, 0.048), ((x * (t + 0.010), 0.07, 1.462), 0.050, 0.048)], Y, Z, 0.5, 0.003, IRON)

    # ── 수의: 앞에 늘어진 긴 폭과 뒤로 끌리는 자락
    b.robe("Bg_Shroud_B", 1.20, math.tau - 1.20, 1.06, 0.045, (0.165, 0.140), (0.330, 0.390), 4.0, 0.020, tuple(OLD * 1.1), tuple(OLD * 0.5), 0.20, 46, 16)
    b.robe("Bg_Shroud_F", -0.42, 0.42, 1.06, 0.20, (0.150, 0.118), (0.190, 0.215), 1.6, 0.013, tuple(LINEN * 0.75), tuple(OLD), 0.22, 18, 15)
    ir.block("pelvis", [((0, 0.026, 1.030), 0.152, 0.118), ((0, 0.026, 1.068), 0.146, 0.112)], X, Y, 0.55, 0.005, IRON * 1.2)
    slab(st, li, "pelvis", (0, -0.112, 1.090), (0, -0.05, -1), (0, -1, 0), 0.046, 0.150, 0.012, rng, True)

    blade(st, li, ir, "hand_r", F._hand_grip(b.arm, "r"), rng)
    st.done("Bg_Names", "boss_tablet")
    ir.done("Bg_Iron", "boss_iron")
    li.done("Bg_Glyphs", GLOW)
    eye.done("Bg_Eye", EYE)


def blade(st, li, ir, bone, grip, rng) -> None:
    """이름돌 칼: 쇠 심에 큰 이름돌 일곱 장을 꿰었다. 폭 넓은 외날, 끝돌은 비스듬히 깨졌다."""
    at = lambda y, z=0.0, x=0.0: Vector(grip) + Vector((x, -y, z))   # noqa: E731
    ir.block(bone, [(at(-0.34), 0.017, 0.017), (at(0.16), 0.019, 0.019)], X, Z, 0.55, 0.002, tuple(OLD))
    for y in (-0.26, -0.15, -0.04, 0.07):
        ir.block(bone, [(at(y - 0.012), 0.0225, 0.0225), (at(y + 0.012), 0.0225, 0.0225)], X, Z, 0.5, 0.003, IRON * 1.3)
    for k in range(10):                                                                                # 자루 끝 고리
        a, c = math.tau * k / 10, at(-0.415)
        p, q = (c + Vector((0, math.cos(t) * 0.058, math.sin(t) * 0.058)) for t in (a, a + math.tau / 10))
        ir.block(bone, [(p, 0.012, 0.011), (q, 0.012, 0.011)], X, (q - p).cross(X), 0.5, 0, IRON * 1.4)
    ir.block(bone, [(at(0.14), 0.034, 0.060), (at(0.21), 0.044, 0.150), (at(0.25), 0.034, 0.120)], X, Z, 0.4, 0.007, IRON * 1.4)
    ir.block(bone, [(at(0.24), 0.016, 0.034), (at(1.88), 0.010, 0.020)], X, Z, 0.4, 0.002, IRON * 1.2)
    y = 0.265
    for k in range(7):
        ln = 0.250 - 0.008 * k
        w0, w1 = 0.128 - 0.007 * k, 0.123 - 0.007 * k
        off, c = 0.020 * (-1) ** k * 0.5, tone(rng)
        if k < 6:
            secs = [(at(y, off), 0.021, w0 * 0.93), (at(y + 0.016, off), 0.027, w0), (at(y + ln - 0.022, off), 0.026, w1), (at(y + ln - 0.008, off), 0.020, w1 * 0.93)]
        else:
            secs = [(at(y, off), 0.020, w0 * 0.93), (at(y + 0.016, off), 0.025, w0), (at(y + 0.17, off - 0.028), 0.020, w0 * 0.62), (at(y + 0.30, off - 0.072), 0.005, 0.010)]
        st.block(bone, secs, X, Z, 0.30, 0.005, c)
        for s in (1, -1):                                                                              # 양쪽 낯에 새긴 이름
            q = lambda t, z: at(y + ln * t, off + z, s * 0.0275)   # noqa: E731,B023
            li.block(bone, [(q(0.16, 0), 0.0022, 0.0066), (q(0.80 if k < 6 else 0.62, 0), 0.0022, 0.0066)], X, Z, bevel=0)
            for m in range(2 + k % 2):
                t, z = 0.28 + 0.20 * m, (0.062 - 0.004 * k) * (-1) ** (m + k)
                li.block(bone, [(q(t, 0), 0.0022, 0.0060), (q(t + 0.10 * (-1) ** m, z), 0.0022, 0.0060)], X, Y, bevel=0)
        y += ln
    for k in range(5):                                                                                 # 자루 고리에 매단 작은 이름돌
        slab(st, li, bone, at(-0.468 - 0.004 * k, -0.02 + 0.012 * k, 0.006 * (k - 2)), Vector((0.1 * (k - 2), 0.8, -0.6)), X, 0.016, 0.085 + 0.012 * (k % 3), 0.005, rng, k % 2 == 0)


def name_slab(chars: str) -> None:
    """떨어지고 솟는 큰 이름돌 하나(높이 2 m). 밑이 바닥(z = 0)이고 겉은 -Y."""
    b, rng = L.loose(chars), random.Random(4)
    st, li = S.Masonry(b), S.Masonry(b)
    slab(st, li, "", (0, 0, 2.0), (0, 0, -1), (0, -1, 0), 0.46, 2.25, 0.13, rng, True)
    for x, z, h in ((0.40, 0.10, 0.34), (-0.42, 0.06, 0.26), (0.12, 0.05, 0.20)):
        st.block("", [((x, -0.14, -0.10), 0.16, 0.12), ((x * 1.05, -0.16, z), 0.13, 0.10), ((x * 1.1, -0.15, h), 0.05, 0.04)], X, Y, 0.35, 0.012, tone(rng))
    st.done("Bg_Name_Stone", "boss_tablet")
    li.done("Bg_Name_Glyph", GLOW)
    b.write(os.path.join(chars, "..", "env", "bg_name.glb"))


def coffin(chars: str) -> None:
    """신하의 돌관(길이 2.7 m, 머리가 -Y)과 뚜껑. 뚜껑은 따로 움직인다: 원점 = 관 위에 바로 덮인 자리."""
    b, rng = L.loose(chars), random.Random(12)
    st, li, ir = S.Masonry(b), S.Masonry(b), S.Masonry(b)
    st.block("", [((0, 0, 0.0), 0.66, 1.46), ((0, 0, 0.12), 0.66, 1.46), ((0, 0, 0.17), 0.58, 1.38)], X, Y, 0.22, 0.02, tuple(PALE * 0.8))
    for x in (0.50, -0.50):                                                                            # 옆벽 · 머리와 발치 벽
        st.block("", [((x, -1.27, 0.42), 0.27, 0.075), ((x, 1.27, 0.42), 0.27, 0.075)], Z, X, 0.2, 0.012, tuple(PALE))
        for y in (-0.85, -0.28, 0.28, 0.85):                                                           # 벽마다 세운 이름돌
            slab(st, li, "", (x * 1.17, y, 0.66), (0, 0, -1), (math.copysign(1, x), 0, 0), 0.20, 0.46, 0.030, rng, True)
    for y in (1.27, -1.27):
        st.block("", [((-0.50, y, 0.42), 0.27, 0.075), ((0.50, y, 0.42), 0.27, 0.075)], Z, Y, 0.2, 0.012, tuple(PALE * 0.95))
    st.block("", [((0, 0, 0.17), 0.43, 1.20), ((0, 0, 0.21), 0.43, 1.20)], X, Y, 0.1, 0, (0.012, 0.012, 0.012))   # 속은 비었다
    st.done("Bg_Coffin", "boss_tablet")
    li.done("Bg_Coffin_Glyph", GLOW)
    b.write(os.path.join(chars, "..", "env", "bg_coffin.glb"))
    b = L.loose(chars)
    st, li = S.Masonry(b), S.Masonry(b)
    st.block("", [((0, 0, 0.0), 0.62, 1.42), ((0, 0, 0.11), 0.64, 1.44), ((0, 0, 0.20), 0.46, 1.24)], X, Y, 0.20, 0.018, tuple(PALE * 1.05), 0.0)
    slab(st, li, "", (0, -1.02, 0.225), (0, 1, 0), (0, 0, 1), 0.27, 1.95, 0.028, rng, True)
    st.done("Bg_Lid", "boss_tablet")
    li.done("Bg_Lid_Glyph", GLOW)
    b.write(os.path.join(chars, "..", "env", "bg_lid.glb"))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    a = ap.parse_args(sys.argv[1:])
    S.GROOVES = S.GROOVES + (GLOW, EYE)
    b = G.Body(os.path.join(a.chars, "foe_gatebearer.glb"))
    body(b)
    b.write(os.path.join(a.chars, "foe_bargon.glb"))
    name_slab(a.chars)
    coffin(a.chars)


if __name__ == "__main__":
    main()
