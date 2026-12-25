"""줄을 쥔 키난(g1.3.749): 팔백 년 동안 등을 고친 막내 기술자. 죽일 적이 아니라 놓지 못하는 사람이다.

사제장(쇠 종 머리·늘어진 자락)과 한눈에 갈리게: 마르고 작은 몸, 볕에 바랜 짚빛 작업 겉옷, 깊은 두건 밑의 돋보기 두 알.
손목에서 팔꿈치 위까지 금빛 줄이 감겼고, 오른손목에는 오백예순아홉 사람의 줄이 타래로 모였다. 등에는 줄 감개 둘과 등 거는 장대.
그 줄로 엮은 큰 손 둘과 바닥의 줄 말뚝은 게임에서 짓는다(src/view/kinan_view.gd).

  /tmp/bpy311/bin/python tools/assets/kinan_body.py --chars assets/characters
→ foe_kinan.glb(뼈대 = foe_gatebearer.glb 그대로)
"""
import argparse
import math
import os
import sys

import bpy  # noqa: F401  (bmesh·mathutils보다 먼저)
import bmesh  # noqa: E402
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import giant_body as G  # noqa: E402
import shrine_priest as P  # noqa: E402
import stone_giant as S  # noqa: E402

K, F, R = G.K, G.F, G.R
X, Y, Z = S.X, S.Y, S.Z
ring = P.ring
STRAW, STRAW_TIP = (0.275, 0.195, 0.105), (0.120, 0.082, 0.048)   # 볕에 바랜 작업복, 자락 끝은 기름때
DUSK, DUSK_TIP = (0.070, 0.105, 0.135), (0.032, 0.046, 0.060)     # 안에 받쳐 입은 푸른 잿빛
SKIN = np.array((0.40, 0.285, 0.215))
ROPE, ROPE_WORN = (0.270, 0.190, 0.100), (0.420, 0.310, 0.170)   # 금빛이 도는 삼줄(큰 손과 같은 빛깔)
WOOD = np.array((0.175, 0.110, 0.062))
BRASS = np.array((0.44, 0.31, 0.15))
IRON = np.array((0.185, 0.180, 0.185))
LENS = "foe_glow_kinan"


def rope(b: G.Body, name: str, runs: list, bone) -> None:
    """줄 여러 가닥을 한 뼈에. runs = (점들, 굵기)."""
    bm = bmesh.new()
    for pts, r in runs:
        G.tube(bm, pts, r, 6)
    b.metal(name, bm, bone, ROPE, ROPE_WORN)
    bpy.data.objects[name].data.materials.clear()
    bpy.data.objects[name].data.materials.append(bpy.data.materials.get("kinan_rope") or bpy.data.materials.new("kinan_rope"))


def kinan(b: G.Body) -> None:
    f = K.Flesh()
    f.ball("spine_03", (0, 0.045, 1.375), (0.140, 0.090, 0.150), 0.06)
    f.ball("spine_02", (0, 0.030, 1.235), (0.108, 0.080, 0.120), 0.06)
    f.ball("spine_01", (0, 0.025, 1.110), (0.100, 0.076, 0.100), 0.05)
    f.ball("pelvis", (0, 0.030, 0.985), (0.128, 0.096, 0.095), 0.05)
    for x in (1, -1):
        f.rod("spine_03", (x * 0.05, 0.050, 1.52), (x * 0.17, 0.060, 1.480), 0.044, 0.040, 0.04)
    f.rod("neck_01", (0, 0.05, 1.50), (0, 0.02, 1.64), 0.046, 0.042, 0.03)
    b.limbs(f, 0.041, 0.060, 1.06)
    f.relief = lambda p: 0.005 * np.sin(p[..., 0] * 80 + 2 * np.sin(p[..., 1] * 30)) * (np.abs(p[..., 0]) > 0.2) * (np.abs(p[..., 0]) < 0.50) + 0.003 * R._noise(p, 6, (21, 40))

    def skin(p, ao):
        sleeve = np.clip((0.50 - np.abs(p[:, 0])) / 0.02, 0, 1)[:, None]          # 소매는 팔꿈치까지 걷었다
        hand = np.clip((np.abs(p[:, 0]) - 0.74) / 0.05, 0, 1)[:, None]            # 손끝은 그을음
        c = SKIN * (1 - 0.55 * hand) * (1 - sleeve) + np.array(DUSK) * 1.2 * sleeve
        return c * (1 + 0.25 * R._noise(p, 3, (12, 25, 44))[:, None]) * ao[:, None] ** 1.2
    b.skin("Kinan_Body", f, (-0.98, -0.28, -0.02), (0.98, 0.28, 1.70), 0.0135, 8500, skin, "boss_cloth", 0.018)

    # 안자락은 무릎 밑까지, 겉옷은 앞이 트여 종아리까지. 오른쪽이 한 뼘 짧다(줄에 쓸려 해졌다)
    b.robe("Kinan_Under", 0.0, math.tau, 1.06, 0.30, (0.146, 0.122), (0.205, 0.205), 7.0, 0.014, DUSK, DUSK_TIP, 0.05, 56, 13)
    for nm, a0, a1, low, seed in (("L", 0.42, math.pi - 0.05, 0.20, 0.11), ("R", math.pi + 0.05, math.tau - 0.42, 0.34, 0.20)):
        b.robe(f"Kinan_Coat_{nm}", a0, a1, 1.14, low, (0.166, 0.140), (0.262, 0.285), 3.0, 0.022, STRAW, STRAW_TIP, seed, 30, 16)
    # 겉옷 윗몸: 앞을 여민 두꺼운 조끼
    f = K.Flesh()
    f.ball("spine_03", (0, 0.045, 1.400), (0.172, 0.118, 0.150), 0.06)
    f.ball("spine_02", (0, 0.032, 1.240), (0.140, 0.106, 0.130), 0.06)
    f.ball("spine_01", (0, 0.028, 1.120), (0.150, 0.124, 0.090), 0.05)
    for x in (1, -1):
        f.ball(f"clavicle_{'l' if x > 0 else 'r'}", (x * 0.165, 0.055, 1.490), (0.090, 0.082, 0.060), 0.05)
    f.relief = lambda p: 0.006 * np.sin(p[..., 2] * 62 + 14 * np.abs(p[..., 0])) + 0.004 * R._noise(p, 5, (18, 33))

    def vest(p, ao):
        seam = np.exp(-(p[:, 0] / 0.010) ** 2) * (p[:, 1] < 0)
        w = np.sin(p[:, 2] * 62 + 14 * np.abs(p[:, 0]))[:, None]
        return np.array(STRAW) * (0.95 + 0.25 * w) * (1 - 0.65 * seam[:, None]) * (1 + 0.2 * R._noise(p, 2, (9, 21))[:, None]) * ao[:, None] ** 1.4
    b.skin("Kinan_Vest", f, (-0.30, -0.16, 1.00), (0.30, 0.22, 1.60), 0.0120, 2600, vest, "boss_cloth", 0.022)

    # 얼굴: 두건 그늘 밑으로 턱과 입가만 드러난다
    f = K.Flesh()
    f.ball("Head", (0, 0.010, 1.735), (0.074, 0.092, 0.100), 0.02)
    f.ball("Head", (0, -0.045, 1.665), (0.045, 0.044, 0.036), 0.025)
    f.ball("Head", (0, -0.092, 1.712), (0.012, 0.016, 0.022), 0.012)
    f.ball("neck_01", (0, 0.030, 1.600), (0.050, 0.052, 0.070), 0.03)
    b.skin("Kinan_Face", f, (-0.12, -0.16, 1.50), (0.12, 0.16, 1.88), 0.0085, 1500, lambda p, ao: SKIN * 0.92 * (1 - 0.35 * np.clip((1.655 - p[:, 2]) / 0.03, 0, 1)[:, None] * (p[:, 1:2] < -0.02)) * ao[:, None], "boss_skin", 0.012)
    f = K.Flesh()                                                                    # 두건: 이마를 덮고 뒤로 처진다
    f.ball("Head", (0, 0.030, 1.770), (0.116, 0.136, 0.156), 0.03, 6)
    f.ball("neck_01", (0, 0.055, 1.590), (0.130, 0.112, 0.090), 0.06)
    f.ball("spine_03", (0, 0.050, 1.530), (0.205, 0.140, 0.046), 0.06)
    f.rod("Head", (0, 0.120, 1.860), (0, 0.270, 1.700), 0.070, 0.024, 0.07)
    f.ball("Head", (0, -0.150, 1.690), (0.078, 0.130, 0.122), 0.0)
    f.cut()
    fold = lambda p: np.sin(34 * p[..., 0] + 26 * p[..., 1] - 18 * p[..., 2])   # noqa: E731  (정수리에서 뒤로 흐르는 주름)
    f.relief = lambda p: 0.0035 * fold(p) + 0.003 * R._noise(p, 6, (18, 33))

    def hood(p, ao):
        edge = np.exp(-((p[:, 1] + 0.085) / 0.016) ** 2) * (p[:, 2] > 1.58)
        return np.array(STRAW) * (0.95 + 0.16 * fold(p)[:, None] - 0.45 * edge[:, None]) * (1 + 0.18 * R._noise(p, 2, (9, 21))[:, None]) * ao[:, None] ** 1.5 * 1.12
    b.skin("Kinan_Hood", f, (-0.28, -0.22, 1.44), (0.28, 0.38, 2.02), 0.0105, 2800, hood, "boss_cloth", 0.028)

    wd, br, fe, le, li = (S.Masonry(b) for _ in range(5))
    for x in (1, -1):                                                                # 돋보기 두 알: 크기가 다르다
        r = 0.030 if x > 0 else 0.038
        c = Vector((x * 0.036, -0.112, 1.728 + (0.006 if x < 0 else 0)))
        ring(br, "Head", c, r, 0.012, BRASS * 1.2, X, Z, 0.003)
        li.block("Head", [(c - Y * 0.013, r * 0.80, r * 0.80), (c - Y * 0.016, r * 0.70, r * 0.70)], X, Z, 0.58, 0)
        le.block("Head", [(c + X * x * r, 0.008, 0.006), (Vector((x * 0.088, -0.02, 1.735)), 0.008, 0.006)], Z, Y, 0.3, 0, (0.07, 0.045, 0.03))
    # 허리: 연장띠, 주머니 넷, 붓과 집게
    le.block("pelvis", [((0, 0.022, 1.045), 0.172, 0.150), ((0, 0.022, 1.092), 0.166, 0.144)], X, Y, 0.55, 0.005, (0.085, 0.052, 0.032))
    for a, w in ((0.55, 0.050), (1.25, 0.042), (-0.75, 0.052), (-1.45, 0.040)):
        d = Vector((math.sin(a), -math.cos(a), 0))
        c = Vector((d.x * 0.185, 0.022 + d.y * 0.165, 0.99))
        le.block("pelvis", [(c + Z * 0.055, w, 0.022), (c, w * 1.08, 0.034), (c - Z * 0.060, w * 0.95, 0.026)], d.cross(Z), d, 0.35, 0.005, (0.12, 0.076, 0.045))
        br.block("pelvis", [(c + d * 0.030 + Z * 0.02, 0.010, 0.006), (c + d * 0.036 + Z * 0.004, 0.010, 0.006)], d.cross(Z), Z, 0.4, 0, BRASS)
    fe.block("pelvis", [((-0.205, -0.045, 1.05), 0.010, 0.008), ((-0.222, -0.045, 0.86), 0.012, 0.010), ((-0.215, -0.045, 0.80), 0.020, 0.010)], X, Y, 0.4, 0, IRON * 1.3)
    wd.block("pelvis", [((0.215, 0.010, 1.05), 0.011, 0.011), ((0.232, 0.010, 0.88), 0.012, 0.012)], X, Y, 0.5, 0, WOOD * 1.4)
    le.block("pelvis", [((0.232, 0.010, 0.88), 0.022, 0.018), ((0.238, 0.010, 0.80), 0.030, 0.014)], X, Y, 0.4, 0, (0.30, 0.24, 0.16))
    # 등: 줄 감개 둘(어깨 뒤로 솟는다)과 등 거는 장대
    wd.block("spine_03", [((-0.17, 0.200, 1.30), 0.020, 0.024), ((0.17, 0.200, 1.30), 0.020, 0.024)], Z, Y, 0.3, 0.004, WOOD)
    for x, z, r in ((-0.135, 1.49, 0.150), (0.150, 1.40, 0.120)):
        c = Vector((x, 0.245, z))
        for y in (-0.075, 0.075):
            ring(wd, "spine_03", c + Y * y, r, 0.013, WOOD * 1.25, X, Z, 0.004)
            for k in range(4):
                a = math.tau * k / 8
                d = Vector((math.cos(a), 0, math.sin(a)))
                wd.block("spine_03", [(c + Y * y - d * r * 0.95, 0.012, 0.009), (c + Y * y + d * r * 0.95, 0.012, 0.009)], d.cross(Y), Y, 0.3, 0, WOOD * 0.85)
        br.block("spine_03", [(c - Y * 0.10, 0.020, 0.020), (c + Y * 0.11, 0.020, 0.020)], X, Z, 0.5, 0.003, BRASS)
        n = 90
        rope(b, f"Kinan_Reel_{'L' if x > 0 else 'R'}", [([c + Vector((math.cos(k * 0.55) * r * 0.72, -0.058 + 0.116 * (k / n), math.sin(k * 0.55) * r * 0.72)) for k in range(n)], 0.0125)], "spine_03")
    p0, p1 = Vector((0.225, 0.215, 0.92)), Vector((0.060, 0.265, 2.36))              # 장대: 머리 위로 솟아 끝이 갈고리로 굽는다
    wd.block("spine_03", [(p0, 0.017, 0.017), (p0.lerp(p1, 0.5), 0.015, 0.015), (p1, 0.013, 0.013)], X, Y, 0.55, 0, WOOD * 1.5)
    ax = (p1 - p0).normalized()
    hook = [p1, p1 + ax * 0.10, p1 + ax * 0.16 + Vector((-0.05, -0.03, 0)), p1 + ax * 0.15 + Vector((-0.13, -0.06, 0)), p1 + ax * 0.08 + Vector((-0.17, -0.08, 0)), p1 + ax * 0.02 + Vector((-0.15, -0.075, 0))]
    for i in range(5):
        d = (hook[i + 1] - hook[i]).normalized()
        br.block("spine_03", [(hook[i], 0.013, 0.013), (hook[i + 1] + d * 0.004, 0.011, 0.011)], d.cross(Y), Y, 0.5, 0, BRASS)
    # 줄: 가슴을 엇갈려 멘 것, 두 팔을 감은 것, 오른손목의 큰 타래
    cross = []
    for x in (1, -1):
        for o in (-0.014, 0.014):
            cross.append(([Vector((x * (0.150 - 0.30 * t) + o, 0.045 - (0.128 + 0.018 * math.sin(t * math.pi)) , 1.525 - 0.40 * t)) for t in (k / 9 for k in range(10))], 0.0115))
    rope(b, "Kinan_Cross", cross, {"spine_03": 0.6, "spine_02": 0.4})
    for s, x in (("l", 1), ("r", -1)):
        q = lambda a, y=0.07, z=1.460: Vector((x * a, y, z))   # noqa: E731
        rope(b, f"Kinan_Fore_{s}", [(G.around(q(0.510), q(0.690), 0.050, 8.5, 90), 0.0125)], f"lowerarm_{s}")
        rope(b, f"Kinan_Upper_{s}", [(G.around(q(0.300), q(0.455), 0.066, 4.5, 60), 0.0125)], f"upperarm_{s}")
        le.block(f"foot_{s}", [((x * 0.094, 0.135, 0.044), 0.046, 0.042), ((x * 0.094, 0.03, 0.060), 0.052, 0.060), ((x * 0.094, -0.075, 0.040), 0.050, 0.040)], X, Z, 0.5, 0.008, (0.090, 0.060, 0.040))
        le.block(f"ball_{s}", [((x * 0.094, -0.070, 0.038), 0.051, 0.038), ((x * 0.094, -0.155, 0.026), 0.036, 0.025)], X, Z, 0.5, 0.008, (0.090, 0.060, 0.040))
        le.block(f"calf_{s}", [((x * 0.094, 0.05, 0.10), 0.056, 0.060), ((x * 0.094, 0.05, 0.36), 0.066, 0.070)], X, Y, 0.55, 0.005, (0.100, 0.070, 0.046))
    big = []
    for k in range(5):                                                               # 오른손목: 타래 다섯 겹, 저마다 다른 굵기
        big.append((G.around((-0.655 - 0.022 * k, 0.07, 1.460), (-0.675 - 0.022 * k, 0.07, 1.460), 0.085 + 0.018 * math.sin(k * 1.4 + 0.6), 3.0, 60, 0.92 + 0.05 * (k % 3)), 0.013))
    rope(b, "Kinan_Coil", big, "lowerarm_r")
    ends = []
    for k in range(9):                                                               # 타래에서 늘어진 끝
        a, x0 = math.tau * k / 9, -0.655 - 0.012 * k
        p = Vector((x0, 0.07 + math.cos(a) * 0.09, 1.460 + math.sin(a) * 0.085))
        ln = 0.16 + 0.05 * ((k * 5) % 4)
        ends.append(([p + Vector((0.02 * math.sin(t * 5 + k), math.cos(a) * 0.05 * t, -ln * t)) for t in (j / 6 for j in range(7))], 0.0075))
    rope(b, "Kinan_Ends", ends, "lowerarm_r")
    wd.done("Kinan_Wood", "boss_iron")
    br.done("Kinan_Brass", "boss_iron")
    fe.done("Kinan_Iron", "boss_iron")
    le.done("Kinan_Leather", "boss_cloth")
    li.done("Kinan_Lens", LENS)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    a = ap.parse_args(sys.argv[1:])
    S.GROOVES = S.GROOVES + (LENS,)
    body = G.Body(os.path.join(a.chars, "foe_gatebearer.glb"))
    kinan(body)
    body.write(os.path.join(a.chars, "foe_kinan.glb"))
