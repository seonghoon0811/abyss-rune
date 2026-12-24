"""길잡이의 쇠뇌 두 종 — 쌍쇠뇌(crossbow.glb, 한 손에 하나씩 같은 모델 둘)와 큰 쇠뇌(heavy_crossbow.glb).

  <bpy가 든 파이썬 3.11> game/tools/assets/crossbow_kit.py [light|heavy] [--shot=/tmp/a.png]     # assets/weapons/*.glb
  bpy 준비: uv venv -p 3.11 bv && uv pip install -p bv/bin/python bpy numpy pillow

고대 룬 공학 물건을 주워 가죽을 감아 쓰는 무기다(시대 양식 기준서: 중세 나무 석궁 금지). 바랜 흰빛 합금 껍데기 + 검게 삭은 청동 속 뼈대,
어두운 오목에 앉은 입체 룬(assets/runes, 글자·테두리 빛·빛나는 선 없음). 쥐는 자리가 원점, 살 나가는 쪽 +X, 위 +Y(블렌더에서는 +Z), 옆 Z.
움직이는 조각은 따로 된 마디다: limb_p·limb_n(활대, 당기면 휨) · drum(룬 탄창, 한 발마다 한 칸) · bolt(걸린 살) · tip_p·tip_n(시위 거는 끝, 빈 마디)
· nut(시위가 걸리는 자리) · muzzle(살이 떠나는 자리) · 큰 쇠뇌는 lever(지렛대) · spike(버팀쇠) · cell_0~3(한 발마다 켜지는 룬 칸)도.
겉결은 사이클스로 한 장에 굽는다(색 · 가림/거칠기/쇠 · 요철 · 빛): 모서리는 닳아 밝고 패인 데는 때가 낀다.
"""
from __future__ import annotations

import math
import os
import sys

import bpy                       # bmesh보다 먼저 불러야 함(모듈판 블렌더)
import bmesh
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "weapons")
SIZE = 1024

MATS: dict[str, bpy.types.Material] = {}
## 이름: 바탕 색 둘(결 사이), 닳은 모서리 색, 거칠기 둘, 쇠, 모서리 닳음, 때, 결 크기
LOOK = {
    "alloy": ((0.66, 0.60, 0.50), (0.44, 0.395, 0.325), (0.93, 0.87, 0.74), (0.34, 0.56), 0.88, 1.0, 1.0, 26.0),
    "bronze": ((0.155, 0.112, 0.07), (0.075, 0.066, 0.056), (0.62, 0.43, 0.22), (0.36, 0.62), 0.9, 1.0, 1.0, 34.0),
    "leather": ((0.115, 0.066, 0.040), (0.050, 0.030, 0.020), (0.25, 0.155, 0.095), (0.62, 0.85), 0.0, 0.7, 1.0, 70.0),
    "dark": ((0.046, 0.044, 0.044), (0.022, 0.022, 0.024), (0.22, 0.20, 0.175), (0.42, 0.66), 0.8, 0.8, 0.6, 40.0),
    "stone": ((0.062, 0.057, 0.053), (0.034, 0.032, 0.031), (0.15, 0.14, 0.13), (0.78, 0.94), 0.0, 0.6, 0.5, 60.0),
    "ring": ((0.30, 0.285, 0.26), (0.16, 0.15, 0.14), (0.55, 0.52, 0.47), (0.42, 0.6), 0.8, 0.8, 0.8, 60.0),
    "rune": ((0.35, 0.10, 0.02), (0.20, 0.05, 0.01), (0.35, 0.10, 0.02), (0.6, 0.8), 0.0, 0.0, 0.0, 60.0),
}


def mat(name: str) -> bpy.types.Material:
    if name not in MATS:
        MATS[name] = bpy.data.materials.new(name)
        MATS[name].use_nodes = True
    return MATS[name]


# ------------------------------------------------------------------ 모양 짓기

def obj(name: str, bm: bmesh.types.BMesh, m: str, bevel=0.0, seg=2) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat(m))
    if bevel > 0:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, seg, "ANGLE", math.radians(32)
        apply(o)
    return o


def apply(o):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    o.modifiers.clear()
    o.data = me


def plate(name, pts, half, m, bevel=0.003, y=0.0, taper=None, seg=2):
    """옆모습 pts(x, z)를 두께 half로 뽑은 판. taper(x, z) → 그 점의 두께 배율(앞뒤로 얇아지는 껍데기)."""
    bm = bmesh.new()
    rows = []
    for s in (-1, 1):
        rows.append([bm.verts.new((x, y + s * half * (taper(x, z) if taper else 1.0), z)) for x, z in pts])
    n = len(pts)
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[1])))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((rows[0][j], rows[0][i], rows[1][i], rows[1][j]))
    return obj(name, bm, m, bevel, seg)


def sweep(name, path, half_a, half_b, m, up=(0, 0, 1), n=12, power=0.6, bevel=0.0):
    """길 path(점들)를 따라 둥근 네모 단면(half_a = 길·up에 수직인 옆, half_b = up 쪽)을 이은 막대."""
    P = [Vector(p) for p in path]
    bm = bmesh.new()
    rings = []
    k = len(P)
    val = lambda h, i: h[i] if hasattr(h, "__len__") else h
    for i, p in enumerate(P):
        d = (P[min(i + 1, k - 1)] - P[max(i - 1, 0)]).normalized()
        a = d.cross(Vector(up)).normalized()
        b = a.cross(d).normalized()
        ring = []
        for j in range(n):
            t = 2 * math.pi * j / n
            c, s = math.cos(t), math.sin(t)
            ring.append(bm.verts.new(p + a * val(half_a, i) * math.copysign(abs(c) ** power, c) + b * val(half_b, i) * math.copysign(abs(s) ** power, s)))
        rings.append(ring)
    for i in range(k - 1):
        for j in range(n):
            bm.faces.new((rings[i][j], rings[i][(j + 1) % n], rings[i + 1][(j + 1) % n], rings[i + 1][j]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return obj(name, bm, m, bevel)


def lathe(name, prof, m, axis="x", at=(0, 0, 0), n=28, bevel=0.0):
    """옆모습 prof(축 위 자리, 반지름)를 축 둘레로 돌린 몸."""
    bm = bmesh.new()
    rings = []
    for u, r in prof:
        ring = []
        for j in range(n):
            t = 2 * math.pi * j / n
            v = {"x": (u, r * math.cos(t), r * math.sin(t)), "z": (r * math.cos(t), r * math.sin(t), u), "y": (r * math.cos(t), u, r * math.sin(t))}[axis]
            ring.append(bm.verts.new(Vector(v) + Vector(at)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for j in range(n):
            bm.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return obj(name, bm, m, bevel)


def cut(o, cutter):
    """패기: 파인 면은 cutter의 재질을 받는다(룬 홈 속 = rune)."""
    md = o.modifiers.new("c", "BOOLEAN")
    md.operation, md.object, md.solver, md.material_mode = "DIFFERENCE", cutter, "EXACT", "TRANSFER"
    apply(o)
    bpy.data.objects.remove(cutter)


def rune(rid, at, size, right, up, faces=1500, flat=0.6, sink=0.0):
    """겉면 자리 at에 게임의 룬 덩어리 하나(assets/runes, RuneHeart와 같은 모델)를 박는다. 글자를 새기지 않는다.
    size = 긴 쪽 길이 m, right·up = 룬의 오른쪽·위쪽, flat = 두께 누름, sink = 겉면 아래로 묻는 깊이. 정점 색 R(빛 정보)은 stone 재질이 굽는다."""
    was = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "..", "..", "assets", "runes", rid + ".glb"))
    got = [o for o in bpy.data.objects if o not in was]
    ms = [o for o in got if o.type == "MESH"]
    for o in ms:
        o.data.transform(o.matrix_world)
        o.parent, o.matrix_world = None, Matrix()
        iron = [any(k in (m.name if m else "") for k in ("iron", "metal", "steel", "alloy")) for m in o.data.materials] or [False]
        ix = [iron[q.material_index] for q in o.data.polygons]
        o.data.materials.clear()
        o.data.materials.append(mat("stone"))
        o.data.materials.append(mat("ring"))
        for q, i in zip(o.data.polygons, ix):
            q.material_index = int(i)
    for o in got:
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    o = join("rune", ms)
    md = o.modifiers.new("d", "DECIMATE")
    md.ratio = min(1.0, faces / sum(len(q.vertices) - 2 for q in o.data.polygons))
    apply(o)
    V = np.array([v.co for v in o.data.vertices])
    lo, hi = V.min(0), V.max(0)
    k = size / max(hi[0] - lo[0], hi[2] - lo[2])
    r, u = Vector(right).normalized(), Vector(up).normalized()
    f = r.cross(u)                                                    # 블렌더로 들어온 룬: 오른쪽 +X · 위 +Z · 앞 -Y
    mid = Vector(((lo[0] + hi[0]) / 2, hi[1], (lo[2] + hi[2]) / 2))
    m = Matrix(((r.x, -f.x * flat, u.x), (r.y, -f.y * flat, u.y), (r.z, -f.z * flat, u.z))).to_4x4()
    o.data.transform(Matrix.Translation(Vector(at) - f * sink) @ m @ Matrix.Scale(k, 4) @ Matrix.Translation(-mid))
    return o


def slot(o, a, b, w, depth, nrm, m="dark"):
    """겉면 a → b로 곧은 홈(판과 판이 만나는 금·도관 자리)."""
    a, b, nrm = Vector(a), Vector(b), Vector(nrm).normalized()
    d = (b - a).normalized()
    s = d.cross(nrm).normalized() * w
    bm = bmesh.new()
    v = [bm.verts.new(p + q + h) for h in (nrm * 0.004, -nrm * depth) for p, q in ((a, s), (b, s), (b, -s), (a, -s))]
    for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm.faces.new([v[i] for i in f])
    cut(o, obj("s", bm, m))


def dish(o, at, r, depth, nrm, m="dark"):
    """겉면에 판 둥근 받침 자리(룬이 앉는 어두운 오목)."""
    q = Vector(nrm).normalized().to_track_quat("Z", "Y").to_matrix()
    bm = bmesh.new()
    rings = [[bm.verts.new(Vector(at) + q @ Vector((math.cos(a) * k, math.sin(a) * k, h))) for a in np.linspace(0, math.tau, 24, endpoint=False)]
             for k, h in ((r, 0.004), (r, 0.0), (r * 0.82, -depth))]
    for a, b in zip(rings, rings[1:]):
        for i in range(24):
            bm.faces.new((a[i], a[(i + 1) % 24], b[(i + 1) % 24], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    cut(o, obj("d", bm, m))


def join(name, parts, pivot=(0, 0, 0), parent=None):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    o = parts[0]
    o.name = name
    o.data.transform(Matrix.Translation(-Vector(pivot)))
    o.location = pivot
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.set_sharp_from_angle(angle=math.radians(34))
    o.select_set(False)
    if parent is not None:
        keep = o.location.copy()
        o.parent = parent
        o.location = keep - parent.location
    return o


def empty(name, at, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = Vector(at) - (parent.location if parent else Vector())
    e.parent = parent
    return e


def bez(p0, p1, p2, p3, n):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = map(np.array, (p0, p1, p2, p3))
    return [tuple(v) for v in (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3]


def wrap(name, path, ra, rb, turns, up, m="leather"):
    """가죽 끈 감은 손잡이: 끈 한 바퀴마다 도톰한 마디."""
    n = turns * 6 + 1
    t = np.linspace(0, 1, n)
    P = np.array(path, float)
    s = np.linspace(0, 1, len(P))
    pts = [tuple(np.interp(v, s, P[:, k]) for k in range(3)) for v in t]
    b = [0.86 + 0.14 * abs(math.sin(math.pi * turns * v)) ** 0.5 for v in t]
    end = [min(1.0, 0.75 + 4 * min(v, 1 - v)) for v in t]
    return sweep(name, pts, [ra * x * e for x, e in zip(b, end)], [rb * x * e for x, e in zip(b, end)], m, up=up, n=14, power=0.8)


# ------------------------------------------------------------------ 쌍쇠뇌(한 자루)

def light():
    """팔뚝 길이 쇠뇌(0.62m): 권총처럼 쥔다. 위에 룬 여섯 칸 탄창, 앞에 칼날처럼 젖힌 활대, 밑에 갈고리 앞날."""
    B = []
    # 손잡이(주먹 구멍 = 원점을 지나는 Z축, 살짝 뒤로 기움)와 끝 추
    B.append(wrap("grip", [(-0.004, 0, 0.052), (-0.002, 0, 0.0), (-0.012, 0, -0.07)], 0.0165, 0.022, 6, (1, 0, 0)))
    B.append(lathe("pommel", [(-0.105, 0.008), (-0.1, 0.018), (-0.088, 0.024), (-0.076, 0.023), (-0.07, 0.018)], "bronze", "z", (-0.016, 0, 0), 20))
    # 속 뼈대(청동): 살길을 받치는 긴 몸
    rail = [(-0.135, 0.062), (-0.10, 0.05), (0.03, 0.05), (0.075, 0.034), (0.15, 0.04), (0.33, 0.062), (0.37, 0.078), (0.37, 0.098), (0.30, 0.108),
            (-0.09, 0.108), (-0.13, 0.095)]
    r = plate("rail", rail, 0.023, "bronze", 0.004)
    slot(r, (0.0, 0, 0.108), (0.375, 0, 0.099), 0.0065, 0.008, (0, 0, 1))      # 살길
    B.append(r)
    # 바랜 합금 껍데기 두 쪽(양옆): 앞은 활대 뿌리를 물고 뒤는 제비 꼬리처럼 갈라짐
    shell = [(-0.165, 0.128), (-0.12, 0.072), (-0.04, 0.066), (0.06, 0.058), (0.12, 0.052), (0.24, 0.064), (0.335, 0.076), (0.345, 0.094), (0.24, 0.103),
             (0.13, 0.112), (0.10, 0.122), (-0.055, 0.122), (-0.085, 0.112), (-0.125, 0.116)]
    for s in (-1, 1):
        p = plate("shell", shell, 0.0075, "alloy", 0.0028, y=s * 0.027, taper=lambda x, z: 1.0)
        slot(p, (0.085, s * 0.0345, 0.05), (0.115, s * 0.0345, 0.125), 0.0016, 0.004, (0, s, 0))
        slot(p, (-0.07, s * 0.0345, 0.06), (-0.075, s * 0.0345, 0.125), 0.0016, 0.004, (0, s, 0))
        slot(p, (0.13, s * 0.0345, 0.082), (0.31, s * 0.0345, 0.086), 0.0026, 0.0045, (0, s, 0))   # 살길 옆 금
        dish(p, (0.018, s * 0.0345, 0.092), 0.0235, 0.006, (0, s, 0))
        B.append(p)
        B.append(rune("hunt", (0.018, s * 0.0345, 0.092), 0.047, (s, 0, 0), (0, 0, 1), sink=0.005))      # 사냥의 룬
        for x, z in ((-0.1, 0.095), (0.15, 0.099), (0.32, 0.081)):       # 대갈못
            B.append(lathe("rivet", [(0.0, 0.0062), (0.0025, 0.0058), (0.0045, 0.003)], "bronze", "y", (x, 0, z), 12) if s > 0 else
                     lathe("rivet", [(0.0, 0.0062), (-0.0025, 0.0058), (-0.0045, 0.003)], "bronze", "y", (x, 0, z), 12))
            B[-1].location.y = s * 0.0342
            B[-1].data.transform(Matrix.Translation((0, s * 0.0342, 0)))
            B[-1].location.y = 0
    # 손가락 덮개: 앞에서 손잡이 끝까지 굽은 합금 띠
    B.append(sweep("guard", bez((0.085, 0, 0.045), (0.082, 0, -0.03), (0.055, 0, -0.085), (-0.012, 0, -0.086), 16),
                   [0.013 - 0.004 * abs(2 * i / 15 - 1) for i in range(16)], 0.0045, "alloy", up=(1, 0, 0.4), n=10, power=0.5))
    B.append(sweep("trigger", bez((0.045, 0, 0.05), (0.04, 0, 0.03), (0.032, 0, 0.018), (0.043, 0, 0.004), 8), 0.0045, 0.0035, "dark", up=(1, 0, 0), n=8))
    # 앞날: 활대 밑에서 앞으로 뻗은 갈고리(찍고 걸기) — 옆모습 실루엣
    B.append(plate("beak", [(0.27, 0.06), (0.36, 0.07), (0.455, 0.052), (0.40, 0.052), (0.345, 0.036), (0.30, 0.012), (0.305, 0.036), (0.27, 0.046)], 0.0085, "alloy",
                   0.003, taper=lambda x, z: 0.35 if x > 0.44 or z < 0.02 else 1.0))
    # 활대 물림: 앞 끝 청동 덩이
    B.append(plate("yoke", [(0.285, 0.068), (0.345, 0.066), (0.372, 0.082), (0.366, 0.112), (0.335, 0.122), (0.29, 0.118)], 0.043, "bronze", 0.005,
                   taper=lambda x, z: 0.8 if x > 0.36 else 1.0))
    slot(B[-1], (0.27, 0, 0.1225), (0.39, 0, 0.1225), 0.0125, 0.021, (0, 0, 1))      # 살이 지나는 골
    # 탄창 받침 둘
    for x in (-0.062, 0.062):
        B.append(plate("cradle", [(x - 0.008, 0.105), (x + 0.008, 0.105), (x + 0.007, 0.15), (x - 0.007, 0.15)], 0.03, "bronze", 0.0025, taper=lambda a, z: 0.55 if z > 0.14 else 1.0))
    body = join("body", B)

    # 룬 탄창: 여섯 모 통, 모마다 깊은 홈에 룬 살 한 대
    c = Vector((0.0, 0, 0.158))
    d = lathe("drumcore", [(-0.054, 0.02), (-0.054, 0.036), (-0.047, 0.043), (0.047, 0.043), (0.054, 0.036), (0.054, 0.02)], "alloy", "x", c, 36, 0.0015)
    D = [d]
    for i in range(6):
        a = math.tau * i / 6
        n_ = Vector((0, math.cos(a), math.sin(a)))
        slot(d, c + n_ * 0.0425 + Vector((-0.036, 0, 0)), c + n_ * 0.0425 + Vector((0.036, 0, 0)), 0.0085, 0.0105, n_, "dark")
        D.append(sweep("chip", [tuple(c + n_ * 0.0352 + Vector((x, 0, 0))) for x in (-0.031, -0.02, 0.016, 0.031)], [0.0055, 0.0055, 0.0055, 0.001], [0.004, 0.004, 0.004, 0.001],
                       "rune", up=tuple(n_), n=8))
    D.append(lathe("axle", [(-0.075, 0.006), (-0.072, 0.011), (-0.055, 0.013), (0.055, 0.013), (0.072, 0.011), (0.075, 0.006)], "bronze", "x", c, 18))
    drum = join("drum", D, c, body)

    # 활대: 뿌리에서 앞으로 살짝 나갔다 뒤로 길게 젖힌 칼날 — 속은 청동, 겉은 합금 깃판 셋
    limbs = []
    for s, nm in ((1, "limb_p"), (-1, "limb_n")):
        root = (0.33, s * 0.036, 0.094)
        path = bez(root, (0.385, s * 0.10, 0.10), (0.33, s * 0.20, 0.108), (0.205, s * 0.292, 0.118), 22)
        t = np.linspace(0, 1, 22)
        L = [sweep("core", path, list(0.0105 * (1 - 0.62 * t)), list(0.017 * (1 - 0.5 * t)), "dark", n=12, power=0.7)]
        P = np.array(path)
        for a, b_, h in ((0.02, 0.36, 1.0), (0.31, 0.66, 0.9), (0.61, 0.97, 0.78)):
            q = np.linspace(a, b_, 9)
            pp = np.stack([np.interp(q, t, P[:, k]) for k in range(3)], 1)
            dd = np.gradient(pp, axis=0)
            out = np.stack([dd[:, 1] * s, -dd[:, 0] * s, 0 * dd[:, 0]], 1)
            out /= np.linalg.norm(out, axis=1, keepdims=True)
            w = (0.0235 * (1 - 0.5 * q)) * h
            edge = 1.0 - 0.72 * np.linspace(0, 1, 9) ** 2.2
            fr = pp + out * (0.0085 * (1 - 0.5 * q))[:, None]
            L.append(sweep("feather", [tuple(v) for v in fr], list(0.0042 * edge + 0.0008), list(w * edge), "alloy", n=10, power=0.55))
        # 깃 끝 가시
        e = np.array(path[-1])
        L.append(sweep("spur", [tuple(e), tuple(e + (-0.03, s * 0.012, 0.004)), tuple(e + (-0.062, s * 0.012, 0.012))], [0.0055, 0.004, 0.0008], [0.009, 0.0065, 0.001], "bronze", n=8))
        L.append(lathe("nock", [(-0.008, 0.006), (-0.004, 0.0085), (0.004, 0.0085), (0.008, 0.006)], "bronze", "z", tuple(e + (0.004, 0, 0)), 14))
        o = join(nm, L, root, body)
        empty("tip_p" if s > 0 else "tip_n", tuple(e + (-0.004, 0, 0)), None).parent = o
        t_ = bpy.data.objects["tip_p" if s > 0 else "tip_n"]
        t_.location = Vector(tuple(e + (-0.004, 0, 0))) - Vector(root)
        limbs.append(o)
    bolt = join("bolt", bolt_mesh(0.30, 0.0052), (0.02, 0, 0.1105), body)
    empty("nut", (0.022, 0, 0.1105), body)
    empty("muzzle", (0.40, 0, 0.1105), body)
    return [body, drum, bolt] + limbs


def bolt_mesh(length, r, big=1.0):
    """걸린 살: 검은 쇠 대 + 합금 날개 셋 + 네모 촉(촉 홈에 룬)."""
    x0 = 0.02
    P = [lathe("shaft", [(x0, r * 0.8), (x0 + 0.004, r), (x0 + length * 0.86, r), (x0 + length * 0.88, r * 0.7)], "dark", "x", (0, 0, 0.1105), 10)]
    h = length * 0.2
    P.append(sweep("head", [(x0 + length * 0.84, 0, 0.1105), (x0 + length * 0.88, 0, 0.1105), (x0 + length * 0.84 + h, 0, 0.1105)], [r * 1.1, r * 2.1 * big, 0.0006],
                   [r * 1.1, r * 2.1 * big, 0.0006], "alloy", n=4, power=1.0))
    P.append(lathe("collar", [(x0 + length * 0.76, r * 1.05), (x0 + length * 0.775, r * 1.5), (x0 + length * 0.815, r * 1.5), (x0 + length * 0.83, r * 1.05)], "rune", "x", (0, 0, 0.1105), 10))
    for a in (90, 210, 330):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        bm = bmesh.new()
        pr = [(x0 + 0.006, r * 0.8), (x0 + 0.0, r * 2.6), (x0 + length * 0.13, r * 2.4), (x0 + length * 0.22, r * 0.8)]
        vs = [[bm.verts.new((x, c * q - s * w, 0.1105 + s * q + c * w)) for x, q in pr] for w in (-0.0007, 0.0007)]
        bm.faces.new(vs[0])
        bm.faces.new(list(reversed(vs[1])))
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((vs[0][j], vs[0][i], vs[1][i], vs[1][j]))
        P.append(obj("vane", bm, "bronze"))
    return P


# ------------------------------------------------------------------ 큰 쇠뇌

def heavy():
    """룬 공학 포(1.5m): 오른손이 방아쇠 손잡이(원점), 왼손이 앞 손잡이(hold), 개머리판은 어깨·허리에. 위아래 두 겹 활대, 배 밑에 약실."""
    B = []
    top = 0.135
    B.append(wrap("grip", [(-0.006, 0, 0.052), (-0.004, 0, 0.0), (-0.022, 0, -0.078)], 0.0175, 0.0235, 6, (1, 0, 0)))
    B.append(lathe("pommel", [(-0.112, 0.01), (-0.106, 0.02), (-0.094, 0.026), (-0.082, 0.024), (-0.076, 0.018)], "bronze", "z", (-0.024, 0, 0), 20))
    # 속 뼈대: 개머리 목 → 몸통 → 포신 받침
    spine = [(-0.44, 0.03), (-0.40, 0.0), (-0.30, 0.03), (-0.14, 0.06), (0.05, 0.052), (0.12, 0.03), (0.42, 0.03), (0.60, 0.055), (0.92, 0.075), (0.95, 0.09), (0.95, 0.12),
             (0.55, 0.142), (-0.10, 0.142), (-0.20, 0.125), (-0.42, 0.10)]
    r = plate("spine", spine, 0.031, "bronze", 0.006)
    slot(r, (0.02, 0, 0.1415), (0.56, 0, 0.1415), 0.012, 0.012, (0, 0, 1))
    B.append(r)
    # 개머리판: 어깨에 닿는 굽은 합금 판 + 가죽 덧댐
    B.append(plate("butt", [(-0.50, 0.135), (-0.43, 0.118), (-0.41, 0.06), (-0.425, -0.01), (-0.475, -0.085), (-0.505, -0.09), (-0.468, 0.0), (-0.465, 0.06), (-0.485, 0.11)], 0.03, "alloy", 0.006,
                   taper=lambda x, z: 0.55 if z < -0.05 or z > 0.125 else 1.0))
    B.append(sweep("pad", bez((-0.492, 0, 0.118), (-0.475, 0, 0.06), (-0.478, 0, 0.0), (-0.502, 0, -0.072), 14), 0.027, 0.013, "leather", up=(1, 0, 0), n=12, power=0.7))
    B.append(wrap("neck", [(-0.40, 0, 0.062), (-0.30, 0, 0.082), (-0.21, 0, 0.096)], 0.035, 0.041, 5, (0, 0, 1)))
    # 겉 껍데기: 몸통 두 쪽 + 포신 덮개
    sh = [(-0.215, 0.158), (-0.18, 0.062), (-0.06, 0.05), (0.07, 0.044), (0.125, 0.02), (0.40, 0.018), (0.47, 0.045), (0.40, 0.108), (0.34, 0.152), (0.04, 0.152), (0.0, 0.17), (-0.13, 0.172)]
    ns = [(0.43, 0.105), (0.50, 0.046), (0.62, 0.05), (0.90, 0.07), (0.985, 0.062), (0.955, 0.10), (0.985, 0.142), (0.90, 0.13), (0.60, 0.148), (0.39, 0.152)]
    for s in (-1, 1):
        p = plate("shell", sh, 0.0095, "alloy", 0.0038, y=s * 0.038)
        y = s * 0.0475
        slot(p, (0.09, y, 0.02), (0.05, y, 0.155), 0.0022, 0.005, (0, s, 0))
        slot(p, (-0.105, y, 0.05), (-0.12, y, 0.175), 0.0022, 0.005, (0, s, 0))
        slot(p, (0.34, y, 0.02), (0.30, y, 0.155), 0.0022, 0.005, (0, s, 0))
        dish(p, (-0.022, y, 0.108), 0.041, 0.0075, (0, s, 0))
        B.append(p)
        B.append(rune("burst", (-0.022, y, 0.108), 0.078, (s, 0, 0), (0, 0, 1), 2200, sink=0.007))      # 폭발의 룬
        q = plate("nose", ns, 0.0085, "alloy", 0.0034, y=s * 0.036)
        slot(q, (0.86, s * 0.0445, 0.06), (0.835, s * 0.0445, 0.14), 0.002, 0.005, (0, s, 0))
        B.append(q)
        for x, z in ((-0.16, 0.11), (0.115, 0.05), (0.37, 0.05), (0.375, 0.115), (0.92, 0.083)):
            v = lathe("rivet", [(0.0, 0.0095), (s * 0.004, 0.009), (s * 0.007, 0.0045)], "bronze", "y", (x, s * 0.0455, z), 14)
            B.append(v)
        B.append(sweep("pipe", bez((0.36, s * 0.05, 0.045), (0.46, s * 0.062, 0.03), (0.52, s * 0.052, 0.075), (0.60, s * 0.046, 0.082), 16), 0.0068, 0.0068, "bronze", n=10, power=1.0))
    # 포신 고리 셋(살길을 죄는 청동 고리)
    for x, w in ((0.44, 0.013), (0.66, 0.012), (0.945, 0.018)):
        B.append(lathe("ring", [(x - w, 0.05), (x - w * 0.7, 0.058), (x + w * 0.7, 0.058), (x + w, 0.05)], "bronze", "x", (0, 0, 0.1), 32, 0.0012))
    # 포구: 네 갈래로 벌어진 합금 이빨
    for i in range(4):
        a = math.radians(45 + 90 * i)
        c, s = math.cos(a), math.sin(a)
        B.append(sweep("tooth", [(0.95, c * 0.052, 0.1 + s * 0.052), (1.0, c * 0.06, 0.1 + s * 0.06), (1.055, c * 0.05, 0.1 + s * 0.05)], [0.017, 0.014, 0.002], [0.008, 0.007, 0.0015],
                       "alloy", up=(0, c, s), n=8, power=0.6))
    # 활대 물림
    B.append(plate("yoke", [(0.60, 0.035), (0.72, 0.045), (0.76, 0.09), (0.735, 0.155), (0.66, 0.172), (0.60, 0.15)], 0.062, "bronze", 0.008, taper=lambda x, z: 0.8 if x > 0.75 else 1.0))
    # 왼손 앞 손잡이(비스듬히 아래로) — hold 마디
    B.append(plate("lug", [(0.36, 0.03), (0.47, 0.035), (0.445, 0.0), (0.385, 0.0)], 0.02, "bronze", 0.004))
    B.append(wrap("fore", [(0.415, 0, 0.004), (0.412, 0, -0.05), (0.402, 0, -0.115)], 0.0185, 0.0205, 6, (1, 0, 0)))
    B.append(lathe("forecap", [(-0.142, 0.008), (-0.136, 0.019), (-0.122, 0.024), (-0.112, 0.02)], "bronze", "z", (0.400, 0, 0), 18))
    B.append(sweep("guard", bez((0.11, 0, 0.03), (0.11, 0, -0.045), (0.07, 0, -0.10), (-0.018, 0, -0.095), 16), 0.013, 0.005, "alloy", up=(1, 0, 0.4), n=10, power=0.5))
    B.append(sweep("trigger", bez((0.052, 0, 0.05), (0.046, 0, 0.03), (0.036, 0, 0.018), (0.05, 0, 0.0), 8), 0.005, 0.004, "dark", up=(1, 0, 0), n=8))
    # 약실 물림쇠
    for x in (0.16, 0.315):
        B.append(plate("clamp", [(x - 0.01, 0.03), (x + 0.01, 0.03), (x + 0.008, -0.022), (x - 0.008, -0.022)], 0.03, "bronze", 0.003))
    # 조준 가늠: 위 뒤쪽 두 뿔
    for s in (-1, 1):
        B.append(sweep("sight", bez((-0.10, s * 0.018, 0.168), (-0.10, s * 0.03, 0.19), (-0.085, s * 0.026, 0.21), (-0.055, s * 0.012, 0.222), 10), list(np.linspace(0.006, 0.0015, 10)),
                       list(np.linspace(0.008, 0.002, 10)), "alloy", up=(1, 0, 0), n=8))
    body = join("body", B)

    # 약실(배 밑 룬 통): 여덟 홈, 가운데 창으로 불씨가 보임
    c = Vector((0.2375, 0, -0.022))
    d = lathe("chamber", [(-0.092, 0.03), (-0.092, 0.05), (-0.08, 0.06), (0.08, 0.06), (0.092, 0.05), (0.092, 0.03)], "alloy", "x", c, 40, 0.002)
    D = [d]
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        n_ = Vector((0, math.cos(a), math.sin(a)))
        slot(d, c + n_ * 0.0595 + Vector((-0.058, 0, 0)), c + n_ * 0.0595 + Vector((0.058, 0, 0)), 0.0105, 0.014, n_, "dark")
        D.append(sweep("chip", [tuple(c + n_ * 0.049 + Vector((x, 0, 0))) for x in (-0.05, -0.036, 0.036, 0.05)], [0.003, 0.0075, 0.0075, 0.003], [0.003, 0.005, 0.005, 0.003], "rune",
                       up=tuple(n_), n=8))
    D.append(lathe("cap", [(-0.112, 0.012), (-0.108, 0.026), (-0.09, 0.034), (0.09, 0.034), (0.108, 0.026), (0.112, 0.012)], "bronze", "x", c, 24))
    drum = join("drum", D, c, body)

    # 룬 칸 넷: 포신 위 어두운 받침마다 다른 룬 하나씩(한 발마다 켜짐)
    cells = []
    for i, rid in enumerate(("gust", "chain", "hunt", "riposte")):
        x = (0.488, 0.571, 0.794, 0.876)[i]          # 앞 둘은 활대 물림(0.60~) 뒤에, 뒤 둘은 그 앞에
        z = 0.158 if i < 2 else 0.146
        p = plate("cell", [(x - 0.040, z - 0.02), (x + 0.040, z - 0.02), (x + 0.037, z + 0.006), (x - 0.037, z + 0.006)], 0.036, "dark", 0.003, taper=lambda a, b: 0.86 if b > z else 1.0)
        dish(p, (x, 0, z + 0.006), 0.031, 0.008, (0, 0, 1))
        cells.append(join(f"cell_{i}", [p, rune(rid, (x, 0, z + 0.006), 0.068, (0, -1, 0), (1, 0, 0), sink=0.0075)], (x, 0, z), body))
    # 활대 두 겹(위 = 크고 뒤로, 아래 = 짧고 앞으로)
    limbs = []
    for s, nm in ((1, "limb_p"), (-1, "limb_n")):
        root = (0.70, s * 0.055, 0.115)
        L = []
        for path, k0 in ((bez(root, (0.80, s * 0.17, 0.125), (0.74, s * 0.36, 0.14), (0.50, s * 0.53, 0.155), 26), 1.0),
                         (bez((0.70, s * 0.05, 0.07), (0.79, s * 0.13, 0.06), (0.77, s * 0.25, 0.05), (0.66, s * 0.355, 0.06), 20), 0.72)):
            n = len(path)
            t = np.linspace(0, 1, n)
            P = np.array(path)
            L.append(sweep("core", path, list(0.0165 * k0 * (1 - 0.6 * t)), list(0.027 * k0 * (1 - 0.5 * t)), "dark", n=12, power=0.7))
            for a, b_ in ((0.02, 0.29), (0.25, 0.53), (0.49, 0.76), (0.72, 0.98)):
                q = np.linspace(a, b_, 9)
                pp = np.stack([np.interp(q, t, P[:, k]) for k in range(3)], 1)
                dd = np.gradient(pp, axis=0)
                o_ = np.stack([dd[:, 1] * s, -dd[:, 0] * s, 0 * dd[:, 0]], 1)
                o_ /= np.linalg.norm(o_, axis=1, keepdims=True)
                w = 0.037 * k0 * (1 - 0.5 * q)
                e_ = 1.0 - 0.72 * np.linspace(0, 1, 9) ** 2.2
                L.append(sweep("feather", [tuple(v) for v in pp + o_ * (0.0135 * k0 * (1 - 0.5 * q))[:, None]], list(0.0062 * k0 * e_ + 0.001), list(w * e_), "alloy", n=10, power=0.55))
            e = np.array(path[-1])
            L.append(sweep("spur", [tuple(e), tuple(e + (-0.05 * k0, s * 0.02, 0.006)), tuple(e + (-0.105 * k0, s * 0.02, 0.02))], [0.0085 * k0, 0.006 * k0, 0.001], [0.014 * k0, 0.01 * k0, 0.0015],
                           "bronze", n=8))
            if k0 == 1.0:
                tip = e + (-0.006, 0, 0)
                L.append(lathe("nock", [(-0.013, 0.009), (-0.007, 0.0135), (0.007, 0.0135), (0.013, 0.009)], "bronze", "z", tuple(e + (0.005, 0, 0)), 16))
        o = join(nm, L, root, body)
        t_ = empty("tip_p" if s > 0 else "tip_n", (0, 0, 0))
        t_.parent = o
        t_.location = Vector(tuple(tip)) - Vector(root)
        limbs.append(o)
    # 지렛대(오른쪽 옆, 뒤로 젖혀 당김)와 버팀쇠(포신 밑, 접혀 있다 내려 박음)
    lv = join("lever", [sweep("arm", bez((0.03, -0.056, 0.10), (-0.03, -0.074, 0.115), (-0.10, -0.075, 0.12), (-0.165, -0.07, 0.108), 14), [0.006] * 14, list(np.linspace(0.013, 0.008, 14)), "alloy", n=10, power=0.6),
                        lathe("knob", [(-0.02, 0.006), (-0.014, 0.0135), (0.006, 0.0145), (0.014, 0.008)], "bronze", "y", (-0.17, -0.078, 0.107), 16),
                        lathe("hub", [(-0.068, 0.012), (-0.064, 0.02), (-0.046, 0.021)], "bronze", "y", (0.03, 0, 0.10), 18)], (0.03, -0.056, 0.10), body)
    sp = join("spike", [plate("leg", [(0.80, 0.045), (0.835, 0.045), (0.835, 0.03), (0.50, -0.012), (0.44, -0.004), (0.50, 0.012), (0.80, 0.055)], 0.0115, "alloy", 0.003,
                              taper=lambda x, z: 0.35 if x < 0.46 else 1.0),
                        lathe("pin", [(-0.034, 0.008), (-0.03, 0.013), (0.03, 0.013), (0.034, 0.008)], "bronze", "y", (0.82, 0, 0.042), 16)], (0.82, 0, 0.042), body)
    P = bolt_mesh(0.42, 0.0115)
    for o in P:
        o.data.transform(Matrix.Translation((0.03, 0, 0.0395)))
    bolt = join("bolt", P, (0.05, 0, 0.15), body)
    empty("nut", (0.055, 0, 0.152), body)
    empty("muzzle", (1.07, 0, 0.1), body)
    empty("hold", (0.410, 0, -0.055), body)
    return [body, drum, bolt, lv, sp] + cells + limbs


# ------------------------------------------------------------------ 겉결 굽기

def _nodes(m, name):
    """재질 하나의 겉결 셈: 색·(가림, 거칠기, 쇠)·빛을 각각 내는 소켓과 요철 노멀."""
    nt = m.node_tree
    nt.nodes.clear()
    N, L = nt.nodes, nt.links
    c0, c1, ce, (r0, r1), metal, wear, dirt, sc = LOOK[name]

    def n(kind, **kw):
        x = N.new(kind)
        for k, v in kw.items():
            if k.startswith("i_"):
                x.inputs[int(k[2:])].default_value = v
            else:
                setattr(x, k, v)
        return x

    def math_(op, a, b=0.0, clamp=False):
        x = n("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b)):
            if hasattr(v, "node"):
                L.new(v, x.inputs[i])
            else:
                x.inputs[i].default_value = v
        return x.outputs[0]

    def mix(f, a, b):
        x = n("ShaderNodeMix", data_type="RGBA")
        for i, v in ((0, f), (6, a), (7, b)):
            if hasattr(v, "node"):
                L.new(v, x.inputs[i])
            else:
                x.inputs[i].default_value = (*v, 1.0) if isinstance(v, tuple) else v
        return x.outputs[2]

    def rng(v, a, b, c=0.0, d=1.0):
        x = n("ShaderNodeMapRange", i_1=a, i_2=b, i_3=c, i_4=d)
        L.new(v, x.inputs[0])
        return x.outputs[0]

    co = n("ShaderNodeTexCoord").outputs["Object"]

    def noise(scale, detail=6.0, rough=0.6, stretch=None):
        x = n("ShaderNodeTexNoise")
        x.inputs["Scale"].default_value, x.inputs["Detail"].default_value, x.inputs["Roughness"].default_value = scale, detail, rough
        v = co
        if stretch:
            mp = n("ShaderNodeMapping")
            mp.inputs["Scale"].default_value = stretch
            L.new(co, mp.inputs[0])
            v = mp.outputs[0]
        L.new(v, x.inputs["Vector"])
        return x.outputs[0]

    ao = n("ShaderNodeAmbientOcclusion", samples=16)
    ao.inputs["Distance"].default_value = 0.03
    occ = ao.outputs["AO"]
    bv = n("ShaderNodeBevel", samples=12)
    bv.inputs["Radius"].default_value = 0.0038
    ge = n("ShaderNodeNewGeometry")
    dt = n("ShaderNodeVectorMath", operation="DOT_PRODUCT")
    L.new(bv.outputs[0], dt.inputs[0])
    L.new(ge.outputs["Normal"], dt.inputs[1])
    edge = rng(dt.outputs["Value"], 0.995, 0.86)
    big, mid, fine = noise(sc * 0.35), noise(sc * 1.6), noise(sc * 9.0, 3.0)
    grain = noise(sc * 1.2, 4.0, 0.7, (1.0, 14.0, 14.0))              # 길이 쪽으로 갈린 결
    edge = math_("MULTIPLY", edge, rng(mid, 0.36, 0.56), True)
    # 파인 데는 볼록 모서리가 아니다 — 가림이 짙으면 닳음을 뺀다
    edge = math_("MULTIPLY", edge, rng(occ, 0.55, 0.85), True)
    edge = math_("MULTIPLY", edge, wear, True)
    base = mix(rng(big, 0.36, 0.64), c0, c1)
    base = mix(rng(grain, 0.52, 0.72, 0.0, 0.45), base, tuple(v * 0.55 for v in c0))
    spot = rng(mid, 0.60, 0.72)                                       # 삭은 얼룩
    if name == "alloy":
        base = mix(math_("MULTIPLY", spot, 0.65), base, (0.16, 0.135, 0.10))
    if name == "bronze":
        base = mix(math_("MULTIPLY", spot, 0.5), base, (0.075, 0.125, 0.105))
    cav = math_("MULTIPLY", rng(occ, 0.78, 0.30), dirt, True)
    base = mix(math_("MULTIPLY", cav, 0.85), base, (0.018, 0.014, 0.011))
    col = mix(edge, base, ce)
    rough = math_("ADD", rng(mid, 0.3, 0.7, r0, r1), math_("MULTIPLY", fine, 0.08))
    rough = math_("ADD", rough, math_("MULTIPLY", cav, 0.25))
    rough = math_("SUBTRACT", rough, math_("MULTIPLY", edge, 0.14), True)
    met = math_("SUBTRACT", metal, math_("MULTIPLY", cav, metal * 0.7), True)
    met = math_("SUBTRACT", met, math_("MULTIPLY", spot, metal * 0.35), True)
    orm = n("ShaderNodeCombineColor")
    for i, v in enumerate((rng(occ, 0.0, 1.0, 0.12, 1.0), rough, met)):
        L.new(v, orm.inputs[i])
    glow = None
    if name == "rune":                                                # 속에서 타는 빛: 깊은 데가 뜨겁고 결이 얼룩짐
        heat = math_("MULTIPLY", rng(mid, 0.3, 0.7, 0.35, 1.0), rng(occ, 0.95, 0.35, 0.45, 1.0))
        glow = mix(heat, (0.10, 0.010, 0.001), (1.0, 0.30, 0.045))
    if name in ("stone", "ring"):                                     # 룬 덩어리: 빛은 핵과 갈라진 홈에만(정점 색 R)
        va = n("ShaderNodeVertexColor", layer_name="Color")
        se = n("ShaderNodeSeparateColor")
        L.new(va.outputs[0], se.inputs[0])
        heat = se.outputs[0]
        glow = mix(rng(heat, 0.05, 0.55), (0.0, 0.0, 0.0), mix(rng(heat, 0.45, 0.95), (0.75, 0.13, 0.012), (1.0, 0.50, 0.13)))
    # 요철: 갈린 결 + 잔 얽음 + 삭은 자리 패임
    h = math_("ADD", math_("MULTIPLY", grain, 0.35), math_("MULTIPLY", fine, 0.3))
    h = math_("SUBTRACT", h, math_("MULTIPLY", spot, 0.5))
    if name == "leather":
        vo = n("ShaderNodeTexVoronoi")
        vo.inputs["Scale"].default_value = 420.0
        L.new(co, vo.inputs["Vector"])
        h = math_("ADD", h, math_("MULTIPLY", vo.outputs[0], 1.2))
    bp = n("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 0.32 if name != "leather" else 0.6
    bp.inputs["Distance"].default_value = 0.0012
    L.new(h, bp.inputs["Height"])
    L.new(bv.outputs[0], bp.inputs["Normal"])                          # 모서리도 둥글게 구움
    return {"color": col, "orm": orm.outputs[0], "glow": glow, "normal": bp.outputs[0]}


def bake(objs, name):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24
    sc.render.bake.margin = 6
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
        for p in list(o.data.uv_layers):
            o.data.uv_layers.remove(p)
        o.data.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.003, area_weight=0.6)
    bpy.ops.object.mode_set(mode="OBJECT")
    socks = {k: _nodes(m, k) for k, m in MATS.items()}
    imgs = {}
    for what in ("color", "orm", "glow", "normal"):
        im = bpy.data.images.new(f"{name}_{what}", SIZE, SIZE, float_buffer=what in ("orm",), is_data=what in ("orm", "normal"))
        imgs[what] = im
        for k, m in MATS.items():
            nt = m.node_tree
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = im
            nt.nodes.active = t
            out = nt.nodes.new("ShaderNodeOutputMaterial")
            out.is_active_output = True
            if what == "normal":
                sh = nt.nodes.new("ShaderNodeBsdfDiffuse")
                nt.links.new(socks[k]["normal"], sh.inputs["Normal"])
            else:
                sh = nt.nodes.new("ShaderNodeEmission")
                if socks[k][what] is not None:
                    nt.links.new(socks[k][what], sh.inputs[0])
                else:
                    sh.inputs[0].default_value = (0, 0, 0, 1)
            nt.links.new(sh.outputs[0], out.inputs[0])
        bpy.ops.object.bake(type="NORMAL" if what == "normal" else "EMIT", use_clear=True)
        print("구움", name, what, flush=True)
    final = bpy.data.materials.new(name)
    final.use_nodes = True
    nt = final.node_tree
    bs = nt.nodes["Principled BSDF"]
    T = {}
    for what, im in imgs.items():
        im.pack()
        T[what] = nt.nodes.new("ShaderNodeTexImage")
        T[what].image = im
    nt.links.new(T["color"].outputs[0], bs.inputs["Base Color"])
    sp = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(T["orm"].outputs[0], sp.inputs[0])
    nt.links.new(sp.outputs[1], bs.inputs["Roughness"])
    nt.links.new(sp.outputs[2], bs.inputs["Metallic"])
    nt.links.new(T["glow"].outputs[0], bs.inputs["Emission Color"])
    bs.inputs["Emission Strength"].default_value = 1.6
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(T["normal"].outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bs.inputs["Normal"])
    g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")   # 가림 칸은 이 이름의 묶음으로 내보낸다
    g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    gn = nt.nodes.new("ShaderNodeGroup")
    gn.node_tree = g
    nt.links.new(sp.outputs[0], gn.inputs[0])
    for o in objs:
        o.data.materials.clear()
        o.data.materials.append(final)
        for p in o.data.polygons:
            p.material_index = 0


def render(path, objs):
    """눈으로 보는 그림 넉 장(옆·앞 비스듬·위·뒤)."""
    sc = bpy.context.scene
    sc.cycles.samples = 40
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 900, 600
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.21, 0.23, 1)
    for e, rot in ((3.0, (50, 0, 30)), (1.2, (70, 0, 200))):
        s = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        s.data.energy = e
        s.data.angle = 0.2
        s.rotation_euler = [math.radians(v) for v in rot]
        sc.collection.objects.link(s)
    P = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = Vector([min(p[i] for p in P) for i in range(3)])
    hi = Vector([max(p[i] for p in P) for i in range(3)])
    c, R = (lo + hi) / 2, (hi - lo).length
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    for i, (d, k) in enumerate((((0, -1, 0.12), 0.95), ((0.8, -0.75, 0.55), 0.8), ((-0.05, -0.2, 1), 0.95), ((-0.85, -0.5, 0.6), 0.8))):
        d = Vector(d).normalized()
        cam.location = c + d * 5
        cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
        cam.data.ortho_scale = R * k
        sc.render.filepath = path.replace(".png", f"_{i}.png")
        bpy.ops.render.render(write_still=True)


def build(kind, shot=""):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    name = {"light": "crossbow", "heavy": "heavy_crossbow"}[kind]
    objs = (light if kind == "light" else heavy)()
    bpy.context.view_layer.update()
    tris = sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons)
    bake(objs, name)
    for o in objs:                                                    # 정점 색은 굽는 데만 쓴다(남기면 게임이 겉면 색에 곱한다)
        for a in list(o.data.color_attributes):
            o.data.color_attributes.remove(a)
    path = os.path.normpath(os.path.join(OUT, name + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_image_format="JPEG", export_image_quality=88, export_tangents=False, export_animations=False)
    print(name, "삼각형", tris, f"{os.path.getsize(path) / 1e6:.2f} MB")
    if shot:
        render(shot, objs)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    shot_ = next((a[7:] for a in sys.argv if a.startswith("--shot=")), "")
    for k in args or ["light", "heavy"]:
        build(k, shot_.replace(".png", f"_{k}.png") if shot_ else "")
