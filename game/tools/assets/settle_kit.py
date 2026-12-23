"""거점 마을 물건(g1.3.202) — ruins_kit.py가 불러 makers()에 더한다. 늦불 마을 = 재벽돌로 짓는 사람들.
  st_kiln(재벽돌 가마: 겹겹이 쌓은 둥근 가마 + 불 드는 아궁이 + 바람 구멍 + 옆에 식히는 벽돌) · st_brickrow(말리는 벽돌 줄).
g1.3.207 곳마다 다른 한가운데(성훈 님 12-22 「어딜 가든 통나무에 사람들이 앉아 있다」): 모여 앉는 통나무 대신 그곳 사람이 하는 일의 물건.
  st_ringseat(잿불 야영지: 무너진 고리 돌을 뉘어 앉는 자리) · st_oilstand(늦불: 기름 나눔대) · st_maptable(하늬재: 상자 위 지도) ·
  st_windbreak(하늬재: 바람막이 가죽 벽) · st_stove(하늬재: 연기 없는 작은 화덕) · st_longtable(들밑: 문짝 밥상) ·
  st_sorter(광부: 광석 고르는 대) · st_transit·st_stakes(측량대: 룬 측량 기구·줄 친 말뚝) · st_wares(상단: 펼친 좌판).
12-23 일하는 사람의 짐: st_handcart(손수레) · st_pallet(짐 받침) · load_sack·load_hay(어깨에 메는 자루·마른풀 단) · st_pail(물동이) · st_trough(물통).
좌표: Blender Z 위, 바닥 가운데 원점, 앞(아궁이) = -y(게임 +z)."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector

R = C = K2 = None
BR, DK, IR, AP, WD, AL = range(6)
MATS = ["ash_brick", "rune_crack", "iron_dark", "ash_pile", "ruin_wood", "alloy_plate"]


def _box(bm, c, s, mat, a=0.0, bevel=0.0): C._box(bm, c, s, Matrix.Rotation(a, 4, "Z"), mat, bevel)


def _tube(bm, prof, mat, n=20, at=(0, 0)):
    K2._loft(bm, [[Vector((math.cos(math.tau * k / n) * r + at[0], math.sin(math.tau * k / n) * r + at[1], z)) for k in range(n)] for z, r in prof], mat, True, True)


def _brick(bm, rng, x, y, z, a):
    _box(bm, (x, y, z + 0.075), (0.34, 0.17, 0.15), BR, a + rng.uniform(-0.05, 0.05), 0.012)


def make_kiln(seed):
    rng = random.Random(seed); bm = bmesh.new()
    n, z, row = 18, 0.0, 0
    prof = lambda h: 1.62 if h < 0.9 else 1.62 * math.sqrt(max(0.05, 1 - ((h - 0.9) / 1.75) ** 2))
    while z < 2.3:                                            # 벽돌 줄: 줄마다 반 장씩 어긋남, 위로 갈수록 오므라듦
        r = prof(z + 0.1)
        for k in range(n):
            a = math.tau * (k + 0.5 * (row % 2)) / n
            front = abs((a + math.pi / 2 + math.pi) % math.tau - math.pi)
            if (z < 0.85 and front < 0.36) or (1.25 < z < 1.45 and k % 5 == 0): continue   # 아궁이 · 바람 구멍
            K2._ann_slab(bm, max(0.1, r - 0.4), r + rng.uniform(-0.025, 0.025), a + 0.012, a + math.tau / n - 0.012, z, z + 0.185, BR, 0.02, 2)
        z += 0.2; row += 1
    _tube(bm, [(0.02, 1.3), (1.2, 1.25), (2.2, 0.5)], DK)
    _tube(bm, [(2.25, 0.5), (2.75, 0.4), (2.8, 0.46), (2.9, 0.44)], BR, 12)   # 굴뚝 목
    for s in (-1, 1): _box(bm, (s * 0.68, -1.72, 0.48), (0.3, 0.42, 0.96), BR, 0, 0.02)
    _box(bm, (0, -1.72, 1.05), (1.75, 0.46, 0.2), AL, 0, 0.02)
    _tube(bm, [(0.0, 0.75), (0.08, 0.5), (0.13, 0.05)], AP, 12, (0.1, -2.1))
    _box(bm, (0.98, -1.85, 0.42), (0.62, 0.05, 0.8), IR, 1.2)                 # 열어 둔 쇠문
    for i in range(3):                                        # 옆에 식히는 벽돌 더미
        for j in range(4 - i):
            for q in range(2): _brick(bm, rng, 1.95 + q * 0.38, 0.55 - (j + i * 0.5) * 0.2, i * 0.155, 0)
    return C._finish("st_kiln", bm, MATS, 0.7)


def make_brickrow(seed):
    """널 위에 세워 말리는 벽돌(2.4m)."""
    rng = random.Random(seed); bm = bmesh.new()
    for y in (-0.3, 0.3): _box(bm, (0, y, 0.04), (2.4, 0.16, 0.08), WD)
    for i in range(9):
        for j in range(2):
            if rng.random() < 0.08: continue
            _box(bm, (-1.05 + i * 0.262, -0.25 + j * 0.5, 0.25), (0.13, 0.34, 0.33), BR, rng.uniform(-0.07, 0.07), 0.012)
    for i in range(3): _brick(bm, rng, -0.8 + i * 0.7, 0.0, 0.415, rng.uniform(-0.2, 0.2) + 1.57)
    return C._finish("st_brickrow", bm, MATS, 0.7)


# ------------------------------------------------------------------ g1.3.207 곳마다 다른 한가운데
def _jar(bm, x, y, z, r, h, mat):
    """목이 좁은 단지(바닥 가운데 x, y, z)."""
    _tube(bm, [(z, r * 0.7), (z + h * 0.3, r), (z + h * 0.65, r * 0.92), (z + h * 0.82, r * 0.45), (z + h, r * 0.5)], mat, 12, (x, y))


def _bowl(bm, x, y, z, r, mat):
    _tube(bm, [(z, r * 0.5), (z + r * 0.55, r), (z + r * 0.56, r * 0.86), (z + r * 0.3, r * 0.6)], mat, 10, (x, y))


def _sheet(bm, rows, mat, back, thick=0.015):
    """격자 점 rows로 만든 천(앞뒤 두 겹). 앞 = 첫 줄에서 법선이 -y 쪽."""
    for off, m, out in ((0.0, mat, Vector((0, -1, 0.25))), (thick, back, Vector((0, 1, -0.25)))):
        v = [[bm.verts.new(p + Vector((0, off, 0))) for p in row] for row in rows]
        for a, b in zip(v, v[1:]):
            for i in range(len(a) - 1):
                R._face_out(bm, [a[i], a[i + 1], b[i + 1], b[i]], out, m).tag = True


def make_ringseat(seed):
    """무너진 고리의 돌 토막 셋이 활꼴로 누운 자리(가운데 = +y 2.0m 앞의 불). 앉는 높이 0.5m."""
    rng = random.Random(seed); bm = bmesh.new()
    ST, AL, FA, HD = range(4)
    mid = -math.pi / 2
    for a0, a1, top in ((-0.52, -0.19, 0.5), (-0.17, 0.2, 0.52), (0.23, 0.5, 0.46)):
        before = set(bm.verts)
        K2._ann_slab(bm, 1.72, 2.28, mid + a0, mid + a1, 0.0, top, ST, 0.05, 5)
        K2._ann_slab(bm, 1.9, 1.98, mid + a0 + 0.02, mid + a1 - 0.02, top - 0.01, top + 0.012, AL, 0.004, 5)
        K2._ann_slab(bm, 1.7, 1.715, mid + a0 + 0.05, mid + a1 - 0.05, 0.2, 0.26, FA, 0.002, 5)
        tilt = Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "X") @ Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Y")
        for v in bm.verts:
            if v not in before:
                v.co = tilt @ v.co + Vector((0, 2.0, 0))
    before = set(bm.verts)
    K2._ann_slab(bm, 1.7, 2.32, mid - 0.13, mid + 0.14, 0.52, 0.55, HD, 0.01, 4)     # 깔아 둔 가죽(돌은 차다)
    for v in bm.verts:
        if v not in before:
            v.co.y += 2.0
    return C._finish("st_ringseat", bm, ["rt_stone", "alloy_worn", "rune_faint", "hide"], 0.6)


def make_oilstand(seed):
    """기름 나눔대(3.0m): 재벽돌 대 위 합금 기름통 셋(꼭지·받침 그릇), 뒤에 심지 다발을 건 틀, 앞에 줄 서서 놓고 간 빈 단지."""
    rng = random.Random(seed); bm = bmesh.new()
    BR_, AL, IR_, WD_, RP, PA, GL, DK_ = range(8)
    for row in range(5):
        for k in range(9):
            x = -1.36 + k * 0.34 + (0.17 if row % 2 else 0.0)
            if x > 1.45: continue
            for y in (-0.26, 0.0, 0.26): _box(bm, (x, y, 0.08 + row * 0.16), (0.325, 0.245, 0.15), BR_, rng.uniform(-0.02, 0.02), 0.012)
    _box(bm, (0, 0, 0.84), (3.1, 0.92, 0.07), AL, 0, 0.015)
    for x in (-1.0, 0.0, 1.0):                                  # 누운 기름통
        rings = R._lathe(bm, [(-0.42, 0.24), (-0.36, 0.3), (-0.1, 0.31), (0.1, 0.31), (0.36, 0.3), (0.42, 0.24)], 16, 1, 1, AL)
        rot = Matrix.Translation((x, 0.05, 1.24)) @ Matrix.Rotation(math.pi / 2, 4, "X")
        for ring in rings:
            for v in ring: v.co = rot @ v.co
        for y in (-0.2, 0.3): _box(bm, (x, y, 0.95), (0.6, 0.08, 0.16), WD_, 0, 0.01)
        _box(bm, (x, -0.42, 1.08), (0.05, 0.16, 0.05), IR_); _box(bm, (x, -0.46, 1.15), (0.14, 0.03, 0.03), IR_)
        _bowl(bm, x, -0.38, 0.88, 0.11, IR_)
        _box(bm, (x, -0.385, 1.3), (0.05, 0.012, 0.2 + 0.08 * x), GL)      # 남은 기름을 보는 눈금 유리
    for x in (-1.5, 1.5): _box(bm, (x, 0.5, 1.05), (0.08, 0.08, 2.1), WD_)
    _box(bm, (0, 0.5, 2.06), (3.2, 0.07, 0.07), WD_)
    for k in range(11):                                         # 말리는 심지 다발
        x = -1.35 + k * 0.27; h = rng.uniform(0.34, 0.52)
        _box(bm, (x, 0.5, 2.02 - h / 2), (0.05, 0.05, h), PA if k % 3 else RP, rng.uniform(-0.3, 0.3))
    for x, y, r in ((-1.2, -0.85, 0.15), (-0.8, -0.95, 0.12), (0.55, -0.9, 0.14), (1.95, 0.1, 0.17), (1.9, -0.35, 0.13)):
        _jar(bm, x, y, 0, r, r * 2.5, BR_ if r > 0.13 else DK_)
    return C._finish("st_oilstand", bm, ["ash_brick", "alloy_plate", "iron_dark", "ruin_wood", "tent_rope", "parchment", "window_glow", "rune_crack"], 0.7)


def make_maptable(seed):
    """짐 상자 둘에 널을 걸치고 편 지도(1.9 × 1.15m): 돌로 눌러 둔 가죽 지도, 길을 따라 꽂은 작은 깃, 접힌 등."""
    rng = random.Random(seed); bm = bmesh.new()
    WD_, PL, PA, HD, IR_, BL, RK, GL = range(8)
    for x in (-0.62, 0.62):
        _box(bm, (x, 0, 0.36), (0.5, 0.85, 0.72), WD_, rng.uniform(-0.06, 0.06), 0.02)
        for z in (0.12, 0.6): _box(bm, (x, 0, z), (0.54, 0.89, 0.06), IR_, 0, 0.005)
    for k in range(5): _box(bm, (rng.uniform(-0.04, 0.04), -0.46 + k * 0.23, 0.76), (1.9, 0.215, 0.05), PL, 0, 0.008)
    _box(bm, (0.02, 0.0, 0.793), (1.55, 0.95, 0.012), HD, 0.05)
    _box(bm, (0.0, 0.0, 0.802), (1.42, 0.84, 0.01), PA, 0.05)
    pts = [(-0.6, -0.25), (-0.35, -0.05), (-0.1, -0.12), (0.15, 0.12), (0.45, 0.2), (0.6, 0.05)]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        _box(bm, ((x0 + x1) / 2, (y0 + y1) / 2, 0.809), (math.hypot(x1 - x0, y1 - y0), 0.018, 0.004), IR_, math.atan2(y1 - y0, x1 - x0))
    for x, y in pts[1::2] + [(-0.45, 0.25), (0.3, -0.25)]:      # 꽂아 둔 표시 깃
        _box(bm, (x, y, 0.89), (0.012, 0.012, 0.17), IR_); _box(bm, (x + 0.045, y, 0.95), (0.09, 0.008, 0.055), BL)
    for x, y in ((-0.66, 0.36), (0.68, 0.34), (-0.62, -0.38), (0.66, -0.36)): R._rock(bm, rng, Vector((x, y, 0.83)), Vector((0.12, 0.1, 0.07)), Matrix())
    for i, y in enumerate((0.1, 0.24)): R._tube_line(bm, [Vector((1.02, y - 0.5, 0.06 + i * 0.05)), Vector((1.1, y + 0.45, 0.06 + i * 0.05))], [0.05, 0.05], 8, PA)
    C._lantern(bm, Vector((0.78, 0.12, 0.79)), IR_, GL, 0.6)
    return C._finish("st_maptable", bm, ["ruin_wood", "plank", "parchment", "hide", "iron_dark", "banner_cloth", "rubble_stone", "window_glow"], 0.7)


def make_windbreak(seed):
    """바람막이(5.2m): 휜 줄로 세운 장대 여섯에 가죽과 천을 이어 걸고 밧줄로 당김. 바람은 +y에서, 사람은 -y 안쪽에."""
    rng = random.Random(seed); bm = bmesh.new()
    WD_, HD, IN, CL, RP = range(5)
    n = 5
    at = lambda t: Vector((2.6 * math.sin(t * 0.62) / math.sin(0.62), -1.15 * (t * t), 0))
    for k in range(n + 1):
        p = at(-1 + 2 * k / n); h = 1.95 + rng.uniform(-0.1, 0.14)
        C._beam(bm, (p.x, p.y + 0.12, 0), (p.x * 1.01, p.y - 0.04, h), 0.075, 0.075, WD_)
        R._rod(bm, Vector((p.x, p.y, h - 0.1)), Vector((p.x * 1.12, p.y + 1.15, 0.04)), 0.02, RP)
        _box(bm, (p.x * 1.12, p.y + 1.15, 0.1), (0.05, 0.05, 0.26), WD_, 0.4)
    for k in range(n):
        rows = []
        for j in range(6):
            u = j / 5; row = []
            for i in range(7):
                s = i / 6; p = at(-1 + 2 * (k + s) / n)
                belly = 0.2 * math.sin(math.pi * s) * math.sin(math.pi * min(1, u * 1.1))     # 바람을 안아 안쪽으로 부푼 배
                sag = 0.13 * math.sin(math.pi * s) * (1 - u)
                row.append(Vector((p.x, p.y - belly, 1.82 - sag - u * (1.72 - sag))))
            rows.append(row)
        _sheet(bm, rows, (HD, CL, HD, HD, CL)[k], IN)
    return C._finish("st_windbreak", bm, ["ruin_wood", "hide", "tent_inner", "banner_cloth", "tent_rope"], 0.7)


def make_stove(seed):
    """접어서 들고 다니는 합금 화덕(0.6m): 다리 셋, 막힌 불통, 굽은 연통, 위에 납작한 솥."""
    bm = bmesh.new()
    AL, IR_, EM, DK_ = range(4)
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        C._beam(bm, (0.34 * math.cos(a), 0.34 * math.sin(a), 0), (0.2 * math.cos(a), 0.2 * math.sin(a), 0.3), 0.04, 0.04, IR_)
    _tube(bm, [(0.24, 0.2), (0.28, 0.27), (0.56, 0.27), (0.6, 0.22)], AL, 14)
    for k in range(4): _box(bm, (-0.12 + k * 0.08, -0.262, 0.4), (0.03, 0.03, 0.14), EM)
    R._tube_line(bm, [Vector((0.2, 0.1, 0.5)), Vector((0.42, 0.2, 0.62)), Vector((0.44, 0.22, 1.25)), Vector((0.62, 0.3, 1.34))], [0.05] * 4, 8, IR_)
    _tube(bm, [(0.6, 0.18), (0.66, 0.25), (0.82, 0.26), (0.83, 0.23), (0.76, 0.21)], IR_, 14)
    _tube(bm, [(0.77, 0.215), (0.775, 0.02)], DK_, 14)
    return C._finish("st_stove", bm, ["alloy_plate", "iron_dark", "ember_bed", "ash_pile"], 0.7)


def make_longtable(seed):
    """문짝 둘을 이어 벽돌에 괸 낮은 밥상(3.6 × 1.05m, 높이 0.42m): 빛 버섯을 심은 단지 셋, 그릇, 광주리, 둘레에 깔개 여섯."""
    rng = random.Random(seed); bm = bmesh.new()
    PL, IR_, BR_, TL, HD, CL, PA = range(7)
    for x in (-1.5, -0.3, 0.3, 1.5):
        for y in (-0.36, 0.36):
            for z in (0.08, 0.24): _box(bm, (x, y, z), (0.34, 0.18, 0.15), BR_, rng.uniform(-0.1, 0.1), 0.012)
    for sx, a in ((-0.9, 0.012), (0.92, -0.02)):                # 떼어 온 문짝: 널 다섯 + 쇠 띠 + 고리
        for k in range(5): _box(bm, (sx, -0.42 + k * 0.21, 0.36), (1.76, 0.2, 0.06), PL, a, 0.008)
        for x in (-0.62, 0.62): _box(bm, (sx + x, 0, 0.395), (0.09, 1.04, 0.014), IR_, a)
    _tube(bm, [(0.39, 0.09), (0.41, 0.09), (0.41, 0.06), (0.39, 0.06)], IR_, 12, (0.22, 0.3))
    for x in (-1.2, 0.05, 1.25):                                # 빛 버섯을 심은 단지
        _jar(bm, x, rng.uniform(-0.1, 0.1), 0.39, 0.12, 0.2, BR_)
        for k in range(5):
            a = math.tau * k / 5; h = rng.uniform(0.6, 0.76); r = rng.uniform(0.045, 0.075)
            px, py = x + 0.07 * math.cos(a), 0.07 * math.sin(a)
            _box(bm, (px, py, (0.55 + h) / 2), (0.018, 0.018, h - 0.55), PA)
            _tube(bm, [(h, r), (h + r * 0.5, r * 0.8), (h + r * 0.9, r * 0.2)], TL, 8, (px, py))
    for x, y in ((-1.5, -0.32), (-0.75, 0.33), (-0.6, -0.3), (0.55, -0.34), (0.7, 0.3), (1.55, 0.3)): _bowl(bm, x, y, 0.39, rng.uniform(0.09, 0.12), BR_ if x < 0 else IR_)
    _tube(bm, [(0.39, 0.16), (0.52, 0.21), (0.53, 0.19), (0.45, 0.16)], PA, 12, (-0.3, 0.05))
    for k in range(6):
        _box(bm, (-1.15 + (k % 3) * 1.15, -0.95 if k < 3 else 0.95, 0.025), (0.7, 0.55, 0.05), (HD, CL)[k % 2], rng.uniform(-0.2, 0.2), 0.015)
    return C._finish("st_longtable", bm, ["plank", "iron_dark", "ash_brick", "crystal_teal", "hide", "tent_cloth", "parchment"], 0.7)


def make_sorter(seed):
    """광석 고르는 대(3.4m): 위 깔때기에 부으면 기운 쇠창살을 타고 내려와 갈린다 — 잔돌은 밑 통으로, 빛나는 조각은 앞 받침에."""
    rng = random.Random(seed); bm = bmesh.new()
    WD_, IR_, RK, GL, PL, RP = range(6)
    top, low = Vector((-1.1, 0, 1.75)), Vector((1.15, 0, 0.7))
    for y in (-0.5, 0.5):
        C._beam(bm, top + Vector((0, y, 0)), low + Vector((0, y, 0)), 0.08, 0.26, PL)
        for x, z in ((-1.05, 1.72), (0.0, 1.22), (1.05, 0.74)): C._beam(bm, (x, y * 1.35, 0), (x, y, z), 0.1, 0.1, WD_)
        C._beam(bm, (-1.05, y * 1.2, 0.35), (1.05, y * 1.2, 0.35), 0.07, 0.07, WD_)
    for k in range(11):                                         # 창살
        y = -0.44 + k * 0.088
        C._beam(bm, (top.x + 0.25, y, top.z - 0.14), (low.x, y, low.z + 0.0), 0.03, 0.03, IR_)
    for s in (-1, 1):                                           # 깔때기
        C._beam(bm, (-1.45, s * 0.62, 2.0), (-0.75, s * 0.62, 1.78), 0.05, 0.42, PL)
    _box(bm, (-1.45, 0, 1.92), (0.06, 1.2, 0.5), PL)
    _box(bm, (1.55, 0, 0.5), (0.85, 1.25, 0.06), PL)
    for y in (-0.62, 0.62): _box(bm, (1.55, y, 0.6), (0.85, 0.05, 0.2), PL)
    _box(bm, (1.98, 0, 0.58), (0.05, 1.25, 0.16), PL)
    for x in (1.25, 1.85):
        for y in (-0.5, 0.5): _box(bm, (x, y, 0.24), (0.09, 0.09, 0.48), WD_)
    def lump(x, y, z, s, m):
        before = set(bm.faces)
        R._rock(bm, rng, Vector((x, y, z)), Vector((s, s * rng.uniform(0.7, 1.1), s * 0.8)), Matrix.Rotation(rng.uniform(0, 6.3), 4, "Z"))
        for f in bm.faces:
            if f not in before: f.material_index = m
    for _ in range(16): lump(rng.uniform(-1.35, -0.85), rng.uniform(-0.42, 0.42), rng.uniform(1.8, 2.02), rng.uniform(0.16, 0.26), RK)
    for _ in range(9):
        t = rng.random(); lump(-0.8 + t * 1.8, rng.uniform(-0.4, 0.4), 1.68 - t * 0.83, rng.uniform(0.09, 0.16), RK)
    for _ in range(12): lump(rng.uniform(1.25, 1.85), rng.uniform(-0.5, 0.5), 0.58, rng.uniform(0.1, 0.17), GL)
    for _ in range(22): lump(rng.gauss(0.0, 0.42), rng.gauss(0, 0.2), rng.uniform(0.05, 0.25), rng.uniform(0.1, 0.2), RK)
    return C._finish("st_sorter", bm, ["ruin_wood", "iron_dark", "rubble_stone", "crystal_teal", "plank", "tent_rope"], 0.7)


def make_transit(seed):
    """등탑령 룬 측량 기구(1.75m): 세 다리, 눈금 고리 둘을 겹친 합금 몸통, 가운데 겨눔 관과 빛나는 룬 추."""
    bm = bmesh.new()
    AL, IR_, GL, WD_, RP = range(5)
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 6
        C._beam(bm, (0.6 * math.cos(a), 0.6 * math.sin(a), 0), (0.07 * math.cos(a), 0.07 * math.sin(a), 1.18), 0.055, 0.055, WD_)
        _box(bm, (0.6 * math.cos(a), 0.6 * math.sin(a), 0.03), (0.1, 0.1, 0.06), IR_, a)
    _tube(bm, [(1.14, 0.1), (1.18, 0.17), (1.23, 0.17), (1.25, 0.06)], AL, 16)
    K2._ann_slab(bm, 0.27, 0.33, 0, math.tau * 0.4999, 1.25, 1.275, AL, 0.004, 14); K2._ann_slab(bm, 0.27, 0.33, math.pi, math.tau * 0.9999, 1.25, 1.275, AL, 0.004, 14)
    for k in range(24):
        a = math.tau * k / 24; _box(bm, (0.3 * math.cos(a), 0.3 * math.sin(a), 1.279), (0.045 if k % 6 == 0 else 0.025, 0.008, 0.006), GL if k % 6 == 0 else IR_, a)
    n = 28                                                      # 선 고리(고도 눈금)
    ring = [Vector((0.3 * math.cos(math.tau * k / n), 0, 1.56 + 0.3 * math.sin(math.tau * k / n))) for k in range(n + 1)]
    for p, q in zip(ring, ring[1:]): R._rod(bm, p, q, 0.032, AL)
    R._tube_line(bm, [Vector((-0.42, -0.03, 1.5)), Vector((0.0, -0.03, 1.56)), Vector((0.44, -0.03, 1.62))], [0.045, 0.038, 0.055], 10, IR_)
    _tube(bm, [(1.5, 0.01), (1.56, 0.055), (1.62, 0.01)], GL, 6)
    R._rod(bm, Vector((0, 0, 1.12)), Vector((0, 0, 0.42)), 0.01, RP); _tube(bm, [(0.26, 0.004), (0.36, 0.045), (0.42, 0.012)], GL, 6)
    return C._finish("st_transit", bm, ["alloy_plate", "iron_dark", "rune_faint", "ruin_wood", "tent_rope"], 0.7)


def make_stakes(seed):
    """줄을 띄운 측량 말뚝(4.5m, 다섯): 번호 천과 붉은 듯 바랜 띠."""
    rng = random.Random(seed); bm = bmesh.new()
    WD_, RP, PA, AL = range(4)
    pts = []
    for k in range(5):
        x, y, h = -2.2 + k * 1.1, rng.uniform(-0.03, 0.03), rng.uniform(0.82, 0.95)
        _box(bm, (x, y, h / 2), (0.055, 0.055, h), WD_, rng.uniform(-0.3, 0.3)); _box(bm, (x, y, h + 0.02), (0.075, 0.075, 0.05), AL)
        _box(bm, (x + 0.08, y, h - 0.2), (0.15, 0.01, 0.13), PA, rng.uniform(-0.4, 0.4)); pts.append(Vector((x, y, h - 0.08)))
    for a, b in zip(pts, pts[1:]):
        m = (a + b) / 2 - Vector((0, 0, 0.04)); R._rod(bm, a, m, 0.013, RP); R._rod(bm, m, b, 0.013, RP)
    return C._finish("st_stakes", bm, ["ruin_wood", "tent_rope", "parchment", "alloy_plate"], 0.7)


def make_wares(seed):
    """바람길 상단 좌판(3.0 × 1.9m): 땅에 편 짠 깔개 위로 천 두루마리·솥·단지·소금 자루·접시저울·새장 등."""
    rng = random.Random(seed); bm = bmesh.new()
    CL, HD, PA, IR_, BR_, AL, WD_, GL = range(8)
    _box(bm, (0, 0, 0.012), (3.0, 1.9, 0.024), CL, 0, 0.006)
    for x in (-1.3, -1.1, 1.1, 1.3): _box(bm, (x, 0, 0.026), (0.07, 1.88, 0.006), PA)
    for y in (-0.93, 0.93):
        for k in range(24): _box(bm, (-1.44 + k * 0.125, y * 1.04, 0.012), (0.025, 0.09, 0.012), PA)
    for i, (x, z) in enumerate(((-1.15, 0.11), (-0.92, 0.11), (-0.69, 0.11), (-1.03, 0.3), (-0.8, 0.3))):    # 천 두루마리
        R._tube_line(bm, [Vector((x, -0.1, z)), Vector((x + rng.uniform(-0.03, 0.03), 0.78, z))], [0.105, 0.1], 10, (HD, PA, CL)[i % 3])
    for x, r in ((-0.2, 0.24), (0.32, 0.2), (0.74, 0.16)):      # 크기대로 늘어놓은 솥
        _tube(bm, [(0.03, r * 0.6), (0.03 + r * 0.5, r), (0.03 + r * 1.1, r * 0.95), (0.03 + r * 1.12, r * 0.85), (0.03 + r * 0.6, r * 0.8)], IR_, 14, (x, 0.5))
    for k in range(7): _jar(bm, -0.35 + k * 0.2, -0.05 + 0.1 * (k % 2), 0.025, 0.07, rng.uniform(0.17, 0.26), (BR_, AL)[k % 2])
    _box(bm, (1.18, -0.3, 0.05), (0.34, 0.2, 0.05), WD_); _box(bm, (1.18, -0.3, 0.33), (0.025, 0.025, 0.55), AL); _box(bm, (1.18, -0.3, 0.6), (0.62, 0.025, 0.025), AL)
    for s in (-1, 1):                                           # 접시저울
        for q in (-0.07, 0.07): R._rod(bm, Vector((1.18 + s * 0.3, -0.3, 0.59)), Vector((1.18 + s * 0.3 + q, -0.3, 0.28 + s * 0.03)), 0.008, IR_)
        _tube(bm, [(0.25 + s * 0.03, 0.05), (0.28 + s * 0.03, 0.12), (0.285 + s * 0.03, 0.1)], AL, 12, (1.18 + s * 0.3, -0.3))
    for k in range(5): _box(bm, (-1.1 + k * 0.26, -0.62, 0.05), (0.2, 0.3 - 0.03 * k, 0.05), (AL, WD_)[k % 2], rng.uniform(-0.2, 0.2), 0.01)
    C._lantern(bm, Vector((1.3, 0.55, 0.03)), IR_, GL, 1.0)
    return C._finish("st_wares", bm, ["banner_cloth", "hide", "parchment", "iron_dark", "ash_brick", "alloy_plate", "ruin_wood", "window_glow"], 0.7)


def make_handcart(seed):
    """짐 싣는 손수레(짐칸 2.1 × 1.0m, 바닥 0.8m, 끌채 = -x): 바퀴 둘, 앞뒤 버팀 다리, 낮은 옆널. 사람이 옆에서 짐을 얹으므로 옆널은 한 뼘."""
    rng = random.Random(seed); bm = bmesh.new()
    WD_, PL, IR_, RP = range(4)
    for k in range(7):                                          # 짐칸 널: 틈과 높이가 조금씩 다름
        _box(bm, (-0.9 + k * 0.3, rng.uniform(-0.02, 0.02), 0.775 + rng.uniform(-0.006, 0.006)), (0.285, 1.0, 0.045), PL, rng.uniform(-0.01, 0.01), 0.006)
    for y in (-0.42, 0.42):
        C._beam(bm, (1.08, y, 0.72), (-1.1, y, 0.72), 0.08, 0.08, WD_)
        C._beam(bm, (-1.05, y, 0.72), (-2.15, y * 0.72, 0.52), 0.065, 0.065, WD_)
        _box(bm, (0, y * 1.18, 0.86), (2.1, 0.035, 0.13), PL, rng.uniform(-0.006, 0.006), 0.006)
        for x in (-0.95, 0.0, 0.95): _box(bm, (x, y * 1.24, 0.83), (0.05, 0.03, 0.22), IR_)
    for x in (-1.04, 1.04): _box(bm, (x, 0, 0.86), (0.035, 1.0, 0.13), PL, 0, 0.006)
    C._beam(bm, (-2.05, -0.36, 0.54), (-2.05, 0.36, 0.54), 0.05, 0.05, WD_)
    _box(bm, (0.1, 0, 0.34), (0.09, 0.9, 0.09), WD_)
    for y in (-0.42, 0.42):                                     # 바퀴는 짐칸 밑(옆에서 짐을 얹을 때 걸리지 않게)
        _box(bm, (0.1, y * 0.8, 0.54), (0.12, 0.07, 0.36), WD_)
        C._wheel(bm, Vector((0.1, y, 0.34)), 0.34, WD_, IR_)
    for y in (-0.36, 0.36): _box(bm, (-0.92, y, 0.35), (0.06, 0.06, 0.72), WD_, 0.1)
    R._tube_line(bm, [Vector((0.75, -0.55, 0.88)), Vector((0.85, -0.58, 0.7)), Vector((1.0, -0.56, 0.86))], [0.014] * 3, 5, RP)
    return C._finish("st_handcart", bm, ["ruin_wood", "plank", "iron_dark", "tent_rope"], 0.7)


def make_pallet(seed):
    """짐 받침(2.1 × 0.6m, 높이 0.34m): 각목 셋 위에 널."""
    rng = random.Random(seed); bm = bmesh.new()
    for x in (-0.85, 0.0, 0.85): _box(bm, (x, 0, 0.145), (0.16, 0.56, 0.29), 0, rng.uniform(-0.05, 0.05), 0.012)
    for k in range(4): _box(bm, (rng.uniform(-0.03, 0.03), -0.225 + k * 0.15, 0.315), (2.1, 0.138, 0.045), 1, rng.uniform(-0.008, 0.008), 0.006)
    return C._finish("st_pallet", bm, ["ruin_wood", "plank"], 0.7)


def make_load_sack(seed):
    """어깨에 메는 자루 하나(길이 0.78m, 누운 채 원점 = 가운데, 긴 쪽 = x): 가운데가 처지고 한쪽 목을 끈으로 묶음."""
    rng = random.Random(seed); bm = bmesh.new()
    prof = [(-0.34, 0.03), (-0.325, 0.11), (-0.27, 0.165), (-0.12, 0.185), (0.06, 0.18), (0.2, 0.145), (0.28, 0.075), (0.31, 0.05), (0.35, 0.075), (0.39, 0.095)]
    turn = Matrix.Rotation(math.pi / 2, 4, "Y")
    for pr, mat in ((prof, 0), ([(0.292, 0.072), (0.322, 0.068)], 1)):
        before = set(bm.verts)
        R._lathe(bm, pr, 14, 1.0, 1.0, mat, cap_top=True, fold=lambda t, z: 0.016 * math.sin(t * 3 + z * 9) + 0.009 * math.sin(t * 7 - z * 14))
        for v in (v for v in bm.verts if v not in before):
            v.co = turn @ v.co
            v.co.z = v.co.z * 0.9 if v.co.z > 0 else v.co.z * 0.8
            v.co.z -= 0.035 * (v.co.x / 0.39) ** 2              # 양끝이 처짐
    return C._finish("load_sack", bm, ["sack_linen", "tent_rope"], 1.4)


def make_load_hay(seed):
    """어깨에 메는 마른풀 단(길이 1.15m, 원점 = 가운데, 긴 쪽 = x): 두 군데를 끈으로 조여 양끝이 퍼진다."""
    rng = random.Random(seed); bm = bmesh.new()
    for k in range(120):
        a, r = rng.uniform(0, math.tau), 0.155 * math.sqrt(rng.random())
        pts = []
        for x in (-0.56, -0.24, 0.0, 0.24, 0.56):
            wide = 1.0 if abs(x) == 0.24 else (1.14 if x == 0 else rng.uniform(1.25, 1.75))
            j = rng.uniform(-0.05, 0.05) if abs(x) > 0.5 else 0.0
            pts.append(Vector((x + j, math.cos(a) * r * wide + rng.uniform(-0.01, 0.01), math.sin(a) * r * wide * 0.92 + rng.uniform(-0.01, 0.01) - (0.03 if abs(x) > 0.5 else 0))))
        R._tube_line(bm, pts, [0.006, 0.013, 0.013, 0.013, 0.004], 3, 0)
    before = set(bm.verts)
    R._lathe(bm, [(-0.45, 0.06), (-0.24, 0.13), (0.0, 0.15), (0.24, 0.13), (0.45, 0.06)], 10, 1, 1, 0)
    for x in (-0.24, 0.24): R._lathe(bm, [(x - 0.02, 0.172), (x + 0.02, 0.172)], 12, 1, 1, 1)
    turn = Matrix.Rotation(math.pi / 2, 4, "Y")
    for v in (v for v in bm.verts if v not in before): v.co = turn @ v.co
    return C._finish("load_hay", bm, ["hay_dry", "tent_rope"], 1.4)


def make_pail(seed):
    """물동이(원점 = 손잡이 꼭대기, 아래로 0.5m): 널쪽을 쇠테로 조인 통, 안에 물."""
    bm = bmesh.new()
    WD_, IR_, WT, DK_ = range(4)
    n = 12
    for k in range(n):
        a = math.tau * k / n
        C._box(bm, (math.cos(a) * 0.145, math.sin(a) * 0.145, -0.345), (0.076, 0.02, 0.31), Matrix.Rotation(a + math.pi / 2, 4, "Z") @ Matrix.Rotation(-0.07, 4, "X"), WD_)
    _tube(bm, [(-0.49, 0.13), (-0.475, 0.13)], WD_, n)
    for z, r in ((-0.44, 0.15), (-0.25, 0.166)): K2._ann_slab(bm, r - 0.012, r, 0, math.tau * 0.4999, z, z + 0.028, IR_, 0.001, 8); K2._ann_slab(bm, r - 0.012, r, math.pi, math.tau * 0.9999, z, z + 0.028, IR_, 0.001, 8)
    _tube(bm, [(-0.262, 0.138), (-0.256, 0.138)], WT, n)
    R._tube_line(bm, [Vector((0, math.cos(math.pi * k / 8) * 0.155, -0.2 + math.sin(math.pi * k / 8) * 0.2)) for k in range(9)], [0.008] * 9, 5, IR_)
    return C._finish("st_pail", bm, ["ruin_wood", "iron_dark", "pail_water", "rune_crack"], 1.2)


def make_trough(seed):
    """마을 물통(1.5 × 0.62m, 높이 0.56m): 널로 짠 긴 통에 물이 찰랑."""
    rng = random.Random(seed); bm = bmesh.new()
    WD_, PL, IR_, WT = range(4)
    for x in (-0.55, 0.55): _box(bm, (x, 0, 0.06), (0.14, 0.72, 0.12), WD_, 0, 0.01)
    _box(bm, (0, 0, 0.15), (1.5, 0.6, 0.05), PL)
    for y in (-0.29, 0.29):
        for z in (0.26, 0.4, 0.5): _box(bm, (rng.uniform(-0.01, 0.01), y, z), (1.5, 0.045, 0.135 if z < 0.45 else 0.07), PL, 0, 0.006)
    for x in (-0.73, 0.73): _box(bm, (x, 0, 0.345), (0.045, 0.6, 0.38), PL, 0, 0.006)
    for x in (-0.5, 0.5):
        for y in (-0.32, 0.32): _box(bm, (x, y, 0.34), (0.05, 0.015, 0.42), IR_)
    _box(bm, (0, 0, 0.47), (1.42, 0.54, 0.01), WT)
    return C._finish("st_trough", bm, ["ruin_wood", "plank", "iron_dark", "pail_water"], 0.7)


def makers(ruins_kit, camp_kit, camp_kit2) -> dict:
    global R, C, K2
    R, C, K2 = ruins_kit, camp_kit, camp_kit2
    for name in MATS + ["sack_linen", "hay_dry", "pail_water"]:
        if name not in R.M:
            R.M[name] = R._flat_mat(name, (0.45, 0.42, 0.38, 1), 0.0, 0.9)
    return {"st_kiln": lambda: make_kiln(811), "st_brickrow": lambda: make_brickrow(812),
            "st_ringseat": lambda: make_ringseat(820), "st_oilstand": lambda: make_oilstand(821), "st_maptable": lambda: make_maptable(822),
            "st_windbreak": lambda: make_windbreak(823), "st_stove": lambda: make_stove(824), "st_longtable": lambda: make_longtable(825),
            "st_sorter": lambda: make_sorter(826), "st_transit": lambda: make_transit(827), "st_stakes": lambda: make_stakes(828),
            "st_wares": lambda: make_wares(829),
            "st_handcart": lambda: make_handcart(830), "st_pallet": lambda: make_pallet(831), "load_sack": lambda: make_load_sack(832),
            "load_hay": lambda: make_load_hay(833), "st_pail": lambda: make_pail(834), "st_trough": lambda: make_trough(835)}
