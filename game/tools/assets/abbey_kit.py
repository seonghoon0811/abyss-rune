"""꺼진 등불 수도원 모델(g1.3.178) — ruins_kit.py가 불러 makers()에 더한다.

지상 던전 기준서 v1 4장 · 시대 양식 기준서: 합금 늑골로 버틴 검은 돌, 둥근 평면, 계단식 고리, 룬 등불. 뾰족 아치·십자·문장 없음.
쓰임새가 한눈에 보이게 곳마다 고유한 물건을 둔다: 등불(탑·큰 등불·길 기둥·벽감) · 먹고 자던 자리(식탁·침상·칸막이·화덕·맷돌) ·
룬을 떼고 새기던 자리(각인 책상·선반·룬 돌판) · 떠난 이들(재 단지·단지 선반).
좌표: Blender Z 위, 바닥 가운데 원점, 앞 = -y(게임 +z), 긴 축 = x."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector

R = C = K2 = T = None
I = Matrix.Identity(4)
UP = Vector((0, 0, 1))
ST, AL, WD, PL, IR, LC, DK, AS, UR, WX, FL, PA, CL, CI, CD, RS = range(16)
MATS = ["abbey_stone", "abbey_alloy", "ruin_wood", "plank", "iron_dark", "lamp_crystal", "rune_crack", "ash_pile", "urn_clay", "wax",
        "candle_flame", "parchment", "tent_cloth", "rune_faint", "rune_glyph", "rubble_stone"]


def _done(name, bm): return C._finish(name, bm, MATS, 0.7)
def _rz(a): return Matrix.Rotation(a, 4, "Z")
def _box(bm, c, s, mat, a=0.0, bevel=0.0): C._box(bm, c, s, _rz(a), mat, bevel)


def _ring(r, z, n=24, a0=0.0): return [Vector((math.cos(a0 + math.tau * k / n) * r, math.sin(a0 + math.tau * k / n) * r, z)) for k in range(n)]
def _tube(bm, prof, mat, n=24, at=(0, 0), cap0=True, cap1=True):
    o = Vector((at[0], at[1], 0)); K2._loft(bm, [[p + o for p in _ring(r, z, n)] for z, r in prof], mat, cap0, cap1)


def _hoop(bm, r0, r1, z0, z1, mat, n=8, at=(0, 0)):          # 납작한 고리(마디 n개)
    before = set(bm.verts)
    for k in range(n): K2._ann_slab(bm, r0, r1, math.tau * k / n, math.tau * (k + 1) / n, z0, z1, mat, 0.02, 4)
    for v in bm.verts:
        if v not in before: v.co += Vector((at[0], at[1], 0))


def _candle(bm, x, y, z, h=0.16, lit=True):
    _tube(bm, [(z, 0.035), (z + h, 0.03)], WX, 7, (x, y))
    if lit: _tube(bm, [(z + h + 0.01, 0.006), (z + h + 0.05, 0.018), (z + h + 0.11, 0.002)], FL, 5, (x, y))


def _urn(bm, rng, x, y, z, s):
    k = rng.uniform(0.85, 1.15)
    _tube(bm, [(z, 0.09 * s), (z + 0.1 * s * k, 0.17 * s), (z + 0.26 * s * k, 0.19 * s), (z + 0.4 * s * k, 0.1 * s), (z + 0.46 * s * k, 0.13 * s)], UR, 10, (x, y))
    if rng.random() < 0.75: _tube(bm, [(z + 0.46 * s * k, 0.145 * s), (z + 0.5 * s * k, 0.13 * s), (z + 0.55 * s * k, 0.03 * s)], AL, 8, (x, y))
    else: _tube(bm, [(z + 0.45 * s * k, 0.1 * s), (z + 0.49 * s * k, 0.03 * s)], AS, 7, (x, y))


def make_tower(seed):
    """등탑(약 19m): 계단식 고리 밑단 + 검은 돌 몸통 + 바깥 합금 늑골 여덟 + 고리 난간 둘 + 꼭대기 큰 등불 틀(꺼짐). 앞(-y) 문."""
    rng = random.Random(seed); bm = bmesh.new()
    _tube(bm, [(0, 4.9), (0.45, 4.9)], ST, 32); _tube(bm, [(0.45, 4.45), (0.9, 4.45)], ST, 32)
    z, r = 0.9, 3.95                                          # 돌 줄: 줄마다 조금씩 좁아지고 돌 이음이 어긋난다
    row = 0
    while z < 13.2:
        h = rng.uniform(0.55, 0.75); n = 14
        for k in range(n):
            a = math.tau * (k + 0.5 * (row % 2)) / n
            if z < 3.4 and abs((a + math.pi / 2 + math.pi) % math.tau - math.pi) < 0.34: continue   # 문 자리
            K2._ann_slab(bm, r - 0.7, r + rng.uniform(-0.03, 0.03), a + 0.008, a + math.tau / n - 0.008, z, z + h - 0.02, ST, 0.04, 2)
        z += h; r -= 0.045 if z < 9 else 0.03; row += 1
    _tube(bm, [(0.9, 3.3), (z, 2.5)], DK, 20)
    for zz, rr in ((4.6, 4.25), (9.4, 3.95)):                 # 고리 난간
        _hoop(bm, rr - 0.75, rr + 0.55, zz, zz + 0.22, ST, 12); _hoop(bm, rr + 0.38, rr + 0.5, zz + 0.95, zz + 1.05, AL, 12)
        for k in range(24):
            a = math.tau * k / 24; _box(bm, (math.cos(a) * (rr + 0.44), math.sin(a) * (rr + 0.44), zz + 0.6), (0.07, 0.07, 0.75), AL, a)
    for k in range(8):                                        # 늑골
        a = math.tau * (k + 0.5) / 8; d = Vector((math.cos(a), math.sin(a), 0))
        pts = [d * 5.0, d * 4.7 + UP * 1.6, d * 4.3 + UP * 7.0, d * 3.75 + UP * 13.4, d * 2.9 + UP * 15.2]
        for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.34, 0.3, AL)
        for zz in (2.8, 6.2, 8.4, 11.2): _box(bm, d * (4.42 - zz * 0.05) + UP * zz, (0.5, 0.62, 0.3), AL, a)
    _box(bm, (0, -3.95, 1.9), (2.5, 0.5, 0.3), AL); _box(bm, (0, -3.9, 3.35), (3.0, 0.7, 0.36), AL)   # 문틀
    for s in (-1, 1): _box(bm, (s * 1.32, -3.95, 2.1), (0.34, 0.7, 2.6), AL)
    _box(bm, (0, -3.55, 2.0), (2.4, 0.3, 2.5), DK); _box(bm, (0, -4.6, 0.62), (2.8, 1.5, 0.3), ST, 0, 0.03); _box(bm, (0, -5.0, 0.3), (3.2, 1.2, 0.3), ST, 0, 0.03)
    for k in range(5): T._strip(bm, Vector((-0.8 + k * 0.4, -4.26, 3.25)), Vector((-0.8 + k * 0.4, -4.26, 3.45)), Vector((0, -1, 0)), 0.05, CD)
    for i, (rr, h) in enumerate(((3.9, 0.35), (3.3, 0.35), (2.7, 0.35))): _tube(bm, [(z + i * 0.35, rr), (z + i * 0.35 + h, rr)], ST if i % 2 else AL, 28)
    z += 1.05                                                 # 등불 방: 꺼진 결정 + 늑골 우리 + 계단식 고리 갓
    _tube(bm, [(z, 0.7), (z + 0.6, 1.15), (z + 2.2, 0.95), (z + 2.9, 0.25)], LC, 8)
    for k in range(8):
        a = math.tau * k / 8; d = Vector((math.cos(a), math.sin(a), 0)); C._beam(bm, d * 2.1 + UP * z, d * 1.95 + UP * (z + 3.0), 0.18, 0.18, AL)
    for i, rr in enumerate((2.9, 2.2, 1.45, 0.7)): _tube(bm, [(z + 3.0 + i * 0.38, rr), (z + 3.3 + i * 0.38, rr * 0.93)], AL if i % 2 == 0 else ST, 24)
    return _done("ab_lamptower", bm)


def make_pillar(seed):
    bm = bmesh.new()
    _tube(bm, [(0, 0.62), (0.28, 0.62)], ST, 8); _tube(bm, [(0.28, 0.5), (0.42, 0.46)], ST, 8); _tube(bm, [(0.42, 0.36), (3.3, 0.31)], ST, 8)
    for k in range(4):
        a = math.tau * k / 4 + math.pi / 4; d = Vector((math.cos(a), math.sin(a), 0)); C._beam(bm, d * 0.44 + UP * 0.3, d * 0.36 + UP * 3.4, 0.1, 0.1, AL)
    for z in (1.1, 2.4): _tube(bm, [(z, 0.43), (z + 0.12, 0.43)], AL, 8)
    _tube(bm, [(3.3, 0.36), (3.6, 0.62), (3.75, 0.62)], ST, 8)
    return _done("ab_pillar", bm)


def make_table(seed):
    """식당 긴 식탁(5.6m) + 양쪽 긴 의자. 마지막 끼니의 그릇과 초가 그대로."""
    rng = random.Random(seed); bm = bmesh.new()
    for k in range(4): _box(bm, (rng.uniform(-0.05, 0.05), -0.33 + k * 0.22, 0.78), (5.6 - rng.uniform(0, 0.2), 0.205, 0.07), PL, rng.uniform(-0.004, 0.004))
    for x in (-2.2, 0, 2.2):
        for y in (-0.3, 0.3): _box(bm, (x, y, 0.38), (0.13, 0.13, 0.74), WD)
        _box(bm, (x, 0, 0.18), (0.1, 0.6, 0.1), WD); _box(bm, (x, 0, 0.7), (0.12, 0.8, 0.09), WD)
    for s in (-1, 1):
        _box(bm, (0.1 * s, s * 0.78, 0.43), (5.3, 0.28, 0.06), PL, s * 0.012)
        for x in (-2.1, 0.1, 2.2): _box(bm, (x, s * 0.78, 0.2), (0.1, 0.24, 0.4), WD)
    for k in range(9):
        x, y = -2.4 + k * 0.6 + rng.uniform(-0.1, 0.1), rng.choice((-0.25, 0.25))
        _tube(bm, [(0.82, 0.05), (0.86, 0.11), (0.875, 0.1)], UR, 9, (x, y))
        if k % 3 == 0: _tube(bm, [(0.815, 0.035), (0.92, 0.045)], AL, 7, (x + 0.2, y))
    _hoop(bm, 0.1, 0.15, 0.815, 0.84, AL, 3)
    for x, h in ((-0.05, 0.12), (0.06, 0.2), (1.5, 0.1)): _candle(bm, x, 0.02, 0.815, h)
    return _done("ab_table", bm)


def make_partition(seed):
    """침소 칸막이(6m): 합금 기둥 사이 판자, 한 칸은 천으로 갈음."""
    rng = random.Random(seed); bm = bmesh.new()
    for k in range(5): _box(bm, (-2.9 + k * 1.45, 0, 1.0), (0.13, 0.16, 2.0), AL)
    for k in range(4):
        x0 = -2.83 + k * 1.45
        if k == 2:
            _box(bm, (x0 + 0.66, 0, 1.0), (1.28, 0.04, 1.7), CL); continue
        for j in range(6):
            if rng.random() < 0.08: continue
            h = 1.75 + rng.uniform(-0.06, 0.05); _box(bm, (x0 + 0.13 + j * 0.215, 0, h / 2 + 0.05), (0.2, 0.05, h), PL, 0)
    for z in (0.35, 1.72): _box(bm, (0, 0.05, z), (5.8, 0.06, 0.11), WD)
    return _done("ab_partition", bm)


def make_bed(seed):
    rng = random.Random(seed); bm = bmesh.new()
    for x in (-0.46, 0.46):
        for y in (-1.0, 1.0): _box(bm, (x, y, 0.22), (0.1, 0.1, 0.44 if y < 0 else 0.7), WD)
        _box(bm, (x, 0, 0.3), (0.07, 2.0, 0.14), WD)
    _box(bm, (0, 0, 0.38), (0.86, 1.92, 0.1), CL, 0, 0.03); _box(bm, (0, 0.78, 0.47), (0.6, 0.3, 0.1), CL, 0.08, 0.03)
    _box(bm, (0.04, -0.3, 0.45), (0.94, 1.1, 0.05), CL, 0.05, 0.02)
    _tube(bm, [(0.0, 0.12), (0.3, 0.11)], WD, 8, (0.7, 0.85)); _candle(bm, 0.7, 0.85, 0.3, 0.1, rng.random() < 2)
    return _done("ab_bed", bm)


def make_urns(seed):
    rng = random.Random(seed); bm = bmesh.new()
    for x, y, s in ((0, 0.1, 1.5), (-0.5, -0.05, 1.15), (0.46, -0.12, 1.2), (0.1, -0.5, 0.9), (-0.28, 0.5, 1.2), (0.55, 0.42, 1.0), (-0.62, -0.5, 0.7)): _urn(bm, rng, x, y, 0, s)
    _tube(bm, [(0, 0.26), (0.05, 0.16), (0.07, 0.02)], AS, 9, (0.5, -0.55))
    return _done("ab_urns", bm)


def make_urnrack(seed):
    """재 단지 선반(3.4m): 돌 기둥 + 돌 선반 세 단, 단지마다 초 하나씩 놓던 자리."""
    rng = random.Random(seed); bm = bmesh.new()
    for x in (-1.62, 0, 1.62): _box(bm, (x, 0.08, 1.0), (0.18, 0.74, 2.0), ST, 0, 0.02)
    _box(bm, (0, 0.42, 1.0), (3.3, 0.1, 1.96), DK)
    for z in (0.12, 0.78, 1.42): _box(bm, (0, 0.05, z), (3.4, 0.8, 0.12), ST, 0, 0.02)
    _box(bm, (0, 0.05, 2.02), (3.56, 0.9, 0.12), AL, 0, 0.02)
    for z in (0.18, 0.84, 1.48):
        x = -1.38
        while x < 1.45:
            if abs(x) > 0.2 and rng.random() < 0.86: _urn(bm, rng, x, 0.05 + rng.uniform(-0.08, 0.08), z, rng.uniform(0.75, 0.98))
            x += 0.4
    for x in (-0.95, 0.9): _candle(bm, x, -0.28, 0.84, 0.12)
    _candle(bm, 1.2, -0.28, 1.48, 0.1)
    return _done("ab_urnrack", bm)


def make_desk(seed):
    """룬 각인 책상(2.7m): 기운 돌 상판에 반쯤 새긴 룬 돌, 물림쇠 팔, 끌, 확대 유리 고리, 뒤 의자."""
    rng = random.Random(seed); bm = bmesh.new()
    for x in (-1.1, 1.1): _box(bm, (x, 0, 0.38), (0.24, 0.95, 0.76), ST, 0, 0.03); _box(bm, (x, -0.5, 0.38), (0.12, 0.06, 0.7), AL)
    C._box(bm, (0, 0, 0.83), (2.7, 1.1, 0.13), Matrix.Rotation(0.06, 4, "X"), ST, 0.02)
    _box(bm, (0, -0.56, 0.8), (2.74, 0.06, 0.1), AL)
    _box(bm, (-0.15, -0.05, 0.96), (0.72, 0.52, 0.14), RS, 0.1, 0.03); K2._glyph(bm, Matrix.Translation((-0.15, -0.05, 1.035)) @ _rz(0.1), 0.3, rng, CI)
    C._beam(bm, (0.75, 0.35, 0.9), (0.75, 0.3, 1.5), 0.06, 0.06, AL); C._beam(bm, (0.75, 0.3, 1.5), (0.1, 0.0, 1.42), 0.05, 0.05, AL); _hoop(bm, 0.12, 0.16, 1.36, 1.4, AL, 4, (0.05, -0.02))
    for k in range(5): _box(bm, (-1.0 + k * 0.09, -0.25, 0.91), (0.03, 0.3, 0.03), IR, rng.uniform(-0.2, 0.2))
    for k in range(3): _box(bm, (0.95 + rng.uniform(-0.1, 0.1), -0.2 + k * 0.03, 0.92 + k * 0.015), (0.34, 0.26, 0.012), PA, rng.uniform(-0.4, 0.4))
    _candle(bm, 0.45, 0.35, 0.92, 0.16); _candle(bm, -1.15, 0.3, 0.92, 0.1)
    return _done("ab_desk", bm)


def make_shelf(seed):
    rng = random.Random(seed); bm = bmesh.new()
    for x in (-1.6, -0.53, 0.53, 1.6): _box(bm, (x, 0, 1.08), (0.09, 0.6, 2.16), WD)
    _box(bm, (0, 0.28, 1.08), (3.2, 0.05, 2.1), PL)
    for z in (0.12, 0.66, 1.2, 1.74, 2.18): _box(bm, (0, 0, z), (3.3, 0.62, 0.06), PL)
    for z in (0.15, 0.69, 1.23, 1.77):
        x = -1.5
        while x < 1.5:
            k = rng.random(); w = rng.uniform(0.07, 0.13)
            if k < 0.62: _box(bm, (x, -0.04, z + 0.17), (w * 0.85, 0.36, rng.uniform(0.26, 0.36)), rng.choice((CL, PA, WD)), 0)
            elif k < 0.75: _box(bm, (x + 0.1, -0.05, z + 0.06), (0.3, 0.24, 0.1), RS, rng.uniform(-0.3, 0.3)); w = 0.32
            elif k < 0.82: _urn(bm, rng, x + 0.1, -0.02, z, 0.62); w = 0.26
            x += w
    return _done("ab_shelf", bm)


def make_lectern(seed):
    rng = random.Random(seed); bm = bmesh.new()
    _tube(bm, [(0, 0.55), (0.14, 0.55)], ST, 8); _tube(bm, [(0.14, 0.2), (1.0, 0.16)], ST, 8); _tube(bm, [(0.5, 0.24), (0.58, 0.24)], AL, 8)
    C._box(bm, (0, 0, 1.1), (0.86, 0.6, 0.08), Matrix.Rotation(0.35, 4, "X"), WD, 0.01)
    for s in (-1, 1): C._box(bm, (s * 0.17, -0.02, 1.17), (0.33, 0.44, 0.04), Matrix.Rotation(0.35, 4, "X") @ Matrix.Rotation(s * 0.1, 4, "Y"), PA)
    _candle(bm, 0.5, 0.1, 0.14, 0.2); _candle(bm, -0.46, 0.05, 0.14, 0.12)
    return _done("ab_lectern", bm)


def make_beacon(seed):
    """꺼진 큰 등불(너비 5.6m 기준): 계단식 고리 받침 위 결정 심지 + 기운 합금 고리 둘 + 늑골 넷. 받침에 재가 쌓임."""
    bm = bmesh.new()
    for r, z in ((2.8, 0.0), (2.25, 0.3), (1.7, 0.6)): _tube(bm, [(z, r), (z + 0.3, r - 0.04)], ST, 24)
    _hoop(bm, 2.28, 2.36, 0.3, 0.36, AL, 12); _tube(bm, [(0.9, 1.3), (1.0, 0.8), (1.04, 0.1)], AS, 14)
    _tube(bm, [(0.95, 0.42), (1.5, 0.72), (2.7, 0.58), (3.4, 0.1)], LC, 7)
    for k in range(4):
        a = math.tau * k / 4 + math.pi / 4; d = Vector((math.cos(a), math.sin(a), 0))
        C._beam(bm, d * 1.6 + UP * 0.9, d * 1.75 + UP * 2.4, 0.16, 0.16, AL); C._beam(bm, d * 1.75 + UP * 2.4, d * 0.9 + UP * 3.9, 0.14, 0.14, AL)
    for r, tilt, z in ((1.62, 0.32, 2.2), (1.25, -0.4, 2.45)):
        before = set(bm.verts); _hoop(bm, r - 0.11, r + 0.05, -0.07, 0.07, AL, 10); m = Matrix.Translation((0, 0, z)) @ Matrix.Rotation(tilt, 4, "X")
        for v in bm.verts:
            if v not in before: v.co = m @ v.co
    _hoop(bm, 0.75, 1.0, 3.82, 3.95, AL, 8)
    for k in range(12):
        a = math.tau * k / 12; d = Vector((math.cos(a), math.sin(a), 0)); T._strip(bm, d * 2.3 + UP * 0.605, d * 1.8 + UP * 0.605, UP, 0.07, CI if k % 3 else CD)
    return _done("ab_beacon", bm)


def make_hearth(seed):
    """식은 부엌 화덕(4.5m): 돌 화구 셋 + 합금 후드 + 매단 솥 + 재."""
    rng = random.Random(seed); bm = bmesh.new()
    for x in (-2.1, -0.72, 0.72, 2.1): _box(bm, (x, 0, 0.5), (0.32, 1.6, 1.0), ST, 0, 0.03)
    _box(bm, (0, 0.72, 0.9), (4.5, 0.2, 1.8), ST, 0, 0.02); _box(bm, (0, 0, 0.06), (4.6, 1.75, 0.12), ST); _box(bm, (0, 0.05, 1.06), (4.6, 1.7, 0.14), ST, 0, 0.03)
    for x in (-1.41, 0, 1.41): _box(bm, (x, 0.1, 0.13), (1.0, 1.2, 0.04), DK); _tube(bm, [(0.13, 0.42), (0.2, 0.26), (0.25, 0.04)], AS, 10, (x, -0.1))
    K2._loft(bm, [[Vector((sx * 1.7, y, 1.55)) for sx, y in ((-1, -0.65), (1, -0.65), (1, 0.8), (-1, 0.8))], [Vector((sx * 0.6, y, 2.4)) for sx, y in ((-1, 0.0), (1, 0.0), (1, 0.8), (-1, 0.8))]], AL)
    _box(bm, (0, -0.66, 1.56), (3.5, 0.08, 0.12), AL)
    for x, r in ((-1.3, 0.3), (0.2, 0.24), (1.4, 0.34)): _tube(bm, [(1.13, r * 0.6), (1.25, r), (1.5, r * 0.95), (1.52, r * 1.05)], IR, 12, (x, -0.1))
    return _done("ab_hearth", bm)


def make_lamppost(seed):
    """순례자 등 기둥(2.9m): 팔각 돌 밑동 + 굽은 합금 목 + 꺼진 룬 등. 목에 순례자 끈."""
    bm = bmesh.new()
    _tube(bm, [(0, 0.42), (0.2, 0.42)], ST, 8); _tube(bm, [(0.2, 0.28), (1.0, 0.2)], ST, 8); _tube(bm, [(0.92, 0.25), (1.04, 0.25)], AL, 8)
    pts = [Vector((0, 0, 1.0)), Vector((0, 0.02, 2.3)), Vector((0, -0.12, 2.75)), Vector((0, -0.42, 2.85))]
    for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.09, 0.09, AL)
    C._lantern(bm, Vector((0, -0.42, 2.38)), AL, LC, 1.25)
    for k, z in enumerate((1.5, 1.62, 1.74)): _tube(bm, [(z, 0.085), (z + 0.07, 0.085)], CL, 7)
    C._beam(bm, (0.06, -0.06, 1.55), (0.12, -0.1, 1.2), 0.05, 0.02, CL)
    return _done("ab_lamppost", bm)


def make_mill(seed):
    """룬 맷돌(지름 4.4m): 홈 파인 밑돌 + 세워 도는 윗돌 + 끌대. 홈에 룬 줄이 말라 있다."""
    bm = bmesh.new()
    _tube(bm, [(0, 2.2), (0.5, 2.2)], ST, 24); _tube(bm, [(0.5, 1.9), (0.62, 1.9)], RS, 24); _hoop(bm, 2.0, 2.2, 0.5, 0.72, ST, 12); _hoop(bm, 2.16, 2.24, 0.2, 0.32, AL, 12)
    for k in range(10):
        a = math.tau * k / 10; d = Vector((math.cos(a), math.sin(a), 0)); T._strip(bm, d * 0.4 + UP * 0.62, d * 1.8 + UP * 0.62, UP, 0.05, CD)
    _tube(bm, [(0.5, 0.22), (2.0, 0.18)], WD, 8)
    before = set(bm.verts); _tube(bm, [(-0.22, 0.86), (0.22, 0.86)], ST, 22); _tube(bm, [(-0.26, 0.3), (0.26, 0.3)], AL, 10)
    m = Matrix.Translation((1.15, 0, 1.48)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    for v in bm.verts:
        if v not in before: v.co = m @ v.co
    C._beam(bm, (0, 0, 1.48), (3.0, 0, 1.48), 0.13, 0.13, WD); C._beam(bm, (3.0, -0.5, 1.48), (3.0, 0.5, 1.48), 0.1, 0.1, WD)
    _tube(bm, [(0.62, 0.7), (0.72, 0.4), (0.76, 0.02)], AS, 12, (-0.9, 0.4))
    return _done("ab_mill", bm)


def make_slab(seed):
    """깎다 만 룬 돌판(3.2m): 굄목 위 비스듬한 판, 반쯤 새긴 룬, 쐐기 자국."""
    rng = random.Random(seed); bm = bmesh.new()
    for x in (-1.0, 1.0): _box(bm, (x, 0, 0.2), (0.3, 1.5, 0.4), WD, rng.uniform(-0.05, 0.05))
    rot = Matrix.Rotation(0.08, 4, "X"); C._box(bm, (0, 0, 0.72), (3.2, 1.55, 0.62), rot, ST, 0.06)
    for k, x in enumerate((-1.05, -0.2, 0.65)): K2._glyph(bm, Matrix.Translation((x, 0, 1.045)) @ rot, 0.6 if k < 2 else 0.4, rng, CI if k == 0 else CD)
    for k in range(7): _box(bm, (-1.4 + k * 0.46, -0.8, 0.72), (0.08, 0.06, 0.34), DK)
    for k in range(6): K2._rock(bm, rng, Vector((rng.uniform(-1.7, 1.7), rng.choice((-1, 1)) * rng.uniform(0.9, 1.1), 0.08)), Vector((0.3, 0.25, 0.18)), RS)
    _box(bm, (1.2, 0.3, 1.06), (0.34, 0.07, 0.06), IR, 0.7)
    return _done("ab_slab", bm)


def make_niche(seed):
    """회랑 벽감 등(1.5m): 벽에 기댄 돌 받침 + 합금 테 + 다 탄 초들."""
    rng = random.Random(seed); bm = bmesh.new()
    _box(bm, (0, 0.05, 0.4), (0.62, 0.42, 0.8), ST, 0, 0.03); _box(bm, (0, 0.02, 0.84), (0.78, 0.54, 0.1), ST, 0, 0.02); _box(bm, (0, 0.24, 1.25), (0.6, 0.08, 0.76), DK)
    for s in (-1, 1): _box(bm, (s * 0.34, 0.2, 1.25), (0.08, 0.16, 0.8), AL)
    _box(bm, (0, 0.18, 1.68), (0.84, 0.24, 0.1), AL)
    for x, h, lit in ((-0.2, 0.12, 0), (-0.05, 0.24, 1), (0.1, 0.16, 1), (0.22, 0.07, 0)): _candle(bm, x, rng.uniform(-0.08, 0.05), 0.89, h, bool(lit))
    return _done("ab_niche", bm)


def makers(ruins_kit, camp_kit, camp_kit2, runetech_kit) -> dict:
    global R, C, K2, T
    R, C, K2, T = ruins_kit, camp_kit, camp_kit2, runetech_kit
    for name in MATS:
        if name not in R.M:
            R.M[name] = R._flat_mat(name, {"abbey_stone": (0.2, 0.2, 0.21, 1), "abbey_alloy": (0.5, 0.5, 0.47, 1), "urn_clay": (0.42, 0.36, 0.31, 1)}.get(name, (0.4, 0.38, 0.35, 1)), 0.0, 0.9)
    fs = [make_tower, make_pillar, make_table, make_partition, make_bed, make_urns, make_urnrack, make_desk, make_shelf, make_lectern, make_beacon,
          make_hearth, make_lamppost, make_mill, make_slab, make_niche]
    out = {"ab_" + f.__name__[5:]: (lambda f=f, i=i: f(700 + i)) for i, f in enumerate(fs)}
    out["ab_lamptower"] = out.pop("ab_tower")
    return out
