"""여섯째 징발군 우두머리 둘의 제 몸(g1.3.544): 수비장 베르한 · 추출장 시엔.

전에는 조장·추출병 몸을 조금 키운 것이라 무리 속에서 누가 우두머리인지 안 보였다. 둘 다 부하와 같은 군대로 읽히되 윤곽이 달라야 한다.
  베르한(52) = 넓은 등갓 투구와 잿빛 수염, 왼 어깨에 등갓을 반으로 잘라 얹은 어깨판, 발목까지 오는 검푸른 외투.
               연장은 성채에서 떼어 온 꺼진 등을 날 밑에 단 긴 등깃대 칼. 나팔은 왼 팔뚝에 감겨 있다.
  시엔(38)   = 비쩍 마르고 굽은 몸, 돋보기 셋이 달린 안경, 밀랍 먹인 흰 앞치마, 등에 진 큰 유리 항아리와 굴뚝 같은 대롱 둘.
               연장은 가운데가 유리통인 긴 뽑기 창. 던지는 유리병은 가슴띠에 꽂혀 있다.
빚는 법은 band_kit.py(살·천)와 stone_giant.py(각진 판), 유리는 levy_kit.py.

  /tmp/ve/bin/python -I levy_heads.py --chars ../../assets/characters [--only berhan,sien]
"""
import argparse
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import band_kit as D  # noqa: E402
import beast_kit as K  # noqa: E402
import giant_body as G  # noqa: E402
import levy_kit as L  # noqa: E402
import mh_foes as F  # noqa: E402
import rift_body as R  # noqa: E402
from stone_giant import ALLOY, Masonry, X, Y, Z, join  # noqa: E402

A = np.array
CLOTH = "boss_cloth"
SKELETON = "foe_garrison_husk"     # 천 뼈까지 있는 사람 뼈대를 가져올 몸(몸은 버린다)

NAVY = ((0.074, 0.086, 0.108), (0.26, 0.225, 0.15))
STRAW = ((0.34, 0.27, 0.14), (0.20, 0.155, 0.085))
BRONZE = A((0.235, 0.205, 0.165))     # 그을음 앉은 청동빛 갑주(병사 갑옷과 같은 쇠)
BRASS = A((0.235, 0.170, 0.090))      # 추출 기구의 황동
DARK = A((0.055, 0.052, 0.050))
HIDE = A((0.110, 0.074, 0.048))
SKIN = A((0.36, 0.235, 0.17))
BEARD = A((0.200, 0.195, 0.185))
WAX = ((0.47, 0.43, 0.33), (0.22, 0.17, 0.095))
RUBBER = A((0.066, 0.078, 0.080))


def shade(m: Masonry, bone: str, c, axis, face, prof: list, a0: float, a1: float, n: int, col, rib=None, thick: float = 0.010) -> None:
    """등갓: 꼭지 c에서 axis를 축으로 살 n장이 벌어진다. prof = [(반지름, 축 따라 높이)…] 꼭지에서 끝으로, face = 각 0이 보는 쪽."""
    c, axis = Vector(c), Vector(axis).normalized()
    f = (Vector(face) - axis * Vector(face).dot(axis)).normalized()
    s = axis.cross(f)
    step = (a1 - a0) / n
    for i in range(n):
        a = a0 + step * (i + 0.5)
        out, tan = f * math.cos(a) + s * math.sin(a), s * math.cos(a) - f * math.sin(a)
        pts = [c + out * r + axis * h for r, h in prof]
        nor = (pts[-1] - pts[0]).normalized().cross(tan).normalized()
        m.block(bone, [(p, max(0.004, r * math.tan(abs(step) * 0.5) * 1.02), thick) for p, (r, _) in zip(pts, prof)], tan, nor, 0.2, 0.004, col)
    if rib is not None:
        for i in range(n + 1):
            a = a0 + step * i
            out, tan = f * math.cos(a) + s * math.sin(a), s * math.cos(a) - f * math.sin(a)
            pts = [c + out * (r + 0.004) + axis * (h + 0.004) for r, h in prof]
            nor = (pts[-1] - pts[0]).normalized().cross(tan).normalized()
            m.block(bone, [(p, 0.008, thick + 0.010) for p in pts], tan, nor, 0.3, 0.003, rib)


def face(name: str, b: G.Body, extra=None) -> None:
    """얼굴: 이마·코·광대·턱. 게임 거리에서는 갓과 안경 밑의 살빛 한 덩이로 읽힌다."""
    f = K.Flesh()
    f.ball("Head", (0, -0.012, 1.705), (0.074, 0.092, 0.105), 0.03)
    f.ball("Head", (0, -0.060, 1.625), (0.052, 0.050, 0.040), 0.03)
    f.rod("Head", (0, -0.098, 1.735), (0, -0.124, 1.682), 0.011, 0.017, 0.012)
    for x in (1, -1):
        f.ball("Head", (x * 0.044, -0.080, 1.690), (0.026, 0.024, 0.020), 0.02)
        f.ball("Head", (x * 0.030, -0.092, 1.752), (0.030, 0.016, 0.010), 0.012)
        f.ball("Head", (x * 0.078, 0.005, 1.700), (0.012, 0.024, 0.032), 0.01)
    if extra:
        extra(f)

    def paint(p, ao):
        eye = np.exp(-(((np.abs(p[:, 0]) - 0.030) / 0.013) ** 2 + ((p[:, 2] - 1.722) / 0.008) ** 2)) * (p[:, 1] < -0.06)
        c = SKIN * (1 + 0.16 * R._noise(p, 3, (20, 41)))[:, None]
        return (c * (1 - 0.9 * eye[:, None])) * ao[:, None] ** 1.6
    b.skin(name, f, (-0.12, -0.18, 1.55), (0.12, 0.13, 1.84), 0.0085, 1500, paint, CLOTH, 0.014)


def glass(b: G.Body, name: str, tubes: list) -> None:
    """유리통들: (밑, 위, 반지름, 담긴 만큼, 뼈)."""
    by: dict = {}
    for a, c, r, full, bone in tubes:
        by.setdefault(bone, []).append((a, c, r, full))
    for bone, its in by.items():
        bm = bmesh.new()
        for a, c, r, full in its:
            L.tube(bm, Vector(a), Vector(c), r, full, 0, 1, 2)
        F._obj(f"{name}_{bone}", bm, ["levy_glass", "levy_dark", "levy_sap"], b.arm, {bone: 1.0})


def wire(b: G.Body, name: str, pts: list, r: float, bone: str, col, worn) -> None:
    bm = bmesh.new()
    G.tube(bm, pts, r, 7)
    b.metal(name, bm, bone, col, worn)


def curve(pts: list, n: int = 14) -> list:
    """점들을 지나는 매끈한 줄."""
    p = [Vector(q) for q in pts]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2 + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return out + [p[-2]]


# ==================================================================== 수비장 베르한

def berhan(b: G.Body) -> None:
    D.man("Body", b, 1.16, 0.064, 0.086, {"top": NAVY[0], "sleeve": (0.086, 0.098, 0.120), "glove": (0.085, 0.058, 0.038), "leg": (0.050, 0.052, 0.058), "boot": (0.055, 0.040, 0.030)}, 0.012, 1.25)
    face("Face", b)
    b.strips("Beard", [((x, -0.098 + abs(x) * 0.5, 1.645 - abs(x) * 0.1), (x * 0.7, -0.16, -1), (x * 3, -1, 0.1), 0.092 - abs(x) * 0.5, 0.034, {"Head": 1.0}) for x in (-0.062, -0.042, -0.021, 0.0, 0.021, 0.042, 0.062)]
             + [((x * 0.020, -0.128, 1.668), (x * 0.9, -0.12, -0.75), (0, -1, 0.3), 0.075, 0.022, {"Head": 1.0}) for x in (1, -1)], BEARD, BEARD * 1.25)
    # 앞이 벌어진 긴 외투. 뒤는 발목까지, 밑단에 바랜 짚빛 띠
    b.robe("Coat", 0.30, math.tau - 0.30, 1.08, 0.13, (0.190, 0.158), (0.360, 0.345), 7, 0.020, *NAVY, 0.10, 72, 16)
    b.robe("Sash", -0.24, 0.24, 1.07, 0.42, (0.196, 0.164), (0.235, 0.262), 1.2, 0.010, *STRAW, 0.10, 14, 10)
    b.strips("Mantle", [((math.sin(a) * 0.215, 0.05 - math.cos(a) * 0.160, 1.555), (math.sin(a) * 0.30, -math.cos(a) * 0.30, -1), (math.sin(a), -math.cos(a), 0.4), 0.50 * b.rng.uniform(0.88, 1.06), 0.150,
                         {"spine_03": 0.7, "spine_02": 0.3}) for a in (math.radians(100 + 160 * k / 15) for k in range(16))], (0.150, 0.130, 0.098), (0.24, 0.205, 0.145))
    m, d = Masonry(b), Masonry(b)
    # 등 하나를 통째로 엎어 쓴 투구: 종처럼 가파른 갓, 목 뒤로 늘어진 살, 꼭지에 꺼진 작은 등
    shade(m, "Head", (0, 0.022, 1.905), -Z, -Y, [(0.030, 0.0), (0.098, 0.022), (0.146, 0.078), (0.190, 0.152)], -math.pi * 0.62, math.pi * 0.62, 7, BRONZE, BRONZE * 2.0)
    shade(m, "Head", (0, 0.022, 1.905), -Z, Y, [(0.030, 0.0), (0.098, 0.022), (0.150, 0.080), (0.200, 0.180), (0.235, 0.300)], -math.pi * 0.38, math.pi * 0.38, 5, BRONZE, BRONZE * 2.0)
    m.block("Head", [((0, 0.022, 1.895), 0.044, 0.044), ((0, 0.022, 1.925), 0.050, 0.050)], X, Y, 0.55, 0.004, BRONZE * 1.6)
    for i in range(6):
        t = math.tau * i / 6
        m.block("Head", [((math.cos(t) * 0.036, 0.022 + math.sin(t) * 0.036, 1.920), 0.006, 0.006), ((math.cos(t) * 0.036, 0.022 + math.sin(t) * 0.036, 2.000), 0.006, 0.006)], X, Y, 0.3, 0, BRONZE * 1.8)
    m.block("Head", [((0, 0.022, 1.995), 0.054, 0.054), ((0, 0.022, 2.030), 0.030, 0.030), ((0, 0.022, 2.075), 0.006, 0.006)], X, Y, 0.55, 0.004, BRONZE * 1.4)
    d.block("Head", [((0, 0.010, 1.775), 0.092, 0.112), ((0, 0.012, 1.835), 0.082, 0.098)], X, Y, 0.55, 0.004, HIDE)
    # 몸통: 겹친 가로 조각 다섯, 가운데 빛 꺼진 룬 자리
    for k in range(5):
        z = 1.470 - 0.082 * k
        w = 0.200 - 0.012 * k
        for y, s in ((-0.128 - 0.008 * (k in (1, 2)), 1), (0.172, -1)):
            m.block("spine_03" if k < 3 else "spine_01", [((0, y, z + 0.046), w * 0.92, 0.024), ((0, y - s * 0.012, z), w, 0.030), ((0, y - s * 0.016, z - 0.048), w * 0.97, 0.022)], X, Y, 0.55, 0.005, BRONZE * (1.0 - 0.05 * k))
    d.block("spine_03", [((0, -0.166, 1.350), 0.044, 0.010), ((0, -0.180, 1.418), 0.060, 0.012), ((0, -0.166, 1.486), 0.044, 0.010)], X, Y, 0.45, 0.004, DARK * 1.6)
    for x in (-0.028, 0.0, 0.028):
        m.block("spine_03", [((x, -0.186, 1.365), 0.005, 0.006), ((x, -0.192, 1.470), 0.005, 0.006)], X, Y, 0.3, 0.002, BRONZE * 1.7)
    # 목을 세운 깃
    for a in (-62, -31, 0, 31, 62):
        t = math.radians(a)
        o, s = Vector((math.sin(t), math.cos(t), 0)), Vector((math.cos(t), -math.sin(t), 0))
        c = Vector((0, 0.035, 1.545)) + o * 0.125
        m.block("spine_03", [(c, 0.040, 0.010), (c + o * 0.030 + Z * 0.105, 0.048, 0.008)], s, o, 0.3, 0.003, BRONZE * 0.9)
    # 왼 어깨: 등갓 반쪽. 오른 어깨: 겹판
    shade(m, "clavicle_l", (0.180, 0.070, 1.640), (0.50, 0, -1), (0, -1, 0), [(0.030, 0.0), (0.110, 0.026), (0.200, 0.090), (0.265, 0.200)], -math.pi * 0.10, math.pi * 1.10, 8, BRONZE, BRONZE * 2.0, 0.012)
    d.block("clavicle_l", [((0.170, 0.07, 1.620), 0.036, 0.036), ((0.150, 0.07, 1.675), 0.028, 0.028)], X, Y, 0.55, 0.005, HIDE)
    for k in range(3):
        shade(m, "upperarm_r", (-0.205 - 0.052 * k, 0.070, 1.500), -X, Z, [(0.100 - 0.006 * k, 0.0), (0.122 - 0.008 * k, 0.050), (0.126 - 0.010 * k, 0.078)], -math.pi * 0.62, math.pi * 0.62, 7, BRONZE * (1.25 - 0.12 * k), None, 0.009)
    D.bracer(m, "r", BRONZE, 1.12)
    D.boots(m, BRONZE * 0.55, BRONZE)
    d.block("pelvis", [((0, 0.022, 1.010), 0.196, 0.164), ((0, 0.022, 1.075), 0.190, 0.158)], X, Y, 0.55, 0.004, HIDE)
    m.block("pelvis", [((0, -0.148, 1.000), 0.050, 0.013), ((0, -0.152, 1.045), 0.058, 0.014), ((0, -0.148, 1.088), 0.040, 0.013)], X, Y, 0.4, 0.004, BRONZE * 1.5)
    # 왼 팔뚝에 감긴 나팔: 입 대는 쪽은 손목, 벌어진 끝은 팔꿈치 바깥
    seg = curve([(0.735, 0.07, 1.525), (0.640, 0.070, 1.548), (0.520, 0.070, 1.560), (0.420, 0.110, 1.560), (0.385, 0.215, 1.555)], 6)
    for i, (p, q) in enumerate(zip(seg, seg[1:])):
        t = i / (len(seg) - 1)
        r0, r1 = 0.012 + 0.060 * t ** 2.6, 0.012 + 0.060 * (t + 1 / (len(seg) - 1)) ** 2.6
        ax = (q - p).normalized()
        m.block("lowerarm_l", [(p - ax * 0.004, r0, r0), (q, r1, r1)], ax.cross(Z), ax.cross(ax.cross(Z)), 0.55, 0, BRONZE * (1.8 if i % 6 == 5 else 1.25))
    # 등깃대 칼: 자루 2.5m, 날 밑에 꺼진 등
    c = F._hand_grip(b.arm, "r")
    at = lambda f, h=0.0, w=0.0: c + Vector((w, -f, h))   # noqa: E731
    d.block("hand_r", [(at(-0.92), 0.018, 0.018), (at(1.02), 0.018, 0.018)], X, Z, 0.55, 0, A((0.085, 0.060, 0.044)))
    for f0 in (-0.60, -0.20, 0.42):
        m.block("hand_r", [(at(f0 - 0.030), 0.024, 0.024), (at(f0 + 0.030), 0.024, 0.024)], X, Z, 0.55, 0.004, BRONZE * 1.2)
    m.block("hand_r", [(at(-1.10), 0.006, 0.006), (at(-1.00), 0.026, 0.026), (at(-0.90), 0.022, 0.022)], X, Z, 0.5, 0.004, BRONZE * 1.3)
    for f0, r in ((0.64, 0.082), (0.94, 0.072)):
        m.block("hand_r", [(at(f0 - 0.016), r, r), (at(f0 + 0.016), r * 0.92, r * 0.92)], X, Z, 0.58, 0.005, BRONZE * 1.1)
    for i in range(6):
        t = math.tau * i / 6
        m.block("hand_r", [(at(0.64, math.sin(t) * 0.068, math.cos(t) * 0.068), 0.007, 0.007), (at(0.94, math.sin(t) * 0.060, math.cos(t) * 0.060), 0.007, 0.007)], X, Z, 0.3, 0, BRONZE * 1.6)
    d.block("hand_r", [(at(0.68), 0.010, 0.010), (at(0.76), 0.034, 0.034), (at(0.84), 0.030, 0.030), (at(0.91), 0.008, 0.008)], X, Z, 0.4, 0.003, A((0.16, 0.17, 0.18)))          # 식은 룬
    steel = A((0.40, 0.41, 0.41))
    m.block("hand_r", [(at(0.95), 0.030, 0.022), (at(1.06), 0.040, 0.020)], Z, X, 0.4, 0.004, BRONZE * 1.3)
    m.block("hand_r", [(at(1.03, 0.004), 0.036, 0.013), (at(1.16, 0.020), 0.072, 0.012), (at(1.42, 0.034), 0.078, 0.010), (at(1.62, 0.018), 0.058, 0.008), (at(1.80, -0.030), 0.006, 0.003)], Z, X, 0.16, 0.003, steel)
    m.block("hand_r", [(at(1.10, 0.090), 0.016, 0.0045), (at(1.42, 0.112), 0.018, 0.004), (at(1.64, 0.074), 0.014, 0.003)], Z, X, 0.2, 0, steel * 2.0)                               # 갈아 세운 날
    m.block("hand_r", [(at(1.12, -0.050), 0.030, 0.010), (at(1.00, -0.128), 0.007, 0.005)], (Y + Z * 0.8).normalized(), X, 0.2, 0.002, steel * 1.3)
    m.done("Plate", ALLOY)
    d.done("Leather", CLOTH)
    b.strips("Pennant", [(at(0.98, -0.03), (0.05 * k, 0.55, -1), (1, 0, 0), 0.34 + 0.07 * k, 0.060, {"hand_r": 1.0}) for k in (0, 1, 2)], *STRAW)


# ==================================================================== 추출장 시엔

def sien(b: G.Body) -> None:
    D.man("Body", b, 0.86, 0.043, 0.062, {"top": (0.092, 0.084, 0.070), "sleeve": (0.105, 0.096, 0.080), "glove": tuple(RUBBER), "leg": (0.060, 0.056, 0.050), "boot": tuple(RUBBER)}, 0.0, 1.3)
    face("Face", b, lambda f: f.ball("Head", (0, 0.090, 1.735), (0.052, 0.046, 0.046), 0.02))
    # 뒤로 빗어 묶은 짧은 머리
    b.strips("Hair", [((math.sin(a) * 0.066, -0.052 + 0.02 * abs(math.sin(a)), 1.800 - 0.030 * abs(math.sin(a))), (math.sin(a) * 0.35, 1.0, -0.12 - 0.5 * abs(math.sin(a))), (math.sin(a), 0.1, 1), 0.200, 0.050, {"Head": 1.0}) for a in (math.radians(-90 + 180 * k / 10) for k in range(11))]
             + [((x * 0.02, 0.120, 1.745), (x * 0.4, 0.5, -1), (0, 1, 0.3), 0.20, 0.034, {"Head": 1.0}) for x in (-1, 0, 1)], (0.115, 0.072, 0.044), (0.20, 0.13, 0.075))
    # 밀랍 먹인 앞치마(앞은 정강이, 얼룩진 밑단)와 뒤가 갈라진 검은 고무 외투
    b.robe("Tails", 0.86, math.tau - 0.86, 1.06, 0.20, (0.150, 0.124), (0.262, 0.262), 6, 0.016, RUBBER * 1.4, RUBBER * 2.2, 0.06, 54, 13)
    b.robe("Apron", -0.98, 0.98, 1.12, 0.24, (0.156, 0.130), (0.250, 0.238), 2.6, 0.010, *WAX, 0.05, 34, 15)
    m, d = Masonry(b), Masonry(b)
    for bone, z0, z1, y0, y1, w0, w1 in (("spine_01", 1.06, 1.21, -0.104, -0.088, 0.128, 0.124), ("spine_02", 1.19, 1.34, -0.092, -0.096, 0.125, 0.114), ("spine_03", 1.32, 1.475, -0.099, -0.082, 0.115, 0.080)):
        d.block(bone, [((0, y0, z0), w0, 0.016), ((0, y1, z1), w1, 0.016)], X, Y, 0.4, 0.003, A(WAX[0]))
    # 깔때기처럼 벌어진 높은 고무 깃
    shade(d, "spine_03", (0, 0.045, 1.500), Z, Y, [(0.105, 0.0), (0.125, 0.070), (0.180, 0.185)], -math.pi * 0.70, math.pi * 0.70, 9, RUBBER * 1.6, None, 0.007)
    d.block("Head", [((0, -0.098, 1.600), 0.036, 0.022), ((0, -0.122, 1.640), 0.048, 0.026), ((0, -0.118, 1.672), 0.040, 0.018)], X, Y, 0.45, 0.004, RUBBER * 1.8)                # 입 가리개
    for x in (1, -1):
        m.block("Head", [((x * 0.046, -0.112, 1.630), 0.020, 0.020), ((x * 0.066, -0.136, 1.622), 0.022, 0.022)], (Y + X * x * 0.8).normalized(), Z, 0.58, 0.003, BRASS * 1.2)
        m.block("Head", [((x * 0.036, -0.092, 1.722), 0.030, 0.030), ((x * 0.037, -0.124, 1.722), 0.027, 0.027)], X, Z, 0.58, 0.003, BRASS * 1.4)
        m.block("Head", [((x * 0.037, -0.1235, 1.722), 0.020, 0.020), ((x * 0.037, -0.1265, 1.722), 0.020, 0.020)], X, Z, 0.58, 0, A((0.85, 0.62, 0.30)))
    d.block("Head", [((0, 0.008, 1.708), 0.090, 0.104), ((0, 0.008, 1.738), 0.090, 0.104)], X, Y, 0.55, 0.003, HIDE)
    # 관자놀이에서 뻗은 돋보기 셋
    for k, (a, r) in enumerate(((18, 0.036), (48, 0.030), (78, 0.024))):
        t = math.radians(a)
        root, tip = Vector((-0.092, -0.030, 1.735)), Vector((-0.100 - 0.105 * math.cos(t), -0.125 + 0.020 * k, 1.735 + 0.135 * math.sin(t)))
        ax = (tip - root).normalized()
        m.block("Head", [(root, 0.005, 0.005), (tip, 0.004, 0.004)], ax.cross(Z).normalized(), Z, 0.3, 0, BRASS)
        m.block("Head", [(tip + Y * 0.006, r, r), (tip - Y * 0.008, r, r)], X, Z, 0.58, 0.003, BRASS * 1.5)
        d.block("Head", [(tip - Y * 0.007, r * 0.76, r * 0.76), (tip - Y * 0.010, r * 0.76, r * 0.76)], X, Z, 0.58, 0, A((0.50, 0.58, 0.58)))
    for s in ("l", "r"):
        D.bracer(d, s, RUBBER * 1.7, 0.92)
    D.boots(d, RUBBER)
    d.block("pelvis", [((0, 0.022, 1.020), 0.160, 0.136), ((0, 0.022, 1.062), 0.156, 0.132)], X, Y, 0.55, 0.004, HIDE)
    # 등에 진 항아리: 지게 틀, 큰 유리, 둘레의 쇠 테, 어깨 위로 솟은 대롱 둘
    y = 0.330
    for x in (-0.115, 0.115):
        m.block("spine_03", [((x, 0.150, 0.98), 0.012, 0.014), ((x, 0.165, 1.62), 0.012, 0.014)], X, Y, 0.3, 0.003, BRASS * 0.8)
    for z, r in ((0.965, 0.168), (1.300, 0.166), (1.645, 0.166)):
        for i in range(12):
            a = math.tau * i / 12
            o, t = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            m.block("spine_03", [(Vector((0, y, z - 0.020)) + o * r, 0.048, 0.010), (Vector((0, y, z + 0.020)) + o * r, 0.048, 0.010)], t, o, 0.2, 0.003, BRASS)
    m.block("spine_03", [((0, y, 1.655), 0.150, 0.150), ((0, y, 1.700), 0.120, 0.120), ((0, y, 1.735), 0.046, 0.046), ((0, y, 1.790), 0.046, 0.046)], X, Y, 0.58, 0.005, BRASS * 0.9)
    m.block("spine_03", [((0, y, 0.955), 0.160, 0.160), ((0, y, 0.890), 0.090, 0.090)], X, Y, 0.58, 0.005, BRASS * 0.9)
    for x, top in ((0.135, 2.16), (-0.135, 2.02)):
        m.block("spine_03", [((x * 1.35, y + 0.02, 1.52), 0.030, 0.030), ((x * 1.45, y + 0.02, top), 0.026, 0.026)], X, Y, 0.55, 0.004, BRASS * 0.7)
        m.block("spine_03", [((x * 1.45, y + 0.02, top - 0.01), 0.030, 0.030), ((x * 1.48, y + 0.02, top + 0.07), 0.052, 0.052)], X, Y, 0.55, 0.004, BRASS * 1.3)
    tubes = [((0, y, 1.005), (0, y, 1.610), 0.142, 0.62, "spine_03")]
    # 가슴띠에 꽂힌 유리병 다섯
    p, q = Vector((0.120, -0.120, 1.455)), Vector((-0.110, -0.150, 1.130))
    for k in range(5):
        c = p.lerp(q, (k + 0.5) / 5)
        tubes.append((c + Vector((-0.020, -0.020, -0.034)), c + Vector((0.020, -0.020, 0.040)), 0.019, 0.9 if k % 2 else 0.6, "spine_03" if k < 2 else "spine_01"))
    # 뽑기 창: 앞은 긴 바늘과 갈고리 셋, 가운데 유리통, 뒤는 밀대 손잡이
    c = F._hand_grip(b.arm, "r")
    at = lambda f, h=0.0, w=0.0: c + Vector((w, -f, h))   # noqa: E731
    m.block("hand_r", [(at(-0.62), 0.013, 0.013), (at(0.22), 0.016, 0.016)], X, Z, 0.5, 0, BRASS * 0.7)
    m.block("hand_r", [(at(-0.64, -0.075), 0.012, 0.014), (at(-0.64, 0.075), 0.012, 0.014)], X, Y, 0.4, 0.003, BRASS * 1.2)
    for f0 in (0.20, 0.62):
        m.block("hand_r", [(at(f0 - 0.022), 0.056, 0.056), (at(f0 + 0.022), 0.056, 0.056)], X, Z, 0.58, 0.005, BRASS * 1.2)
    for i in range(3):
        t = math.tau * i / 3 + 0.5
        o = Vector((math.cos(t), 0, math.sin(t)))
        m.block("hand_r", [(at(0.20) + o * 0.052, 0.006, 0.006), (at(0.62) + o * 0.052, 0.006, 0.006)], X, Z, 0.3, 0, BRASS * 1.5)
        hook = [at(0.64) + o * 0.036, at(0.78) + o * 0.105, at(0.92) + o * 0.090, at(1.00) + o * 0.040]
        for u, v in zip(hook, hook[1:]):
            e = (v - u).normalized()
            w = 0.010 if v is not hook[-1] else 0.003
            m.block("hand_r", [(u, 0.011, 0.007), (v, w, w * 0.7)], e.cross(o).normalized(), o, 0.3, 0, BRASS * 1.6)
    m.block("hand_r", [(at(0.64), 0.026, 0.026), (at(0.74), 0.012, 0.012), (at(1.34), 0.008, 0.008), (at(1.46), 0.001, 0.001)], X, Z, 0.5, 0, A((0.62, 0.62, 0.60)))
    tubes.append((at(0.245), at(0.58), 0.040, 0.45, "hand_r"))
    m.done("Plate", ALLOY)
    d.done("Leather", CLOTH)
    glass(b, "Glass", tubes)
    D.straps("Strap", b, [([(0.135, -0.040, 1.520), (0.120, -0.128, 1.455), (0.0, -0.150, 1.29), (-0.115, -0.128, 1.125), (-0.150, -0.02, 1.07)], 0.014, "spine_02"),
                          ([(-0.110, 0.160, 1.60), (-0.125, 0.06, 1.545), (-0.115, -0.095, 1.46), (-0.125, -0.06, 1.25), (-0.130, 0.12, 1.12)], 0.013, "spine_03")], HIDE, HIDE * 2)
    wire(b, "Hose_a", curve([(0.150, y + 0.02, 1.98), (0.290, y - 0.03, 1.80), (0.235, 0.16, 1.62), (0.10, -0.02, 1.585), (0.062, -0.128, 1.622)], 8), 0.013, "spine_03", RUBBER * 1.6, BRASS)
    wire(b, "Hose_b", curve([(-0.10, y, 0.92), (-0.24, 0.24, 0.80), (-0.235, 0.05, 0.86), (-0.165, -0.03, 1.03)], 8), 0.014, "pelvis", RUBBER * 1.6, BRASS)


BODIES = {"berhan": (berhan, "foe_berhan"), "sien": (sien, "foe_sien")}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    ap.add_argument("--only", default="")
    a = ap.parse_args(sys.argv[1:])
    for n in (a.only.split(",") if a.only else BODIES):
        make, file = BODIES[n]
        b = G.Body(os.path.join(a.chars, SKELETON + ".glb"))
        make(b)
        for o in [o for o in bpy.data.objects if o.type == "MESH"]:      # 이름이 같아야 합칠 때 UV가 한 벌로 이어진다
            o.data.uv_layers[0].name = "UVMap"
        join([o.name for o in bpy.data.objects if o.type == "MESH"], "Levy_Body")
        b.write(os.path.join(a.chars, f"{file}.glb"))


if __name__ == "__main__":
    main()
