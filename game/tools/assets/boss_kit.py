"""보스가 지닌 물건(g1.3.241). 묘역의 문지기가 등에 진 묘문 한 짝(gk_slab), 던지는 비석 조각(gk_shard), 그가 지키는 문(gk_gate).

왜 따로: mh_foes.py가 몸과 함께 구운 석판은 반쪽 크기로 구워져(상자 크기에 반지름을 넘김) 합금 테와 머릿돌이 허공에 떠 있었다.
그 조각은 strip_slab()이 몸 glb에서 떼어 내고, 문짝은 등뼈(spine_03)에 붙는 물건으로 새로 짓는다 → 셋째 단계에서 떨어져 바닥에 남는다.

좌표(Blender): 원점 = spine_03(땅에서 1.311m), 앞 = -y, 등 = +y, 위 = +z. 배율 1(게임은 몸 배율 2.3을 곱함).
  python3 game/tools/assets/boss_kit.py            (bpy 필요)
"""
from __future__ import annotations

import json
import math
import os
import random
import struct
import sys

import bpy  # bmesh보다 먼저
import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from strip_shield import read_acc  # noqa: E402

ROOT = os.path.join(HERE, "..", "..", "assets")
STONE, DARK, METAL, IRON, GLOW, WOOD, EMBER, FLESH, VIOLET, PALE, COLD = range(11)
NAMES = ["gk_stone", "gk_groove", "gk_metal", "gk_iron", "gk_glow", "gk_wood", "gk_ember", "gk_flesh", "gk_violet", "gk_pale", "gk_cold"]


def V(*a): return Vector(a)


def prism(bm, pts, y0, y1, mat, bevel=0.0):
    """x-z 평면의 다각형을 y0~y1로 세운다."""
    a = [bm.verts.new((x, y0, z)) for x, z in pts]
    b = [bm.verts.new((x, y1, z)) for x, z in pts]
    n = len(pts)
    fs = [bm.faces.new(a), bm.faces.new(b[::-1])]
    fs += [bm.faces.new((a[(i + 1) % n], a[i], b[i], b[(i + 1) % n])) for i in range(n)]
    for f in fs:
        f.material_index = mat
    if bevel:
        bmesh.ops.bevel(bm, geom=list({e for f in fs for e in f.edges}), offset=bevel, segments=2, profile=0.6, affect="EDGES")


def box(bm, c, s, mat, bevel=0.0, rot=0.0):
    ca, sa = math.cos(rot), math.sin(rot)
    q = [(-s[0] / 2, -s[2] / 2), (s[0] / 2, -s[2] / 2), (s[0] / 2, s[2] / 2), (-s[0] / 2, s[2] / 2)]
    prism(bm, [(c[0] + x * ca - z * sa, c[2] + x * sa + z * ca) for x, z in q], c[1] - s[1] / 2, c[1] + s[1] / 2, mat, bevel)


def arc(bm, c, r, w, y0, y1, a0, a1, mat, n=10):
    for i in range(n):
        p, q = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
        prism(bm, [(c[0] + math.cos(t) * rr, c[1] + math.sin(t) * rr) for t, rr in ((p, r - w / 2), (p, r + w / 2), (q, r + w / 2), (q, r - w / 2))], y0, y1, mat)


def torus(bm, m, R, r, mat, n=12, k=6, sx=1.0):
    rings = [[bm.verts.new(m @ V((R + r * math.cos(b)) * math.cos(a) * sx, (R + r * math.cos(b)) * math.sin(a), r * math.sin(b)))
              for b in (math.tau * j / k for j in range(k))] for a in (math.tau * i / n for i in range(n))]
    for i in range(n):
        for j in range(k):
            f = bm.faces.new((rings[i][j], rings[(i + 1) % n][j], rings[(i + 1) % n][(j + 1) % k], rings[i][(j + 1) % k]))
            f.material_index = mat
            f.smooth = True


def links(bm, pts, size, r):
    """점을 잇는 사슬: 한 마디씩 90도 엇갈린다."""
    seg = [(p, q, (q - p).length) for p, q in zip(pts, pts[1:])]
    total = sum(s[2] for s in seg)
    n = max(int(total / (size * 0.72)), 1)
    for i in range(n):
        d = total * (i + 0.5) / n
        for p, q, l in seg:
            if d <= l:
                break
            d -= l
        t = (q - p).normalized()
        m = Matrix.Translation(p.lerp(q, d / l)) @ t.to_track_quat("X", "Z").to_matrix().to_4x4() @ Matrix.Rotation(math.pi / 2 * (i % 2) + 0.5, 4, "X")
        torus(bm, m, size * 0.36, r, IRON, 8, 4, 1.35)


def save(name: str, bm) -> None:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    for n in NAMES:
        me.materials.append(bpy.data.materials.new(n))
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    print(name, "삼각형", sum(len(p.vertices) - 2 for p in me.polygons))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "env", name + ".glb"), export_format="GLB", export_yup=True, export_apply=True)


def rough(bm, k: float, f: float) -> None:
    for v in {v for g in bm.faces if g.material_index == STONE for v in g.verts}:
        v.co += noise.noise_vector(v.co * f) * k


def shard() -> None:
    """허리에 매단 비석 조각 하나: 깨진 가장자리, 이름 두 줄, 끊긴 사슬 몇 마디. 가로 0.6 m."""
    bm = bmesh.new()
    prism(bm, [(-0.3, -0.36), (0.26, -0.4), (0.31, 0.08), (0.12, 0.2), (0.16, 0.36), (-0.12, 0.42), (-0.27, 0.2)], -0.07, 0.07, STONE, 0.02)
    for s in (1, -1):
        for z, w in ((0.1, 0.3), (0.0, 0.36), (-0.1, 0.24), (-0.2, 0.33)):
            box(bm, (-0.03, s * 0.071, z), (w, 0.006, 0.03), GLOW if z == 0.0 else DARK)
    links(bm, [V(-0.1, 0, 0.36), V(-0.2, 0.05, 0.55), V(-0.12, 0.1, 0.72)], 0.13, 0.02)
    rough(bm, 0.02, 4.0)
    save("gk_shard", bm)


def gate() -> None:
    """묘역의 안쪽 문(폭 6.2 m, 높이 5.6 m): 통돌 기둥 둘과 처진 인방, 왼쪽 문짝만 닫혀 있다. 오른쪽 문짝은 문지기가 떼어 등에 졌다.
    앞(방 쪽) = -y. 원점 = 문지방 가운데."""
    rng = random.Random(5)
    bm = bmesh.new()
    for sx in (-1, 1):   # 기둥: 위로 갈수록 좁은 통돌 셋을 쌓고 이음에 합금 띠
        z = 0.0
        for k, h in enumerate((1.7, 1.55, 1.35)):
            w = 0.62 - 0.05 * k
            x = sx * (2.55 - 0.02 * k)
            prism(bm, [(x - w, z), (x + w, z), (x + w - 0.03, z + h), (x - w + 0.03, z + h)], -0.55 + 0.03 * k, 0.6, STONE, 0.06)
            z += h
            box(bm, (x, 0.02, z), (w * 2 + 0.06, 1.2, 0.09), METAL, 0.015)
        for k in range(9):   # 기둥 앞면의 이름 줄
            zz = 0.5 + k * 0.42
            box(bm, (sx * 2.55 + rng.uniform(-0.08, 0.08), -0.565 + 0.012 * (zz // 1.6), zz), (rng.uniform(0.3, 0.75), 0.02, 0.07), GLOW if k in (2, 5, 6) else DARK)
    prism(bm, [(-3.25, 4.62), (3.2, 4.68), (2.9, 5.3), (0.9, 5.42), (0.5, 5.62), (-0.6, 5.6), (-0.95, 5.4), (-3.0, 5.2)], -0.62, 0.62, STONE, 0.07)
    for r, w, m in ((0.4, 0.05, METAL), (0.29, 0.025, GLOW), (0.12, 0.04, GLOW)):
        arc(bm, (0, 5.02), r, w, -0.68, -0.6, 0.35 if m == GLOW else 0, math.tau - (0.4 if m == GLOW else 0), m, 22)
    # 닫힌 왼쪽 문짝(문지기 등에 진 것과 한 짝)
    prism(bm, [(-1.95, 0.05), (-0.04, 0.05), (-0.04, 4.45), (-1.95, 4.45)], 0.1, 0.42, STONE, 0.04)
    for z in (0.7, 2.25, 3.85):
        box(bm, (-1.05, 0.07, z), (1.8, 0.1, 0.16), METAL, 0.02)
    for x in (-1.75, -0.3):
        box(bm, (x, 0.06, 2.25), (0.2, 0.08, 4.1), STONE, 0.02)
    arc(bm, (-0.05, 3.05), 0.62, 0.06, 0.05, 0.11, math.pi / 2, math.pi * 1.5, GLOW, 14)
    torus(bm, Matrix.Translation((-0.32, -0.02, 1.5)) @ Matrix.Rotation(math.pi / 2, 4, "X"), 0.2, 0.035, METAL, 16, 7)
    # 뜯긴 오른쪽 경첩, 끊긴 사슬
    for z in (0.75, 3.9):
        torus(bm, Matrix.Translation((1.95, -0.05, z)), 0.13, 0.07, METAL, 12, 7)
    links(bm, [V(2.0, -0.5, 3.6), V(1.9, -0.7, 2.6), V(2.0, -0.75, 1.4), V(1.7, -1.0, 0.1), V(1.0, -1.3, 0.08)], 0.3, 0.045)
    links(bm, [V(-2.0, -0.6, 3.9), V(-1.0, -0.2, 3.1), V(-0.2, -0.15, 1.6)], 0.3, 0.045)
    prism(bm, [(-2.6, 0.0), (2.6, 0.0), (2.6, 0.12), (-2.6, 0.12)], -0.9, 0.9, STONE, 0.03)   # 문지방
    for k in range(9):   # 떨어져 나온 돌
        x, y, r = rng.choice((-1, 1)) * rng.uniform(1.9, 3.4), -rng.uniform(0.9, 1.7), rng.uniform(0.1, 0.24)
        prism(bm, [(x + math.cos(a) * r * rng.uniform(0.7, 1.2), max(0.0, r * 0.6 + math.sin(a) * r * 0.8)) for a in (math.tau * i / 6 for i in range(6))], y - r * 0.7, y + r * 0.7, STONE, 0.02)
    rough(bm, 0.05, 1.3)
    save("gk_gate", bm)


def slab() -> None:
    rng = random.Random(11)
    bm = bmesh.new()
    # 돌문 한 짝: 위가 뾰족하고 오른쪽 윗귀가 떨어져 나갔다
    H0, H1, W = -0.62, 0.86, 0.47
    out = [(-W, H0), (W * 0.96, H0 + 0.02), (W, 0.5), (0.36, 0.6), (0.31, 0.71), (0.17, 0.76), (0.0, H1 + 0.05), (-0.3, H1 - 0.05), (-W, 0.64)]
    prism(bm, out, -0.075, 0.075, STONE, 0.016)
    for s in (1, -1):   # 앞뒤 면: 두른 테, 가운데 문 이음매, 새긴 이름 줄, 해 고리
        y = 0.075 * s
        a, b = sorted((y, y + 0.03 * s))
        g0, g1 = sorted((y - 0.004 * s, y + 0.006 * s))
        h0, h1 = sorted((y, y + 0.012 * s))
        for x in (-W + 0.05, W - 0.055):
            box(bm, (x, (a + b) / 2, -0.06 if x > 0 else 0.0), (0.075, 0.03, 1.06 if x > 0 else 1.2), STONE, 0.008)
        box(bm, (0, (a + b) / 2, H0 + 0.06), (0.8, 0.03, 0.09), STONE, 0.008)
        box(bm, (-0.05, (a + b) / 2, 0.62), (0.62, 0.03, 0.075), STONE, 0.008, 0.03)
        box(bm, (0, (g0 + g1) / 2, -0.24), (0.016, g1 - g0, 0.62), DARK)
        for r, w, m in ((0.235, 0.034, STONE), (0.19, 0.012, GLOW), (0.075, 0.02, GLOW)):
            arc(bm, (-0.0, 0.3), r, w, h0 if m == STONE else g0, (h1 + 0.012 if m == STONE else g1) if s > 0 else g1, 0.35 if m == GLOW else 0, math.tau - (0.5 if m == GLOW else 0), m, 18)
        for k in range(8):
            t = math.tau * k / 8 + 0.2
            box(bm, (math.cos(t) * 0.132, (g0 + g1) / 2, 0.3 + math.sin(t) * 0.132), (0.07, g1 - g0, 0.012), GLOW, 0, t)
        for sx in (-1, 1):   # 묻힌 이들의 이름: 길이가 제각각인 줄
            for k in range(8):
                x = sx * 0.2 - 0.135
                z = 0.0 - k * 0.066
                while x < sx * 0.2 + 0.12:
                    w = rng.uniform(0.02, 0.065)
                    box(bm, (x + w / 2, (g0 + g1) / 2, z + rng.uniform(-0.004, 0.004)), (w, g1 - g0, 0.018), GLOW if rng.random() < 0.12 else DARK)
                    x += w + 0.018
    # 귀를 감싼 합금 띠와 경첩(문이었다는 표): 왼쪽 옆
    for z in (-0.42, 0.42):
        box(bm, (-W + 0.1, 0, z), (0.26, 0.24, 0.09), METAL, 0.012)
        torus(bm, Matrix.Translation((-W - 0.06, 0, z)), 0.045, 0.026, METAL, 10, 6)
    box(bm, (W - 0.06, 0, -0.5), (0.16, 0.23, 0.16), METAL, 0.012)
    # 문고리 둘
    for x in (-0.09, 0.09):
        torus(bm, Matrix.Translation((x, 0.128, -0.1)) @ Matrix.Rotation(math.pi / 2 - 0.12, 4, "X"), 0.06, 0.012, METAL, 14, 6)
        box(bm, (x, 0.11, -0.035), (0.045, 0.05, 0.045), METAL, 0.008)
    # 석판을 동여맨 사슬 두 바퀴
    for z, dz in ((0.12, 0.05), (-0.3, -0.04)):
        y = 0.115
        pts = [V(W + 0.02, -0.09, z), V(W + 0.02, y, z), V(0, y + 0.03, z + dz), V(-W - 0.02, y, z), V(-W - 0.02, -0.09, z), V(0, -0.1, z), V(W + 0.02, -0.09, z)]
        links(bm, pts, 0.085, 0.0135)
    rough(bm, 0.007, 5.0)   # 거친 돌
    # 등 뒤로 세운다(어깨가 버티게 살짝 눕힘)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0, 0.235, 0.08)) @ Matrix.Rotation(math.radians(-9), 4, "X") @ Matrix.Scale(0.88, 4), verts=bm.verts)
    save("gk_slab", bm)


def pick() -> None:
    """갱도의 감독관 모르크의 망치 곡괭이. 원점 = 오른손이 쥔 자리, 자루 = +z, 망치 머리 = -y, 곡괭이 날 = +y(배율 1, 게임은 2.0)."""
    bm = bmesh.new()

    def tube(z0, z1, r0, r1, mat, n=9, y=0.0):
        a = [bm.verts.new((math.cos(math.tau * i / n) * r0, y + math.sin(math.tau * i / n) * r0, z0)) for i in range(n)]
        b = [bm.verts.new((math.cos(math.tau * i / n) * r1, y + math.sin(math.tau * i / n) * r1, z1)) for i in range(n)]
        for f in [bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])) for i in range(n)] + [bm.faces.new(a[::-1]), bm.faces.new(b)]:
            f.material_index = mat
            f.smooth = len(f.verts) == 4
    tube(-0.54, 0.6, 0.024, 0.03, WOOD)          # 갱목을 깎은 자루
    tube(-0.58, -0.5, 0.034, 0.03, IRON)         # 끝쇠
    for z in (-0.44, -0.4, -0.36, -0.32, -0.04, 0.0, 0.04, 0.08):   # 손이 닿는 자리의 가죽 감개
        tube(z, z + 0.034, 0.031, 0.031, DARK)
    for z in (0.3, 0.42):
        tube(z, z + 0.03, 0.036, 0.036, METAL)
    for sx in (-1, 1):                           # 머리를 붙드는 쇠 볼
        box(bm, (sx * 0.036, 0.0, 0.58), (0.014, 0.06, 0.3), IRON, 0.004)
    c = 0.76
    box(bm, (0, 0.0, c), (0.13, 0.17, 0.15), IRON, 0.014)      # 머리 몸통
    box(bm, (0, -0.17, c), (0.19, 0.2, 0.21), IRON, 0.02)      # 망치
    box(bm, (0, -0.285, c), (0.215, 0.04, 0.235), METAL, 0.012)
    for x in (-0.055, 0.055):                    # 망치 옆에 박힌 광석(잿불 호박 룬)
        box(bm, (x * 1.72, -0.17, c), (0.014, 0.075, 0.075), EMBER, 0.004, 0.78)
    prev = None                                  # 곡괭이 날: 네모 단면이 가늘어지며 아래로 굽는다
    for i in range(9):
        t = i / 8
        y, z, w = 0.07 + 0.46 * t, c + 0.02 - 0.17 * t * t, 0.062 * (1 - t) ** 0.8 + 0.004
        q = [bm.verts.new((sx * w * 0.8, y, z + sz * w)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        if prev:
            for k in range(4):
                f = bm.faces.new((prev[k], prev[(k + 1) % 4], q[(k + 1) % 4], q[k]))
                f.material_index = METAL if i > 5 else IRON
        prev = q
    bm.faces.new(prev).material_index = METAL
    save("mr_pick", bm)


def helm() -> None:
    """모르크의 갱도 투구. 원점 = 머리 가운데, 앞 = -y. 셋째 단계를 열 때 벗어 던진다."""
    bm = bmesh.new()
    n, r = 16, 0.142

    def ring(z, k, dy=0.0):
        return [bm.verts.new((math.cos(math.tau * i / n) * r * k, math.sin(math.tau * i / n) * r * k * 1.1 + dy, z)) for i in range(n)]
    def skin(a, b, mat):
        for i in range(n):
            f = bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
            f.material_index = mat
            f.smooth = True
    low = ring(0.012, 1.0)
    prev = low
    for k in range(1, 6):   # 두드려 편 쇠 사발
        el = math.radians(k * 17)
        cur = ring(0.012 + math.sin(el) * 0.135, math.cos(el))
        skin(prev, cur, IRON)
        prev = cur
    f = bm.faces.new(prev)
    f.material_index = IRON
    lip = [bm.verts.new((v.co.x * 1.3, v.co.y * (1.52 if v.co.y < 0 else 1.24), -0.016)) for v in low]   # 앞이 긴 챙
    skin(lip, low, METAL)
    for a in (0.0, math.pi / 2):   # 정수리를 가로지르는 덧쇠 둘
        for i in range(8):
            e0, e1 = math.radians(10 + 20 * i), math.radians(30 + 20 * i)
            q = []
            for e in (e0, e1):
                for s in (-0.014, 0.014):
                    x, z = math.cos(e) * r * 1.03, 0.012 + math.sin(e) * 0.141
                    q.append(bm.verts.new((x * math.cos(a) - s * math.sin(a), (x * math.sin(a) + s * math.cos(a)) * 1.1, z)))
            bm.faces.new((q[0], q[1], q[3], q[2])).material_index = METAL
    box(bm, (0, -0.172, 0.062), (0.062, 0.05, 0.062), METAL, 0.006)   # 이마의 광석 등
    box(bm, (0, -0.199, 0.062), (0.042, 0.008, 0.042), EMBER, 0.003)
    save("mr_helm", bm)


def keg() -> None:
    """모르크가 던지는 화약통: 쇠테 두른 작은 나무통, 위에 타들어 가는 심지."""
    bm = bmesh.new()
    n = 10

    def ring(z, r):
        return [bm.verts.new((math.cos(math.tau * i / n) * r, math.sin(math.tau * i / n) * r, z)) for i in range(n)]
    rs = [ring(z, r) for z, r in ((-0.24, 0.15), (-0.12, 0.185), (0.12, 0.185), (0.24, 0.15))]
    for a, b in zip(rs, rs[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])).material_index = WOOD
    bm.faces.new(rs[0][::-1]).material_index = WOOD
    bm.faces.new(rs[-1]).material_index = WOOD
    for z, r in ((-0.17, 0.178), (0.0, 0.192), (0.17, 0.178)):
        a, b = ring(z - 0.02, r), ring(z + 0.02, r)
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])).material_index = IRON
    box(bm, (0, 0, 0.29), (0.05, 0.05, 0.1), EMBER, 0.01, 0.3)
    save("mr_keg", bm)


def slug() -> None:
    """거상이 쏘는 달군 쇳덩이: 여섯모 마개, 허리에 룬 홈."""
    bm = bmesh.new()
    hexa = [(math.cos(math.tau * i / 6), math.sin(math.tau * i / 6)) for i in range(6)]
    prism(bm, [(x * 0.2, z * 0.2) for x, z in hexa], -0.26, 0.2, IRON, 0.03)
    prism(bm, [(x * 0.215, z * 0.215) for x, z in hexa], -0.05, 0.03, EMBER, 0.004)
    prism(bm, [(x * 0.13, z * 0.13) for x, z in hexa], 0.2, 0.32, METAL, 0.02)
    save("co_slug", bm)


def egg() -> None:
    """균열의 어미가 뱉는 알주머니: 쭈글한 살 껍질, 터진 틈으로 자주 빛."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.24)
    for v in bm.verts:
        v.co *= 1 + 0.35 * noise.noise(v.co * 7)
        v.co.z *= 1.25
    for f in bm.faces:
        f.material_index = VIOLET if noise.noise(f.calc_center_median() * 9 + V(3, 1, 7)) > 0.3 else FLESH
        f.smooth = True
    save("rm_egg", bm)


def _shard(bm, base, ln, r, d, rng, mat=PALE) -> None:
    """여섯모 결정 하나: 밑동에서 굵어졌다 비스듬히 깎인 끝."""
    q = Vector(d).normalized().to_track_quat("Z", "Y").to_matrix()
    rows = []
    for z, k in ((0.0, 0.7), (0.5, 1.0), (0.78, 0.82)):
        rows.append([bm.verts.new(Vector(base) + q @ V(math.cos(t) * r * k, math.sin(t) * r * k * 0.85, z * ln)) for t in (math.tau * i / 6 + rng.uniform(-0.18, 0.18) for i in range(6))])
    tip = bm.verts.new(Vector(base) + q @ V(rng.uniform(-0.3, 0.3) * r, rng.uniform(-0.3, 0.3) * r, ln))
    fs = [bm.faces.new((a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i])) for a, b in zip(rows, rows[1:]) for i in range(6)]
    fs += [bm.faces.new((rows[-1][i], rows[-1][(i + 1) % 6], tip)) for i in range(6)] + [bm.faces.new(rows[0][::-1])]
    for f in fs:
        f.material_index = mat


def splinter() -> None:
    """결정 포식자가 뱉고 털어 내는 결정 조각."""
    bm = bmesh.new()
    rng = random.Random(4)
    for ln, r, d in ((0.62, 0.1, (0, 0, 1)), (0.4, 0.07, (0.5, 0.2, 1)), (0.34, 0.06, (-0.45, 0.3, 1)), (0.28, 0.055, (0.1, -0.6, 1))):
        _shard(bm, (0, 0, -0.2), ln, r, d, rng)
    save("cp_shard", bm)


def pillar() -> None:
    """포식자의 둥지에 선 결정 기둥(높이 약 3.4m): 큰 것 셋을 작은 것들이 둘러싼다."""
    bm = bmesh.new()
    rng = random.Random(9)
    for ln, r, x, y in ((3.4, 0.42, 0, 0), (2.7, 0.34, 0.42, 0.2), (2.3, 0.32, -0.36, 0.3)):
        _shard(bm, (x, y, -0.2), ln, r, (x * 0.35, y * 0.35, 1), rng)
    for i in range(11):
        t = math.tau * i / 11 + rng.uniform(-0.2, 0.2)
        k = rng.uniform(0.55, 0.85)
        _shard(bm, (math.cos(t) * k, math.sin(t) * k, -0.15), rng.uniform(0.6, 1.5), rng.uniform(0.1, 0.2), (math.cos(t) * 0.6, math.sin(t) * 0.6, 1), rng)
    save("cp_pillar", bm)


def rod(bm, a, b, r0, r1, mat, n=8) -> None:
    """두 점을 잇는 둥근 막대."""
    a, b = Vector(a), Vector(b)
    q = (b - a).to_track_quat("Z", "X").to_matrix()
    ra, rb = ([bm.verts.new(p + q @ V(math.cos(t) * r, math.sin(t) * r, 0)) for t in (math.tau * i / n for i in range(n))] for p, r in ((a, r0), (b, r1)))
    fs = [bm.faces.new((ra[i], ra[(i + 1) % n], rb[(i + 1) % n], rb[i])) for i in range(n)]
    for f in fs:
        f.smooth = True
    fs += [bm.faces.new(ra[::-1]), bm.faces.new(rb)]
    for f in fs:
        f.material_index = mat


def crook() -> None:
    """등지기의 장대(오르엔, 길이 약 2.1 m): 자루 = +z, 고리 = -y 쪽. 끝에 심지 집게와 불 덮개, 등불은 따로 매단다(lk_lantern).
    원점 = 쥔 자리. 등불이 걸리는 점 = (0, -0.2, 1.24)."""
    bm = bmesh.new()
    pts = [(-0.72, 0.0), (-0.35, 0.012), (0.1, -0.008), (0.55, 0.012), (1.0, 0.0)]
    for (z0, x0), (z1, x1) in zip(pts, pts[1:]):
        rod(bm, (x0, 0, z0), (x1, 0, z1), 0.026, 0.024, WOOD)
    rod(bm, (0, 0, -0.84), (0, 0, -0.68), 0.016, 0.034, IRON)   # 바닥을 짚는 쇠굽
    for z in (-0.16, 0.16, 0.6):   # 쥐는 자리에 감은 끈과 쇠띠
        rod(bm, (0.004, 0, z - 0.03), (0.004, 0, z + 0.03), 0.032, 0.032, METAL)
    rod(bm, (0, 0, 0.96), (0, 0, 1.12), 0.034, 0.02, METAL)
    prev = V(0, 0, 1.1)
    for i in range(1, 11):   # 등불을 거는 고리
        t = math.pi * 1.15 * i / 10
        p = V(0, -0.1 + 0.1 * math.cos(t), 1.28 + 0.11 * math.sin(t))
        rod(bm, prev, p, 0.016, 0.014, METAL, 6)
        prev = p
    rod(bm, (0, 0.0, 1.16), (0, 0.13, 1.28), 0.012, 0.01, METAL, 6)   # 반대쪽 가지: 불을 덮는 작은 고깔
    rod(bm, (0, 0.13, 1.2), (0, 0.13, 1.36), 0.085, 0.012, IRON, 10)
    save("lk_crook", bm)


def lantern() -> None:
    """장대에 매다는 등불. 원점 = 거는 고리, 아래로 0.52 m. 유리 대신 쇠살 여섯, 속은 식은 불."""
    bm = bmesh.new()
    torus(bm, Matrix.Rotation(math.pi / 2, 4, "X"), 0.035, 0.008, IRON, 10, 4)
    rod(bm, (0, 0, -0.03), (0, 0, -0.12), 0.01, 0.02, IRON, 6)
    rod(bm, (0, 0, -0.18), (0, 0, -0.1), 0.13, 0.03, METAL, 8)
    rod(bm, (0, 0, -0.2), (0, 0, -0.18), 0.125, 0.13, METAL, 8)
    rod(bm, (0, 0, -0.5), (0, 0, -0.46), 0.1, 0.13, METAL, 8)
    for i in range(6):
        t = math.tau * i / 6
        rod(bm, (math.cos(t) * 0.112, math.sin(t) * 0.112, -0.47), (math.cos(t) * 0.112, math.sin(t) * 0.112, -0.19), 0.009, 0.009, IRON, 5)
    rng = random.Random(3)
    for ln, r, d in ((0.22, 0.04, (0, 0, 1)), (0.15, 0.028, (0.4, 0.1, 1)), (0.14, 0.026, (-0.3, 0.3, 1))):
        _shard(bm, (0, 0, -0.46), ln, r, d, rng, COLD)
    save("lk_lantern", bm)


def frame() -> None:
    """오르엔이 등에 진 등 틀(높이 1.45 m). 원점 = 받침 가운데(등허리), 앞(등에 닿는 쪽) = -y. 아래 칸 = 심지 단과 이름패, 위 칸 = 거둔 불(게임이 불꽃을 넣는다)."""
    bm = bmesh.new()
    w, d, mid, top = 0.27, 0.19, 0.6, 1.12
    for z, k in ((0.0, 1.12), (mid, 1.0)):
        box(bm, (0, 0, z), (2 * w * k, 2 * d * k, 0.05), WOOD, 0.012)
    for sx in (1, -1):   # 위는 트인 테두리: 비스듬히 내려다봐도 속의 불이 보인다
        box(bm, (sx * w, 0, top), (0.05, 2 * d + 0.05, 0.05), METAL, 0.01)
        box(bm, (0, sx * d, top), (2 * w + 0.05, 0.05, 0.05), METAL, 0.01)
    box(bm, (0, 0, top), (2 * w, 0.045, 0.04), METAL, 0.008)
    for sx in (1, -1):
        for sy in (1, -1):
            rod(bm, (w * sx, d * sy, -0.1), (w * sx * 0.96, d * sy * 0.96, top + 0.05), 0.022, 0.018, METAL, 7)
            rod(bm, (w * sx, d * sy, -0.16), (w * sx, d * sy, -0.09), 0.03, 0.03, IRON, 7)
    box(bm, (0, d * 0.86, mid * 0.5), (2 * w - 0.03, 0.03, mid - 0.07), STONE, 0.006)   # 뒤판: 순번을 새긴 돌
    for i in range(8):   # 여덟 등의 순번: 고리로 놓인 금 여덟
        t = math.pi / 2 - math.tau * i / 8
        box(bm, (math.cos(t) * 0.15, d * 0.86 + 0.018, mid * 0.5 + math.sin(t) * 0.17), (0.026, 0.008, 0.06), COLD if i < 5 else DARK, 0.0, t - math.pi / 2)
    rng = random.Random(12)
    for i in range(9):   # 심지 단: 꼬아 말린 끈
        x = -w + 0.07 + i * 0.05
        rod(bm, (x, -0.02 + rng.uniform(-0.05, 0.05), 0.03), (x + rng.uniform(-0.01, 0.01), rng.uniform(-0.05, 0.05), rng.uniform(0.26, 0.44)), 0.026, 0.02, WOOD, 6)
    rod(bm, (0, 0, mid + 0.02), (0, 0, mid + 0.12), 0.06, 0.15, IRON, 12)   # 불 그릇
    rod(bm, (0, 0, top), (0, 0, top + 0.09), 0.07, 0.02, METAL, 8)
    arc(bm, (0, top + 0.28), 0.18, 0.035, -0.018, 0.018, 0.0, math.tau, METAL, 24)   # 잃은 해의 고리
    for i in range(12):
        t = math.tau * i / 12
        box(bm, (math.cos(t) * 0.225, 0, top + 0.28 + math.sin(t) * 0.225), (0.05, 0.022, 0.014), METAL, 0.0, t)
    for sx in (1, -1):   # 틀 옆에 매단 여벌 등피와 사슬
        links(bm, [V(sx * w * 1.05, 0, mid - 0.02), V(sx * (w + 0.05), 0.02, mid - 0.3)], 0.06, 0.009)
        rod(bm, (sx * (w + 0.05), 0.02, mid - 0.42), (sx * (w + 0.05), 0.02, mid - 0.3), 0.06, 0.035, IRON, 8)
    save("lk_frame", bm)


def strip_slab() -> None:
    """석판만 뺀다(허리·어깨의 X자 사슬은 그대로)."""
    strip("foe_gatekeeper", "spine_03", ("foe_stone", "foe_alloy", "foe_glow_gk"))


def strip(body_name: str, joint: str | tuple, mats: tuple) -> None:
    """몸 glb에서 뼈 하나(joint, 여럿이면 그 뼈들)에만 붙은 그 재질 조각을 뺀다(물건으로 새로 지어 붙이려고). 두 번 돌려도 같다."""
    path = os.path.join(ROOT, "characters", body_name + ".glb")
    data = open(path, "rb").read()
    jl = struct.unpack("<I", data[12:16])[0]
    j = json.loads(data[20:20 + jl])
    off = 20 + jl
    bin_ = bytearray(data[off + 8:off + 8 + struct.unpack("<I", data[off:off + 4])[0]])
    raw = bytes(bin_)
    body = next(i for i, n in enumerate(j["nodes"]) if "mesh" in n and "skin" in n)
    joints = [j["nodes"][k]["name"] for k in j["skins"][j["nodes"][body]["skin"]]["joints"]]
    on_j = [joints.index(n) for n in ((joint,) if isinstance(joint, str) else joint)]
    for p in j["meshes"][j["nodes"][body]["mesh"]]["primitives"]:
        name = j["materials"][p["material"]]["name"]
        if name not in mats:
            continue
        a = p["attributes"]
        w = read_acc(j, raw, a["WEIGHTS_0"]).astype(float)
        w /= w.sum(1, keepdims=True)
        on = (np.isin(read_acc(j, raw, a["JOINTS_0"]), on_j) * w).sum(1) > 0.99
        ix = read_acc(j, raw, p["indices"]).reshape(-1, 3).astype(np.uint32)
        keep = ix[~on[ix].all(1)]
        print(name, "뺀 삼각형", len(ix) - len(keep), "/", len(ix))
        if len(keep) == len(ix):
            continue
        if not len(keep):   # 다 빠지면 점 하나짜리 세모를 남긴다(빈 조각은 불러오지 못한다)
            keep = np.zeros((1, 3), np.uint32)
        while len(bin_) % 4:
            bin_.append(0)
        b = keep.reshape(-1).tobytes()
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(b), "target": 34963})
        bin_.extend(b)
        j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125, "count": int(keep.size), "type": "SCALAR"})
        p["indices"] = len(j["accessors"]) - 1
    while len(bin_) % 4:
        bin_.append(0)
    j["buffers"][0]["byteLength"] = len(bin_)
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(bin_)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))


if __name__ == "__main__":
    want = sys.argv[1:]   # 이름을 주면 그것만(slab shard gate pick helm keg slug egg splinter pillar crook lantern frame)
    for f in (slab, shard, gate, pick, helm, keg, slug, egg, splinter, pillar, crook, lantern, frame):
        if not want or f.__name__ in want:
            f()
    if not want or "slab" in want:
        strip_slab()
    if not want or "pick" in want:
        strip("foe_morc", "hand_r", ("foe_wood", "foe_iron"))
    if not want or "helm" in want:
        strip("foe_morc", "Head", ("foe_iron", "foe_lamp"))
    if not want or "crook" in want:
        strip("foe_lampkeeper", "hand_r", ("foe_alloy", "foe_lamp_cold", "foe_iron", "foe_wood"))
    if not want or "frame" in want:
        strip("foe_lampkeeper", ("spine_01", "spine_02"), ("foe_wood", "foe_alloy", "foe_lamp_cold", "foe_stone", "foe_iron"))
