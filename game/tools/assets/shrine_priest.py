"""교단 사제장(g1.3.671): 수로의 빛 도관을 고치던 기술자. 끄는 것이 친절이라고 믿게 된 뒤에도 연장은 버리지 못했다.

오르엔(등을 진 수도사)·얼굴 없는 영주(곧은 장교)와 한눈에 갈리게: 촛불 끄는 덮개를 그대로 쓴 쇠 종과 얼굴을 가린 천, 등 뒤로 솟은 도관 셋,
한끝은 등 덮개 다른 끝은 관 집게인 긴 연장. 옷은 식은 재 빛, 안자락은 보랏빛 그늘. 앞에는 기름 먹은 가죽 앞치마를 둘렀다.
가슴의 유리 통은 비어 있다가, 마지막 등을 삼킨 뒤에만 빛난다(src/view/priest_view.gd).

  /tmp/bpy311/bin/python tools/assets/shrine_priest.py --chars assets/characters
→ foe_shrine_priest.glb(뼈대 = foe_gatebearer.glb 그대로), env/sp_lamp.glb(성소의 등), env/sp_pipe.glb(바닥에 박는 관)
"""
import argparse
import math
import os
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
ASH, ASH_TIP = (0.36, 0.345, 0.335), (0.150, 0.130, 0.150)      # 식은 재, 자락 끝은 그을렸다
SHADE, SHADE_TIP = (0.125, 0.074, 0.185), (0.060, 0.038, 0.092)  # 안자락의 보랏빛 그늘
HIDE = np.array((0.225, 0.130, 0.068))                           # 기름 먹은 앞치마
BRASS = np.array((0.42, 0.30, 0.15))
IRON = np.array((0.200, 0.195, 0.205))
CORE = "foe_glow_priest"                                         # 가슴의 유리 통
LAMP = "foe_glow_shrine"                                         # 성소의 등


def ring(kit, bone, c, r: float, h: float, col, u=X, v=Y, bevel=0.004) -> None:
    n = Vector(u).cross(Vector(v)).normalized()
    c = Vector(c)
    kit.block(bone, [(c - n * h, r * 0.94, r * 0.94), (c - n * h * 0.4, r, r), (c + n * h * 0.4, r, r), (c + n * h, r * 0.94, r * 0.94)], u, v, 0.58, bevel, col)


def staff(pl, dk, bone: str, grip, k: float) -> None:
    """긴 연장: 앞끝은 불을 덮는 종 모양 덮개, 뒤끝은 관을 무는 집게."""
    at = lambda y, x=0.0, z=0.0: Vector(grip) + Vector((x, -(y + 0.25), z)) * k   # noqa: E731  (쥔 자리가 가운데보다 뒤: 덮개 쪽이 길다)
    bk = lambda s: [(c, u * k, v * k) for c, u, v in s]   # noqa: E731
    dk.block(bone, bk([(at(-0.80), 0.017, 0.017), (at(1.02), 0.019, 0.019)]), X, Z, 0.55, 0, (0.085, 0.058, 0.040))
    for y in (-0.52, -0.16, 0.30, 0.72):
        pl.block(bone, bk([(at(y - 0.018), 0.026, 0.026), (at(y + 0.018), 0.026, 0.026)]), X, Z, 0.5, 0.004 * k, BRASS * 0.8)
    # 덮개: 좁은 목에서 벌어져 앞으로 입을 연다. 안은 그을음
    pl.block(bone, bk([(at(0.98), 0.030, 0.030), (at(1.06), 0.044, 0.044), (at(1.16), 0.100, 0.100), (at(1.32), 0.150, 0.150), (at(1.37), 0.172, 0.172), (at(1.40), 0.168, 0.168)]), X, Z, 0.58, 0.005 * k, BRASS)
    dk.block(bone, bk([(at(1.392), 0.150, 0.150), (at(1.405), 0.150, 0.150)]), X, Z, 0.58, 0, (0.020, 0.015, 0.024))
    # 집게: 굵은 턱 하나와 움직이는 턱 하나, 조임 나사
    pl.block(bone, bk([(at(-0.76), 0.034, 0.030), (at(-0.90), 0.046, 0.034), (at(-0.96), 0.040, 0.030)]), X, Z, 0.3, 0.005 * k, IRON)
    pl.block(bone, bk([(at(-0.92, 0.030), 0.020, 0.028), (at(-1.06, 0.085), 0.022, 0.028), (at(-1.22, 0.060), 0.014, 0.022), (at(-1.27, 0.030), 0.006, 0.016)]), X, Z, 0.3, 0.004 * k, IRON * 1.2)
    pl.block(bone, bk([(at(-0.92, -0.030), 0.018, 0.026), (at(-1.03, -0.070), 0.018, 0.026), (at(-1.15, -0.040), 0.012, 0.020)]), X, Z, 0.3, 0.004 * k, IRON * 1.2)
    ring(pl, bone, at(-0.87), 0.050 * k, 0.012 * k, BRASS, X, Z, 0.003)


def priest(b: G.Body) -> None:
    f = K.Flesh()
    f.ball("spine_03", (0, 0.050, 1.375), (0.158, 0.100, 0.150), 0.06)
    f.ball("spine_02", (0, 0.030, 1.235), (0.120, 0.088, 0.120), 0.06)
    f.ball("spine_01", (0, 0.025, 1.110), (0.108, 0.082, 0.100), 0.05)
    f.ball("pelvis", (0, 0.030, 0.985), (0.138, 0.102, 0.095), 0.05)
    for x in (1, -1):
        f.rod("spine_03", (x * 0.05, 0.055, 1.52), (x * 0.18, 0.065, 1.480), 0.050, 0.044, 0.04)
    f.rod("neck_01", (0, 0.05, 1.50), (0, 0.02, 1.64), 0.054, 0.050, 0.03)
    b.limbs(f, 0.050, 0.068, 1.14)
    f.relief = lambda p: 0.0045 * np.sin(p[..., 0] * 95 + 2 * np.sin(p[..., 1] * 30)) * (np.abs(p[..., 0]) > 0.2) * (np.abs(p[..., 0]) < 0.60) + 0.003 * R._noise(p, 6, (21, 40))

    def skin(p, ao):
        sleeve = np.clip((0.56 - np.abs(p[:, 0])) / 0.02, 0, 1)[:, None] * np.clip((p[:, 2] - 0.90) / 0.03, 0, 1)[:, None]
        c = np.array((0.060, 0.046, 0.038)) * (1 - sleeve) + np.array(SHADE) * 1.15 * sleeve                 # 소매는 안자락과 같은 천, 손은 두꺼운 가죽 장갑
        return c * (1 + 0.35 * R._noise(p, 3, (12, 25, 44))[:, None]) * ao[:, None] ** 1.2
    b.skin("Priest_Body", f, (-0.98, -0.28, -0.02), (0.98, 0.28, 1.70), 0.0140, 8000, skin, "boss_cloth", 0.018)

    # 안자락은 발목까지 둥글게, 겉자락은 앞이 트여 뒤로 끌린다
    b.robe("Priest_Under", 0.0, math.tau, 1.06, 0.09, (0.158, 0.130), (0.262, 0.262), 9.0, 0.016, SHADE, SHADE_TIP, 0.05, 64, 16)
    for nm, a0, a1, low, seed in (("L", 0.62, math.pi - 0.10, 0.13, 0.13), ("R", math.pi + 0.10, math.tau - 0.62, 0.18, 0.17)):
        b.robe(f"Priest_Over_{nm}", a0, a1, 1.10, low, (0.176, 0.146), (0.296, 0.318), 3.2, 0.020, ASH, ASH_TIP, seed, 30, 16)
    # 앞치마: 가슴에서 무릎까지 한 장. 가운데가 닳아 밝고 그을린 자국이 있다
    ni, nj = 18, 11
    rows, ws, cs = [], [], []
    for i in range(ni):
        t = i / (ni - 1)
        z = 1.375 - 0.86 * t
        half = 0.092 + 0.062 * min(t / 0.35, 1.0)
        row, w, c = [], [], []
        for j in range(nj):
            u = 2 * j / (nj - 1) - 1
            x = u * half
            y = -0.085 - 0.085 * min(t / 0.4, 1) - 0.085 * max(0, t - 0.35) + 0.055 * u * u + 0.006 * math.sin(7 * u + 5 * t)
            row.append((x, y, z + 0.015 * u * u * (1 if t > 0.9 else 0)))
            w.append(b.skirt_weight(math.atan2(x, 0.3), z) if z < 0.98 else {"spine_03": max(0.0, min(1.0, (z - 1.16) / 0.16)), "spine_01": 1 - max(0.0, min(1.0, (z - 1.16) / 0.16))})
            worn = math.exp(-(u * u * 3 + (t - 0.45) ** 2 * 14))
            burn = 1 - 0.75 * math.exp(-(((u - 0.45) / 0.28) ** 2 + ((t - 0.72) / 0.09) ** 2))
            c.append(HIDE * (0.72 + 0.75 * worn) * burn * (0.7 if abs(u) > 0.9 or i in (0, ni - 1) else 1.0))
        rows.append(row)
        ws.append(w)
        cs.append(c)
    b.cloth("Priest_Apron", rows, ws, cs, "boss_cloth", 0.009)
    # 어깨: 그을린 심지처럼 늘어뜨린 재 빛 천 조각 두 겹
    items = []
    for z, out, ln, n in ((1.545, 0.020, 0.30, 17), (1.565, 0.045, 0.19, 15)):
        for k in range(n):
            a = 0.42 + (math.tau - 0.84) * k / (n - 1)
            d = Vector((math.sin(a), -math.cos(a), 0))
            c = Vector((0, 0.055, z)) + Vector((d.x * (0.150 + out), d.y * (0.088 + out), 0))
            side = "l" if d.x > 0.45 else "r" if d.x < -0.45 else ""
            items.append((c, (d.x * 0.34, d.y * 0.22, -1), d, ln * (0.8 + 0.4 * ((k * 7) % 5) / 4), 0.070, {"spine_03": 0.5, f"clavicle_{side}": 0.5} if side else {"spine_03": 1.0}))
    b.strips("Priest_Mantle", items, ASH, ASH_TIP)

    f = K.Flesh()                                                                                    # 덮개 속의 머리: 그늘뿐이다
    f.ball("Head", (0, 0.010, 1.745), (0.088, 0.104, 0.110), 0.02)
    f.ball("neck_01", (0, 0.030, 1.600), (0.066, 0.066, 0.070), 0.03)
    b.skin("Priest_Head", f, (-0.13, -0.16, 1.50), (0.13, 0.16, 1.90), 0.0120, 700, lambda p, ao: np.array((0.018, 0.013, 0.022)) * np.ones((len(p), 1)), "boss_cloth", 0.012)

    pl, dk, le, br, core = (S.Masonry(b) for _ in range(5))
    # 고깔이 아니라 종: 촛불을 덮어 끄는 덮개를 그대로 썼다. 그을린 쇠에 놋쇠 테, 꼭대기의 긴 손잡이는 뒤로 휘어 내린다
    pl.block("Head", [((0, -0.014, 1.735), 0.178, 0.192), ((0, -0.012, 1.775), 0.158, 0.172), ((0, -0.006, 1.850), 0.142, 0.156), ((0, 0.002, 1.925), 0.126, 0.138), ((0, 0.010, 1.985), 0.094, 0.102), ((0, 0.016, 2.020), 0.048, 0.052), ((0, 0.018, 2.045), 0.022, 0.024)], X, Y, 0.58, 0.006, IRON * 0.62)
    br.block("Head", [((0, -0.014, 1.722), 0.182, 0.196), ((0, -0.014, 1.742), 0.188, 0.202), ((0, -0.013, 1.752), 0.176, 0.190)], X, Y, 0.58, 0.003, BRASS * 0.75)
    ring(br, "Head", (0, 0.004, 1.940), 0.128, 0.008, BRASS * 0.6)
    neck = [Vector(p) for p in ((0, 0.018, 2.035), (0, 0.030, 2.100), (0, 0.075, 2.150), (0, 0.150, 2.165), (0, 0.215, 2.130), (0, 0.250, 2.060))]
    for i in range(5):
        ax = (neck[i + 1] - neck[i]).normalized()
        br.block("Head", [(neck[i] - ax * 0.004, 0.013, 0.013), (neck[i + 1] + ax * 0.004, 0.012, 0.012)], X, ax.cross(X), 0.5, 0, BRASS * 0.8)
    ring(br, "Head", (0, 0.252, 2.030), 0.034, 0.008, BRASS, Y, Z)
    dk.block("Head", [((0, -0.012, 1.724), 0.160, 0.172), ((0, -0.012, 1.730), 0.160, 0.172)], X, Y, 0.58, 0, (0.012, 0.009, 0.015))
    veil = []                                                                                         # 테에서 내려온 가림천: 얼굴은 끝까지 보이지 않는다
    for lap, (n, ln, inn) in enumerate(((8, 0.30, 0.012), (7, 0.26, 0.0))):
        for k in range(n):
            a = math.tau * (k + 0.5 * lap) / n
            d = Vector((math.sin(a), -math.cos(a), 0))
            veil.append((Vector((d.x * (0.158 - inn), -0.014 + d.y * (0.170 - inn), 1.735)), (-d.x * 0.16, -d.y * 0.12, -1), d, ln * (0.86 + 0.28 * ((k * 5) % 7) / 6), 0.165, {"Head": 1.0}))
    b.strips("Priest_Veil", veil, (0.052, 0.034, 0.070), (0.020, 0.013, 0.028))
    # 목을 두른 가죽 깃, 가슴의 유리 통(빈 채로 매달린 등)
    le.block("neck_01", [((0, 0.045, 1.535), 0.128, 0.104), ((0, 0.040, 1.600), 0.092, 0.084)], X, Y, 0.55, 0.006, (0.075, 0.050, 0.036))
    for z in (1.335, 1.475):
        br.block("spine_03", [((0, -0.128, z - 0.012), 0.056, 0.046), ((0, -0.128, z + 0.012), 0.056, 0.046)], X, Y, 0.55, 0.003, BRASS)
    core.block("spine_03", [((0, -0.128, 1.345), 0.036, 0.030), ((0, -0.128, 1.405), 0.042, 0.035), ((0, -0.128, 1.465), 0.036, 0.030)], X, Y, 0.58, 0)
    for a in (0.6, 2.2, 3.9, 5.5):
        d = Vector((math.sin(a) * 0.050, -math.cos(a) * 0.041, 0))
        pl.block("spine_03", [(Vector((0, -0.128, 1.34)) + d, 0.005, 0.005), (Vector((0, -0.128, 1.47)) + d, 0.005, 0.005)], X, Y, 0.4, 0, IRON)
    for x in (1, -1):                                                                                 # 멜빵
        le.block("spine_03", [((x * 0.070, -0.105, 1.350), 0.017, 0.010), ((x * 0.100, -0.060, 1.500), 0.017, 0.010), ((x * 0.105, 0.030, 1.555), 0.017, 0.010)], X, Y, 0.3, 0.003, (0.085, 0.056, 0.036))
    # 허리: 연장띠. 망치, 열쇠 꾸러미, 관 토막
    le.block("pelvis", [((0, 0.020, 1.030), 0.190, 0.168), ((0, 0.020, 1.085), 0.182, 0.160)], X, Y, 0.55, 0.006, (0.075, 0.048, 0.032))
    br.block("pelvis", [((0, -0.150, 1.030), 0.034, 0.014), ((0, -0.150, 1.086), 0.034, 0.014)], X, Y, 0.3, 0.005, BRASS)
    dk.block("pelvis", [((-0.215, -0.030, 1.080), 0.013, 0.013), ((-0.232, -0.030, 0.790), 0.015, 0.015)], X, Y, 0.4, 0, (0.10, 0.066, 0.042))
    pl.block("pelvis", [((-0.213, -0.095, 1.100), 0.024, 0.024), ((-0.213, 0.045, 1.100), 0.028, 0.028)], X, Z, 0.35, 0.005, IRON)
    for k in range(4):
        a = 0.95 + 0.10 * k
        d = Vector((math.sin(a) * 0.205, 0.02 - math.cos(a) * 0.190, 0))
        br.block("pelvis", [(d + Z * 1.03, 0.007, 0.004), (d * 1.04 + Z * (0.915 - 0.018 * (k % 2)), 0.012, 0.004)], X, Y, 0.3, 0.002, BRASS * (0.8 + 0.12 * k))

    # 등: 멜 틀에 묶은 도관 셋. 오른쪽이 가장 길고, 저마다 다른 꼴로 끝난다(꺾인 관·밸브·찢긴 관)
    le.block("spine_02", [((0, 0.160, 1.08), 0.135, 0.022), ((0, 0.170, 1.30), 0.150, 0.022), ((0, 0.165, 1.50), 0.140, 0.022)], X, Y, 0.3, 0.006, (0.080, 0.052, 0.034))
    for x, z0, z1, r, col, y in ((-0.130, 0.86, 2.14, 0.046, BRASS * 0.85, 0.235), (0.010, 0.94, 1.92, 0.054, IRON * 1.05, 0.250), (0.145, 0.90, 1.76, 0.042, BRASS * 0.70, 0.235)):
        br.block("spine_03", [((x, y, z0), r, r), ((x * 1.12, y + 0.015, z1), r, r)], X, Y, 0.58, 0.003, col)
        for t in (0.02, 0.34, 0.70, 0.96):
            ring(pl, "spine_03", (x * (1 + 0.12 * t), y + 0.015 * t, z0 + (z1 - z0) * t), r * 1.28, 0.016, IRON * 0.85)
    br.block("spine_03", [((-0.146, 0.250, 2.12), 0.046, 0.046), ((-0.148, 0.240, 2.195), 0.046, 0.044), ((-0.150, 0.190, 2.235), 0.044, 0.044), ((-0.152, 0.110, 2.240), 0.044, 0.044)], X, Vector((0, 0.75, 0.66)), 0.58, 0.003, BRASS * 0.9)
    ring(pl, "spine_03", (-0.152, 0.105, 2.240), 0.060, 0.014, IRON, X, Z)
    dk.block("spine_03", [((-0.152, 0.092, 2.240), 0.040, 0.040), ((-0.152, 0.088, 2.240), 0.040, 0.040)], X, Z, 0.58, 0, (0.015, 0.010, 0.020))
    for i in range(6):                                                                                # 밸브 손잡이: 바퀴살 여섯
        a = math.tau * i / 6
        d = Vector((math.cos(a), 0, math.sin(a)))
        d2 = Vector((math.cos(a + math.tau / 6), 0, math.sin(a + math.tau / 6)))
        c = Vector((0.012, 0.335, 1.60))
        br.block("spine_03", [(c, 0.006, 0.006), (c + d * 0.082, 0.006, 0.006)], d.cross(Y), Y, 0.4, 0, BRASS)
        br.block("spine_03", [(c + d * 0.082, 0.010, 0.010), (c + d2 * 0.082, 0.010, 0.010)], Y, (d2 - d).cross(Y), 0.4, 0, BRASS)
    dk.block("spine_03", [((0.012, 0.290, 1.60), 0.014, 0.014), ((0.012, 0.345, 1.60), 0.014, 0.014)], X, Z, 0.5, 0, IRON)
    for i in range(5):
        a = math.tau * i / 5
        d = Vector((math.cos(a), math.sin(a), 0))
        br.block("spine_03", [(Vector((0.162, 0.250, 1.755)) + d * 0.036, 0.020, 0.005), (Vector((0.162, 0.250, 1.80 + 0.03 * (i % 3))) + d * 0.052, 0.004, 0.002)], d.cross(Z), d, 0.3, 0, BRASS)
    # 팔: 오른팔은 소매를 걷은 가죽 토시, 왼팔은 등의 관에서 이어진 쇠 토시(손등에 노즐)
    for s, x in (("l", 1), ("r", -1)):
        q = lambda a, y, z: (x * a, y, z)   # noqa: E731
        up, lo, ft = (f"{n}_{s}" for n in ("upperarm", "lowerarm", "foot"))
        dk.block(up, [(q(0.375, 0.07, 1.46), 0.068, 0.064), (q(0.450, 0.07, 1.455), 0.092, 0.086)], Y, Z, 0.5, 0.005, SHADE)
        le.block(lo, [(q(0.500, 0.07, 1.462), 0.050, 0.048), (q(0.680, 0.07, 1.460), 0.044, 0.042)], Y, Z, 0.5, 0.004, (0.090, 0.058, 0.036))
        for t in (0.53, 0.60, 0.66):
            dk.block(lo, [(q(t, 0.07, 1.461), 0.052, 0.050), (q(t + 0.012, 0.07, 1.461), 0.052, 0.050)], Y, Z, 0.5, 0, (0.045, 0.030, 0.022))
        le.block(ft, [(q(0.094, 0.135, 0.044), 0.050, 0.044), (q(0.094, 0.03, 0.058), 0.056, 0.058), (q(0.094, -0.075, 0.040), 0.054, 0.040)], X, Z, 0.5, 0.008, (0.060, 0.044, 0.034))
        le.block(f"ball_{s}", [(q(0.094, -0.070, 0.038), 0.055, 0.038), (q(0.094, -0.165, 0.026), 0.038, 0.025)], X, Z, 0.5, 0.008, (0.060, 0.044, 0.034))
    pl.block("lowerarm_l", [((0.515, 0.07, 1.462), 0.066, 0.062), ((0.590, 0.07, 1.466), 0.074, 0.070), ((0.690, 0.07, 1.460), 0.056, 0.052)], Y, Z, 0.42, 0.006, IRON * 0.9, 0.005)
    br.block("lowerarm_l", [((0.530, 0.07, 1.545), 0.026, 0.024), ((0.700, 0.07, 1.530), 0.026, 0.024)], Y, Z, 0.58, 0.003, BRASS)
    br.block("hand_l", [((0.715, 0.07, 1.525), 0.024, 0.022), ((0.790, 0.07, 1.515), 0.034, 0.030), ((0.815, 0.07, 1.512), 0.040, 0.036)], Y, Z, 0.58, 0.003, BRASS * 1.1)
    hose = [Vector(p) for p in ((0.150, 0.250, 1.70), (0.215, 0.255, 1.655), (0.270, 0.215, 1.590), (0.320, 0.155, 1.565))]
    for i in range(3):
        ax = (hose[i + 1] - hose[i]).normalized()
        dk.block("clavicle_l", [(hose[i], 0.021, 0.021), (hose[i + 1] + ax * 0.01, 0.021, 0.021)], ax.cross(Z), ax.cross(ax.cross(Z)), 0.58, 0, (0.050, 0.038, 0.036))
    dk.block("upperarm_l", [((0.315, 0.150, 1.565), 0.021, 0.021), ((0.460, 0.105, 1.553), 0.021, 0.021)], Y, Z, 0.58, 0, (0.050, 0.038, 0.036))
    dk.block("lowerarm_l", [((0.450, 0.100, 1.552), 0.021, 0.021), ((0.540, 0.072, 1.545), 0.021, 0.021)], Y, Z, 0.58, 0, (0.050, 0.038, 0.036))
    kit = [S.Masonry(b) for _ in range(2)]
    staff(*kit, "hand_r", F._hand_grip(b.arm, "r"), 1.0)
    for k in range(2):
        kit[k].done(f"Staff_{k}", "boss_iron")
    S.join(["Staff_0", "Staff_1"], "Priest_Staff")
    pl.done("Priest_Iron", "boss_iron")
    dk.done("Priest_Dark", "boss_iron")
    br.done("Priest_Brass", "boss_iron")
    le.done("Priest_Leather", "boss_cloth")
    core.done("Priest_Core", CORE)


def lamp(chars: str) -> None:
    """성소의 등(높이 2.5 m): 세 발 받침에서 올라온 관이 빛 담는 유리를 받치고, 위에 덮개가 열린 채 걸려 있다."""
    b = L.loose(chars)
    st, br, dk, li = (S.Masonry(b) for _ in range(4))
    st.block("", [((0, 0, -0.06), 0.52, 0.52), ((0, 0, 0.12), 0.48, 0.48)], X, Y, 0.58, 0.02, np.array((0.34, 0.33, 0.32)), 0.015)
    st.block("", [((0, 0, 0.12), 0.36, 0.36), ((0, 0, 0.26), 0.30, 0.30)], X, Y, 0.58, 0.02, np.array((0.38, 0.37, 0.35)))
    br.block("", [((0, 0, 0.24), 0.15, 0.15), ((0, 0, 0.42), 0.085, 0.085), ((0, 0, 1.42), 0.075, 0.075), ((0, 0, 1.56), 0.21, 0.21), ((0, 0, 1.62), 0.23, 0.23)], X, Y, 0.58, 0.008, BRASS)
    for z in (0.60, 0.98, 1.34):
        ring(br, "", (0, 0, z), 0.115, 0.03, BRASS * 0.75, X, Y, 0.006)
    li.block("", [((0, 0, 1.62), 0.10, 0.10), ((0, 0, 1.76), 0.165, 0.165), ((0, 0, 1.96), 0.14, 0.14), ((0, 0, 2.08), 0.05, 0.05)], X, Y, 0.58, 0)
    for i in range(4):
        a = math.tau * (i + 0.5) / 4
        d = Vector((math.cos(a), math.sin(a), 0))
        br.block("", [(d * 0.20 + Z * 1.60, 0.022, 0.016), (d * 0.24 + Z * 1.84, 0.020, 0.014), (d * 0.17 + Z * 2.12, 0.020, 0.014)], d.cross(Z), d, 0.3, 0.004, BRASS * 0.9)
    ring(br, "", (0, 0, 2.13), 0.19, 0.03, BRASS, X, Y, 0.006)
    # 열려 젖혀진 덮개(그가 끌 때 덮는 것과 같은 꼴)
    up = Vector((0, 0.62, 0.78)).normalized()
    c = Vector((0, 0.17, 2.18))
    dk.block("", [(c, 0.20, 0.20), (c + up * 0.05, 0.205, 0.205), (c + up * 0.24, 0.11, 0.11), (c + up * 0.40, 0.035, 0.035)], X, up.cross(X), 0.58, 0.006, IRON * 1.2)
    st.done("Lamp_Stone", "boss_marble")
    br.done("Lamp_Brass", "boss_iron")
    dk.done("Lamp_Lid", "boss_iron")
    li.done("Lamp_Light", LAMP)
    b.write(os.path.join(chars, "..", "env", "sp_lamp.glb"))


def stake(chars: str) -> None:
    """바닥에 박는 관(길이 2.1 m, 땅 위 1.7 m): 끝이 비스듬히 잘린 도관. 옆으로 난 구멍 넷에서 그늘이 샌다."""
    b = L.loose(chars)
    br, dk = S.Masonry(b), S.Masonry(b)
    br.block("", [((0, 0, -0.40), 0.05, 0.05), ((0, 0, -0.05), 0.15, 0.15), ((0, 0, 1.70), 0.14, 0.14)], X, Y, 0.58, 0.01, BRASS * 0.9)
    for z in (0.10, 0.95, 1.62):
        ring(dk, "", (0, 0, z), 0.20, 0.05, IRON, X, Y, 0.008)
    for i in range(4):
        d = Vector((math.cos(math.tau * i / 4), math.sin(math.tau * i / 4), 0))
        br.block("", [(d * 0.12 + Z * 0.55, 0.085, 0.085), (d * 0.26 + Z * 0.55, 0.10, 0.10)], d.cross(Z), Z, 0.58, 0.008, BRASS)
        dk.block("", [(d * 0.262 + Z * 0.55, 0.075, 0.075), (d * 0.268 + Z * 0.55, 0.075, 0.075)], d.cross(Z), Z, 0.58, 0, (0.012, 0.008, 0.018))
    dk.block("", [((0, 0, 1.70), 0.11, 0.11), ((0, 0, 1.705), 0.11, 0.11)], X, Y, 0.58, 0, (0.012, 0.008, 0.018))
    br.done("Stake_Brass", "boss_iron")
    dk.done("Stake_Iron", "boss_iron")
    b.write(os.path.join(chars, "..", "env", "sp_pipe.glb"))


def blot(chars: str) -> None:
    """도관 바닥에서 떠낸 그늘 한 덩이: 뒤로 늘어진 끈끈한 방울."""
    b = L.loose(chars)
    dk = S.Masonry(b)
    secs = []
    for i in range(10):
        t = i / 9
        r = 0.34 * math.sin(math.pi * min(t * 1.25, 1) ** 0.8) + 0.02 + (0.10 * (1 - t) if t > 0.6 else 0)
        secs.append((Vector((0.03 * math.sin(i * 1.7), 0.75 * t - 0.25, 0.10 * t * t + 0.03 * math.cos(i * 2.1))), max(r, 0.02), max(r * 0.8, 0.02)))
    dk.block("", secs, X, Z, 0.58, 0, (0.05, 0.035, 0.08))
    dk.done("Blot", LAMP)
    b.write(os.path.join(chars, "..", "env", "sp_blot.glb"))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    a = ap.parse_args(sys.argv[1:])
    S.GROOVES = S.GROOVES + (CORE, LAMP)
    body = G.Body(os.path.join(a.chars, "foe_gatebearer.glb"))
    priest(body)
    body.write(os.path.join(a.chars, "foe_shrine_priest.glb"))
    lamp(a.chars)
    stake(a.chars)
    blot(a.chars)
