"""지상 확장·여러 지하·작은 심연 조각(g1.3.61) — ruins_kit.py가 불러 같은 재질 표·도구를 쓴다.

성훈 님 12-17 02:15 「지상·지하 전부, 맵 확장, 지하 → 작은 심연 → 대심연을 기조로」 · 02:19 「시범 말고 전부」.
세계관 v0.7: 룬을 악용하는 인간 조직(노예를 부리고 생물을 조종해 약탈) · 무너진 광산 · 가라앉은 고대 룬 공방 ·
대심연에 물든 작은 균열(뒤틀린 룬 = 탁한 자주 #9a5a86, 아트 규칙 0-4) · 대심연 가장자리.
금지(아트 규칙 0-2·0-7): 피·내장, SF(네온·로봇), 고전식 기둥, 특정 작품 디자인.

- cage: 약탈단의 노예 우리(그을린 나무 기둥 + 검은 쇠 창살 + 사슬 고리). 앞 = -y.
- mine_support: 갱도 버팀목(기둥 둘 + 들보 + 받침 빗장), 폭 3.4m 높이 3.1m.
- mine_cart: 광차(나무 상자 + 쇠 띠 + 바퀴 넷) + 실은 돌과 청록 룬 광석.
- mine_entrance: 무너진 광산 입구 — 바위 언덕에 박힌 버팀목 틀 + 안쪽 어둠 + 앞에 끊긴 레일. 앞 = -y.
- twist_spike: 뒤틀린 룬 결정 가시 무리 — 꺾이고 비틀린 자주 결정(작은 심연·균열 둘레).
- rift_crack: 땅에 벌어진 작은 균열(길이 약 7m) — 들린 돌 가장자리 + 안쪽에서 올라오는 자주 빛 + 가시 결정.
- vault_door: 가라앉은 룬 공방 입구 — 땅에 비스듬히 묻힌 검은 석재 문틀 + 합금 테 + 회로 홈 + 안쪽 어둠. 앞 = -y.
- ore_vein: 갱도 벽에서 드러난 청록 룬 광맥 바위.
"""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector

R = None
RT = None

MATS = {
    "iron_dark": ((0.06, 0.06, 0.065), 0.7, 0.5),
    "crystal_violet": ((0.5, 0.3, 0.45), 0.0, 0.12),   # 뒤틀린 룬 결정(게임: 자주 빛 셰이더)
    "rift_glow": ((0.6, 0.35, 0.55), 0.0, 0.5),        # 균열 안쪽 빛(게임: 자주 빛)
    "void_black": ((0.0, 0.0, 0.0), 0.0, 1.0),         # 입구 안쪽 어둠
}

# 재질 칸(이 키트 전용 순서)
WD, IR, RS, RD, CV, RG, VB, CT, ST, AL, CI = range(11)
SLOTS = ["ruin_wood", "iron_dark", "rubble_stone", "ruin_dirt", "crystal_violet", "rift_glow", "void_black", "crystal_teal",
         "rt_stone", "rt_alloy", "rt_circuit"]


def _obj(name: str, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = R._link(name, bm)
    for s in SLOTS:
        o.data.materials.append(R.M[s])
    return o


def _box(bm, c, size, rot=None, mat=0, bevel=0.0):
    R._box_into(bm, c, size, rot if rot is not None else Matrix.Identity(4), mat, bevel)


def _post(bm, a: Vector, b: Vector, r: float, mat: int, sides: int = 6):
    """a → b 둥근 기둥(나무·쇠)."""
    d = b - a
    ln = d.length
    z = d.normalized()
    x = Vector((1, 0, 0)) if abs(z.x) < 0.9 else Vector((0, 1, 0))
    x = (x - z * x.dot(z)).normalized()
    y = z.cross(x)
    xf = Matrix.Translation(a) @ Matrix((x, y, z)).transposed().to_4x4()
    pts = [(math.cos(k * math.tau / sides) * r, math.sin(k * math.tau / sides) * r) for k in range(sides)]
    lo = [bm.verts.new(xf @ Vector((px, py, 0))) for px, py in pts]
    hi = [bm.verts.new(xf @ Vector((px, py, ln))) for px, py in pts]
    bm.faces.new(lo[::-1]).material_index = mat
    bm.faces.new(hi).material_index = mat
    for i in range(sides):
        bm.faces.new((lo[i], lo[(i + 1) % sides], hi[(i + 1) % sides], hi[i])).material_index = mat


def make_cage(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    w, d, h = 1.9, 1.7, 2.0
    corners = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
    for x, y in corners:   # 그을린 나무 모서리 기둥
        _post(bm, Vector((x, y, -0.1)), Vector((x + rng.uniform(-0.04, 0.04), y, h + 0.15)), 0.08, WD, 7)
    for z in (0.12, h):    # 위·아래 테두리 각목
        for (x0, y0), (x1, y1) in zip(corners, corners[1:] + corners[:1]):
            _box(bm, ((x0 + x1) / 2, (y0 + y1) / 2, z), (abs(x1 - x0) + 0.16, abs(y1 - y0) + 0.16, 0.12), mat=WD)
    for (x0, y0), (x1, y1) in zip(corners, corners[1:] + corners[:1]):   # 쇠 창살
        n = 6
        for k in range(1, n):
            t = k / n
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            bend = rng.uniform(-0.03, 0.03)
            _post(bm, Vector((x, y, 0.15)), Vector((x + bend, y + bend, h - 0.02)), 0.022, IR, 5)
    _box(bm, (0, 0, h + 0.08), (w + 0.1, d + 0.1, 0.06), mat=WD)   # 지붕 판자
    for k in range(3):     # 바닥에 늘어진 사슬 고리(작은 쇠 고리)
        a = rng.uniform(0, math.tau)
        c = Vector((math.cos(a) * 0.4, math.sin(a) * 0.35, 0.05))
        _box(bm, c, (0.16, 0.05, 0.05), Matrix.Rotation(a, 4, "Z"), IR)
    o = _obj("cage", bm)
    R._cube_uv(o, 0.7)
    R._ground_center(o)
    return o


def make_mine_support(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    w, h = 3.4, 3.1
    for sx in (-1, 1):
        _post(bm, Vector((sx * w / 2, 0, -0.1)), Vector((sx * (w / 2 - 0.12), rng.uniform(-0.04, 0.04), h)), 0.14, WD, 7)
        _post(bm, Vector((sx * (w / 2 - 0.15), 0, h - 0.75)), Vector((sx * (w / 2 - 0.85), 0, h - 0.08)), 0.07, WD, 6)  # 빗장
    _box(bm, (0, 0, h + 0.05), (w + 0.5, 0.32, 0.3), Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Y"), WD)   # 들보
    _box(bm, (0, 0.18, h + 0.24), (w * 0.9, 0.08, 0.12), mat=WD)
    o = _obj("mine_support", bm)
    R._cube_uv(o, 0.8)
    R._ground_center(o)
    return o


def make_mine_cart(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    L, W, H = 1.35, 0.85, 0.62
    z0 = 0.28
    _box(bm, (0, 0, z0 + 0.04), (L, W, 0.08), mat=WD)                         # 바닥
    for sy in (-1, 1):
        _box(bm, (0, sy * W / 2, z0 + H / 2), (L, 0.07, H), mat=WD)         # 옆판
    for sx in (-1, 1):
        _box(bm, (sx * L / 2, 0, z0 + H / 2), (0.07, W, H), mat=WD)
    for x in (-L / 2 + 0.12, L / 2 - 0.12):                                    # 쇠 띠
        _box(bm, (x, 0, z0 + H / 2), (0.06, W + 0.04, H + 0.02), mat=IR)
    for sx in (-1, 1):                                                         # 바퀴
        for sy in (-1, 1):
            c = Vector((sx * L * 0.33, sy * (W / 2 + 0.06), 0.2))
            _post(bm, c - Vector((0, 0.05, 0)), c + Vector((0, 0.05, 0)), 0.2, IR, 10)
    nf0 = len(bm.faces)
    for k in range(7):                                                         # 실은 돌 + 룬 광석
        at = Vector((rng.uniform(-0.45, 0.45), rng.uniform(-0.28, 0.28), z0 + H * 0.82))
        R._rock(bm, rng, at, Vector((0.32, 0.26, 0.22)), Matrix.Rotation(rng.uniform(0, 6.3), 4, "Z"))
    bm.faces.ensure_lookup_table()
    for i in range(nf0, len(bm.faces)):
        bm.faces[i].material_index = RS
    RT._crystal(bm, Vector((0.15, 0.05, z0 + H * 0.8)), Vector((0.3, 0.2, 1)), 0.45, 0.07, CT)
    RT._crystal(bm, Vector((-0.2, -0.1, z0 + H * 0.8)), Vector((-0.4, 0.1, 1)), 0.32, 0.05, CT)
    o = _obj("mine_cart", bm)
    R._cube_uv(o, 0.7)
    R._ground_center(o)
    return o


def _rock_mound(bm, rng, cx, cy, rx, ry, h, n, mat):
    for k in range(n):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(0.0, 1.0) ** 0.6
        x, y = cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr
        s = rng.uniform(0.9, 1.8) * (1.2 - rr * 0.5)
        R._rock(bm, rng, Vector((x, y, h * (1 - rr) * rng.uniform(0.4, 0.8))), Vector((s * 1.4, s * 1.2, s)),
                Matrix.Rotation(rng.uniform(0, 6.3), 4, "Z"))
    for f in bm.faces:
        if f.material_index == 0:
            f.material_index = mat


def make_mine_entrance(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 바위 언덕(입구 뒤·양옆)
    rocks = bmesh.new()
    _rock_mound(rocks, rng, 0, 2.2, 4.2, 2.6, 3.8, 34, 0)
    for f in rocks.faces:
        f.material_index = RS
    import bpy
    me = bpy.data.meshes.new("tmp")
    rocks.to_mesh(me)
    rocks.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    # 입구 어둠(문틀 안쪽 판)
    _box(bm, (0, 0.55, 1.45), (2.6, 0.1, 2.9), mat=VB)
    # 버팀목 틀 두 겹
    for y in (-0.15, 0.4):
        for sx in (-1, 1):
            _post(bm, Vector((sx * 1.45, y, -0.1)), Vector((sx * 1.35, y, 3.0)), 0.16, WD, 7)
        _box(bm, (0, y, 3.08), (3.5, 0.34, 0.32), Matrix.Rotation(rng.uniform(-0.04, 0.04), 4, "Y"), WD)
    # 끊긴 레일(앞으로 나옴)
    for sx in (-0.45, 0.45):
        _box(bm, (sx, -1.4, 0.04), (0.07, 2.8, 0.07), Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Z"), IR)
    for k in range(6):
        _box(bm, (0, -0.2 - k * 0.5, 0.02), (1.3, 0.16, 0.06), Matrix.Rotation(rng.uniform(-0.1, 0.1), 4, "Z"), WD)
    # 입구 옆 청록 룬 광맥(사람들이 파 들어간 이유)
    RT._crystal(bm, Vector((1.9, 0.3, 0.6)), Vector((0.5, -0.3, 1)), 0.9, 0.13, CT)
    RT._crystal(bm, Vector((2.1, 0.6, 0.4)), Vector((0.8, 0.1, 0.7)), 0.6, 0.09, CT)
    o = _obj("mine_entrance", bm)
    R._cube_uv(o, 0.6)
    R._ground_center(o)
    o.data.transform(Matrix.Translation((0, 0, -0.15)))
    return o


def _twisted(bm, rng, base: Vector, axis: Vector, length: float, r: float, mat: int):
    """꺾이고 비틀린 결정 가시(두 마디 — 마디마다 방향이 틀어지고 끝이 갈라짐)."""
    a = axis.normalized()
    mid = base + a * length * 0.5
    kink = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)).normalized() * length * rng.uniform(0.12, 0.25)
    a2 = (a * length * 0.5 + kink).normalized()
    RT._crystal(bm, base, a, length * 0.58, r, mat)
    RT._crystal(bm, mid + kink * 0.3, a2, length * 0.55, r * 0.7, mat)
    if rng.random() < 0.6:
        side = (a2 + Vector((rng.uniform(-0.8, 0.8), rng.uniform(-0.8, 0.8), 0))).normalized()
        RT._crystal(bm, mid + kink * 0.4, side, length * 0.32, r * 0.45, mat)


def make_twist_spike(seed: int, name: str = "twist_spike", n: int = 9, big: float = 1.0):
    rng = random.Random(seed)
    bm = bmesh.new()
    for k in range(5):
        a = rng.uniform(0, math.tau)
        s = rng.uniform(0.4, 0.75) * big
        R._rock(bm, rng, Vector((math.cos(a) * 0.5 * big, math.sin(a) * 0.5 * big, 0.1 * big)), Vector((s * 1.5, s * 1.1, s * 0.6)),
                Matrix.Rotation(rng.uniform(0, 6.3), 4, "Z"))
    for f in bm.faces:
        f.material_index = RS
    for k in range(n):
        a = rng.uniform(0, math.tau)
        lean = rng.uniform(0.15, 0.9) if k else 0.12
        axis = Vector((math.cos(a) * math.sin(lean), math.sin(a) * math.sin(lean), math.cos(lean)))
        ln = (rng.uniform(0.45, 1.0) if k else 1.0) * big * 2.3
        base = Vector((math.cos(a) * rng.uniform(0.0, 0.5) * big, math.sin(a) * rng.uniform(0.0, 0.5) * big, 0.05))
        _twisted(bm, rng, base, axis, ln, ln * rng.uniform(0.07, 0.11), CV)
    o = _obj(name, bm)
    R._cube_uv(o, 0.5)
    R._ground_center(o)
    o.data.transform(Matrix.Translation((0, 0, -0.1)))
    return o


def make_rift_crack(seed: int):
    """땅의 균열(길이 7m, x 방향): 들린 돌 판 가장자리 두 줄 + 갈라진 틈 안쪽 빛 판(아래로 꺼진 V) + 가시 결정."""
    rng = random.Random(seed)
    bm = bmesh.new()
    L = 7.0
    n = 14
    pts = []
    for k in range(n + 1):
        t = k / n
        x = -L / 2 + L * t
        w = (math.sin(t * math.pi) ** 0.7) * 0.75 + 0.08
        y = math.sin(t * 5.1 + 1.0) * 0.35
        pts.append((x, y, w))
    # 안쪽 빛(V자로 꺼진 틈 — 위에서 보면 빛나는 갈라진 줄)
    for k in range(n):
        (x0, y0, w0), (x1, y1, w1) = pts[k], pts[k + 1]
        l0, r0 = Vector((x0, y0 - w0, 0.02)), Vector((x0, y0 + w0, 0.02))
        l1, r1 = Vector((x1, y1 - w1, 0.02)), Vector((x1, y1 + w1, 0.02))
        b0, b1 = Vector((x0, y0, -0.9)), Vector((x1, y1, -0.9))
        vs = [bm.verts.new(v) for v in (l0, l1, b1, b0)]
        bm.faces.new(vs).material_index = RG
        vs = [bm.verts.new(v) for v in (r1, r0, b0, b1)]
        bm.faces.new(vs).material_index = RG
    # 들린 돌 판(양쪽 가장자리)
    for k in range(n):
        x, y, w = pts[k]
        for sy in (-1, 1):
            rot = Matrix.Rotation(sy * rng.uniform(0.15, 0.4), 4, "X") @ Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "Z")
            _box(bm, (x + rng.uniform(-0.1, 0.1), y + sy * (w + 0.35), 0.06), (rng.uniform(0.5, 0.8), rng.uniform(0.45, 0.7), 0.22),
                 rot, RS)
    # 틈에서 돋은 뒤틀린 결정
    for k in range(6):
        x, y, w = pts[rng.randint(2, n - 2)]
        side = rng.choice((-1, 1))
        _twisted(bm, rng, Vector((x, y + side * w * 0.6, -0.1)), Vector((rng.uniform(-0.3, 0.3), side * 0.5, 1)),
                 rng.uniform(0.6, 1.3), 0.07, CV)
    o = _obj("rift_crack", bm)
    R._cube_uv(o, 0.6)
    return o


def make_vault_door(seed: int):
    """가라앉은 룬 공방 입구(폭 5m, 보이는 높이 약 4m): 비스듬히 묻힌 팔각 문틀(검은 석재 + 합금 테 + 금빛 회로) + 안쪽 어둠."""
    rng = random.Random(seed)
    bm = bmesh.new()
    tilt = Matrix.Rotation(math.radians(-14), 4, "X")
    R0, R1 = 2.3, 3.1
    sides = 8
    for k in range(sides):
        a0 = k / sides * math.tau + math.pi / sides
        a1 = (k + 1) / sides * math.tau + math.pi / sides
        quad = [Vector((math.cos(a) * r, 0, math.sin(a) * r)) for a, r in ((a0, R0), (a1, R0), (a1, R1), (a0, R1))]
        f_lo = [bm.verts.new(tilt @ (q + Vector((0, -0.6, 1.6)))) for q in quad]
        f_hi = [bm.verts.new(tilt @ (q + Vector((0, 0.6, 1.6)))) for q in quad]
        bm.faces.new(f_lo).material_index = ST
        bm.faces.new(f_hi[::-1]).material_index = ST
        for i in range(4):
            bm.faces.new((f_lo[i], f_lo[(i + 1) % 4], f_hi[(i + 1) % 4], f_hi[i])).material_index = ST
        # 앞면 합금 테 + 회로 홈
        mid = (quad[0] + quad[1] + quad[2] + quad[3]) / 4
        c = tilt @ (mid + Vector((0, -0.62, 1.6)))
        RT._node(bm, c, tilt @ Vector((0, -1, 0)), 0.12, CI if rng.random() < 0.7 else AL)
    # 안쪽 어둠
    inner = [bm.verts.new(tilt @ Vector((math.cos(k / 12 * math.tau) * R0, 0.2, math.sin(k / 12 * math.tau) * R0 + 1.6))) for k in range(12)]
    bm.faces.new(inner).material_index = VB
    # 문턱 돌 계단(내려감)
    for k in range(3):
        _box(bm, (0, -1.4 + k * 0.5, 0.1 - k * 0.12), (3.4 - k * 0.4, 0.5, 0.3), mat=ST)
    # 둘레 흙·돌
    for k in range(10):
        a = rng.uniform(0, math.tau)
        R._rock(bm, rng, Vector((math.cos(a) * 3.3, abs(math.sin(a)) * 1.5 + 0.5, 0.2)), Vector((1.0, 0.9, 0.6)),
                Matrix.Rotation(rng.uniform(0, 6.3), 4, "Z"))
    for f in bm.faces:
        if f.material_index == 0:
            f.material_index = RD
    o = _obj("vault_door", bm)
    R._cube_uv(o, 0.5)
    R._ground_center(o)
    o.data.transform(Matrix.Translation((0, 0, -0.6)))
    return o


def make_ore_vein(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    for k in range(6):
        a = rng.uniform(0, math.tau)
        R._rock(bm, rng, Vector((math.cos(a) * 0.7, math.sin(a) * 0.5, 0.3)), Vector((1.3, 1.0, 0.9)),
                Matrix.Rotation(rng.uniform(0, 6.3), 4, "Z"))
    for f in bm.faces:
        f.material_index = RS
    for k in range(7):
        a = rng.uniform(0, math.tau)
        RT._crystal(bm, Vector((math.cos(a) * 0.5, math.sin(a) * 0.4, 0.4)), Vector((math.cos(a), math.sin(a), 0.6)),
                    rng.uniform(0.4, 0.9), 0.08, CT)
    o = _obj("ore_vein", bm)
    R._cube_uv(o, 0.5)
    R._ground_center(o)
    o.data.transform(Matrix.Translation((0, 0, -0.15)))
    return o


def makers(ruins_kit, runetech_kit) -> dict:
    global R, RT
    R = ruins_kit
    RT = runetech_kit
    for name, (col, metal, rough) in MATS.items():
        if name not in R.M:
            R.M[name] = R._flat_mat(name, (*col, 1.0), metal, rough)
    return {
        "cage": lambda: make_cage(101),
        "mine_support": lambda: make_mine_support(102),
        "mine_cart": lambda: make_mine_cart(103),
        "mine_entrance": lambda: make_mine_entrance(104),
        "twist_spike": lambda: make_twist_spike(105),
        "twist_spike_b": lambda: make_twist_spike(106, "twist_spike_b", 6, 0.6),
        "rift_crack": lambda: make_rift_crack(107),
        "vault_door": lambda: make_vault_door(108),
        "ore_vein": lambda: make_ore_vein(109),
    }
