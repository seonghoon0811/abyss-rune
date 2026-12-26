"""저수조의 얼음 군주(g1.3.674): 얼음을 손으로 메워 온 일꾼 우두머리. 왕관도 무기도 없다. 팔백 년 동안 금을 문지른 두 손만 있다.

다른 보스와 한눈에 갈리게: 늘 엎드려 있던 굽은 등에 천장에서 떨어진 물이 겹겹이 얼어 돌기둥처럼 자랐고,
메운 얼음이 손에 붙고 또 붙어 팔꿈치 아래가 통째로 얼음 덩이다. 몸은 누빈 솜옷과 가죽 앞치마, 귀 덮는 솜 두건, 수염은 고드름.

  /tmp/bpy311/bin/python tools/assets/ice_lord.py --chars assets/characters
→ foe_ice_lord.glb(뼈대 = foe_gatebearer.glb 그대로), env/il_chunk.glb(뜯어 던지는 얼음), env/il_spike.glb(솟는 고드름)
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
FELT = np.array((0.150, 0.118, 0.092))        # 솜옷: 물이 밴 흙빛
FROST = np.array((0.62, 0.68, 0.72))
APRON = np.array((0.135, 0.070, 0.040))
STRAP = (0.070, 0.050, 0.036)
HORN = (0.30, 0.25, 0.18)
ICE = "boss_ice"                               # character_model.gd rime_mat()
EYE = "foe_glow_rime"
CLEAR, MILK = np.array((0.16, 0.30, 0.36)), np.array((0.62, 0.74, 0.80))


def frosted(p, base, at: float, wide: float = 0.10):
    """위를 본 자리와 at 높이 위로 서리가 앉는다."""
    k = np.clip((p[:, 2] - at) / wide, 0, 1) * np.clip(0.35 + 1.5 * R._noise(p, 5, (14, 31)), 0, 1)
    return base + (FROST - base) * k[:, None] * 0.8


def icicle(kit, bone, c, ln: float, r: float, rng, lean=(0, 0)) -> None:
    c = Vector(c)
    d = Vector((lean[0], lean[1], -1)).normalized()
    secs = [(c - d * r * 0.8, r * 0.7, r * 0.7), (c, r, r * 0.9)]
    for t in (0.22, 0.45, 0.70, 0.90, 1.0):
        q = r * (1 - t) ** 0.85 * (1.0 + 0.16 * math.sin(t * 17 + rng.random() * 6)) + 0.0012
        secs.append((c + d * ln * t, q, q * 0.9))
    kit.block(bone, secs, X, Y, 0.5, 0, tuple(CLEAR + (MILK - CLEAR) * rng.uniform(0.15, 0.6)))


def body(b: G.Body) -> None:
    rng = random.Random(41)
    f = K.Flesh()                                                                                    # 넓고 두꺼운 등, 굵은 목
    f.ball("spine_03", (0, 0.065, 1.400), (0.225, 0.140, 0.165), 0.07)
    f.ball("spine_03", (0, 0.120, 1.470), (0.170, 0.095, 0.105), 0.07)                               # 굽은 등의 혹
    f.ball("spine_02", (0, 0.030, 1.235), (0.180, 0.130, 0.130), 0.07)
    f.ball("spine_01", (0, 0.015, 1.110), (0.172, 0.132, 0.110), 0.06)
    f.ball("pelvis", (0, 0.025, 0.985), (0.172, 0.128, 0.105), 0.06)
    for x in (1, -1):
        f.rod("spine_03", (x * 0.05, 0.065, 1.53), (x * 0.20, 0.070, 1.485), 0.075, 0.070, 0.05)
    f.rod("neck_01", (0, 0.05, 1.50), (0, 0.02, 1.64), 0.082, 0.074, 0.04)
    b.limbs(f, 0.074, 0.092, 1.30)

    def quilt(p):                                                                                     # 누빔: 가로 골, 소매는 팔 둘레 골
        sleeve = np.abs(p[..., 0]) > 0.24
        ridge = np.where(sleeve, np.abs(np.sin(p[..., 0] * 52)), np.abs(np.sin(p[..., 2] * 46)))
        return 0.010 * (ridge ** 0.6 - 0.6) * (p[..., 2] > 0.90) + 0.003 * R._noise(p, 6, (21, 40))
    f.relief = quilt

    def skin(p, ao):
        coat = np.clip((p[:, 2] - 0.90) / 0.03, 0, 1)[:, None]
        sleeve = np.abs(p[:, 0]) > 0.24
        ridge = np.where(sleeve, np.abs(np.sin(p[:, 0] * 52)), np.abs(np.sin(p[:, 2] * 46)))[:, None]
        c = np.array((0.050, 0.042, 0.038)) * (1 - coat) + FELT * (0.45 + 0.75 * ridge ** 0.5) * coat
        c = c * (1 + 0.35 * R._noise(p, 3, (12, 25, 44))[:, None])
        c = frosted(p, c, 1.40)
        cold = np.clip((np.abs(p[:, 0]) - 0.40) / 0.10, 0, 1)[:, None]                              # 팔꿈치로 갈수록 언다
        return (c + (FROST * 0.8 - c) * cold * 0.75) * ao[:, None] ** 1.2
    b.skin("Ice_Body", f, (-0.98, -0.32, -0.02), (0.98, 0.34, 1.72), 0.0140, 9500, skin, "boss_cloth", 0.020)

    # 솜옷 자락: 언 채로 뻣뻣하게 벌어졌다. 앞은 트이고 뒤가 길다
    for nm, a0, a1, low, seed in (("L", 0.78, math.pi - 0.05, 0.34, 0.16), ("R", math.pi + 0.05, math.tau - 0.78, 0.28, 0.20)):
        b.robe(f"Ice_Coat_{nm}", a0, a1, 1.06, low, (0.200, 0.158), (0.330, 0.330), 2.0, 0.020, tuple(FELT * 0.9), tuple(FROST * 0.8), seed, 30, 14)
    ni, nj = 16, 11                                                                                  # 앞치마: 무릎으로 기느라 아래가 닳아 희다
    rows, ws, cs = [], [], []
    for i in range(ni):
        t = i / (ni - 1)
        z = 1.36 - 0.90 * t
        half = 0.105 + 0.085 * min(t / 0.35, 1.0)
        row, w, c = [], [], []
        for j in range(nj):
            u = 2 * j / (nj - 1) - 1
            x = u * half
            y = -0.120 - 0.075 * min(t / 0.4, 1) - 0.080 * max(0, t - 0.35) + 0.065 * u * u + 0.007 * math.sin(7 * u + 5 * t)
            row.append((x, y, z + 0.03 * math.sin(u * 9) * (t > 0.95)))
            w.append(b.skirt_weight(math.atan2(x, 0.3), z) if z < 0.98 else {"spine_03": max(0.0, min(1.0, (z - 1.16) / 0.16)), "spine_01": 1 - max(0.0, min(1.0, (z - 1.16) / 0.16))})
            worn = math.exp(-(u * u * 2 + (t - 0.78) ** 2 * 20))
            c.append((APRON * (0.75 + 0.5 * rng.random() * 0.4) * (0.7 if abs(u) > 0.9 else 1.0)) * (1 - 0.7 * worn) + FROST * 0.7 * 0.7 * worn)
        rows.append(row)
        ws.append(w)
        cs.append(c)
    b.cloth("Ice_Apron", rows, ws, cs, "boss_cloth", 0.010)

    f = K.Flesh()                                                                                    # 귀 덮는 솜 두건과 어깨까지 내린 목도리
    f.ball("Head", (0, 0.020, 1.785), (0.122, 0.140, 0.128), 0.03)
    f.ball("Head", (0, 0.050, 1.690), (0.126, 0.110, 0.105), 0.04)
    for x in (1, -1):
        f.ball("Head", (x * 0.112, -0.010, 1.690), (0.036, 0.062, 0.100), 0.03)
        f.ball("Head", (x * 0.105, -0.035, 1.605), (0.026, 0.040, 0.060), 0.03)
    f.ball("Head", (0, -0.100, 1.850), (0.105, 0.030, 0.034), 0.03)                                  # 이마의 두툼한 단
    f.ball("neck_01", (0, 0.040, 1.590), (0.135, 0.125, 0.060), 0.05)
    f.ball("spine_03", (0, 0.055, 1.535), (0.175, 0.145, 0.050), 0.05)
    f.ball("Head", (0, -0.165, 1.725), (0.068, 0.100, 0.092), 0.02)                                  # 얼굴 구멍
    f.cut()
    f.relief = lambda p: 0.005 * R._noise(p, 5, (28, 55)) + 0.004 * np.abs(np.sin(np.arctan2(p[..., 0], p[..., 1]) * 9)) * (p[..., 2] > 1.64)

    def hood(p, ao):
        c = np.array((0.115, 0.078, 0.052)) * (0.8 + 0.6 * R._noise(p, 4, (18, 40))[:, None])
        c = np.where((np.linalg.norm((p - np.array((0, -0.13, 1.725))) / np.array((0.074, 0.075, 0.098)), axis=1) < 1.0)[:, None], np.array((0.012, 0.012, 0.014)), c)
        return frosted(p, c, 1.80, 0.09) * ao[:, None] ** 1.3
    b.skin("Ice_Hood", f, (-0.26, -0.26, 1.46), (0.26, 0.26, 1.96), 0.0105, 5000, hood, "boss_cloth", 0.018)

    ice, dk, eye = S.Masonry(b), S.Masonry(b), S.Masonry(b)
    f = K.Flesh()                                                                                    # 두건 속의 언 얼굴: 광대와 코만 드러난 마른 얼굴
    f.ball("Head", (0, -0.040, 1.725), (0.066, 0.070, 0.090), 0.02)
    f.ball("Head", (0, -0.112, 1.715), (0.014, 0.022, 0.032), 0.014)
    for x in (1, -1):
        f.ball("Head", (x * 0.038, -0.088, 1.705), (0.022, 0.018, 0.016), 0.014)
        f.ball("Head", (x * 0.030, -0.098, 1.768), (0.030, 0.016, 0.012), 0.012)                     # 눈두덩
    b.skin("Ice_Face", f, (-0.10, -0.16, 1.61), (0.10, 0.06, 1.84), 0.0080, 1400, lambda p, ao: (np.array((0.24, 0.255, 0.27)) * (0.8 + 0.5 * R._noise(p, 5, (30, 61))[:, None])) * ao[:, None] ** 1.6, "boss_skin", 0.012)
    for x in (0.029, -0.029):
        eye.block("Head", [((x, -0.106, 1.746), 0.0115, 0.0050), ((x, -0.112, 1.746), 0.0085, 0.0035)], X, Z, 0.5, 0)
    # 수염과 눈썹: 고드름
    for lap, (n, y, z, ln) in enumerate(((9, -0.098, 1.672, 0.24), (8, -0.112, 1.690, 0.17), (6, -0.122, 1.700, 0.10))):
        for k in range(n):
            u = 2 * k / (n - 1) - 1
            icicle(ice, "Head", (u * (0.082 - lap * 0.012), y + 0.045 * u * u, z - 0.012 * abs(u)), ln * (1 - 0.45 * abs(u)) * rng.uniform(0.75, 1.2), 0.0145 - 0.002 * lap, rng, (u * 0.12, -0.10))
    for u in (-0.05, -0.03, 0.028, 0.052):
        icicle(ice, "Head", (u, -0.121, 1.782), rng.uniform(0.028, 0.050), 0.0075, rng)

    # 등에 자란 얼음: 천장 물이 떨어져 겹겹이 언 기둥. 뒤에서 보면 사람보다 얼음 바위가 먼저 보인다
    g = K.Flesh()
    g.ball("spine_03", (0.010, 0.215, 1.470), (0.215, 0.115, 0.170), 0.06)
    g.ball("spine_02", (-0.020, 0.200, 1.270), (0.175, 0.090, 0.140), 0.06)
    # 그 위로 뒤로 누운 얼음 기둥들: 부러지고 다시 언 모난 조각
    for x, y, z, h, r, tx, ty in ((0.010, 0.215, 1.50, 0.50, 0.092, 0.05, 0.42), (-0.120, 0.205, 1.48, 0.36, 0.076, -0.30, 0.50), (0.135, 0.200, 1.48, 0.27, 0.070, 0.42, 0.45), (-0.050, 0.265, 1.40, 0.32, 0.072, -0.12, 0.95), (0.085, 0.270, 1.36, 0.24, 0.066, 0.25, 1.05),
            (0.215, 0.130, 1.47, 0.20, 0.056, 0.85, 0.30), (-0.215, 0.130, 1.47, 0.26, 0.060, -0.80, 0.30), (0.0, 0.265, 1.24, 0.20, 0.070, 0.10, 1.5), (-0.150, 0.225, 1.27, 0.16, 0.056, -0.8, 1.2), (0.155, 0.220, 1.24, 0.17, 0.056, 0.8, 1.2)):
        d = Vector((tx, ty, 1)).normalized()
        c, u = Vector((x, y, z)), d.cross(Y).normalized()
        v = d.cross(u)
        t = tuple(CLEAR + (MILK - CLEAR) * rng.uniform(0.0, 0.45))
        ice.block("spine_03" if z > 1.3 else "spine_02", [(c - d * 0.06, r * 0.9, r * 0.9), (c + d * h * 0.35, r, r * 0.88), (c + d * h * 0.72, r * 0.70, r * 0.60), (c + d * h * 0.90 + u * r * 0.15, r * 0.34, r * 0.26), (c + d * h + u * r * 0.22, 0.004, 0.004)], u, v, 0.30, 0.007, t)
    for k in range(13):                                                                              # 옆으로 흘러내리다 언 줄기
        u = 2 * k / 12 - 1
        g.rod("spine_02", (u * 0.19, 0.235 - 0.07 * u * u, 1.36), (u * 0.205, 0.225 - 0.08 * u * u, 1.13 - 0.10 * ((k * 5) % 4) / 3), 0.034, 0.012, 0.030)
    g.relief = lambda p: 0.006 * np.sin(p[..., 2] * 62 + 3 * np.sin(p[..., 0] * 14)) + 0.004 * R._noise(p, 5, (18, 37))

    def rime(p, ao):
        k = np.clip(0.02 + 0.8 * R._noise(p, 5, (9, 20, 41)) + 0.35 * np.sin(p[:, 2] * 62 + 3 * np.sin(p[:, 0] * 14)), 0, 1)[:, None]
        return (CLEAR + (MILK - CLEAR) * k) * ao[:, None] ** 0.8
    b.skin("Ice_Back", g, (-0.36, 0.02, 0.96), (0.36, 0.52, 2.02), 0.0130, 6500, rime, ICE, 0.020)

    # 손: 메운 얼음이 겹겹이 붙어 팔꿈치 아래가 통째로 덩이가 됐다. 손가락 넷이 굵은 얼음 조각으로 남아 있다
    for s, x in (("l", 1), ("r", -1)):
        el, wr = b.at(f"upperarm_{s}")[1], b.at(f"lowerarm_{s}")[1]
        ax = Vector(wr - el).normalized()
        lo, h = f"lowerarm_{s}", f"hand_{s}"
        up = ax.cross(Y).normalized()
        P = lambda t, y=0.0, z=0.0: Vector(el) + Vector(wr - el) * t + Y * y + Z * z   # noqa: E731
        m = K.Flesh()
        for t, r in ((0.30, 0.066), (0.55, 0.088), (0.80, 0.104)):
            m.ball(lo, P(t), (0.070, r, r * 0.95), 0.05)
        m.rod(lo, P(0.12), P(0.95), 0.058, 0.100, 0.04)
        pm = Vector(wr) + ax * 0.075
        m.ball(h, pm, (0.112, 0.124, 0.082), 0.05)
        m.ball(h, pm + ax * 0.075, (0.066, 0.128, 0.072), 0.045)
        for k, (y, ln, r) in enumerate(((-0.090, 0.150, 0.036), (-0.030, 0.185, 0.040), (0.034, 0.180, 0.040), (0.094, 0.135, 0.035))):
            fn = ("index", "middle", "ring", "pinky")[k]
            a = pm + ax * 0.085 + Y * y
            m.rod(f"{fn}_01_{s}", a, a + ax * ln * 0.55 - Z * 0.008, r, r * 0.92, 0.022)
            m.rod(f"{fn}_02_{s}", a + ax * ln * 0.55 - Z * 0.008, a + ax * ln - Z * 0.030, r * 0.92, r * 0.60, 0.018)
        a = pm - Y * 0.095
        m.rod(f"thumb_01_{s}", a, a + ax * 0.055 - Y * 0.062, 0.040, 0.034, 0.025)
        m.rod(f"thumb_02_{s}", a + ax * 0.055 - Y * 0.062, a + ax * 0.125 - Y * 0.082, 0.034, 0.020, 0.018)
        m.relief = lambda p: 0.006 * np.abs(np.sin(p[..., 0] * 48 + 2.2 * np.sin(p[..., 1] * 26))) + 0.004 * R._noise(p, 5, (22, 45))
        x0, x1 = sorted((x * 0.40, x * 1.12))
        b.skin(f"Ice_Hand_{s}", m, (x0, -0.26, 1.24), (x1, 0.32, 1.68), 0.0115, 6500, rime, ICE, 0.016)
        for t, y, z, w, h in ((0.30, 0.02, 0.055, 0.050, 0.10), (0.55, -0.055, 0.060, 0.058, 0.13), (0.62, 0.060, 0.062, 0.055, 0.12), (0.86, 0.0, 0.085, 0.064, 0.12), (0.88, 0.095, 0.045, 0.046, 0.10), (0.84, -0.100, 0.040, 0.046, 0.10)):   # 팔등과 손등에 덧난 모난 조각(손목 쪽이 뿌리)
            q, d = P(t, y, z), (Vector((0, y * 6, 0.55)) - ax * 0.85).normalized()
            v = d.cross(Y).normalized()
            ice.block(lo, [(q - d * 0.03, w, w * 0.6), (q + d * h * 0.55, w * 0.80, w * 0.45), (q + d * h, w * 0.10, w * 0.08)], Y, v, 0.3, 0.005, tuple(CLEAR + (MILK - CLEAR) * rng.uniform(0.0, 0.5)))
        for k in range(9):                                                                           # 팔 밑에 늘어진 고드름
            t = 0.16 + 0.80 * k / 8
            icicle(ice, lo, P(t, 0.02 * math.sin(k * 2.4), -0.060 - 0.025 * t), rng.uniform(0.06, 0.17) * (0.6 + 0.6 * t), 0.015, rng, (x * 0.04, 0))
        dk.block(f"upperarm_{s}", [((x * 0.402, 0.07, 1.46), 0.098, 0.092), ((x * 0.440, 0.07, 1.46), 0.104, 0.096)], Y, Z, 0.5, 0.006, STRAP)
        th, ca, ft = (f"{n}_{s}" for n in ("thigh", "calf", "foot"))
        dk.block(ca, [((x * 0.094, -0.045, 0.62), 0.072, 0.044), ((x * 0.094, -0.082, 0.535), 0.084, 0.046), ((x * 0.094, -0.050, 0.44), 0.066, 0.038)], X, Y, 0.4, 0.010, tuple(APRON * 1.2))   # 무릎받이
        for z in (0.37, 0.30, 0.23, 0.16):                                                                 # 각반을 동인 끈
            dk.block(ca, [((x * 0.097, 0.036, z - 0.030), 0.066, 0.064), ((x * 0.097, 0.036, z + 0.026), 0.072, 0.070)], X, Y, 0.5, 0.004, STRAP)
        dk.block(ft, [((x * 0.094, 0.140, 0.046), 0.058, 0.046), ((x * 0.094, 0.03, 0.066), 0.070, 0.066), ((x * 0.094, -0.085, 0.045), 0.068, 0.045)], X, Z, 0.5, 0.010, (0.075, 0.056, 0.042))
        dk.block(f"ball_{s}", [((x * 0.094, -0.080, 0.043), 0.069, 0.043), ((x * 0.094, -0.180, 0.030), 0.048, 0.029)], X, Z, 0.5, 0.010, (0.075, 0.056, 0.042))
        for u in (-0.045, 0.0, 0.045):                                                               # 얼음을 딛는 징
            dk.block(f"ball_{s}", [((x * 0.094 + u, -0.150, 0.030), 0.010, 0.010), ((x * 0.094 + u, -0.215, 0.006), 0.004, 0.004)], X, Z, 0.4, 0, HORN)
    # 허리띠와 자락 끝의 고드름
    dk.block("pelvis", [((0, 0.020, 1.040), 0.206, 0.164), ((0, 0.020, 1.095), 0.200, 0.158)], X, Y, 0.55, 0.008, STRAP)
    for k in range(22):
        a = 0.95 + (math.tau - 1.9) * k / 21
        z = 0.46 + 0.06 * math.sin(k * 2.7)
        icicle(ice, max(b.skirt_weight(a, z).items(), key=lambda q: q[1])[0], (math.sin(a) * 0.318, 0.02 - math.cos(a) * 0.318, z), rng.uniform(0.08, 0.24), 0.014, rng, (math.sin(a) * 0.1, -math.cos(a) * 0.1))
    ice.done("Ice_Icicles", ICE)
    dk.done("Ice_Dark", "boss_cloth")
    eye.done("Ice_Eye", EYE)


def chunk(chars: str) -> None:
    """바닥에서 뜯어낸 얼음 판 덩이."""
    b = L.loose(chars)
    ice, rng = S.Masonry(b), random.Random(5)
    for c, u, v, w, h in (((0, 0, 0), 0.50, 0.42, 0.22, 0), ((0.22, 0.10, 0.14), 0.26, 0.30, 0.20, 1), ((-0.24, -0.12, -0.12), 0.28, 0.22, 0.18, 2), ((0.05, -0.30, 0.10), 0.20, 0.18, 0.26, 3)):
        a = h * 1.3
        d = Vector((math.cos(a), math.sin(a), 0.25)).normalized()
        e = d.cross(Z).normalized()
        c = Vector(c)
        ice.block("", [(c - d.cross(e) * w, u * 0.72, v * 0.7), (c, u, v), (c + d.cross(e) * w, u * 0.66, v * 0.76)], d, e, 0.30, 0.02, tuple(CLEAR + (MILK - CLEAR) * rng.uniform(0.2, 0.7)))
    ice.done("Il_Chunk", ICE)
    b.write(os.path.join(chars, "..", "env", "il_chunk.glb"))


def spike(chars: str) -> None:
    """바닥에서 솟는 고드름 다발. 가운데가 가장 높고 앞(-Y)으로 기운다."""
    b = L.loose(chars)
    ice, rng = S.Masonry(b), random.Random(9)
    for k in range(9):
        a, r = k * 2.4, 0.0 if k == 0 else 0.22 + 0.045 * k
        c = Vector((math.cos(a) * r, math.sin(a) * r, -0.12))
        h = 2.3 if k == 0 else rng.uniform(0.75, 1.65)
        d = Vector((math.cos(a) * 0.30 * (k > 0), math.sin(a) * 0.30 * (k > 0) - 0.12, 1)).normalized()
        w = 0.20 if k == 0 else rng.uniform(0.10, 0.16)
        u = d.cross(Y).normalized()
        ice.block("", [(c, w, w), (c + d * h * 0.30, w * 0.92, w * 0.86), (c + d * h * 0.68, w * 0.56, w * 0.52), (c + d * h, 0.012, 0.012)], u, d.cross(u), 0.36, 0.008, tuple(CLEAR + (MILK - CLEAR) * rng.uniform(0.1, 0.8)))
    ice.done("Il_Spike", ICE)
    b.write(os.path.join(chars, "..", "env", "il_spike.glb"))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    a = ap.parse_args(sys.argv[1:])
    b = G.Body(os.path.join(a.chars, "foe_gatebearer.glb"))
    body(b)
    b.write(os.path.join(a.chars, "foe_ice_lord.glb"))
    chunk(a.chars)
    spike(a.chars)


if __name__ == "__main__":
    main()
