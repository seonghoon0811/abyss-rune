"""하늬재 망명 성채 모델(g1.3.208) — ruins_kit.py가 불러 makers()에 더한다.

무너진 나라의 옛 성채를 물려받아 고쳐 쓰는 나라: 계단식으로 물린 검은 돌 고리 담 + 합금 늑골 + 구리판으로 때운 자리 + 룬 등불.
시대 양식 기준서 v1: 네모 성탑·톱니 성가퀴·뾰족 지붕·문장 깃발은 쓰지 않는다(담 위는 이어진 난간, 탑은 둥근 계단식).
  hd_wall(담 8m) · hd_bastion(둥근 보루) · hd_gate(성문) · hd_beacon(큰 등탑, 꺼짐) · hd_row_a·b(두 층 살림집 줄) ·
  hd_seat(여왕의 자리와 빈 구리 심지 틀) · hd_wallmap(흩어진 백성의 지도) · hd_lampbed(등불 밭 이랑) · hd_copper(구리 세공대) · hd_register(이름책과 곡식 저울)
좌표: Blender Z 위, 바닥 가운데 원점, 앞(성 안쪽) = -y(게임 +z), 긴 축 = x."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector

R = C = K2 = T = A = None
UP = Vector((0, 0, 1))
ST, BK, AL, CU, WD, PL, IR, GW, DK, CL, GG, FL, DI, PA, LC, LP, HD = range(17)
MATS = ["abbey_stone", "abbey_black", "abbey_alloy", "copper_patch", "ruin_wood", "plank", "iron_dark", "window_glow", "rune_crack", "abbey_cloth",
        "abbey_gold", "candle_flame", "ruin_dirt", "parchment", "lamp_crystal", "lime_plaster", "hide"]


def _done(name, bm): return C._finish(name, bm, MATS, 0.6)
def _box(bm, c, s, mat, a=0.0, bevel=0.0): C._box(bm, c, s, Matrix.Rotation(a, 4, "Z"), mat, bevel)
def _tube(bm, prof, mat, n=24, at=(0, 0)): A._tube(bm, prof, mat, n, at)
def _hoop(bm, r0, r1, z0, z1, mat, n=12, at=(0, 0)): A._hoop(bm, r0, r1, z0, z1, mat, n, at)
def _pol(a, r, z=0.0): return Vector((math.cos(a) * r, math.sin(a) * r, z))


def _courses(bm, rng, x0, x1, y0, y1, z0, z1, mat, h=0.62, ln=1.5):
    """줄눈이 어긋난 큰 돌 줄로 쌓은 덩어리(x0~x1, y0~y1 두께 그대로)."""
    n = max(1, round((z1 - z0) / h)); h = (z1 - z0) / n
    for i in range(n):
        x = x0
        first = True
        while x < x1 - 0.02:
            w = ln * rng.uniform(0.75, 1.25) * (0.5 if first and i % 2 else 1.0); first = False
            if x1 - (x + w) < 0.45: w = x1 - x
            o = rng.uniform(-0.035, 0.035)
            _box(bm, (x + w / 2, (y0 + y1) / 2 + o, z0 + h * (i + 0.5)), (w - 0.025, y1 - y0, h - 0.02), mat, 0, 0.03)
            x += w


def _drum(bm, rng, r, z0, z1, mat, n=14, thick=0.7, h=0.62, taper=0.0, skip=None):
    """둥근 돌 줄. skip(각, z) → 그 돌을 뺀다(문·창 자리)."""
    m = max(1, round((z1 - z0) / h)); h = (z1 - z0) / m
    for i in range(m):
        rr = r - taper * i / m
        for k in range(n):
            a = math.tau * (k + 0.5 * (i % 2)) / n
            if skip and skip(a + math.pi / n, z0 + h * (i + 0.5)): continue
            K2._ann_slab(bm, rr - thick, rr + rng.uniform(-0.03, 0.03), a + 0.006, a + math.tau / n - 0.006, z0 + h * i, z0 + h * (i + 1) - 0.02, mat, 0.04, 2)


def _patch(bm, rng, c, w, h, face=-1):
    """구리로 때운 자리: 겹친 판 두세 장 + 못. face = 바라보는 쪽(-1 앞, 1 뒤)."""
    x, y, z = c
    for k in range(3):
        ww, hh = w * rng.uniform(0.5, 0.75), h * rng.uniform(0.5, 0.7)
        px, pz = x + (k - 1) * w * 0.26, z + rng.uniform(-0.16, 0.16) * h
        _box(bm, (px, y + face * (0.03 + k * 0.022), pz), (ww, 0.03, hh), CU)
        for sx in (-1, 1):
            for sz in (-1, 1): _box(bm, (px + sx * (ww / 2 - 0.07), y + face * (0.055 + k * 0.022), pz + sz * (hh / 2 - 0.07)), (0.05, 0.03, 0.05), IR)


def _lamp(bm, at, s=1.0):
    """담·벽에 매단 룬 등(쇠 우리 속 불빛)."""
    x, y, z = at
    _box(bm, (x, y + 0.2 * s, z + 0.34 * s), (0.06, 0.5 * s, 0.06), IR)
    _tube(bm, [(z - 0.2 * s, 0.08 * s), (z - 0.12 * s, 0.13 * s), (z + 0.12 * s, 0.13 * s), (z + 0.2 * s, 0.07 * s)], GW, 6, (x, y))
    for zz in (z - 0.23 * s, z + 0.2 * s): _tube(bm, [(zz, 0.17 * s), (zz + 0.05 * s, 0.15 * s)], IR, 8, (x, y))


def make_wall(seed):
    """담 한 칸(8m, 높이 6.6m): 안쪽으로 세 번 물린 계단 단면 + 늑골 둘 + 걷는 길 + 바깥으로 이어진 난간."""
    rng = random.Random(seed); bm = bmesh.new()
    _courses(bm, rng, -4.05, 4.05, -1.75, 1.6, 0.0, 1.5, BK, 0.75, 2.1)
    _courses(bm, rng, -4.05, 4.05, -1.3, 1.5, 1.5, 3.9, ST, 0.6, 1.5)
    _courses(bm, rng, -4.05, 4.05, -0.9, 1.4, 3.9, 5.6, ST, 0.57, 1.4)
    _box(bm, (0, 0.2, 5.68), (8.1, 2.6, 0.16), BK, 0, 0.03)                    # 걷는 길
    _courses(bm, rng, -4.05, 4.05, 1.02, 1.5, 5.76, 6.5, ST, 0.74, 2.0)
    _box(bm, (0, 1.26, 6.55), (8.1, 0.62, 0.12), AL, 0, 0.02)
    for y, z in ((-1.52, 1.53), (-1.1, 3.93)): _box(bm, (0, y, z), (8.1, 0.5, 0.1), AL, 0, 0.015)   # 물린 단의 합금 갓
    for x in (-2.7, 2.7):                                                       # 늑골(단면을 타고 오른다)
        pts = [Vector((x, -2.35, 0)), Vector((x, -1.98, 1.7)), Vector((x, -1.5, 4.05)), Vector((x, -1.0, 5.9)), Vector((x, 0.2, 6.15))]
        for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.36, 0.34, AL)
        pts = [Vector((x, 2.2, 0)), Vector((x, 1.75, 4.0)), Vector((x, 1.6, 6.5))]
        for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.36, 0.34, AL)
        _box(bm, (x, -2.2, 0.3), (0.8, 0.9, 0.6), BK, 0, 0.04)
    _patch(bm, rng, (rng.uniform(-1.0, 1.0), -1.34, 2.8), 1.9, 1.4)
    _patch(bm, rng, (rng.uniform(-1.5, 1.5), 1.55, 3.2), 2.2, 1.6, 1)
    _lamp(bm, (0.0, -1.35, 4.7), 1.5)
    return _done("hd_wall", bm)


def make_bastion(seed):
    """둥근 보루(높이 9.5m): 네 번 물린 원통 + 늑골 여섯 + 이어진 난간 + 가운데 불 그릇."""
    rng = random.Random(seed); bm = bmesh.new()
    _drum(bm, rng, 4.7, 0, 1.5, BK, 14, 1.2, 0.75); _drum(bm, rng, 4.25, 1.5, 4.5, ST, 14, 1.0, 0.6); _drum(bm, rng, 3.8, 4.5, 7.5, ST, 13, 1.0, 0.6)
    _tube(bm, [(0, 3.4), (7.4, 2.9)], DK, 18); _tube(bm, [(7.5, 4.15), (7.8, 4.15)], BK, 28)
    for z, r in ((1.5, 4.75), (4.5, 4.3)): _hoop(bm, r - 0.55, r, z, z + 0.1, AL, 14)
    _drum(bm, rng, 4.05, 7.8, 8.7, ST, 12, 0.45, 0.9); _hoop(bm, 3.5, 4.15, 8.7, 8.84, AL, 14)
    for k in range(6):
        a = math.tau * (k + 0.5) / 6
        pts = [_pol(a, 5.3), _pol(a, 4.85, 1.7), _pol(a, 4.35, 4.7), _pol(a, 4.1, 8.0), _pol(a, 4.25, 9.3)]
        for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.38, 0.36, AL)
    _tube(bm, [(7.8, 0.5), (8.5, 0.4), (8.9, 1.25), (9.15, 1.4), (9.16, 1.2), (8.98, 1.0)], IR, 14); _tube(bm, [(8.98, 1.05), (9.12, 0.7), (9.3, 0.1)], GW, 9)
    for a in (-math.pi / 2, -math.pi / 2 + 1.05, -math.pi / 2 - 1.05):
        d = _pol(a, 3.86, 5.9); _box(bm, d, (0.55, 0.2, 1.1), GW, a + math.pi / 2); _box(bm, _pol(a, 3.9, 6.55), (0.95, 0.3, 0.2), AL, a + math.pi / 2)
    return _done("hd_bastion", bm)


def make_gate(seed):
    """성문(폭 5.6m, 전체 폭 20m, 높이 12m): 둥근 보루 둘 사이 두꺼운 이맛돌 + 그 위 빈 해 고리 + 옆으로 미끄러져 열린 합금 문짝."""
    rng = random.Random(seed); bm = bmesh.new()
    for s in (-1, 1):
        at = Vector((s * 6.4, 0, 0)); before = set(bm.verts)
        _drum(bm, rng, 3.6, 0, 1.6, BK, 12, 1.0, 0.8); _drum(bm, rng, 3.25, 1.6, 5.4, ST, 12, 0.9, 0.63); _drum(bm, rng, 2.85, 5.4, 8.8, ST, 11, 0.8, 0.62)
        _tube(bm, [(0, 2.7), (8.7, 2.1)], DK, 16); _tube(bm, [(8.8, 3.2), (9.1, 3.2)], BK, 24); _tube(bm, [(9.1, 2.6), (9.5, 2.5)], ST, 24); _tube(bm, [(9.5, 1.9), (9.9, 1.8)], AL, 24)
        for z, r in ((1.6, 3.65), (5.4, 3.3)): _hoop(bm, r - 0.5, r, z, z + 0.1, AL, 12)
        for k in range(6):
            a = math.tau * (k + 0.5) / 6; pts = [_pol(a, 4.1), _pol(a, 3.7, 1.8), _pol(a, 3.3, 5.6), _pol(a, 3.0, 9.0)]
            for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.34, 0.32, AL)
        for a in (-math.pi / 2, math.pi / 2):
            for z in (3.6, 7.2): _box(bm, _pol(a, 3.28 if z < 5 else 2.88, z), (0.5, 0.2, 0.95), GW, 0); _box(bm, _pol(a, 3.34 if z < 5 else 2.94, z + 0.6), (0.9, 0.3, 0.18), AL, 0)
        _patch(bm, rng, (0, -3.35, 2.4), 1.5, 1.2)
        for v in bm.verts:
            if v not in before: v.co += at
        _box(bm, (s * 3.15, -0.2, 2.5), (0.8, 2.6, 5.0), BK, 0, 0.05)                    # 문설주
        _box(bm, (s * 2.55, 0.9, 2.45), (1.0, 0.22, 4.7), AL, 0, 0.02)                   # 열어 둔 문짝 끝
        for z in (1.0, 2.4, 3.8): _box(bm, (s * 2.55, 0.74, z), (0.9, 0.12, 0.2), CU)
        _lamp(bm, (s * 3.15, -1.75, 3.9), 1.9); _lamp(bm, (s * 3.15, 1.3, 3.9), 1.6)
    _courses(bm, rng, -3.7, 3.7, -1.4, 1.2, 5.0, 6.3, BK, 0.65, 2.0); _box(bm, (0, -0.1, 6.4), (7.6, 3.0, 0.2), AL, 0, 0.03)
    _courses(bm, rng, -3.3, 3.3, -0.9, 0.9, 6.5, 7.3, ST, 0.8, 1.7)
    before = set(bm.verts); _hoop(bm, 1.75, 2.15, -0.22, 0.22, AL, 16); _hoop(bm, 1.55, 1.7, -0.1, 0.1, GG, 16)   # 빈 해 고리
    m = Matrix.Translation((0, 0, 9.2)) @ Matrix.Rotation(math.pi / 2, 4, "X")
    for v in bm.verts:
        if v not in before: v.co = m @ v.co
    for s in (-1, 1): C._beam(bm, Vector((s * 2.6, 0, 7.2)), Vector((s * 1.7, 0, 8.2)), 0.3, 0.3, AL)
    return _done("hd_gate", bm)


def make_beacon(seed):
    """하늬재의 큰 등탑(높이 27m): 넓은 계단 단 셋 + 네 번 물린 몸통 + 몸을 감는 바깥 계단 + 구리로 때운 몸 + 꼭대기 빈 심지 틀(꺼짐)."""
    rng = random.Random(seed); bm = bmesh.new()
    for r, z in ((7.4, 0.0), (6.6, 0.4), (5.8, 0.8)): _tube(bm, [(z, r), (z + 0.34, r), (z + 0.4, r - 0.06)], BK if z != 0.4 else ST, 40)
    _hoop(bm, 6.9, 7.05, 0.4, 0.43, GG, 20)
    door = lambda a, z: z < 4.2 and abs((a + math.pi / 2 + math.pi) % math.tau - math.pi) < 0.33
    tiers = [(4.9, 1.2, 6.6, BK), (4.3, 6.6, 12.0, ST), (3.7, 12.0, 17.0, ST), (3.2, 17.0, 20.6, ST)]
    for i, (r, z0, z1, m) in enumerate(tiers):
        _drum(bm, rng, r, z0, z1, m, 16 - i, 0.8, 0.68, 0.15, door if i == 0 else None); _hoop(bm, r - 1.0, r + 0.32, z1 - 0.14, z1 + 0.12, AL, 16)
    _tube(bm, [(1.2, 4.1), (20.6, 2.4)], DK, 20)
    for k in range(8):                                          # 늑골
        a = math.tau * (k + 0.5) / 8; pts = [_pol(a, 6.2, 1.2), _pol(a, 5.4, 3.4), _pol(a, 4.75, 9.0), _pol(a, 4.1, 15.0), _pol(a, 3.55, 20.6), _pol(a, 3.9, 21.6)]
        for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.42, 0.38, AL)
    n = 58                                                      # 바깥으로 감아 오르는 계단
    for k in range(n):
        a = -math.pi / 2 + 0.55 + k * 0.155; z = 1.3 + k * 0.33; r = 5.0 - z * 0.075
        K2._ann_slab(bm, r - 0.35, r + 1.05, a, a + 0.17, z, z + 0.16, ST, 0.015, 2)
        if k % 2 == 0: _box(bm, _pol(a + 0.08, r + 1.0, z + 0.62), (0.07, 0.07, 0.95), AL, a)
    for a, z, r in ((-1.9, 8.6, 4.35), (-1.1, 14.2, 3.72), (-2.3, 4.8, 4.95), (-0.6, 10.2, 4.32)):   # 구리 때움
        before = set(bm.verts); _patch(bm, rng, (0, 0, 0), 2.0, 1.7); m = Matrix.Translation(_pol(a, r, z)) @ Matrix.Rotation(a + math.pi / 2, 4, "Z")
        for v in bm.verts:
            if v not in before: v.co = m @ v.co
    for z, r in ((9.4, 4.32), (15.0, 3.74)): _box(bm, _pol(-math.pi / 2, r, z), (0.5, 0.2, 1.1), GW); _box(bm, _pol(-math.pi / 2, r + 0.06, z + 0.7), (0.9, 0.3, 0.18), AL)
    _box(bm, (0, -4.75, 4.5), (3.4, 0.9, 0.5), AL, 0, 0.03); _box(bm, (0, -4.3, 2.7), (2.5, 0.25, 3.1), DK)
    for s in (-1, 1): _box(bm, (s * 1.45, -4.85, 2.75), (0.45, 0.8, 3.1), AL, 0, 0.03); _lamp(bm, (s * 2.1, -5.3, 3.3), 1.6)
    z = 20.6                                                    # 등불 방: 넓은 그릇 + 구리 심지 틀(비어 있음) + 겹친 고리
    _tube(bm, [(z, 3.3), (z + 0.5, 4.3), (z + 0.9, 4.5)], BK, 32); _hoop(bm, 3.9, 4.6, z + 0.9, z + 1.1, AL, 16); _tube(bm, [(z + 0.9, 3.8), (z + 0.95, 3.7)], DK, 28)
    for k in range(4):
        a = math.tau * k / 4 + 0.4; pts = [_pol(a, 1.6, z + 0.95), _pol(a, 1.25, z + 2.4), _pol(a, 0.55, z + 3.4)]
        for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.16, 0.16, CU)
    _hoop(bm, 0.45, 0.62, z + 3.35, z + 3.5, CU, 8); _tube(bm, [(z + 0.95, 1.1), (z + 1.4, 1.2), (z + 1.45, 0.9)], CU, 14)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8; pts = [_pol(a, 4.2, z + 1.0), _pol(a, 4.4, z + 3.0), _pol(a, 3.3, z + 4.9)]
        for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.22, 0.2, AL)
    _hoop(bm, 3.0, 3.7, z + 4.8, z + 5.05, AL, 16); _hoop(bm, 2.2, 2.65, z + 5.5, z + 5.7, CU, 16)
    for k in range(4): a = math.tau * (k + 0.5) / 4; C._beam(bm, _pol(a, 3.3, z + 5.0), _pol(a, 2.4, z + 5.55), 0.14, 0.14, AL)
    return _done("hd_beacon", bm)


def _row(name, seed, widths):
    """성벽 안 살림집 줄: 아래층 검은 돌, 위층 회벽을 뒤로 물려 앞에 긴 마루 길. 낮은 합금·구리 지붕, 문마다 천과 등불, 굴뚝."""
    rng = random.Random(seed); bm = bmesh.new(); W = sum(widths); x = -W / 2; d0, d1 = -2.6, 2.6
    _box(bm, (0, 0, 0.12), (W + 0.5, d1 - d0 + 0.6, 0.24), BK, 0, 0.03)
    for i, w in enumerate(widths):
        h1 = 2.9; h2 = 5.4 + rng.uniform(-0.15, 0.35); cx = x + w / 2; door = cx + rng.uniform(-0.12, 0.12) * w
        _courses(bm, rng, x + 0.03, door - 0.62, d0, d0 + 0.5, 0.24, h1, ST, 0.53, 1.1); _courses(bm, rng, door + 0.62, x + w - 0.03, d0, d0 + 0.5, 0.24, h1, ST, 0.53, 1.1)
        _box(bm, (cx, 0.25, h1 / 2 + 0.12), (w - 0.05, d1 - d0 - 0.5, h1 - 0.24), DK)
        _courses(bm, rng, x + 0.03, x + w - 0.03, d1 - 0.4, d1, 0.24, h1, ST, 0.66, 1.4)
        _box(bm, (door, d0 + 0.02, 2.46), (1.7, 0.7, 0.24), AL, 0, 0.02)
        col = CL if i % 2 else HD
        for k in range(5): _box(bm, (door - 0.46 + k * 0.23, d0 + 0.3 + (0.05 if k % 2 else 0), 1.42), (0.22, 0.05, 1.85), col)   # 문에 친 천
        _lamp(bm, (door + 0.95, d0 - 0.32, 2.0), 1.1)
        wx = x + (0.2 if door > cx else 0.8) * w; _box(bm, (wx, d0 - 0.01, 1.7), (0.55, 0.1, 0.5), GW); _box(bm, (wx, d0 - 0.05, 2.02), (0.85, 0.2, 0.12), AL)
        _box(bm, (cx, -0.1, h1 + 0.08), (w, d1 - d0 + 0.35, 0.16), PL, 0, 0.02)                       # 위층 바닥 = 앞 마루 길
        y2 = d0 + 1.35
        _box(bm, (cx, (y2 + d1) / 2, (h1 + 0.16 + h2) / 2), (w - 0.06, d1 - y2, h2 - h1 - 0.16), LP, 0, 0.04)
        for sx in (-1, 1): _box(bm, (cx + sx * (w / 2 - 0.12), y2 - 0.03, (h1 + h2) / 2 + 0.05), (0.2, 0.14, h2 - h1 - 0.1), AL)
        _box(bm, (cx - 0.22 * w, y2 - 0.03, h1 + 1.12), (0.85, 0.12, 1.9), WD); lit = rng.random() < 0.65
        _box(bm, (cx + 0.2 * w, y2 - 0.03, h1 + 1.45), (0.6, 0.1, 0.55), GW if lit else DK); _box(bm, (cx + 0.2 * w, y2 - 0.07, h1 + 1.8), (0.9, 0.2, 0.1), AL)
        for k in range(3):                                                                            # 낮은 계단식 지붕(판을 겹쳐 얹음)
            q = k * 0.55; m = [AL, CU, AL][(k + i) % 3] if rng.random() < 0.75 else AL
            _box(bm, (cx, (y2 + d1) / 2, h2 + 0.09 + k * 0.17), (w + 0.12 - q, d1 - y2 + 0.8 - q * 1.5, 0.17), m, 0, 0.03)
        cy = rng.uniform(0.6, 1.6); chx = cx + rng.choice((-1, 1)) * w * 0.26
        _box(bm, (chx, cy, h2 + 0.95), (0.6, 0.6, 1.2), ST, 0, 0.04); _box(bm, (chx, cy, h2 + 1.6), (0.8, 0.8, 0.12), CU)
        x += w
    for k in range(int(W / 1.6) + 1): _box(bm, (-W / 2 + 0.1 + k * (W - 0.2) / int(W / 1.6), d0 + 0.02, 3.55), (0.09, 0.09, 0.95), WD)   # 마루 길 난간
    _box(bm, (0, d0 + 0.02, 4.02), (W, 0.1, 0.09), WD)
    for k in range(5):                                                                                # 난간에 넌 빨래
        px = rng.uniform(-W / 2 + 0.6, W / 2 - 0.6); _box(bm, (px, d0 - 0.05, 3.62), (rng.uniform(0.5, 0.9), 0.04, rng.uniform(0.6, 0.85)), rng.choice((CL, HD, CL)))
    n = 10                                                                                            # 옆 바깥 계단
    for k in range(n): _box(bm, (W / 2 + 0.62, d1 - 0.3 - k * 0.36, 0.24 + (k + 0.5) * 0.29), (1.0, 0.42, 0.14), ST if k < 4 else PL)
    return _done(name, bm)


def make_row_a(seed): return _row("hd_row_a", seed, [4.4, 4.0, 4.6])
def make_row_b(seed): return _row("hd_row_b", seed + 9, [4.2, 4.8])


def make_seat(seed):
    """여왕의 자리: 두 단 돌 위 등받이 없는 넓은 돌 자리 + 뒤에 등탑 모양의 빈 구리 심지 틀(높이 5m). 금장식·문장 없음."""
    bm = bmesh.new()
    _tube(bm, [(0, 3.9), (0.16, 3.9), (0.2, 3.84)], BK, 36); _tube(bm, [(0.2, 3.1), (0.36, 3.1), (0.4, 3.04)], ST, 36); _hoop(bm, 3.35, 3.5, 0.2, 0.225, GG, 18)
    _box(bm, (0, -0.5, 0.65), (1.9, 0.95, 0.5), BK, 0, 0.05); _box(bm, (0, -0.5, 0.94), (1.6, 0.8, 0.08), HD, 0, 0.02)
    for s in (-1, 1): _box(bm, (s * 1.08, -0.45, 0.9), (0.3, 1.0, 1.0), ST, 0, 0.05); _box(bm, (s * 1.08, -0.45, 1.43), (0.36, 1.06, 0.08), AL, 0, 0.02)
    y = 1.35; before = set(bm.verts)
    _tube(bm, [(0.4, 1.35), (0.75, 1.3), (0.8, 1.05), (1.15, 1.0)], ST, 20); _hoop(bm, 0.95, 1.12, 1.15, 1.25, CU, 12)
    for k in range(6):
        a = math.tau * k / 6; pts = [_pol(a, 1.0, 1.2), _pol(a, 0.95, 2.9), _pol(a, 1.25, 3.7), _pol(a, 0.9, 4.7)]
        for p, q in zip(pts, pts[1:]): C._beam(bm, p, q, 0.12, 0.12, CU)
    for r0, r1, z in ((0.85, 1.05, 2.85), (1.12, 1.36, 3.7), (0.8, 1.0, 4.7)): _hoop(bm, r0, r1, z, z + 0.12, CU, 12)
    _tube(bm, [(1.2, 0.35), (1.7, 0.28), (1.75, 0.14)], CU, 12)                                      # 심지 꽂는 자리(비어 있음)
    for v in bm.verts:
        if v not in before: v.co.y += y
    return _done("hd_seat", bm)


def make_wallmap(seed):
    """벽에 세운 큰 가죽 지도(4.4m): 백성이 흩어진 나라마다 못, 못에서 성채로 이은 실."""
    rng = random.Random(seed); bm = bmesh.new()
    for s in (-1, 1): _box(bm, (s * 2.25, 0, 1.75), (0.16, 0.2, 3.5), WD); _box(bm, (s * 2.25, 0, 0.08), (0.4, 1.0, 0.16), WD)
    for z in (0.75, 3.4): _box(bm, (0, 0, z), (4.6, 0.16, 0.14), WD)
    _box(bm, (0, -0.04, 2.08), (4.2, 0.05, 2.45), HD); _box(bm, (0.1, -0.08, 2.1), (3.7, 0.03, 2.1), PA)
    for k in range(9):
        p = Vector((rng.uniform(-1.6, 1.7), -0.105, rng.uniform(1.3, 2.9))); q = p + Vector((rng.uniform(-0.8, 0.8), 0, rng.uniform(-0.4, 0.4)))
        C._beam(bm, p, q, 0.03, 0.02, DK)
    hub = Vector((0.5, -0.14, 1.8)); _box(bm, hub, (0.16, 0.06, 0.16), GG, 0)
    for k in range(13):
        p = Vector((rng.uniform(-1.6, 1.8), -0.14, rng.uniform(1.25, 2.95))); _box(bm, p, (0.055, 0.1, 0.055), CU); C._beam(bm, hub, p, 0.012, 0.012, IR)
    return _done("hd_wallmap", bm)


def make_lampbed(seed):
    """등불 밭 이랑(6m x 2.2m): 돌 테 두른 검은 흙 + 순무 잎 줄 + 구리 반사판을 씌운 밭 등불 둘."""
    rng = random.Random(seed); bm = bmesh.new()
    for y in (-1.1, 1.1): _courses(bm, rng, -3.1, 3.1, y - 0.14, y + 0.14, 0, 0.36, ST, 0.36, 0.9)
    for x in (-3.0, 3.0): _box(bm, (x, 0, 0.18), (0.26, 2.1, 0.36), ST, 0, 0.03)
    _box(bm, (0, 0, 0.14), (5.8, 2.0, 0.28), DI)
    for y in (-0.62, 0.0, 0.62):
        _box(bm, (0, y, 0.3), (5.6, 0.34, 0.12), DI, 0, 0.05)
        for k in range(12):
            x = -2.6 + k * 0.47 + rng.uniform(-0.06, 0.06)
            if rng.random() < 0.12: continue
            _tube(bm, [(0.34, 0.05), (0.42, 0.09), (0.47, 0.03)], LP, 6, (x, y))
            for j in range(4):
                a = math.tau * j / 4 + rng.uniform(-0.4, 0.4); p = Vector((x, y, 0.45)); q = p + Vector((math.cos(a) * 0.17, math.sin(a) * 0.17, rng.uniform(0.1, 0.2))); C._beam(bm, p, q, 0.09, 0.015, LEAF)
    for x in (-1.6, 1.6):
        _box(bm, (x, 1.1, 1.25), (0.1, 0.1, 2.5), IR); C._beam(bm, Vector((x, 1.1, 2.45)), Vector((x, 0.1, 2.6)), 0.07, 0.07, IR)
        _tube(bm, [(2.12, 0.72), (2.34, 0.5), (2.52, 0.14)], CU, 14, (x, 0.05)); _tube(bm, [(1.95, 0.06), (2.05, 0.13), (2.2, 0.12), (2.3, 0.05)], GW, 7, (x, 0.05))
    return _done("hd_lampbed", bm)


def make_copper(seed):
    """구리 세공대(3.4m): 두꺼운 상판, 모루 말뚝, 두드리던 큰 그릇, 뒤 틀에 건 냄비·등갓, 판 묶음."""
    rng = random.Random(seed); bm = bmesh.new()
    _box(bm, (0, 0, 0.86), (3.4, 1.05, 0.12), WD, 0, 0.02)
    for x in (-1.5, 1.5):
        for y in (-0.4, 0.4): _box(bm, (x, y, 0.4), (0.16, 0.16, 0.8), WD)
        _box(bm, (x, 0.62, 1.3), (0.1, 0.1, 2.6), WD)
    _box(bm, (0, 0.62, 2.55), (3.3, 0.1, 0.1), WD); _box(bm, (0, 0.62, 1.9), (3.3, 0.06, 0.06), WD)
    for k in range(6):
        x = -1.3 + k * 0.52; r = rng.uniform(0.17, 0.27); z = 2.2 if k % 2 else 1.55
        _box(bm, (x, 0.58, z + r + 0.14), (0.02, 0.02, 0.32), IR); _tube(bm, [(z - r * 0.6, r * 0.45), (z, r), (z + r * 0.35, r * 0.96), (z + r * 0.36, r * 0.8)], CU, 12, (x, 0.5))
    for x, r in ((-1.0, 0.24), (0.2, 0.34), (1.1, 0.2)): _tube(bm, [(0.92, r * 0.4), (0.92 + r * 0.7, r), (0.93 + r * 0.7, r * 0.88), (0.95 + r * 0.2, r * 0.4)], CU, 14, (x, -0.05))
    _tube(bm, [(0, 0.3), (0.55, 0.27)], WD, 10, (2.35, -0.5)); _box(bm, (2.35, -0.5, 0.68), (0.5, 0.2, 0.26), IR, 0.3, 0.02)
    for k in range(6): _box(bm, (-2.15, -0.1 + k * 0.05, 0.5 + 0.01 * k), (0.75, 0.025, 1.0 - 0.05 * k), CU, rng.uniform(-0.05, 0.05))
    _box(bm, (0.8, -0.36, 0.96), (0.34, 0.05, 0.05), WD, 0.5); _box(bm, (0.95, -0.28, 0.98), (0.1, 0.16, 0.1), IR, 0.5)
    return _done("hd_copper", bm)


def make_register(seed):
    """이름책 상(3.2m): 두 손으로 넘기는 큰 책 + 곡식 저울 + 말 그릇. 옆에 나눠 줄 자루."""
    rng = random.Random(seed); bm = bmesh.new()
    _box(bm, (0, 0, 0.88), (3.2, 1.1, 0.12), ST, 0, 0.03)
    for x in (-1.2, 1.2): _box(bm, (x, 0, 0.41), (0.42, 0.85, 0.82), BK, 0, 0.04)
    C._box(bm, (-0.7, 0.02, 1.08), (1.35, 0.8, 0.07), Matrix.Rotation(0.22, 4, "X"), WD, 0.01)
    for s in (-1, 1):
        m = Matrix.Rotation(0.22, 4, "X") @ Matrix.Rotation(s * -0.07, 4, "Y"); C._box(bm, (-0.7 + s * 0.31, 0.0, 1.19), (0.6, 0.72, 0.12), m, PA, 0.02)
        for k in range(8): C._box(bm, (-0.7 + s * 0.31, 0.27 - k * 0.075, 1.262 + 0.06 - k * 0.0166), (0.44, 0.014, 0.006), m, DK)
    x = 0.85; _tube(bm, [(0.94, 0.2), (1.0, 0.16)], CU, 12, (x, 0.1)); _box(bm, (x, 0.1, 1.4), (0.05, 0.05, 0.85), CU); _box(bm, (x, 0.1, 1.8), (0.95, 0.045, 0.05), CU)
    for s in (-1, 1): _box(bm, (x + s * 0.44, 0.1, 1.58), (0.015, 0.015, 0.42), IR); _tube(bm, [(1.32, 0.08), (1.37, 0.19), (1.375, 0.17)], CU, 12, (x + s * 0.44, 0.1))
    for k in range(3): _box(bm, (0.35 + k * 0.17, -0.38, 0.99), (0.12, 0.12, 0.1 - k * 0.02), CU)
    for px, py, z in ((2.1, 0.1, 0), (2.5, -0.35, 0), (2.6, 0.45, 0), (2.35, 0.05, 0.5)):
        s = rng.uniform(0.9, 1.1); _tube(bm, [(z, 0.26 * s), (z + 0.2, 0.33 * s), (z + 0.42, 0.27 * s), (z + 0.55, 0.1), (z + 0.66, 0.15)], HD, 10, (px, py))
    return _done("hd_register", bm)


def make_lamppost(seed):
    """안뜰 등 기둥(3.6m): 여덟모 돌 받침 + 합금 기둥 + 구리 갓 아래 켜진 룬 등 둘."""
    bm = bmesh.new()
    _tube(bm, [(0, 0.5), (0.3, 0.5), (0.36, 0.4), (0.6, 0.36)], BK, 8); _tube(bm, [(0.6, 0.16), (3.3, 0.11), (3.55, 0.18)], AL, 8); _hoop(bm, 0.12, 0.24, 1.6, 1.7, CU, 8)
    C._beam(bm, Vector((-0.8, 0, 3.32)), Vector((0.8, 0, 3.32)), 0.09, 0.09, IR)
    for x in (-0.7, 0.7):
        _tube(bm, [(2.92, 0.36), (3.08, 0.24), (3.2, 0.06)], CU, 12, (x, 0)); _tube(bm, [(2.62, 0.08), (2.7, 0.14), (2.9, 0.14), (2.98, 0.08)], GW, 7, (x, 0)); _tube(bm, [(2.54, 0.06), (2.62, 0.13)], IR, 7, (x, 0))
    return _done("hd_lamppost", bm)


LEAF = 17


def make_drill(seed):
    """창 익히는 짚 기둥: 돌 굄에 세운 기둥을 짚과 가죽으로 감고 밧줄로 조였다. 허리 높이가 헐었다."""
    rng = random.Random(seed); bm = bmesh.new()
    for k in range(6):
        a = math.tau * k / 6 + 0.2; p = _pol(a, 0.27, 0.09)
        _box(bm, p, (0.26, 0.2, 0.18), ST, a, 0.04)
    _tube(bm, [(0.0, 0.09), (1.0, 0.085), (1.86, 0.075)], WD, 8)
    _tube(bm, [(0.5, 0.13), (0.62, 0.21), (0.95, 0.2), (1.08, 0.17), (1.24, 0.21), (1.5, 0.2), (1.64, 0.12)], HD, 11)
    for z, r in ((0.6, 0.215), (0.84, 0.22), (1.08, 0.185), (1.3, 0.22), (1.52, 0.2)): _hoop(bm, r - 0.02, r + 0.018, z, z + 0.045, WD, 11)
    for k in range(26):                                        # 삐져나온 짚
        a = rng.uniform(0, math.tau); z = rng.choice((0.56, 1.05, 1.1, 1.6)) + rng.uniform(-0.05, 0.05)
        _box(bm, _pol(a, 0.23, z), (0.16, 0.014, 0.014), PL, a + rng.uniform(-0.5, 0.5))
    return _done("hd_drill", bm)


def makers(ruins_kit, camp_kit, camp_kit2, runetech_kit, abbey_kit) -> dict:
    global R, C, K2, T, A
    R, C, K2, T, A = ruins_kit, camp_kit, camp_kit2, runetech_kit, abbey_kit
    if "leaf_dull" not in MATS: MATS.append("leaf_dull")
    for name in MATS:
        if name not in R.M:
            R.M[name] = R._flat_mat(name, {"copper_patch": (0.45, 0.25, 0.16, 1), "leaf_dull": (0.2, 0.26, 0.14, 1)}.get(name, (0.5, 0.48, 0.44, 1)), 0.0, 0.9)
    fs = [make_wall, make_bastion, make_gate, make_beacon, make_row_a, make_row_b, make_seat, make_wallmap, make_lampbed, make_copper, make_register, make_lamppost, make_drill]
    return {"hd_" + f.__name__[5:]: (lambda f=f, i=i: f(820 + i)) for i, f in enumerate(fs)}
