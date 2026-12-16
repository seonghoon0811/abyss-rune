"""고대 룬 공학 유적 + 룬이 스며든 빛나는 자연 조각(g1.3.60 판타지 배경 시범) — ruins_kit.py가 불러 같은 재질 표·도구를 쓴다.

성훈 님 12-16 18:02 「디아블로2에 중세 느낌만 — 심연의 룬은 판타지」, 12-17 01:44 「우리 게임의 판타지를 살려서」.
아트 규칙 0-7(고대 왕국 = 가장 위대한 룬 공학 문명): 거대하고 정밀한 기하 구조, **이음매 없는 검은 석재 + 흰빛 합금**,
회로처럼 새긴 룬 홈, 빛나는 혈관 같은 도관, 회전하는 룬 고리 문, 떠 있는 룬 핵. 얕은 곳(지상)은 부서진 조각만 — 땅을 뚫고 나온 끝.
아트 규칙 0-6(자연 발광): 룬이 스며든 결정·버섯 — 청록·청백(적 공격 적색 #d8344c는 쓰지 않음).
금지(0-7): 우주선·네온·로봇·현대 차량 같은 SF, 고전식 기둥, 특정 작품 디자인. g1.3.17 '검은 관 + 흰 띠'가 쇠 파이프처럼 보인 실수 →
도관은 관이 아니라 땅에 반쯤 묻힌 '돌 껍질 혈관'(마디마다 합금 고리, 등줄기만 빛남).

- rt_shard: 땅속 거대 구조물의 모서리가 비스듬히 뚫고 나온 검은 돌 기둥(보이는 높이 약 8m). 깎은 팔각 단면, 위는 깨끗하게 쪼개짐,
  합금 띠 3줄 + 모서리 합금 테, 앞·옆면에 회로처럼 새긴 룬 홈(금빛, 일부는 꺼짐). 밑동은 흙더미·깨진 돌.
- rt_ring_gate: 반쯤 묻힌 룬 고리 문(지름 7.6m) — 검은 돌 마디 14개(하나는 빠져 땅에 떨어짐), 합금 테, 앞면 회로 홈, 두 받침돌.
- rt_ring_inner: 고리 문 안쪽에서 도는 합금 고리(게임이 천천히 돌린다) — 룬 문법(태양핵 + 줄기 + 가지 + 잿불 꺾임) 글자 8개가 금빛.
- rt_core: 떠 있는 룬 핵(게임이 띄워 돌린다) — 빛나는 팔면체 결정 + 합금 고리 세 겹.
- rt_vein: 땅에 반쯤 묻혀 구불구불 기어가는 도관(돌 껍질 + 마디 합금 고리 + 등줄기 금빛 홈).
- crystal_cluster_a / _b: 바위를 뚫고 돋은 청록 룬 결정 무리(육각 기둥 + 뾰족 끝).
- glow_shrooms: 빛 버섯 무리(청록 갓, 흰 줄기).
재질은 이름만(EnvKit.MATS가 게임 재질로 바꿈). 좌표: Blender Z 위, 바닥 가운데가 원점.
"""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector

R = None   # ruins_kit 모듈(재질 M·도구)

MATS = {
    "rt_stone": ((0.05, 0.05, 0.056), 0.0, 0.38),       # 이음매 없는 검은 석재
    "rt_alloy": ((0.74, 0.72, 0.68), 0.75, 0.34),       # 정체를 알 수 없는 흰빛 합금
    "rt_circuit": ((1.0, 0.72, 0.32), 0.0, 0.4),        # 켜진 룬 홈(게임: 금빛으로 빛남)
    "rt_circuit_dead": ((0.06, 0.05, 0.045), 0.0, 0.8),  # 꺼진 룬 홈
    "rt_core": ((1.0, 0.86, 0.56), 0.0, 0.2),           # 룬 핵 결정(게임: 흰 금빛으로 강하게)
    "crystal_teal": ((0.2, 0.75, 0.72), 0.0, 0.12),     # 룬 결정(게임: 청록으로 빛남)
    "shroom_cap": ((0.3, 0.85, 0.8), 0.0, 0.5),         # 빛 버섯 갓(게임: 청록 빛)
    "shroom_stem": ((0.55, 0.55, 0.5), 0.0, 0.7),
}

ST, AL, CI, CD, CO, CR, RS, RD, SC, SS = range(10)   # 재질 칸
SLOTS = ["rt_stone", "rt_alloy", "rt_circuit", "rt_circuit_dead", "rt_core", "crystal_teal",
         "rubble_stone", "ruin_dirt", "shroom_cap", "shroom_stem"]


def _obj(name: str, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = R._link(name, bm)
    for s in SLOTS:
        o.data.materials.append(R.M[s])
    return o


def _center_xy(o) -> None:
    """바닥 높이는 그대로 두고(땅속에 묻힌 부분이 있는 조각) 가로·세로만 가운데로."""
    vs = [v.co for v in o.data.vertices]
    cx = (min(v.x for v in vs) + max(v.x for v in vs)) / 2
    cy = (min(v.y for v in vs) + max(v.y for v in vs)) / 2
    o.data.transform(Matrix.Translation((-cx, -cy, 0)))


def _prism(bm, pts2d: list, z0: float, z1: float, xf: Matrix, mat: int) -> None:
    """2D 다각형(반시계)을 z0~z1로 세운 닫힌 기둥을 xf로 옮겨 bm에 더한다."""
    lo = [bm.verts.new(xf @ Vector((x, y, z0))) for x, y in pts2d]
    hi = [bm.verts.new(xf @ Vector((x, y, z1))) for x, y in pts2d]
    fs = [bm.faces.new(lo[::-1]), bm.faces.new(hi)]
    n = len(pts2d)
    for i in range(n):
        fs.append(bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i])))
    for f in fs:
        f.material_index = mat


def _octagon(w: float, d: float, ch: float, grow: float = 0.0) -> list:
    """모서리를 크게 깎은 직사각형(팔각) 단면. grow만큼 바깥으로 키움(합금 띠)."""
    hw, hd = w / 2 + grow, d / 2 + grow
    c = ch + grow * 0.4
    return [(-hw + c, -hd), (hw - c, -hd), (hw, -hd + c), (hw, hd - c), (hw - c, hd), (-hw + c, hd), (-hw, hd - c), (-hw, -hd + c)]


def _strip(bm, a: Vector, b: Vector, normal: Vector, width: float, mat: int, proud: float = 0.012) -> None:
    """면 위 a→b 회로 줄(면 바깥쪽 normal로 proud만큼 솟음, 절반은 묻힘)."""
    d = b - a
    ln = d.length
    if ln < 1e-4:
        return
    x = d / ln
    z = normal.normalized()
    y = z.cross(x)
    rot = Matrix((x, y, z)).transposed().to_4x4()
    c = (a + b) * 0.5 + z * (proud * 0.5 - 0.01)
    R._box_into(bm, c, (ln + width, width, proud + 0.02), rot, mat)


def _node(bm, at: Vector, normal: Vector, r: float, mat: int) -> None:
    """회로 끝 마디(작은 팔각 단추)."""
    z = normal.normalized()
    x = Vector((1, 0, 0)) if abs(z.x) < 0.9 else Vector((0, 1, 0))
    x = (x - z * x.dot(z)).normalized()
    y = z.cross(x)
    xf = Matrix.Translation(at - z * 0.01) @ Matrix((x, y, z)).transposed().to_4x4()
    pts = [(math.cos(k * math.pi / 4 + math.pi / 8) * r, math.sin(k * math.pi / 4 + math.pi / 8) * r) for k in range(8)]
    _prism(bm, pts, 0.0, 0.026, xf, mat)


def _circuit(bm, rng: random.Random, origin: Vector, u: Vector, v: Vector, n: Vector, w: float, h: float,
             dead_frac: float = 0.3, width: float = 0.065) -> None:
    """면(origin에서 u 방향 너비 w, v 방향 높이 h) 위에 회로처럼 새긴 룬 홈: 줄기 2~3개 + 가지(45° 꺾임) + 끝 마디.
    일부 마디는 꺼짐(dead_frac) — 오래되어 끊긴 회로."""
    def P(s: float, t: float) -> Vector:
        return origin + u * s + v * t
    trunks = sorted(rng.uniform(0.15, 0.85) for _ in range(rng.randint(2, 3)))
    for tu in trunks:
        t = rng.uniform(0.04, 0.12) * h
        top = h * rng.uniform(0.7, 0.95)
        while t < top:
            seg = rng.uniform(0.6, 1.6)
            t1 = min(top, t + seg)
            mat = CD if rng.random() < dead_frac else CI
            _strip(bm, P(tu * w, t), P(tu * w, t1), n, width, mat)
            if rng.random() < 0.65:   # 가지: 45°로 꺾여 옆으로 가다 마디에서 끝남
                side = rng.choice((-1, 1))
                run = rng.uniform(0.18, 0.4) * w
                k = rng.uniform(0.12, 0.3)
                a = P(tu * w, t1)
                b = a + u * side * k + v * k
                c = b + u * side * run
                if 0.03 * w < (c - origin).dot(u) < 0.97 * w:
                    _strip(bm, a, b, n, width * 0.8, mat)
                    _strip(bm, b, c, n, width * 0.8, mat)
                    _node(bm, c, n, 0.075, mat)
            t = t1 + rng.uniform(0.08, 0.25)   # 끊긴 틈
        _node(bm, P(tu * w, top), n, 0.1, CI)


def make_shard(seed: int):
    import bpy
    rng = random.Random(seed)
    W, D, CH, L = 3.2, 2.1, 0.62, 11.5
    sec = _octagon(W, D, CH)
    # 1) 몸통만 먼저 쪼갠다(합금 띠·회로 줄이 겹친 채로 EXACT 불리언을 하면 몸통이 통째로 사라졌다 — 첫 미리보기)
    bm = bmesh.new()
    _prism(bm, sec, 0.0, L, Matrix.Identity(4), ST)
    o = _obj("rt_shard", bm)
    for nm, at, sz, rot in (("cut1", (0.6, 0, L + 1.4), (7, 7, 4), Matrix.Rotation(0.42, 4, "Y") @ Matrix.Rotation(0.18, 4, "X")),
                            ("cut2", (-1.4, -1.2, L - 0.2), (2.4, 2.4, 2.4), Matrix.Rotation(0.6, 4, "Z") @ Matrix.Rotation(0.5, 4, "X"))):
        R._bool(o, R._box_cutter(nm, at, sz, rot), "DIFFERENCE")   # 자르개 재질(ruin_stone)이 옮겨 붙음 → 아래에서 돌로
    for p in o.data.polygons:
        if p.material_index >= len(SLOTS):
            p.material_index = ST
    while len(o.data.materials) > len(SLOTS):
        o.data.materials.pop()
    # 2) 쪼갠 몸통에 합금 띠·모서리 테·회로 홈·밑동을 더한다(모두 쪼갠 면보다 아래)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for z in (2.2, 5.4, 8.3):
        _prism(bm, _octagon(W, D, CH, 0.05), z, z + 0.26, Matrix.Identity(4), AL)
    for sx in (-1, 1):
        x = sx * (W / 2 - CH)
        _strip(bm, Vector((x, -D / 2, 0.3)), Vector((x, -D / 2, (L - 2.2) if sx < 0 else (L - 1.4))), Vector((sx * 0.4, -1, 0)), 0.14, AL, 0.04)
    fw = W - 2 * CH
    _circuit(bm, rng, Vector((-fw / 2, -D / 2, 0.0)), Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, -1, 0)), fw, L * 0.8, 0.35)
    sd = D - 2 * CH
    _circuit(bm, rng, Vector((-W / 2, sd / 2, 0.0)), Vector((0, -1, 0)), Vector((0, 0, 1)), Vector((-1, 0, 0)), sd, L * 0.72, 0.45, 0.06)
    cw = Vector((CH, -CH, 0)).length
    _circuit(bm, rng, Vector((-W / 2, -D / 2 + CH, 0.0)), Vector((CH, -CH, 0)).normalized(), Vector((0, 0, 1)), Vector((-1, -1, 0)), cw, L * 0.7, 0.5, 0.055)
    # 비스듬히 박힘: 뒤(+y)로 24° 눕고 살짝 비틀림, 2.6m 묻힘
    # 땅(z 0)을 지나는 축이 원점에 오게 앞으로 2.6·tan24°만큼 당김 → 지도의 막힘 원이 몸통 밑동과 맞는다
    tilt = Matrix.Translation((0, -2.6 * math.tan(math.radians(24)), -2.6)) @ Matrix.Rotation(math.radians(-24), 4, "X") \
        @ Matrix.Rotation(math.radians(8), 4, "Y")
    bmesh.ops.transform(bm, matrix=tilt, verts=bm.verts[:])
    # 밑동: 밀려 올라온 흙더미 + 깨진 돌
    for k in range(16):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(1.6, 3.4)
        at = Vector((math.cos(a) * rr * 1.1, math.sin(a) * rr * 0.9, 0.05))
        s = rng.uniform(0.35, 0.95)
        nf = len(bm.faces)
        R._rock(bm, rng, at, Vector((s * 1.3, s, s * 0.6)), Matrix.Rotation(rng.uniform(0, 6.3), 4, "Z"))
        bm.faces.ensure_lookup_table()
        for f in bm.faces[nf:]:
            f.material_index = RS
    mound = bmesh.new()
    bmesh.ops.create_uvsphere(mound, u_segments=20, v_segments=8, radius=1.0)
    for v in mound.verts:
        v.co = Vector((v.co.x * 3.6, v.co.y * 3.0, max(v.co.z, -0.05) * 0.75)) + Vector((0, 0.3, -0.1))
    me = bpy.data.meshes.new("tmp")
    mound.to_mesh(me)
    mound.free()
    nf = len(bm.faces)
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    bm.faces.ensure_lookup_table()
    for f in bm.faces[nf:]:
        f.material_index = RD
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(o.data)
    bm.free()
    R._cube_uv(o, 0.25)
    return o


def _annulus_seg(bm, r0: float, r1: float, a0: float, a1: float, y0: float, y1: float, mat: int, steps: int = 3,
                 xf: Matrix | None = None) -> None:
    """XZ 평면 고리(가운데 원점, 축 = Y)의 한 마디(각 a0~a1)를 y0~y1 두께로."""
    xf = xf or Matrix.Identity(4)
    ring = []
    for k in range(steps + 1):
        a = a0 + (a1 - a0) * k / steps
        ring.append((math.cos(a), math.sin(a)))
    outer = [(c * r1, s * r1) for c, s in ring]
    inner = [(c * r0, s * r0) for c, s in ring[::-1]]
    pts = outer + inner
    f = [bm.verts.new(xf @ Vector((x, y0, z))) for x, z in pts]
    b = [bm.verts.new(xf @ Vector((x, y1, z))) for x, z in pts]
    faces = [bm.faces.new(f), bm.faces.new(b[::-1])]
    n = len(pts)
    for i in range(n):
        faces.append(bm.faces.new((f[(i + 1) % n], f[i], b[i], b[(i + 1) % n])))
    for fc in faces:
        fc.material_index = mat


def make_ring_gate(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    R0, R1, DEP, N = 3.0, 3.8, 1.3, 14
    CZ = 3.35   # 고리 가운데 높이(아래 0.45m는 땅속)
    missing = 2
    for k in range(N):
        a0 = k / N * math.tau + 0.02
        a1 = (k + 1) / N * math.tau - 0.02
        jit = Matrix.Translation((rng.uniform(-0.03, 0.03), rng.uniform(-0.05, 0.05), CZ + rng.uniform(-0.03, 0.03))) \
            @ Matrix.Rotation(rng.uniform(-0.015, 0.015), 4, "Y")
        if k == missing:
            # 빠진 마디: 땅에 떨어져 비스듬히 박힘
            drop = Matrix.Translation((4.6, -1.8, 0.2)) @ Matrix.Rotation(1.1, 4, "Z") @ Matrix.Rotation(0.5, 4, "X") \
                @ Matrix.Translation((-R1 * math.cos((a0 + a1) / 2), 0, -R1 * math.sin((a0 + a1) / 2)))
            _annulus_seg(bm, R0, R1, a0, a1, -DEP / 2, DEP / 2, ST, 3, drop)
            continue
        _annulus_seg(bm, R0, R1, a0, a1, -DEP / 2, DEP / 2, ST, 3, jit)
        # 합금 테: 앞·뒤 바깥 가장자리
        for y0, y1 in ((-DEP / 2 - 0.04, -DEP / 2 + 0.06), (DEP / 2 - 0.06, DEP / 2 + 0.04)):
            _annulus_seg(bm, R1 - 0.12, R1 + 0.03, a0, a1, y0, y1, AL, 3, jit)
        # 앞면 회로: 가운데 고리 줄(마디마다 끊김) + 바깥으로 뻗는 짧은 가지 + 마디 단추
        mat = CD if rng.random() < 0.3 else CI
        rm = (R0 + R1) / 2
        pts = [Vector((math.cos(a0 + (a1 - a0) * t) * rm, -DEP / 2, math.sin(a0 + (a1 - a0) * t) * rm)) for t in (0.08, 0.5, 0.92)]
        for p, q in ((pts[0], pts[1]), (pts[1], pts[2])):
            _strip(bm, jit @ p, jit @ q, Vector((0, -1, 0)), 0.07, mat)
        am = (a0 + a1) / 2
        p0 = jit @ Vector((math.cos(am) * rm, -DEP / 2, math.sin(am) * rm))
        p1 = jit @ Vector((math.cos(am) * (R1 - 0.2), -DEP / 2, math.sin(am) * (R1 - 0.2)))
        _strip(bm, p0, p1, Vector((0, -1, 0)), 0.06, mat)
        _node(bm, p1, Vector((0, -1, 0)), 0.09, mat)
    # 받침돌 두 개(고리 아래 양쪽, 땅에 박힌 정밀한 쐐기)
    for sx in (-1, 1):
        xf = Matrix.Translation((sx * 2.3, 0, -0.4)) @ Matrix.Rotation(sx * 0.12, 4, "Y")
        _prism(bm, [(-1.0, -1.1), (1.0, -1.1), (1.25, 0.0), (1.0, 1.1), (-1.0, 1.1), (-1.25, 0.0)], 0.0, 1.55, xf, ST)
        _prism(bm, [(-1.05, -1.15), (1.05, -1.15), (1.3, 0.0), (1.05, 1.15), (-1.05, 1.15), (-1.3, 0.0)], 1.35, 1.5, xf, AL)
    o = _obj("rt_ring_gate", bm)
    R._cube_uv(o, 0.25)
    # 원점 = 고리 가운데 아래 땅(z 0). 고리 밑 0.45m·받침 밑 0.4m는 땅속
    return o


def _glyph(bm, at: Matrix, s: float, rng: random.Random, mat: int) -> None:
    """룬 문법 글자 하나(아트 규칙 0-4): 태양핵 + 세로 줄기 + 가지 2~3 + 잿불 표식(위로 튀는 꺾임). at = 면 위 자리(+z가 면 바깥)."""
    n = Vector((0, 0, 1))
    def p(x: float, y: float) -> Vector:
        return at @ Vector((x * s, y * s, 0))
    nn = (at.to_3x3() @ n).normalized()
    _node(bm, p(0, 0.62), nn, 0.11 * s, mat)
    _strip(bm, p(0, -0.6), p(0, 0.45), nn, 0.07 * s, mat, 0.01)
    ys = sorted(rng.uniform(-0.45, 0.3) for _ in range(rng.randint(2, 3)))
    for y in ys:
        side = rng.choice((-1, 1))
        _strip(bm, p(0, y), p(side * 0.32, y + rng.choice((0.18, -0.12))), nn, 0.06 * s, mat, 0.01)
    _strip(bm, p(0.08, 0.78), p(0.2, 0.95), nn, 0.05 * s, mat, 0.01)
    _strip(bm, p(0.2, 0.95), p(0.3, 0.86), nn, 0.05 * s, mat, 0.01)


def make_ring_inner(seed: int):
    """고리 문 안쪽 합금 고리(가운데 원점, 축 Y) — 게임이 Y축으로 돌린다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    R0, R1, DEP, N = 2.2, 2.75, 0.36, 24
    for k in range(N):
        a0 = k / N * math.tau
        a1 = (k + 1) / N * math.tau
        _annulus_seg(bm, R0, R1, a0, a1, -DEP / 2, DEP / 2, AL, 1)
    for k in range(8):
        a = k / 8 * math.tau + 0.2
        c = Vector((math.cos(a) * (R0 + R1) / 2, -DEP / 2, math.sin(a) * (R0 + R1) / 2))
        # 면 바깥 = -Y, 글자 세로 = 바깥 반지름 방향
        up = Vector((math.cos(a), 0, math.sin(a)))
        nz = Vector((0, -1, 0))
        x = up.cross(nz)
        at = Matrix.Translation(c) @ Matrix((x, up, nz)).transposed().to_4x4()
        _glyph(bm, at, 0.36, rng, CI)
    o = _obj("rt_ring_inner", bm)
    R._cube_uv(o, 0.5)
    return o


def make_core(seed: int):
    """떠 있는 룬 핵(가운데 원점) — 빛나는 팔면체 + 합금 고리 세 겹."""
    bm = bmesh.new()
    r = 0.42
    vs = [bm.verts.new(v) for v in ((r, 0, 0), (-r, 0, 0), (0, r, 0), (0, -r, 0), (0, 0, r * 1.5), (0, 0, -r * 1.5))]
    for a, b in ((0, 2), (2, 1), (1, 3), (3, 0)):
        bm.faces.new((vs[a], vs[b], vs[4])).material_index = CO
        bm.faces.new((vs[b], vs[a], vs[5])).material_index = CO
    for ax, tilt in (("X", 0.0), ("Y", 1.05), ("Z", 2.1)):
        xf = Matrix.Rotation(tilt, 4, "Z") @ Matrix.Rotation(math.pi / 2 if ax != "Y" else 0.0, 4, "X" if ax != "Z" else "Y")
        for k in range(16):
            _annulus_seg(bm, 0.66, 0.74, k / 16 * math.tau, (k + 1) / 16 * math.tau, -0.035, 0.035, AL, 1, xf)
    return _obj("rt_core", bm)


def make_vein(seed: int):
    """땅에 반쯤 묻혀 기어가는 도관(길이 약 7m): 돌 껍질 + 마디 합금 고리 + 등줄기 금빛 홈."""
    rng = random.Random(seed)
    bm = bmesh.new()
    pts = []
    for k in range(29):
        t = k / 28
        pts.append(Vector((t * 7.0 - 3.5, math.sin(t * 5.2 + 0.4) * 0.6 + math.sin(t * 11.0) * 0.12, 0.0)))
    rad = [0.34 * (1.0 - 0.35 * abs(2 * k / 28 - 1) ** 2) for k in range(29)]
    seg = 10
    rings = []
    for k, p in enumerate(pts):
        d = (pts[min(k + 1, 28)] - pts[max(k - 1, 0)]).normalized()
        side = Vector((0, 0, 1)).cross(d).normalized()
        ring = []
        for j in range(seg):
            a = j / seg * math.tau
            off = side * math.cos(a) * rad[k] + Vector((0, 0, 1)) * math.sin(a) * rad[k] * 0.8
            ring.append(bm.verts.new(p + off + Vector((0, 0, 0.06))))
        rings.append(ring)
    for k in range(28):
        for j in range(seg):
            f = bm.faces.new((rings[k][j], rings[k][(j + 1) % seg], rings[k + 1][(j + 1) % seg], rings[k + 1][j]))
            f.material_index = ST
    bm.faces.new(rings[0][::-1]).material_index = ST
    bm.faces.new(rings[-1]).material_index = ST
    # 마디 합금 고리 + 등줄기 홈
    for k in range(2, 27, 4):
        d = (pts[k + 1] - pts[k - 1]).normalized()
        side = Vector((0, 0, 1)).cross(d).normalized()
        xf = Matrix.Translation(pts[k] + Vector((0, 0, 0.06))) @ Matrix((side, d, Vector((0, 0, 1)))).transposed().to_4x4()
        for j in range(12):
            _annulus_seg(bm, rad[k] * 0.98, rad[k] * 1.12, j / 12 * math.tau, (j + 1) / 12 * math.tau, -0.07, 0.07, AL, 1,
                         xf @ Matrix.Diagonal((1.0, 1.0, 0.8, 1.0)))
    for k in range(28):
        if k % 4 == 2:
            continue
        mat = CD if rng.random() < 0.25 else CI
        a = pts[k] + Vector((0, 0, 0.06 + rad[k] * 0.8))
        b = pts[k + 1] + Vector((0, 0, 0.06 + rad[k + 1] * 0.8))
        _strip(bm, a, b, Vector((0, 0, 1)), 0.07, mat, 0.015)
    o = _obj("rt_vein", bm)
    R._cube_uv(o, 0.4)
    R._ground_center(o)
    o.data.transform(Matrix.Translation((0, 0, -0.16)))   # 반쯤 묻힘
    return o


def _crystal(bm, base: Vector, axis: Vector, length: float, r: float, mat: int) -> None:
    z = axis.normalized()
    x = Vector((1, 0, 0)) if abs(z.x) < 0.9 else Vector((0, 1, 0))
    x = (x - z * x.dot(z)).normalized()
    y = z.cross(x)
    xf = Matrix.Translation(base) @ Matrix((x, y, z)).transposed().to_4x4()
    hexa = [(math.cos(k * math.pi / 3) * r, math.sin(k * math.pi / 3) * r) for k in range(6)]
    lo = [bm.verts.new(xf @ Vector((px, py, -0.2))) for px, py in hexa]
    hi = [bm.verts.new(xf @ Vector((px * 0.92, py * 0.92, length * 0.78))) for px, py in hexa]
    tip = bm.verts.new(xf @ Vector((r * 0.15, 0, length)))
    bm.faces.new(lo[::-1]).material_index = mat
    for i in range(6):
        bm.faces.new((lo[i], lo[(i + 1) % 6], hi[(i + 1) % 6], hi[i])).material_index = mat
        bm.faces.new((hi[i], hi[(i + 1) % 6], tip)).material_index = mat


def make_crystals(name: str, seed: int, n: int, big: float):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 받침 바위
    for k in range(4):
        a = rng.uniform(0, math.tau)
        s = rng.uniform(0.45, 0.8) * big
        R._rock(bm, rng, Vector((math.cos(a) * 0.4 * big, math.sin(a) * 0.4 * big, 0.12 * big)), Vector((s * 1.4, s * 1.1, s * 0.7)),
                Matrix.Rotation(rng.uniform(0, 6.3), 4, "Z"))
    for f in bm.faces:
        f.material_index = RS
    for k in range(n):
        a = rng.uniform(0, math.tau)
        lean = rng.uniform(0.05, 0.75) if k else 0.08
        axis = Vector((math.cos(a) * math.sin(lean), math.sin(a) * math.sin(lean), math.cos(lean)))
        ln = (rng.uniform(0.5, 1.0) if k else 1.0) * big * 1.9
        r = ln * rng.uniform(0.1, 0.15)
        base = Vector((math.cos(a) * rng.uniform(0.0, 0.45) * big, math.sin(a) * rng.uniform(0.0, 0.45) * big, 0.1))
        _crystal(bm, base, axis, ln, r, CR)
    o = _obj(name, bm)
    R._cube_uv(o, 0.5)
    R._ground_center(o)
    o.data.transform(Matrix.Translation((0, 0, -0.12)))
    return o


def make_shrooms(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    for k in range(15):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(0.0, 0.95)
        h = rng.uniform(0.18, 0.62)
        cr = h * rng.uniform(0.34, 0.46)
        at = Vector((math.cos(a) * rr, math.sin(a) * rr, 0))
        lean = Matrix.Rotation(rng.uniform(-0.25, 0.25), 4, "X") @ Matrix.Rotation(rng.uniform(-0.25, 0.25), 4, "Y")
        st = bmesh.new()
        bmesh.ops.create_cone(st, cap_ends=True, segments=6, radius1=cr * 0.22, radius2=cr * 0.16, depth=h)
        bmesh.ops.translate(st, vec=Vector((0, 0, h / 2)), verts=st.verts[:])
        for f in st.faces:
            f.material_index = SS
        cap = bmesh.new()
        bmesh.ops.create_uvsphere(cap, u_segments=10, v_segments=5, radius=cr)
        for v in cap.verts:
            v.co.z = max(v.co.z, -cr * 0.08) * 0.48   # 납작한 갓(둥근 공처럼 보였다)
        bmesh.ops.translate(cap, vec=Vector((0, 0, h)), verts=cap.verts[:])
        for f in cap.faces:
            f.material_index = SC
        for part in (st, cap):
            bmesh.ops.transform(part, matrix=Matrix.Translation(at) @ lean, verts=part.verts[:])
            import bpy
            me = bpy.data.meshes.new("tmp")
            part.to_mesh(me)
            part.free()
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
    o = _obj("glow_shrooms", bm)
    R._cube_uv(o, 1.0)
    R._ground_center(o)
    return o


def makers(ruins_kit) -> dict:
    global R
    R = ruins_kit
    for name, (col, metal, rough) in MATS.items():
        if name not in R.M:
            R.M[name] = R._flat_mat(name, (*col, 1.0), metal, rough)
    return {
        "rt_shard": lambda: make_shard(81),
        "rt_ring_gate": lambda: make_ring_gate(82),
        "rt_ring_inner": lambda: make_ring_inner(83),
        "rt_core": lambda: make_core(84),
        "rt_vein": lambda: make_vein(85),
        "crystal_cluster_a": lambda: make_crystals("crystal_cluster_a", 86, 9, 1.0),
        "crystal_cluster_b": lambda: make_crystals("crystal_cluster_b", 87, 6, 0.6),
        "glow_shrooms": lambda: make_shrooms(88),
    }
