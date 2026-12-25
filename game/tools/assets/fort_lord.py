"""얼굴 없는 영주(g1.3.669): 외곽 요새의 수비대장. 투구가 얼굴에 녹아 붙었고, 쇳물이 목과 왼어깨로 흘러내린 채 굳었다.

드랄(판을 덧댄 거구)과 한눈에 갈리게: 마르고 곧은 장교의 몸, 앞이 트인 긴 외투, 이음매 없이 흘러내린 쇠, 사람 키 둘의 창.
어깨에서 허리로 건너지른 사슬에 짐표 아홉이 달렸다. 그가 짐을 하나 셀 때마다 표 하나에 불이 든다(src/view/fort_lord_view.gd).

  /tmp/bpy311/bin/python tools/assets/fort_lord.py --chars assets/characters
→ foe_fort_lord.glb(뼈대 = foe_gatebearer.glb 그대로), env/fl_spear.glb(던진 창), env/fl_load.glb(덮개 씌운 짐: 덮개 = Load_Cover, 속 = Load_Core)
"""
import argparse
import math
import os
import sys

import bpy  # noqa: F401  (bmesh·mathutils보다 먼저)
import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import giant_body as G  # noqa: E402
import stone_giant as S  # noqa: E402

K, F, R = G.K, G.F, G.R
X, Y, Z = S.X, S.Y, S.Z
SCALE = 1.72                                  # balance enemies.fort_lord.scale
COAT, HEM = (0.070, 0.088, 0.078), (0.16, 0.105, 0.060)   # 수비대의 잿빛 풀색, 단은 녹물이 뱄다
CAPE, CAPE_TIP = (0.105, 0.070, 0.046), (0.20, 0.13, 0.075)
IRON = np.array((0.215, 0.205, 0.190))
RUST = np.array((0.235, 0.105, 0.045))
DARK = (0.060, 0.058, 0.056)
BOOT = (0.062, 0.050, 0.040)
JADE = "foe_glow_lord"
TALLY = [f"foe_glow_lord_{k}" for k in range(9)]
EYE = "foe_glow_lord_eye"


def melted(p, ao, low: float = 1.36):
    """식은 쇳물: 흘러내린 줄마다 밝고 어둡고, 아래로 갈수록 녹이 슬었다."""
    face = np.clip((1.68 - p[:, 2]) / 0.08, 0, 1)                      # 민얼굴은 매끈하고 턱 아래부터 줄이 진다
    run = 0.5 + 0.5 * (0.12 + 0.88 * face[:, None]) * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 11 + 2.2 * np.sin(p[:, 2] * 21))[:, None]
    rust = np.clip(R._noise(p, 4, (9, 19, 34)) * 1.1 + (low + 0.16 - p[:, 2]) * 1.6, 0, 1)[:, None]
    c = IRON * (0.72 + 0.62 * run) * (1 + 0.25 * R._noise(p, 7, (31, 57))[:, None])
    return (c + (RUST * (0.7 + 0.6 * run) - c) * rust * 0.8) * ao[:, None] ** 1.5


def lord(b: G.Body) -> None:
    f = K.Flesh()
    f.ball("spine_03", (0, 0.045, 1.385), (0.178, 0.112, 0.150), 0.06)
    f.ball("spine_02", (0, 0.025, 1.235), (0.132, 0.095, 0.120), 0.06)
    f.ball("spine_01", (0, 0.025, 1.110), (0.112, 0.086, 0.100), 0.05)
    f.ball("pelvis", (0, 0.030, 0.985), (0.142, 0.105, 0.095), 0.05)
    for x in (1, -1):
        f.rod("spine_03", (x * 0.05, 0.055, 1.52), (x * 0.18, 0.065, 1.490), 0.055, 0.050, 0.04)
        f.ball("spine_03", (x * 0.080, -0.045, 1.405), (0.080, 0.042, 0.075), 0.03)
    f.rod("neck_01", (0, 0.05, 1.50), (0, 0.02, 1.64), 0.066, 0.060, 0.03)
    b.limbs(f, 0.055, 0.076, 1.12)
    f.relief = lambda p: 0.0035 * np.sin(p[..., 0] * 120) * (np.abs(p[..., 0]) > 0.2) * (np.abs(p[..., 0]) < 0.66) + 0.003 * R._noise(p, 6, (21, 40))

    def skin(p, ao):
        coat = np.clip((0.52 - np.abs(p[:, 0])) / 0.02, 0, 1)[:, None] * np.clip((p[:, 2] - 0.90) / 0.03, 0, 1)[:, None]   # 외투 몸판과 소매, 그 밖은 가죽 장갑과 바지
        c = np.array((0.055, 0.048, 0.042)) * (1 - coat) + np.array(COAT) * coat
        return c * (1 + 0.35 * R._noise(p, 3, (12, 25, 44))[:, None]) * ao[:, None] ** 1.2
    b.skin("Lord_Body", f, (-0.98, -0.28, -0.02), (0.98, 0.28, 1.86), 0.0140, 8500, skin, "boss_cloth", 0.018)

    # 외투 자락: 앞이 활짝 트이고 옆과 뒤도 갈라진 네 폭. 종처럼 둘러싸면 멀리서 치마로 보인다(드랄 때의 교훈)
    for nm, a0, a1, low, seed in (("Fl", 0.66, 1.50, 0.42, 0.10), ("Bl", 1.60, math.pi - 0.07, 0.22, 0.16), ("Br", math.pi + 0.07, math.tau - 1.60, 0.30, 0.20), ("Fr", math.tau - 1.50, math.tau - 0.66, 0.36, 0.14)):
        b.robe(f"Lord_Coat_{nm}", a0, a1, 1.08, low, (0.176, 0.142), (0.238, 0.252), 1.7, 0.017, COAT, HEM, seed, 22, 16)
    b.robe("Lord_Skirt", -0.50, 0.50, 1.05, 0.66, (0.168, 0.136), (0.184, 0.178), 1.6, 0.008, (0.050, 0.046, 0.042), HEM, 0.08, 16)
    # 오른어깨를 덮은 녹빛 어깨 망토: 뒤로 길게, 앞은 짧게 겹쳐 내린 조각들
    rows = []
    for ring, (z, out, ln, n) in enumerate(((1.555, 0.060, 0.34, 9), (1.535, 0.030, 0.50, 8))):
        for k in range(n):
            a = -0.55 + 3.6 * k / (n - 1)                    # 앞(0)에서 오른쪽을 돌아 등 뒤로
            d = Vector((-math.sin(a), -math.cos(a), 0))
            c = Vector((-0.115, 0.055, z)) + Vector((d.x * 0.125, d.y * (0.105 + out * 0.4), 0)) + d * out * 0.5
            long = ln * (0.75 + 0.55 * max(0.0, -d.y * -1.0))
            w = {"spine_03": 0.55, "clavicle_r": 0.45} if d.x < -0.4 else {"spine_03": 1.0}
            rows.append((c, (d.x * 0.22, d.y * 0.16, -1), d, long, 0.105, w))
    b.strips("Lord_Mantle", rows, CAPE, CAPE_TIP)

    # 녹아 붙은 투구: 눈도 입도 없는 매끈한 앞면이 턱 아래로 흘러내려 깃과 왼어깨에 붙은 채 굳었다
    f = K.Flesh()
    f.ball("Head", (0, 0.016, 1.765), (0.108, 0.130, 0.122), 0.02)
    f.ball("Head", (0, -0.050, 1.695), (0.080, 0.092, 0.132), 0.030)                                  # 이음매 없는 민얼굴
    f.ball("Head", (0, 0.060, 1.660), (0.098, 0.090, 0.090), 0.040)
    f.ball("Head", (0.004, 0.030, 1.895), (0.017, 0.125, 0.080), 0.014)                               # 장교의 볏: 앞은 곧고 뒤는 녹아 왼쪽으로 주저앉았다
    f.ball("Head", (0.014, 0.105, 1.935), (0.018, 0.085, 0.082), 0.018)
    f.rod("Head", (0.020, 0.150, 1.965), (0.060, 0.215, 1.905), 0.024, 0.017, 0.020)
    f.rod("Head", (0.060, 0.215, 1.905), (0.078, 0.232, 1.790), 0.017, 0.008, 0.012)
    f.ball("neck_01", (0, 0.045, 1.585), (0.108, 0.104, 0.058), 0.05)
    f.ball("spine_03", (0, 0.055, 1.520), (0.158, 0.122, 0.040), 0.05)
    rng = b.rng
    drips = [(-0.060, 1.62, 0.17), (-0.034, 1.60, 0.26), (-0.006, 1.58, 0.20), (0.026, 1.60, 0.34), (0.056, 1.61, 0.24), (0.088, 1.60, 0.30)]
    for x, z, ln in drips:                                                                           # 앞으로 흐른 줄기
        y0 = -0.088 + abs(x) * 0.35
        mid = (x * 1.35, -0.112 + abs(x) * 0.30, 1.490)
        end = (x * 1.45 + rng.uniform(-0.01, 0.01), -0.128 + abs(x) * 0.22, z - ln)
        f.rod("neck_01", (x, y0, z), mid, 0.020, 0.015, 0.024)
        f.rod("spine_03", mid, end, 0.015, 0.0085, 0.016)
        f.ball("spine_03", end, (0.0135, 0.0125, 0.019), 0.010)
    for k in range(7):                                                                               # 왼어깨에 고여 흘러내린 쇠
        a = -0.95 + 0.42 * k
        top = (0.215 + 0.035 * math.cos(a), 0.065 + 0.075 * math.sin(a), 1.535)
        ln = 0.13 + 0.10 * ((k * 5) % 3)
        end = (0.262 + 0.050 * math.cos(a), 0.065 + 0.112 * math.sin(a), 1.500 - ln)
        f.rod("clavicle_l", (0.12, 0.060, 1.550), top, 0.040, 0.034, 0.045)
        f.rod("clavicle_l", top, end, 0.026, 0.010, 0.026)
        f.ball("clavicle_l", end, (0.0145, 0.0145, 0.021), 0.010)
    f.ball("clavicle_l", (0.205, 0.065, 1.545), (0.100, 0.100, 0.046), 0.05)
    f.ball("Head", (0, -0.150, 1.725), (0.0085, 0.036, 0.098), 0.0)                                  # 끝내 붙지 않은 틈 한 줄
    f.cut()
    f.relief = lambda p: 0.0045 * np.sin(np.arctan2(p[..., 0], -p[..., 1]) * 11 + 2.2 * np.sin(p[..., 2] * 21)) * np.clip((1.66 - p[..., 2]) / 0.06, 0, 1) + 0.0012 * R._noise(p, 5, (28, 55))
    b.skin("Lord_Helm", f, (-0.24, -0.24, 1.18), (0.40, 0.30, 2.10), 0.0095, 9000, melted, "boss_iron", 0.020)

    pl, dk, eye, le = (S.Masonry(b) for _ in range(4))
    tally = [S.Masonry(b) for _ in range(9)]
    eye.block("Head", [((0, -0.122, 1.640), 0.006, 0.010), ((0, -0.124, 1.720), 0.009, 0.010), ((0, -0.104, 1.810), 0.005, 0.010)], X, Y, 0.2, 0)
    # 허리: 넓은 띠, 등 뒤의 장부 통, 왼쪽 허리에 매단 인수 장부(쇠 표지)
    dk.block("pelvis", [((0, 0.022, 1.045), 0.182, 0.148), ((0, 0.022, 1.092), 0.174, 0.140)], X, Y, 0.55, 0.006, (0.085, 0.060, 0.040))
    pl.block("pelvis", [((0, -0.134, 1.040), 0.036, 0.014), ((0, -0.134, 1.098), 0.036, 0.014)], X, Y, 0.3, 0.005, IRON * 0.9)
    for y, col in ((-0.024, IRON * 0.55), (0.024, IRON * 0.55)):
        pl.block("pelvis", [((0.212, 0.03 + y, 0.800), 0.078, 0.008), ((0.196, 0.03 + y, 0.985), 0.078, 0.008)], X, Y, 0.2, 0.004, col)
    dk.block("pelvis", [((0.211, 0.03, 0.806), 0.070, 0.015), ((0.197, 0.03, 0.979), 0.070, 0.015)], X, Y, 0.1, 0, (0.26, 0.23, 0.17))
    dk.block("spine_01", [((-0.17, 0.165, 1.085), 0.036, 0.036), ((0.17, 0.165, 1.135), 0.036, 0.036)], Y, Z, 0.55, 0.006, (0.085, 0.060, 0.040))
    # 짐표 아홉: 오른어깨에서 왼허리로 건너지른 사슬에 매달린 쇠표. 표마다 룬 획이 하나
    bm = bmesh.new()
    path = []
    for i in range(25):
        t = i / 24
        a = -0.75 + 1.75 * t
        r = 0.158 + 0.012 * math.sin(t * math.pi)
        path.append((math.sin(a) * (r + 0.02), 0.035 - math.cos(a) * (r * 0.90 + 0.012), 1.475 - 0.375 * t))
    G.chain(bm, path, 0.034, 0.0046)
    b.metal("Lord_Chain", bm, "spine_02", (0.10, 0.092, 0.085), (0.34, 0.31, 0.27))
    for k in range(9):
        p = Vector(path[2 + int(round(k * 2.6))])
        out = Vector((p.x, (p.y - 0.035), 0)).normalized()
        side = out.cross(Z).normalized()
        bone = "spine_03" if k < 4 else "spine_02" if k < 7 else "spine_01"
        at = p + out * 0.016 - Z * 0.040
        pl.block(bone, [(at + Z * 0.036, 0.017, 0.006), (at + Z * 0.010, 0.027, 0.007), (at - Z * 0.040, 0.024, 0.006)], side, out, 0.3, 0.003, IRON * 0.62)
        tally[k].block(bone, [(at + Z * 0.012 + out * 0.0085, 0.0055, 0.003), (at - Z * 0.030 + out * 0.0085, 0.0055, 0.003)], side, out, bevel=0)
        for m in range(k % 3 + 1):                                                                   # 획의 수로 갈린다
            h = at + Z * (0.004 - 0.013 * m) + out * 0.0085
            tally[k].block(bone, [(h - side * 0.015, 0.0036, 0.003), (h + side * 0.015, 0.0036, 0.003)], Z, out, bevel=0)

    for s, x in (("l", 1), ("r", -1)):
        q = lambda a, y, z: (x * a, y, z)   # noqa: E731
        up, lo, th, ca, ft = (f"{n}_{s}" for n in ("upperarm", "lowerarm", "thigh", "calf", "foot"))
        if s == "r":                                                                                 # 성한 쪽 어깨판 둘
            pl.block(f"clavicle_{s}", [(q(0.150, 0.065, 1.545), 0.092, 0.022), (q(0.245, 0.065, 1.555), 0.112, 0.028), (q(0.315, 0.065, 1.515), 0.094, 0.020)], Y, Z, 0.4, 0.006, IRON * 0.8, 0.005)
            pl.block(up, [(q(0.250, 0.068, 1.470), 0.080, 0.072), (q(0.330, 0.068, 1.465), 0.084, 0.074), (q(0.385, 0.068, 1.460), 0.064, 0.056)], Y, Z, 0.4, 0.006, IRON * 0.7, 0.004)
        pl.block(lo, [(q(0.470, 0.07, 1.462), 0.052, 0.050), (q(0.540, 0.07, 1.466), 0.070, 0.066), (q(0.672, 0.07, 1.460), 0.050, 0.046)], Y, Z, 0.42, 0.006, IRON * 0.75, 0.005)
        dk.block(lo, [(q(0.560, 0.07, 1.466), 0.074, 0.070), (q(0.578, 0.07, 1.466), 0.074, 0.070)], Y, Z, 0.5, 0.004, (0.085, 0.060, 0.040))
        dk.block(up, [(q(0.405, 0.07, 1.46), 0.068, 0.062), (q(0.452, 0.07, 1.46), 0.080, 0.072)], Y, Z, 0.5, 0.005, COAT)      # 접어 올린 소매단
        pl.block(ca, [(q(0.094, -0.030, 0.605), 0.046, 0.036), (q(0.094, -0.052, 0.545), 0.056, 0.038), (q(0.094, -0.030, 0.480), 0.044, 0.030)], X, Y, 0.4, 0.005, IRON * 0.8)
        pl.block(ca, [(q(0.096, 0.018, 0.468), 0.058, 0.054), (q(0.098, 0.030, 0.350), 0.074, 0.070), (q(0.096, 0.055, 0.125), 0.056, 0.058)], X, Y, 0.38, 0.006, IRON * 0.8, 0.005)
        le.block(ca, [(q(0.096, 0.034, 0.400), 0.072, 0.070), (q(0.096, 0.036, 0.375), 0.072, 0.070)], X, Y, 0.45, 0.004, (0.085, 0.060, 0.040))
        le.block(ft, [(q(0.094, 0.135, 0.044), 0.050, 0.044), (q(0.094, 0.03, 0.058), 0.058, 0.058), (q(0.094, -0.075, 0.040), 0.056, 0.040)], X, Z, 0.5, 0.008, BOOT)
        le.block(f"ball_{s}", [(q(0.094, -0.070, 0.038), 0.057, 0.038), (q(0.094, -0.165, 0.026), 0.040, 0.025)], X, Z, 0.5, 0.008, BOOT)
    kit = [S.Masonry(b) for _ in range(3)]                                                           # 창은 던지면 손에서 사라진다: 한 마디(Lord_Spear)로 묶는다
    spear(*kit, "hand_r", F._hand_grip(b.arm, "r"), 1.0)
    for k, m in enumerate(("boss_iron", "boss_iron", JADE)):
        kit[k].done(f"Spear_{k}", m)
    S.join(["Spear_0", "Spear_1", "Spear_2"], "Lord_Spear")
    pl.done("Lord_Plate", "boss_iron")
    dk.done("Lord_Dark", "boss_iron")
    le.done("Lord_Boot", "boss_cloth")
    eye.done("Lord_Eye", EYE)
    for k in range(9):
        tally[k].done(f"Lord_Tally_{k}", TALLY[k])


def spear(pl, dk, li, bone: str, grip, k: float) -> None:
    """빛 도관을 잘라 만든 창: 마디진 대, 가지 하나가 부러진 날개, 가운데가 갈라진 긴 날. 날 속에 빛이 한 줄."""
    at = lambda y, x=0.0, z=0.0: Vector(grip) + Vector((x, -y, z)) * k   # noqa: E731
    bk = lambda s: [(c, u * k, v * k) for c, u, v in s]   # noqa: E731
    dk.block(bone, bk([(at(-0.98), 0.015, 0.015), (at(0.98), 0.018, 0.018)]), X, Z, 0.55, 0, (0.075, 0.062, 0.050))
    for y in (-0.70, -0.32, 0.22, 0.60):                                                             # 도관 이음 테
        pl.block(bone, bk([(at(y - 0.022), 0.026, 0.026), (at(y + 0.022), 0.026, 0.026)]), X, Z, 0.5, 0.004 * k, IRON * 1.2)
    pl.block(bone, bk([(at(-1.12), 0.006, 0.006), (at(-0.99), 0.026, 0.026), (at(-0.93), 0.020, 0.020)]), X, Z, 0.5, 0.003 * k, IRON * 0.8)      # 물미
    pl.block(bone, bk([(at(0.90), 0.030, 0.030), (at(1.02), 0.044, 0.036), (at(1.06), 0.030, 0.028)]), X, Z, 0.45, 0.005 * k, IRON * 0.8)
    for z, ln in ((1, 0.17), (-1, 0.10)):                                                            # 날개: 하나는 부러졌다
        pl.block(bone, bk([(at(0.99, 0, z * 0.03), 0.013, 0.030), (at(1.07, 0, z * (0.03 + ln * 0.7)), 0.010, 0.024), (at(1.17, 0, z * (0.03 + ln)), 0.004, 0.008)]), X, Y, 0.3, 0.003 * k, IRON)
    for z in (1, -1):                                                                                # 두 갈래 날
        pl.block(bone, bk([(at(1.05, 0, z * 0.022), 0.012, 0.014), (at(1.18, 0, z * 0.046), 0.011, 0.026), (at(1.36, 0, z * 0.030), 0.008, 0.020), (at(1.58, 0, z * 0.004), 0.002, 0.004)]), X, Z, 0.3, 0.003 * k, IRON * 1.25)
    li.block(bone, bk([(at(1.06), 0.006, 0.008), (at(1.20), 0.007, 0.017), (at(1.44), 0.004, 0.006)]), X, Z, bevel=0)


def loose(chars: str) -> G.Body:
    b = G.Body(os.path.join(chars, "foe_gatebearer.glb"))
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    b.arm = None
    return b


def thrown(chars: str) -> None:
    """날아가는 창. 날이 -Y(게임에서 +Z)를 본다. 게임 안 크기."""
    b = loose(chars)
    pl, dk, li = S.Masonry(b), S.Masonry(b), S.Masonry(b)
    spear(pl, dk, li, "", (0, 0, 0), SCALE)
    pl.done("Spear_Plate", "boss_iron")
    dk.done("Spear_Dark", "boss_iron")
    li.done("Spear_Light", JADE)
    b.write(os.path.join(chars, "..", "env", "fl_spear.glb"))


def load(chars: str) -> None:
    """덮개 씌운 짐 하나(가로 1.5 m, 높이 1.5 m): 쇠 썰매 위의 빛 통. 덮개 천이 벗겨지면 통 속의 빛이 드러난다."""
    b = loose(chars)
    pl, dk, core, seal = S.Masonry(b), S.Masonry(b), S.Masonry(b), S.Masonry(b)
    for x in (0.52, -0.52):
        dk.block("", [((x, -0.86, 0.13), 0.07, 0.05), ((x, -0.66, 0.06), 0.07, 0.06), ((x, 0.66, 0.06), 0.07, 0.06), ((x, 0.86, 0.13), 0.07, 0.05)], X, Z, 0.3, 0.012, DARK)
    for y in (-0.42, 0.42):
        dk.block("", [((-0.60, y, 0.16), 0.07, 0.05), ((0.60, y, 0.16), 0.07, 0.05)], Y, Z, 0.3, 0.012, (0.085, 0.072, 0.058))
    pl.block("", [((0, 0, 0.21), 0.60, 0.60), ((0, 0, 0.32), 0.60, 0.60)], X, Y, 0.5, 0.02, IRON * 1.1, 0.02)
    core.block("", [((0, 0, 0.34), 0.34, 0.34), ((0, 0, 1.14), 0.34, 0.34)], X, Y, 0.58, 0)
    for i in range(6):                                                                               # 통을 감싼 살
        a = math.tau * (i + 0.5) / 6
        d = Vector((math.cos(a), math.sin(a), 0))
        pl.block("", [(d * 0.47 + Z * 0.30, 0.055, 0.045), (d * 0.52 + Z * 0.75, 0.045, 0.040), (d * 0.44 + Z * 1.18, 0.055, 0.045)], d.cross(Z), d, 0.3, 0.010, IRON * 1.2)
    pl.block("", [((0, 0, 1.14), 0.50, 0.50), ((0, 0, 1.24), 0.54, 0.54), ((0, 0, 1.36), 0.30, 0.30)], X, Y, 0.5, 0.02, IRON * 1.1, 0.02)
    # 봉인 표(그가 셀 때 켜진다): 썰매 앞뒤와 옆에 하나씩
    for k in range(4):
        a = math.tau * k / 4
        d = Vector((math.sin(a), -math.cos(a), 0))
        s = d.cross(Z)
        dk.block("", [(d * 0.63 + Z * 0.20, 0.13, 0.030), (d * 0.65 + Z * 0.44, 0.13, 0.030)], s, d, 0.25, 0.010, DARK)
        seal.block("", [(d * 0.682 + Z * 0.23, 0.016, 0.004), (d * 0.692 + Z * 0.41, 0.016, 0.004)], s, d, bevel=0)
        for m in (0.28, 0.35):
            seal.block("", [(d * 0.687 + Z * m - s * 0.07, 0.013, 0.004), (d * 0.687 + Z * m + s * 0.07, 0.013, 0.004)], Z, d, bevel=0)
    pl.done("Load_Frame", "boss_iron")
    dk.done("Load_Sled", "boss_iron")
    core.done("Load_Core", EYE)
    seal.done("Load_Seal", JADE)
    # 덮개: 위에서 눌러 덮어 옆으로 주름져 내린 천, 밧줄 두 줄
    nj, ni = 56, 13
    rows, cs = [], []
    for i in range(ni):
        t = i / (ni - 1)
        row, rc = [], []
        for j in range(nj + 1):
            a = math.tau * (j % nj) / nj
            fold = math.sin(a * 7 + 1.3) + 0.5 * math.sin(a * 13 + 0.4)
            top = min(t / 0.30, 1.0)
            side = max(0.0, (t - 0.30) / 0.70)
            sq = 1.0 / max(abs(math.cos(a)), abs(math.sin(a))) ** 0.35
            r = (0.60 * top ** 0.8 + 0.12 * side) * sq + 0.035 * side * fold
            z = 1.46 - 0.10 * top ** 3 - side * (1.08 + 0.05 * math.sin(a * 5))
            if 0.42 < t < 0.58:
                r -= 0.05
            row.append((math.sin(a) * r, -math.cos(a) * r, z))
            rc.append(np.array((0.34, 0.285, 0.20)) * (0.72 + 0.32 * fold / 1.5 * side) * (1.0 - 0.35 * side) * (0.55 if 0.44 < t < 0.56 else 1.0))
        rows.append(row)
        cs.append(rc)
    o = b.cloth("Load_Cover", rows, [[{} for _ in r] for r in rows], cs)
    b.write(os.path.join(chars, "..", "env", "fl_load.glb"))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    a = ap.parse_args(sys.argv[1:])
    S.GROOVES = S.GROOVES + (JADE, EYE, *TALLY)
    b = G.Body(os.path.join(a.chars, "foe_gatebearer.glb"))
    lord(b)
    b.write(os.path.join(a.chars, "foe_fort_lord.glb"))
    thrown(a.chars)
    load(a.chars)


if __name__ == "__main__":
    main()
