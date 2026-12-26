"""작은 떼 몸 셋의 겉(g1.3.928): 룬 핵 드론 · 공명 기계 · 공명체. 뼈대와 동작은 creature_kit.py에 있다.

그전에는 셋 다 매끈한 공에 고리와 원뿔을 꽂은 모양이라 장난감으로 보였다. 던전 여러 곳에 무리로 나온다.
드론: 갈비 쇠창살 속에 갇힌 빛. 앞의 외눈은 벌어진 판 사이로만 보이다가 쏠 때 판이 열리며 드러난다. 고리는 끊긴 채 돈다
공명 기계: 겹겹의 등판 아래 북통 하나. 등에 선 소리굽쇠 셋이 떨며 빛이 새고, 판 하나는 떨어져 나가 속이 보인다
공명체: 균열의 어미가 뱉은 알이 자란 것. 비치는 알주머니를 껍질 갈고리 다섯이 움켜쥐었고 결정이 속에서 뚫고 나왔다
단위 = 뼈대 m. 앞 = Blender −Y.

  /tmp/bpy311/bin/python -I tools/assets/creature_kit.py --out assets/characters/creatures --only drone,resonator,resonant
"""
import math
import random

import bmesh
import numpy as np
from mathutils import Vector

import beast_kit as K
import cog_body as C
import ghoul_assemble as G
import rift_body as R
import stone_giant as S
import beast_variants as V

Y, Z = S.Y, S.Z
ALLOY, STEEL = (0.250, 0.240, 0.215), (0.140, 0.135, 0.130)     # 고대 합금: 새것과 닳은 것
BLACK, DEEP = (0.070, 0.067, 0.072), (0.045, 0.043, 0.048)      # 검은 석재, 속
BRASS, RUST = (0.300, 0.200, 0.095), (0.170, 0.090, 0.050)
LIGHT = "mote_light"


def _around(deg: float, r: float, z: float, long: float = 1.0) -> Vector:
    a = math.radians(deg)
    return Vector((math.cos(a) * r, math.sin(a) * r * long, z))


def _ball(lon: float, lat: float, r: float) -> Vector:
    b = math.radians(lat)
    return _around(lon, math.cos(b) * r, math.sin(b) * r)


def drone(arm) -> None:
    b = C._Bare(arm, 7)
    ir, br, li = S.Masonry(b), S.Masonry(b), S.Masonry(b)
    drum, lathe, rod, hoop = C.shapes(b)
    # 갇힌 빛과 갈비 창살 일곱
    lathe(li, "body", Z, [((0, 0, -0.105), 0.050), ((0, 0, -0.070), 0.092), ((0, 0, 0), 0.112), ((0, 0, 0.070), 0.092), ((0, 0, 0.105), 0.050)], ALLOY, 14)
    for k in range(7):
        lon = 360 * k / 7 + 20
        side = _around(lon + 90, 1, 0)
        ps = [_ball(lon, lat, 0.136) for lat in (-64, -34, 0, 34, 64)]
        for i, (p, q) in enumerate(zip(ps, ps[1:])):
            wide = (0.020, 0.032, 0.032, 0.020)[i]
            ir.block("body", [(p, wide, 0.012), (q, wide, 0.012)], side, (q - p).cross(side), 0.3, 0, BLACK if (k + i) % 4 else STEEL)
    # 게임은 위에서 내려다본다: 정수리를 막지 않고 살 여섯만 걸쳐, 안의 빛이 위로 샌다
    lathe(li, "body", Z, [((0, 0, 0.100), 0.078), ((0, 0, 0.128), 0.060), ((0, 0, 0.140), 0.020)], ALLOY, 14)
    hoop(ir, "body", (0, 0, 0.128), Z, 0.094, 0.016, 0.020, STEEL, 12)
    for k in range(6):
        a, c = _around(60 * k, 0.090, 0.142), _around(60 * k + 22, 0.022, 0.160)
        ir.block("body", [(a, 0.011, 0.008), (c, 0.006, 0.008)], _around(60 * k + 90, 1, 0), Z, 0.2, 0, BLACK)
    for s in (-1,):
        lathe(ir, "body", (0, 0, s), [((0, 0, s * 0.100), 0.092), ((0, 0, s * 0.135), 0.086), ((0, 0, s * 0.165), 0.050), ((0, 0, s * 0.185), 0.030)], STEEL, 12)
        hoop(br, "body", (0, 0, s * 0.118), Z, 0.094, 0.008, 0.008, BRASS, 12)
    # 아래의 추와 끊긴 줄 셋
    ir.block("body", [((0, 0, -0.18), 0.030, 0.030), ((0, 0, -0.24), 0.036, 0.036), ((0.01, 0, -0.44), 0.004, 0.004)], (1, 0, 0), Y, 0.55, 0, ALLOY)
    for k, (lon, drop) in enumerate(((40, 0.20), (165, 0.31), (285, 0.14))):
        p = _around(lon, 0.070, -0.150)
        for i in range(3):
            q = p + Vector((0.012 * math.sin(i * 2.1 + k), 0.014 * math.cos(i * 1.7 + k), -drop / 3))
            rod(br, "body", p, q, 0.0085, 0.0075, RUST if k else BRASS)
            p = q
        drum(ir, "body", p, Z, 0.014, 0.016, STEEL, 0)
    # 외눈: 깊은 테와 조리개
    lathe(ir, "body", (0, -1, 0), [((0, -0.105, 0), 0.075), ((0, -0.150, 0), 0.072), ((0, -0.168, 0), 0.060)], DEEP, 14)
    hoop(br, "body", (0, -0.166, 0), Y, 0.058, 0.010, 0.009, BRASS, 14)
    lathe(li, "body", (0, -1, 0), [((0, -0.166, 0), 0.040), ((0, -0.176, 0), 0.030), ((0, -0.180, 0), 0.012)], ALLOY, 12)
    for k in range(6):
        c, t = _around(60 * k, 1, 0), _around(60 * k + 62, 1, 0)
        c, t = Vector((c.x, 0, c.y)), Vector((t.x, 0, t.y))
        ir.block("body", [(c * 0.046 - Y * 0.172 - t * 0.020, 0.012, 0.003), (c * 0.040 - Y * 0.176 + t * 0.022, 0.006, 0.003)], c, Y, 0.2, 0, STEEL)
    # 겉판 셋: 조각 판을 이은 껍데기. 저마다 다른 자리가 깨져 나갔다
    for i, (bone, lon0) in enumerate((("shell_1", -90), ("shell_2", 30), ("shell_3", 150))):
        for row, lat in enumerate((-40, 0, 40)):
            for col, dl in enumerate((-31, 0, 31)):
                if (i, row, col) in ((0, 1, 1), (0, 2, 1), (1, 2, 2), (1, 2, 0), (2, 0, 0), (2, 0, 1), (2, 2, 1)):
                    continue
                n = _ball(lon0 + dl, lat, 1.0)
                side = _around(lon0 + dl + 90, 1, 0)
                up = n.cross(side)
                r = 0.212 + 0.006 * ((row + col) % 2)
                w = 0.052 * (0.80 if row != 1 else 1.0)
                ir.block(bone, [(n * r - up * 0.066, w * (0.82 if row == 2 else 1), 0.010), (n * (r + 0.010), w, 0.013), (n * r + up * 0.066, w * (0.82 if row == 0 else 1), 0.010)], side, n, 0.35, 0.004,
                         ALLOY if (row, col) in ((1, 0), (1, 2)) else STEEL if row == 2 else BLACK)
        mid = _ball(lon0, 0, 1.0)
        for s in (1, -1):                                             # 판을 잡는 놋쇠 팔
            d = _ball(lon0 + 24 * s, -18, 1.0)
            rod(br, bone, d * 0.135, d * 0.205, 0.010, 0.013, BRASS)
        ir.block(bone, [(mid * 0.222 + Z * 0.125, 0.030, 0.008), (mid * 0.205 + Z * 0.205, 0.006, 0.005)], _around(lon0 + 90, 1, 0), mid, 0.3, 0, STEEL)     # 위로 선 뿔
    # 끊긴 큰 고리와 날개 셋
    for k in range(18):
        if k in (6, 7):
            continue
        p, q = _around(20 * k, 0.330, 0), _around(20 * k + 17, 0.330, 0)
        ir.block("ring_a", [(p, 0.026, 0.009), (q, 0.026, 0.009)], Z, (q - p).cross(Z), 0.3, 0, (ALLOY, STEEL, BLACK)[k * 5 % 3])
        rod(br, "ring_a", _around(20 * k + 14, 0.322, 0), _around(20 * k + 24, 0.322, 0), 0.008, 0.008, BRASS) if k != 5 else None
        if k % 3 == 0:                                                   # 고리 등에 새긴 빛줄
            li.block("ring_a", [(p.lerp(q, 0.2) + Z * 0.024, 0.0035, 0.004), (p.lerp(q, 0.8) + Z * 0.024, 0.0035, 0.004)], (q - p).cross(Z).normalized(), Z, 0.0, 0, ALLOY)
    for lon in (10, 90, 210, 290):
        out, side = _around(lon, 1, 0), _around(lon + 90, 1, 0)
        ir.block("ring_a", [(out * 0.335 - side * 0.03, 0.020, 0.012), (out * 0.385 + side * 0.02, 0.016, 0.009), (out * 0.435 + side * 0.085, 0.004, 0.004)], Z, side, 0.3, 0, STEEL)
        li.block("ring_a", [(out * 0.346 - side * 0.012, 0.023, 0.006), (out * 0.378 + side * 0.014, 0.019, 0.004)], Z, side, 0.2, 0, ALLOY)
    hoop(br, "ring_b", (0, 0, 0), Y, 0.268, 0.012, 0.008, BRASS, 16, (25, 318))
    for a in (25, 318):
        drum(ir, "ring_b", (0.268 * math.cos(math.radians(a)), 0, 0.268 * math.sin(math.radians(a))), Y, 0.022, 0.018, STEEL, 0)
    ir.done("Drone_Iron", "warden_shell")
    br.done("Drone_Brass", "boss_iron")
    li.done("Drone_Light", LIGHT)


def resonator(arm) -> None:
    b = C._Bare(arm, 19)
    ir, br, li = S.Masonry(b), S.Masonry(b), S.Masonry(b)
    drum, lathe, rod, hoop = C.shapes(b)
    # 북통: 바닥은 어둡고 옆 틈으로 빛이 샌다
    lathe(ir, "body", (0, 0, 1), [((0, 0, 0.235), 0.090), ((0, 0, 0.265), 0.190), ((0, 0, 0.320), 0.262), ((0, 0, 0.375), 0.270)], DEEP, 18)
    lathe(li, "body", Z, [((0, 0, 0.372), 0.245), ((0, 0, 0.440), 0.235), ((0, 0, 0.500), 0.150), ((0, 0, 0.560), 0.060)], ALLOY, 18)
    for k in range(12):                                               # 북통을 죄는 쇠못
        drum(br, "body", _around(30 * k + 8, 0.276, 0.345), _around(30 * k + 8, 1, 0), 0.016, 0.014, BRASS, 0)
    # 등판 두 겹: 바깥 열 장(하나는 떨어져 나갔다), 안 여섯 장
    for k in range(10):
        if k == 2:
            continue
        a = 36 * k + 18
        t = _around(a + 90, 1, 0)
        ps = [_around(a, 0.150, 0.520, 1.12), _around(a, 0.300, 0.470, 1.12), _around(a, 0.392, 0.385, 1.12), _around(a, 0.405, 0.325, 1.12)]
        lift = 0.012 * ((k * 3) % 4) / 3                              # 판마다 조금씩 들떠 있다
        n = (ps[2] - ps[0]).cross(t) * -1
        n = n if n.z > 0 else -n
        n.normalize()
        ir.block("body", [(ps[0] + n * lift, 0.045, 0.013), (ps[1] + n * lift, 0.088, 0.017), (ps[2] + n * lift, 0.104, 0.014), (ps[3] + n * lift * 0.5, 0.086, 0.009)], t, n, 0.35, 0.005, BLACK if k % 3 else STEEL, 0.004)
        rod(br, "body", _around(a + 17, 0.180, 0.506, 1.12), _around(a + 17, 0.390, 0.392, 1.12), 0.008, 0.007, BRASS)
    for k in range(6):
        a = 60 * k + 5
        t = _around(a + 90, 1, 0)
        p, q = _around(a, 0.075, 0.592), _around(a, 0.200, 0.548)
        ir.block("body", [(p, 0.026, 0.011), (q, 0.076, 0.013)], t, (q - p).cross(t) * -1, 0.35, 0.004, RUST if k == 4 else (STEEL if k % 2 else BLACK))
    hoop(br, "body", (0, 0, 0.602), Z, 0.070, 0.012, 0.012, BRASS, 14)
    for k in range(4):                                                # 가운데 구멍의 창살
        a = 45 * k + 20
        rod(ir, "body", _around(a, 0.068, 0.606), _around(a + 180, 0.068, 0.606), 0.007, 0.007, STEEL)
    # 소리굽쇠 셋: 크기가 저마다 다르다
    for a, r, h in ((92, 0.205, 0.30), (208, 0.215, 0.20), (330, 0.210, 0.24)):
        out, t = _around(a, 1, 0), _around(a + 90, 1, 0)
        up = (Z + out * 0.28).normalized()
        c = _around(a, r, 0.545)
        drum(br, "body", c, up, 0.034, 0.024, BRASS, 0)
        rod(ir, "body", c, c + up * 0.055, 0.015, 0.013, STEEL)
        ir.block("body", [(c + up * 0.055 - t * 0.036, 0.012, 0.010), (c + up * 0.055 + t * 0.036, 0.012, 0.010)], up, out, 0.3, 0, STEEL)
        for s in (1, -1):
            ir.block("body", [(c + up * 0.050 + t * 0.034 * s, 0.009, 0.013), (c + up * h * 0.6 + t * 0.036 * s, 0.009, 0.012), (c + up * h + t * 0.030 * s, 0.006, 0.009)], t, out, 0.3, 0, ALLOY)
        li.block("body", [(c + up * 0.075, 0.008, 0.005), (c + up * h * 0.62, 0.004, 0.003)], t, out, 0.2, 0, ALLOY)
    # 앞머리: 낮게 내민 주둥이와 가는 눈 둘, 더듬이
    ir.block("body", [((0, -0.36, 0.375), 0.105, 0.045), ((0, -0.47, 0.360), 0.080, 0.038), ((0, -0.53, 0.340), 0.045, 0.020)], (1, 0, 0), Z, 0.4, 0.005, BLACK, 0.003)
    for s in (1, -1):
        li.block("body", [((s * 0.030, -0.500, 0.372), 0.020, 0.006), ((s * 0.066, -0.470, 0.380), 0.014, 0.004)], Y, Z, 0.2, 0, ALLOY)
        p = Vector((s * 0.055, -0.50, 0.335))
        for q in (Vector((s * 0.095, -0.60, 0.36)), Vector((s * 0.105, -0.70, 0.30)), Vector((s * 0.085, -0.76, 0.20))):
            rod(br, "body", p, q, 0.008, 0.006, BRASS)
            p = q
    # 다리 넷: 겹대, 굵은 마디, 땅을 찍는 날
    for i in range(4):
        h, k, f = (Vector(arm.data.bones[f"leg_{i}_a"].head_local), Vector(arm.data.bones[f"leg_{i}_a"].tail_local), Vector(arm.data.bones[f"leg_{i}_b"].tail_local))
        ax = (k - h).cross(f - k).normalized()
        up = (k - h).normalized().cross(ax)
        drum(ir, f"leg_{i}_a", h, ax, 0.046, 0.044, DEEP, 0)
        for s in (1, -1):
            ir.block(f"leg_{i}_a", [(h + ax * 0.026 * s, 0.010, 0.026), (h.lerp(k, 0.55) + ax * 0.026 * s, 0.010, 0.031), (k + ax * 0.026 * s, 0.010, 0.020)], ax, up, 0.3, 0, STEEL)
        rod(br, f"leg_{i}_a", h.lerp(k, 0.10) - up * 0.004, h.lerp(k, 0.92), 0.013, 0.010, BRASS)
        drum(br, f"leg_{i}_a", k, ax, 0.034, 0.046, BRASS, 0)
        out = (k - f).normalized().cross(ax)
        out = out if out.dot(_around(45 + 90 * i, 1, 0)) > 0 else -out
        ir.block(f"leg_{i}_b", [(k + out * 0.004, 0.022, 0.026), (k.lerp(f, 0.35) + out * 0.022, 0.024, 0.030), (k.lerp(f, 0.75) + out * 0.010, 0.015, 0.018), (f, 0.004, 0.005)], ax, out, 0.35, 0.004, BLACK)
        ir.block(f"leg_{i}_b", [(k.lerp(f, 0.10) + out * 0.040, 0.014, 0.008), (k.lerp(f, 0.55) + out * 0.045, 0.010, 0.006)], ax, out, 0.3, 0, ALLOY)
    ir.done("Reso_Iron", "warden_shell")
    br.done("Reso_Brass", "boss_iron")
    li.done("Reso_Light", LIGHT)


def resonant(arm) -> None:
    rng = random.Random(29)
    mid = np.array((0.0, 0.0, 0.60))
    f = K.Flesh()
    f.ball("body", mid, (0.235, 0.250, 0.255), 0.05)
    for lon, lat, r, push in ((-70, -12, 0.150, 0.150), (40, -28, 0.165, 0.130), (150, 4, 0.140, 0.160), (215, -38, 0.130, 0.150), (95, 38, 0.110, 0.170)):
        f.ball("body", mid + np.array(_ball(lon, lat, push)), (r, r, r * 1.05), 0.045)
    tails = []
    for k in range(8):                                                # 밑으로 끌리는 줄기: 길이와 휨이 고르지 않다
        lon = 45 * k + rng.uniform(-14, 14)
        p, ln = _ball(lon, -48, 0.21) + Vector(mid), rng.uniform(0.26, 0.50)
        w = rng.uniform(0.024, 0.036)
        for i in range(4):
            q = p + _around(lon + 35 * math.sin(i * 1.4 + k), 0.030 * (1.8 - i), 0) - Z * ln / 4
            f.rod("body", p, q, w * (1 - i * 0.22), w * (1 - (i + 1) * 0.22), 0.030 if i == 0 else 0.008)
            p = q
        tails.append(p)

    def strap(p):
        """주머니를 비스듬히 감은 힘줄: 1 = 힘줄 한가운데."""
        d = p - mid
        a = np.arctan2(d[..., 1], d[..., 0])
        s = np.sin(a * 4 + d[..., 2] * 11 + 0.9 * R._noise(p, 5, (4, 9)))
        return R._step(s, 0.35, 0.95)

    def relief(p):
        return 0.012 * strap(p) + 0.005 * R._noise(p, 3, (14, 27, 41))
    f.relief = relief

    def color(p, ao):
        k = np.maximum(strap(p), 1 - R._step(p[:, 2], 0.30, 0.44))[:, None]
        c = np.array((0.250, 0.180, 0.165)) * (1 - k) + np.array((0.062, 0.044, 0.060)) * k
        c = c * (1 + 0.25 * R._noise(p, 11, (6, 13))[:, None])
        return c * ao[:, None]
    lo, hi = (-0.42, -0.42, -0.02), (0.42, 0.42, 0.96)
    R._sculpt("Reso2_Sac", f, arm, lo, hi, 0.0125, 5200, color, 0.02, "rift_sac")
    # 껍질 갈고리 다섯: 정수리에서 내려와 주머니를 움켜쥔다
    bm = bmesh.new()
    for k in range(5):
        lon = 72 * k + rng.uniform(-10, 10)
        reach = rng.uniform(-30, 5)
        K._horn(bm, [Vector(mid) + _ball(lon + 14 * t, 82 + (reach - 82) * t, 0.285 + 0.085 * math.sin(t * math.pi) + 0.02 * k % 0.03) for t in (i / 9 for i in range(10))], 0.046)
    o = V._skinned("Reso2_Claws", bm, ["beast_chitin"], arm, "body")
    at = np.array([v.co for v in o.data.vertices])
    tip = R._step(-at[:, 2], -0.72, -0.48)[:, None]
    K._paint(o, np.array((0.070, 0.055, 0.075)) * (1 - tip) + np.array((0.270, 0.230, 0.190)) * tip)
    for q in o.data.polygons:
        q.use_smooth = True
    # 속에서 뚫고 나온 결정: 한쪽으로 쏠려 난다
    for name, bone, c, d, n, h, wide in (("Reso2_Crown", "crown", (0.03, 0.05, 0.80), (0.25, 0.45, 1.0), 9, 0.46, 0.13), ("Reso2_SideA", "body", (-0.20, 0.04, 0.66), (-1.0, 0.1, 0.35), 5, 0.26, 0.09), ("Reso2_SideB", "body", (0.17, -0.14, 0.52), (0.8, -0.7, -0.1), 4, 0.20, 0.07)):
        bm = bmesh.new()
        for i in range(n):
            q = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
            k = rng.uniform(0.35, 0.80) if i else 1.1
            G._shard(bm, Vector(c) + q * wide * 0.5, h * k, h * k * 0.13, (Vector(d) + q * 0.5).normalized(), rng)
        V._skinned(name, bm, ["crystal_twist"], arm, bone)
