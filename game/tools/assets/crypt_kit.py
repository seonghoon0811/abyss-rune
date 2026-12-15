"""묘역 던전 꾸밈 조각 — ruins_kit.py가 불러 같은 방식(Blender, 재질 이름만)으로 짓는다.

세계관: 심연 위 첫 층 「묘소」는 고대 왕국이 무너진 뒤 지상 사람들이 죽은 이를 묻던 묘역. 룬이 다 꺼져 무덤이 내려앉고
벽은 무너져 흙이 쏟아져 들어왔다(성훈 님 12-16: 던전에도 무너진 벽·흙더미). 해는 없고 빛은 촛불·룬뿐.
- grave_slab: 기운 묘비(높이 약 1m) — 윗머리가 깨진 판석 + 받침돌 + 앞면에 새긴 룬 줄 + 금
- grave_mound: 흙 봉분(1.9 × 0.9m) — 길쭉한 흙무더기 + 머리맡 작은 돌
- crypt_candles: 촛불 무리 — 받침돌 위 굵기·높이가 다른 초 7개 + 흘러내린 촛농 + 불꽃 끝(빛나는 재질, 촛불 빛 #ffcf7a)
- sarcophagus: 돌널(2.1 × 0.86m) — 몸통 + 비스듬히 밀린 뚜껑 + 깨진 모서리 + 룬 띠
- broken_column: 부러진 돌기둥 — 받침 + 들쭉날쭉 부러진 기둥(1.7m) + 옆에 쓰러진 기둥 토막 둘
- dirt_heap: 벽이 무너져 쏟아진 큰 흙더미(3.2 × 2.2m, 높이 1.5m) + 박힌 돌
- wall_slump: 벽에서 떨어져 기운 벽 덩어리(돌을 쌓은 판, 2.6m) + 밑동 흙
- ledger_stone: 바닥에 박힌 묘석(0.9 × 1.9m) — 깨진 모서리 + 새긴 테두리·룬·비문 + 금(g1.3.5)
- crypt_stair: 묘소 안 첫 방의 내려온 계단(g1.3.14) — 양옆 쌓은 돌벽 사이로 계단이 뒤 위 어둠 속 문으로 올라감 + 문 위 룬 상인방 + 아래 쇠 등 기둥 둘(들판 입구와 같은 모양)
- great_pillar: 무너진 대회랑 가운데 납골 기둥(지름 약 5.5m, g1.3.12) — 팔각 두 단 받침 + 북 돌 넷을 쌓은 굵은 기둥(위는
  부러짐) + 두 줄 납골 감실(어두운 안 + 돌 테, 아랫줄 몇 칸에 촛불·윗줄에 유골 단지)
재질: ruins_kit.MATS 이름(게임 EnvKit.MATS가 질감·빛으로 바꿈). 앞 = -y, 바닥 가운데 = 원점.
"""
from __future__ import annotations

import math
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
from mathutils import Matrix, Vector  # noqa: E402

R = None   # ruins_kit 모듈
C = None   # camp_kit 모듈(돌덩이·쌓은 벽 도구)
I = Matrix.Identity(4)


def _cyl(bm, c: Vector, r0: float, r1: float, h: float, sides: int, mat: int, jag: float = 0.0, rng=None) -> None:
    """세운 원기둥(아래 r0 → 위 r1). jag > 0이면 윗면 꼭짓점 높이를 들쭉날쭉(부러진 기둥)."""
    bot, top = [], []
    for s in range(sides):
        a = math.tau * s / sides
        bot.append(bm.verts.new((c.x + math.cos(a) * r0, c.y + math.sin(a) * r0, c.z)))
        dz = -rng.uniform(0.0, jag) if jag > 0 and rng is not None else 0.0
        top.append(bm.verts.new((c.x + math.cos(a) * r1, c.y + math.sin(a) * r1, c.z + h + dz)))
    for s in range(sides):
        f = bm.faces.new((bot[s], bot[(s + 1) % sides], top[(s + 1) % sides], top[s]))
        f.material_index = mat
    f = bm.faces.new(list(reversed(bot)))
    f.material_index = mat
    f = bm.faces.new(top)
    f.material_index = mat


def make_grave_slab(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    tilt = Matrix.Rotation(-0.14, 4, "X") @ Matrix.Rotation(0.06, 4, "Y")
    # 받침돌(반쯤 묻힘)
    C._blk(bm, rng, (0, 0.02, 0.06), (0.78, 0.36, 0.22), I, 0)
    # 판석: 아래는 네모, 위는 깨져 비스듬
    w, t, h = 0.58, 0.14, 0.98
    cut = rng.uniform(0.12, 0.22)
    pts = [(-w / 2, 0.0), (w / 2, 0.0), (w / 2, h - cut), (w * 0.12, h), (-w / 2, h - cut * 0.35)]
    front, back = [], []
    for x, z in pts:
        front.append(bm.verts.new(tilt @ Vector((x, -t / 2, z + 0.12))))
        back.append(bm.verts.new(tilt @ Vector((x, t / 2, z + 0.12))))
    n = len(pts)
    bm.faces.new(front[::-1]).material_index = 0
    bm.faces.new(back).material_index = 0
    for k in range(n):
        f = bm.faces.new((front[k], front[(k + 1) % n], back[(k + 1) % n], back[k]))
        f.material_index = 0
    # 앞면 룬 줄(살짝 튀어나온 어두운 획 — 게임에서 새긴 홈처럼 보임)
    y = -t / 2 - 0.006
    strokes = [((-0.16, 0.62), (0.16, 0.62)), ((0.0, 0.5), (0.0, 0.8)), ((-0.12, 0.42), (0.1, 0.32)),
               ((-0.18, 0.24), (0.18, 0.24))]
    for (x0, z0), (x1, z1) in strokes:
        mid = Vector(((x0 + x1) / 2, y, (z0 + z1) / 2 + 0.12))
        ln = math.hypot(x1 - x0, z1 - z0)
        rot = tilt @ Matrix.Rotation(-math.atan2(z1 - z0, x1 - x0), 4, "Y")
        before = set(bm.faces)
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(tilt @ mid) @ rot @ Matrix.Diagonal((ln, 0.012, 0.035, 1)))
        for f in bm.faces:
            if f not in before:
                f.material_index = 1
    # 금(위에서 아래로 한 줄)
    before = set(bm.faces)
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(tilt @ Vector((0.17, y - 0.002, 0.78))) @ tilt
                          @ Matrix.Rotation(0.5, 4, "Y") @ Matrix.Diagonal((0.24, 0.01, 0.012, 1)))
    for f in bm.faces:
        if f not in before:
            f.material_index = 2
    return C._finish("grave_slab", bm, ["statue_stone", "rune_glyph", "rune_crack"], 0.5)


def make_grave_mound(seed: int):
    o = R.make_rubble("grave_mound", 1.0, 0.46, 0.42, 4, seed)
    return o


def make_candles(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 받침돌은 낮고 작게(g1.3.5: 멀리서 '검은 주사위'로 보이던 것 → 초가 주인공)
    C._blk(bm, rng, (0, 0, 0.05), (0.56, 0.44, 0.12), I, 0)
    C._blk(bm, rng, (0.3, -0.14, 0.03), (0.26, 0.22, 0.08), Matrix.Rotation(0.5, 4, "Z"), 0)
    spots = [(-0.14, -0.06, 0.11, 0.055), (0.02, 0.05, 0.11, 0.05), (0.16, -0.08, 0.11, 0.045), (-0.05, -0.15, 0.11, 0.04),
             (0.12, 0.12, 0.11, 0.042), (0.32, -0.14, 0.07, 0.034), (-0.22, 0.12, 0.11, 0.045), (-0.38, -0.2, 0.0, 0.04)]
    for x, y, z0, r in spots:
        h = rng.uniform(0.14, 0.42)
        _cyl(bm, Vector((x, y, z0)), r * 1.25, r, h, 8, 1)              # 초(아래 촛농으로 굵음)
        _cyl(bm, Vector((x, y, z0)), r * 1.9, r * 1.4, 0.025, 8, 1)     # 바닥에 고인 촛농
        _cyl(bm, Vector((x, y, z0 + h)), r * 0.35, 0.002, r * 1.6, 5, 2)   # 불꽃 끝(빛)
    return C._finish("crypt_candles", bm, ["ruin_block", "wax", "candle_flame"], 0.4)


def make_ledger_stone(seed: int):
    """바닥에 박힌 묘석(0.9 × 1.9m, 두께 7cm): 한 모서리 깨짐 + 새긴 테두리 + 가운데 룬(줄기·가지·가운데 해) + 아래 비문 + 금."""
    rng = random.Random(seed)
    bm = bmesh.new()
    W, L, T = 0.9, 1.9, 0.07
    pts = [(-W / 2, -L / 2), (W / 2, -L / 2), (W / 2, L / 2 - 0.24), (W / 2 - 0.2, L / 2), (-W / 2, L / 2)]
    bot = [bm.verts.new((x, y, 0.0)) for x, y in pts]
    top = [bm.verts.new((x * 0.985, y * 0.992, T)) for x, y in pts]   # 윗면 가장자리를 살짝 깎음
    n = len(pts)
    bm.faces.new(bot[::-1]).material_index = 0
    bm.faces.new(top).material_index = 0
    for k in range(n):
        bm.faces.new((bot[k], bot[(k + 1) % n], top[(k + 1) % n], top[k])).material_index = 0
    z = T + 0.003

    def stroke(x0, y0, x1, y1, w=0.03, mat=1):
        ln = math.hypot(x1 - x0, y1 - y0)
        before = set(bm.faces)
        m = Matrix.Translation(((x0 + x1) / 2, (y0 + y1) / 2, z)) @ Matrix.Rotation(math.atan2(y1 - y0, x1 - x0), 4, "Z") \
            @ Matrix.Diagonal((ln + w * 0.5, w, 0.006, 1))
        bmesh.ops.create_cube(bm, size=1.0, matrix=m)
        for f in bm.faces:
            if f not in before:
                f.material_index = mat

    # 새긴 테두리(깨진 모서리에선 끊김)
    e = 0.09
    stroke(-W / 2 + e, -L / 2 + e, W / 2 - e, -L / 2 + e, 0.022)
    stroke(-W / 2 + e, -L / 2 + e, -W / 2 + e, L / 2 - e, 0.022)
    stroke(W / 2 - e, -L / 2 + e, W / 2 - e, L / 2 - 0.36, 0.022)
    stroke(-W / 2 + e, L / 2 - e, W / 2 - 0.34, L / 2 - e, 0.022)
    # 가운데 룬: 줄기 + 위 Y 가지 + 아래 한쪽 가지 둘 + 가운데 해(원판)
    stroke(0.0, -0.42, 0.0, 0.5)
    stroke(0.0, 0.26, -0.17, 0.46)
    stroke(0.0, 0.26, 0.17, 0.46)
    stroke(0.0, -0.12, 0.15, -0.3)
    stroke(0.0, -0.26, -0.13, -0.42)
    _cyl(bm, Vector((0.0, 0.07, T)), 0.085, 0.085, 0.008, 12, 1)
    _cyl(bm, Vector((0.0, 0.07, T + 0.002)), 0.045, 0.045, 0.008, 12, 0)
    # 아래 비문(짧은 획 세 줄)
    for row, yy in enumerate((-0.6, -0.68, -0.76)):
        x = -0.26 + rng.uniform(0, 0.04)
        while x < 0.24 - row * 0.08:
            ln = rng.uniform(0.03, 0.07)
            stroke(x, yy, x + ln, yy, 0.016)
            x += ln + rng.uniform(0.02, 0.04)
    # 금(깨진 모서리에서 대각선으로)
    stroke(0.3, 0.7, 0.08, 0.32, 0.012, 2)
    stroke(0.08, 0.32, 0.14, 0.05, 0.01, 2)
    # 떨어져 나간 모서리 조각
    C._blk(bm, rng, (W / 2 + 0.08, L / 2 + 0.02, 0.03), (0.2, 0.16, 0.06), Matrix.Rotation(0.6, 4, "Z"), 0)
    return C._finish("ledger_stone", bm, ["statue_stone", "rune_glyph", "rune_crack"], 0.6)


def make_crypt_entrance(seed: int):
    """잊힌 지하 묘소 입구(g1.3.9): 흙 언덕(지름 약 7m, 높이 2.6m)에 박힌 돌 문 — 두 기둥 + 룬 새긴 상인방 + 뒤로 얹힌 덮개돌,
    문 안은 어둠, 문턱 앞 낮은 단에서 계단이 문 안 어둠으로 내려감. 언덕엔 박힌 돌, 문 양옆에 쇠 등 기둥(게임이 빛을 붙임).
    앞 = -y(문), 원점 = 문턱 앞 땅. 게임 좌표 등불 자리: (±1.75, 2.05, -0.25) Blender → Godot (±1.75, 2.05, 0.25)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_dirt · 1 statue_stone · 2 rune_glyph · 3 rune_faint · 4 tent_inner(어둠) · 5 rubble_stone · 6 lamp_iron · 7 lamp_crystal
    # 흙 언덕: 20면체를 납작하게 + 잡음, 문 쪽은 파여 들어감
    b = bmesh.new()
    bmesh.ops.create_icosphere(b, subdivisions=3, radius=1.0)
    off = Vector((rng.uniform(0, 30), rng.uniform(0, 30), 0))
    for v in b.verts:
        n = R.noise.noise(v.co * 2.2 + off)
        v.co *= 1.0 + 0.12 * n
        v.co.x *= 3.6
        v.co.y *= 3.2
        v.co.z = max(v.co.z, -0.05) * 2.6
        v.co.y += 3.0
        if v.co.y < 1.55 and abs(v.co.x) < 2.0:         # 문 자리는 언덕을 깎아 냄
            v.co.y = 1.55 + (v.co.y - 1.55) * 0.1
    me = R.bpy.data.meshes.new("tmp_mound")
    b.to_mesh(me)
    b.free()
    before = set(bm.faces)
    bm.from_mesh(me)
    R.bpy.data.meshes.remove(me)
    for f in bm.faces:
        if f not in before:
            f.material_index = 0
    # 언덕에 박힌 돌
    for k in range(9):
        a = rng.uniform(0.15, math.pi - 0.15)
        rr = rng.uniform(2.4, 3.4)
        at = Vector((math.cos(a) * rr * 1.0, 3.0 + math.sin(a) * rr * 0.75, 0.0))
        e = 1.0 - (at.x / 3.6) ** 2 - ((at.y - 3.0) / 3.2) ** 2
        at.z = 2.6 * math.sqrt(max(e, 0.0)) - 0.12             # 언덕 겉면에 반쯤 묻힘
        before = set(bm.faces)
        R._rock(bm, rng, at, Vector((0.6, 0.5, 0.42)) * rng.uniform(0.7, 1.3), Matrix.Rotation(rng.uniform(0, 6), 4, "Z"))
        for f in bm.faces:
            if f not in before:
                f.material_index = 5
    # 돌 문: 두 기둥 + 상인방(앞면에 룬) + 덮개돌(뒤로 언덕에 얹힘)
    for x in (-1.3, 1.3):
        C._box(bm, (x, 0.95, 1.35), (0.62, 0.7, 2.7), Matrix.Rotation(x * -0.01, 4, "Y"), 1, 0.03)
        C._blk(bm, rng, (x * 1.06, 0.8, 0.12), (0.86, 0.9, 0.26), I, 5)                      # 밑동 받침
    C._box(bm, (0, 0.95, 2.98), (3.5, 0.82, 0.56), Matrix.Rotation(0.015, 4, "Y"), 1, 0.03)  # 상인방
    C._box(bm, (0.1, 2.0, 3.06), (3.3, 1.9, 0.3), Matrix.Rotation(-0.2, 4, "X") @ Matrix.Rotation(0.04, 4, "Y"), 1, 0.03)  # 덮개돌(언덕으로 눕힘)
    C._blk(bm, rng, (1.5, 1.2, 3.35), (0.5, 0.42, 0.3), Matrix.Rotation(0.5, 4, "Z"), 5)   # 덮개돌 위 떨어진 돌
    # 상인방 앞면 룬(빛나는 홈): 줄기 + 위 갈래 + 가운데 해 + 양옆 짧은 획
    y = 0.95 - 0.41 - 0.006
    for (x0, z0), (x1, z1) in (((0, 2.78), (0, 3.18)), ((0, 3.06), (-0.14, 3.2)), ((0, 3.06), (0.14, 3.2)),
                               ((0, 2.92), (0.12, 2.82)), ((-0.9, 2.92), (-0.5, 2.92)), ((0.5, 2.92), (0.9, 2.92)),
                               ((-1.25, 2.86), (-1.05, 3.06)), ((1.05, 3.06), (1.25, 2.86))):
        ln = math.hypot(x1 - x0, z1 - z0) + 0.03
        C._box(bm, ((x0 + x1) / 2, y, (z0 + z1) / 2), (ln, 0.012, 0.045), Matrix.Rotation(-math.atan2(z1 - z0, x1 - x0), 4, "Y"), 3)
    before_v = set(bm.verts)
    R._lathe(bm, [(0.0, 0.075), (0.014, 0.075)], 12, 1, 1, 3)          # 가운데 해(원판)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0, y, 2.97)) @ Matrix.Rotation(math.pi / 2, 4, "X"),
                        verts=[v for v in bm.verts if v not in before_v])
    # 문 안 어둠(문 틀 안쪽 뒤를 채우는 검은 상자 — 계단이 그 속으로 사라짐)
    C._box(bm, (0, 2.0, 1.3), (2.0, 1.4, 2.62), I, 4)
    # 문턱 앞 낮은 단 + 앞 디딤돌 + 문 안으로 내려가는 계단 셋(뒤로 갈수록 낮고 어두움 → 어둠 속으로)
    C._blk(bm, rng, (0, 0.15, 0.08), (3.0, 0.9, 0.16), I, 5)
    C._box(bm, (0, -0.55, 0.05), (2.4, 0.5, 0.1), I, 1, 0.02)
    for k, mat in enumerate((1, 5, 4)):
        C._box(bm, (0, 0.78 + k * 0.32, 0.12 - k * 0.06), (1.9, 0.32, 0.08), I, mat, 0.01)
    C._box(bm, (0, 1.12, 0.012), (1.95, 0.9, 0.02), I, 4)   # 계단 밑 어둠(바닥 흙이 비치지 않게)
    # 양옆 쇠 등 기둥(문 앞, 살짝 바깥)
    for x in (-1.75, 1.75):
        C._box(bm, (x, -0.25, 1.0), (0.09, 0.09, 2.0), I, 6)
        C._box(bm, (x * 0.94, -0.25, 1.98), (0.3, 0.06, 0.06), I, 6)
        C._lantern(bm, Vector((x * 0.9, -0.25, 1.78)), 6, 7, 1.0)
    return C._finish("crypt_entrance", bm, ["ruin_dirt", "statue_stone", "rune_glyph", "rune_faint", "tent_inner",
                                            "rubble_stone", "lamp_iron", "lamp_crystal"], 0.6)


def make_sarcophagus(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    L, W, H = 2.1, 0.86, 0.66
    C._blk(bm, rng, (0, 0, 0.05), (L + 0.16, W + 0.16, 0.12), I, 0)       # 받침
    C._box(bm, (0, 0, H / 2 + 0.08), (L, W, H), I, 0, 0.03)                # 몸통
    # 룬 띠(앞뒤 옆면에 띄엄띄엄 새긴 획)
    for k in range(7):
        x = -L / 2 + 0.2 + k * (L - 0.4) / 6
        for side in (-1, 1):
            C._box(bm, (x, side * (W / 2 + 0.006), H * 0.55), (0.05, 0.014, 0.22 if k % 2 else 0.12), I, 1)
    # 깨진 모서리: 떨어진 조각 둘
    C._blk(bm, rng, (L / 2 + 0.35, -W / 2 - 0.2, 0.1), (0.36, 0.3, 0.2), Matrix.Rotation(0.7, 4, "Z"), 0)
    C._blk(bm, rng, (L / 2 + 0.1, -W / 2 - 0.45, 0.06), (0.2, 0.18, 0.12), Matrix.Rotation(1.3, 4, "Z"), 0)
    # 비스듬히 밀린 뚜껑(한쪽이 바닥에 걸침)
    lid = Matrix.Translation((0.32, 0.28, H + 0.16)) @ Matrix.Rotation(0.22, 4, "Z") @ Matrix.Rotation(-0.1, 4, "X")
    C._box(bm, lid.to_translation(), (L * 0.98, W * 1.06, 0.14), lid.to_3x3().to_4x4(), 0, 0.02)
    return C._finish("sarcophagus", bm, ["statue_stone", "rune_glyph"], 0.6)


def make_broken_column(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    C._blk(bm, rng, (0, 0, 0.12), (0.95, 0.95, 0.26), I, 0)
    _cyl(bm, Vector((0, 0, 0.24)), 0.36, 0.32, 1.5, 12, 0, jag=0.45, rng=rng)
    # 쓰러진 토막 둘(누운 원기둥)
    for (x, y, rz, ln) in [(1.05, 0.35, 0.4, 0.75), (0.55, -0.85, -0.9, 0.6)]:
        before = set(bm.verts)
        _cyl(bm, Vector((0, 0, -ln / 2)), 0.32, 0.31, ln, 12, 0)
        new = [v for v in bm.verts if v not in before]
        bmesh.ops.transform(bm, matrix=Matrix.Translation((x, y, 0.3)) @ Matrix.Rotation(rz, 4, "Z")
                            @ Matrix.Rotation(math.pi / 2, 4, "Y"), verts=new)
    C._blk(bm, rng, (-0.7, 0.5, 0.1), (0.4, 0.3, 0.22), Matrix.Rotation(0.3, 4, "Z"), 0)
    return C._finish("broken_column", bm, ["statue_stone"], 0.55)


def make_column_stub(seed: int):
    """막힌 원 기둥 자리용(쓰러진 토막 없이 원 안에 들어감): 받침 + 부러진 굵은 기둥(2.2m) + 밑동에 떨어진 작은 돌."""
    rng = random.Random(seed)
    bm = bmesh.new()
    C._blk(bm, rng, (0, 0, 0.14), (1.0, 1.0, 0.3), I, 0)
    _cyl(bm, Vector((0, 0, 0.28)), 0.42, 0.38, 2.0, 14, 0, jag=0.6, rng=rng)
    for _ in range(5):
        a = rng.uniform(0, math.tau)
        C._blk(bm, rng, (math.cos(a) * 0.45, math.sin(a) * 0.45, 0.34), (rng.uniform(0.12, 0.2), rng.uniform(0.1, 0.18), 0.1),
               Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"), 0)
    return C._finish("column_stub", bm, ["statue_stone"], 0.55)


def make_dirt_heap(seed: int):
    return R.make_rubble("dirt_heap", 3.2, 2.2, 1.5, 14, seed)


def make_wall_slump(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 기운 벽 덩어리: 돌을 쌓은 판(2.6 × 0.6 × 2.4)을 앞으로 기울여 세움
    before = set(bm.verts)
    # 윗선이 계단처럼 무너진 모양: 세 토막을 높이를 달리해 쌓는다(돌이 떠 있지 않게 jag 없이)
    for x0, x1, top in [(-1.3, -0.45, 2.4), (-0.45, 0.5, 1.75), (0.5, 1.3, 1.05)]:
        C._course_wall(bm, rng, Vector((x0, 0.0)), Vector((x1, 0.0)), 0.6, 0.0, top, 0)
    new = [v for v in bm.verts if v not in before]
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0, 0.15, 0.0)) @ Matrix.Rotation(-0.32, 4, "X")
                        @ Matrix.Rotation(0.08, 4, "Y"), verts=new)
    # 밑동에 무너진 돌
    for _ in range(9):
        C._blk(bm, rng, (rng.uniform(-1.4, 1.4), rng.uniform(-0.9, -0.2), 0.1),
               (rng.uniform(0.25, 0.55), rng.uniform(0.2, 0.4), rng.uniform(0.15, 0.3)),
               Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"), 0)
    return C._finish("wall_slump", bm, ["ruin_stone"], 0.6)


def make_crypt_stair(seed: int):
    """묘소 첫 방의 「내려온 계단」(g1.3.14): 들판 입구(crypt_entrance)로 내려와 도착한 자리. 문 안 어둠에서 계단이 방으로
    내려오고, 양옆은 쌓은 돌벽(뒤로 갈수록 높아짐), 맨 위는 룬 상인방을 얹은 돌 문 + 어둠, 아래 양옆에 입구와 같은 쇠 등 기둥.
    앞 = -y(방 쪽), 원점 = 발자국 가운데(지도 막힘 원의 가운데). 발자국 약 3.4 × 4.6m, 높이 약 4.5m.
    등 결정 자리 Blender (±1.5, -2.05, 1.78) → Godot (±1.5, 1.78, 2.05)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 statue_stone · 1 ruin_stone(쌓은 벽) · 2 rubble_stone · 3 tent_inner(어둠) · 4 rune_faint · 5 lamp_iron · 6 lamp_crystal · 7 ruin_dirt
    n, run, rise = 9, 0.37, 0.27
    y0 = -1.95
    for i in range(n):                                     # 계단: 아래 → 뒤 위
        top = rise * (i + 1)
        y = y0 + run * (i + 0.5)
        C._box(bm, (rng.uniform(-0.02, 0.02), y, top / 2), (2.0, run + 0.01, top), Matrix.Rotation(rng.uniform(-0.01, 0.01), 4, "Z"), 0, 0.02)
        if rng.random() < 0.3:                             # 닳아 깨진 디딤 모서리
            C._blk(bm, rng, (rng.uniform(-0.7, 0.7), y - run * 0.3, top + 0.03), (0.3, 0.16, 0.08), Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), 2)
    land = rise * n
    yl = y0 + run * n
    C._box(bm, (0, (yl + 2.3) / 2, land / 2), (2.0, 2.3 - yl, land), I, 0, 0.02)      # 위 층계참
    # 양옆 쌓은 돌벽: 앞은 낮고 뒤로 갈수록 높아짐(계단을 따라 올라감)
    for x in (-1.25, 1.25):
        for (ya, yb, zt) in ((-2.25, -1.2, 0.95), (-1.2, -0.15, 1.75), (-0.15, 0.9, 2.65), (0.9, 2.3, 4.1)):
            C._course_wall(bm, rng, Vector((x, ya)), Vector((x, yb)), 0.5, 0.0, zt, 1, course=0.42, jag=0.22)
        C._blk(bm, rng, (x, -2.3, 0.4), (0.7, 0.5, 0.8), Matrix.Rotation(rng.uniform(-0.1, 0.1), 4, "Z"), 2)   # 벽 끝 받침돌
    # 맨 위 돌 문: 두 기둥 + 룬 상인방 + 문 안 어둠 + 뒤를 막는 바위 덩어리(다른 쪽에서 봐도 안이 비치지 않게)
    for x in (-1.0, 1.0):
        C._box(bm, (x, 2.05, land + 0.8), (0.3, 0.4, 1.6), I, 0, 0.02)
    C._box(bm, (0, 2.05, land + 1.78), (2.6, 0.5, 0.36), Matrix.Rotation(0.012, 4, "Y"), 0, 0.02)
    yf = 2.05 - 0.25 - 0.006
    for (x0, z0), (x1, z1) in (((0, -0.12), (0, 0.13)), ((0, 0.05), (-0.1, 0.14)), ((0, 0.05), (0.1, 0.14)),
                               ((0, -0.03), (0.08, -0.1)), ((-0.75, 0.0), (-0.42, 0.0)), ((0.42, 0.0), (0.75, 0.0))):
        ln = math.hypot(x1 - x0, z1 - z0) + 0.03
        C._box(bm, ((x0 + x1) / 2, yf, land + 1.78 + (z0 + z1) / 2), (ln, 0.012, 0.04),
               Matrix.Rotation(-math.atan2(z1 - z0, x1 - x0), 4, "Y"), 4)
    C._box(bm, (0, 2.28, land + 0.8), (1.75, 0.2, 1.6), I, 3)                           # 문 안 어둠
    for _ in range(7):                                                                   # 뒤를 막는 바위
        C._blk(bm, rng, (rng.uniform(-1.4, 1.4), rng.uniform(2.45, 2.75), rng.uniform(0.4, land + 1.9)),
               (rng.uniform(0.8, 1.3), rng.uniform(0.4, 0.6), rng.uniform(0.7, 1.2)), Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "Y"), 2)
    for _ in range(5):                                                                   # 문 위에 무너져 얹힌 돌
        C._blk(bm, rng, (rng.uniform(-1.2, 1.2), rng.uniform(2.1, 2.6), land + 2.05 + rng.uniform(0, 0.25)),
               (rng.uniform(0.5, 0.8), rng.uniform(0.4, 0.6), rng.uniform(0.3, 0.45)), Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), 2)
    # 아래 양옆 쇠 등 기둥(들판 입구와 같은 모양 — 내려오면 같은 불빛이 맞아 준다)
    for x in (-1.75, 1.75):
        C._box(bm, (x, -2.05, 1.0), (0.09, 0.09, 2.0), I, 5)
        C._box(bm, (x * 0.94, -2.05, 1.98), (0.3, 0.06, 0.06), I, 5)
        C._lantern(bm, Vector((x * 0.86, -2.05, 1.78)), 5, 6, 1.0)
    return C._finish("crypt_stair", bm, ["statue_stone", "ruin_stone", "rubble_stone", "tent_inner", "rune_faint",
                                         "lamp_iron", "lamp_crystal", "ruin_dirt"], 0.55)


def make_great_pillar(seed: int):
    """대회랑 가운데 막힌 원(반지름 = 방 반지름 × 0.3)을 채우던 민무늬 원통(6m, '벽돌 굴뚝'처럼 보임) 대신.
    죽은 이를 모시던 납골 기둥: 감실 어둠 + 촛불 점이 무덤 층임을 알리고, 위가 부러져 「무너진」 대회랑이 읽힌다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 statue_stone · 2 tent_inner(감실 안 어둠) · 3 wax · 4 candle_flame · 5 ruin_dirt · 6 rubble_stone
    R._lathe(bm, [(0.0, 2.75), (0.36, 2.75), (0.36, 2.48), (0.66, 2.48)], 8, 1, 1, 0)       # 팔각 두 단 받침
    # 기둥: 북 돌 셋 + 부러진 윗토막(이음매마다 살짝 들어가 줄이 보임)
    z = 0.66
    for h in (1.3, 1.25):
        R._lathe(bm, [(z, 2.1), (z + 0.05, 2.16), (z + h - 0.05, 2.16), (z + h, 2.1)], 20, 1, 1, 1)
        z += h
    R._lathe(bm, [(z, 2.04), (z + 0.1, 2.24), (z + 0.22, 2.24), (z + 0.26, 2.1)], 20, 1, 1, 0)   # 처마 띠
    z += 0.26
    _cyl(bm, Vector((0, 0, z)), 2.08, 2.02, 0.95, 20, 1, jag=0.8, rng=rng)                        # 부러진 윗토막
    top = z + 0.95
    # 부러진 윗면에 쌓인 흙·돌(위에서 내려다보는 쿼터뷰라 민 판이 안 보이게)
    _add_lathe(bm, Vector((0.2, -0.1, top - 0.55)), [(0.0, 1.85), (0.3, 1.6), (0.55, 1.0), (0.72, 0.3), (0.75, 0.0)], 12, 5)
    for _ in range(9):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.3, 1.6)
        C._blk(bm, rng, (math.cos(a) * r, math.sin(a) * r, top - 0.1 + rng.uniform(0, 0.25)),
               (rng.uniform(0.35, 0.7), rng.uniform(0.3, 0.55), rng.uniform(0.2, 0.35)),
               Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X"), 6)
    # 세로 띠(붙임 기둥) 10개 + 사이사이 납골 감실 두 줄(어두운 안 + 테 + 밑 턱)
    n = 10
    for k in range(n):
        a = math.tau * k / n
        d = Vector((math.cos(a), math.sin(a), 0))
        C._box(bm, d * 2.2 + Vector((0, 0, 0.66 + 1.28)), (0.2, 0.22, 2.56), Matrix.Rotation(a, 4, "Z"), 1)
    for row, (z0, hh) in enumerate(((0.92, 0.98), (2.2, 0.9))):
        for k in range(n):
            a = math.tau * (k + 0.5) / n
            rot = Matrix.Rotation(a, 4, "Z")
            d = Vector((math.cos(a), math.sin(a), 0))
            t = Vector((-d.y, d.x, 0))
            if (row, k) in ((1, 2), (1, 6), (0, 8)):        # 무너져 돌로 메운 칸
                C._blk(bm, rng, d * 2.14 + Vector((0, 0, z0 + hh / 2)), (0.12, 0.78, hh * 0.92), rot, 6)
                continue
            C._box(bm, d * 2.15 + Vector((0, 0, z0 + hh / 2)), (0.04, 0.8, hh), rot, 2)             # 감실 안 어둠
            C._box(bm, d * 2.2 + Vector((0, 0, z0 + hh + 0.05)), (0.1, 0.98, 0.1), rot, 1)          # 윗돌
            C._box(bm, d * 2.24 + Vector((0, 0, z0 - 0.03)), (0.18, 0.92, 0.07), rot, 1)            # 턱
            if row == 0 and k % 2 == 0:
                for m in range(rng.randint(2, 4)):                                                   # 턱 위 촛불
                    q = d * 2.26 + t * rng.uniform(-0.36, 0.36)
                    h = rng.uniform(0.1, 0.26)
                    rc = rng.uniform(0.03, 0.045)
                    base = Vector((q.x, q.y, z0))
                    _cyl(bm, base, rc * 1.2, rc, h, 6, 3)
                    _cyl(bm, base + Vector((0, 0, h)), rc * 0.35, 0.002, rc * 1.7, 4, 4)
            else:
                for m in range(rng.randint(1, 2)):                                                   # 감실 안 유골 단지
                    q = d * 2.12 + t * rng.uniform(-0.22, 0.22) + Vector((0, 0, z0 + 0.01))
                    sc = rng.uniform(0.85, 1.15)
                    _add_lathe(bm, q, [(0.0, 0.08 * sc), (0.07 * sc, 0.14 * sc), (0.22 * sc, 0.15 * sc), (0.34 * sc, 0.1 * sc),
                                       (0.38 * sc, 0.11 * sc), (0.41 * sc, 0.0)], 7, 0)
    # 밑동: 떨어진 테 돌·작은 돌(게임이 큰 돌무더기 넷을 따로 둘러 놓는다)
    for _ in range(6):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(2.55, 2.9)
        C._blk(bm, rng, (math.cos(a) * r, math.sin(a) * r, 0.1), (rng.uniform(0.2, 0.36), rng.uniform(0.16, 0.28), 0.16),
               Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), 6)
    return C._finish("great_pillar", bm, ["ruin_block", "statue_stone", "tent_inner", "wax", "candle_flame", "ruin_dirt",
                                          "rubble_stone"], 0.5)


def _add_lathe(bm, at: Vector, prof: list, sides: int, mat: int) -> None:
    before = set(bm.verts)
    R._lathe(bm, prof, sides, 1, 1, mat)
    bmesh.ops.translate(bm, vec=at, verts=[v for v in bm.verts if v not in before])


def makers(ruins_kit, camp_kit) -> dict:
    global R, C
    R = ruins_kit
    C = camp_kit
    return {
        "grave_slab": lambda: make_grave_slab(41),
        "grave_mound": lambda: make_grave_mound(42),
        "crypt_candles": lambda: make_candles(43),
        "sarcophagus": lambda: make_sarcophagus(44),
        "broken_column": lambda: make_broken_column(45),
        "dirt_heap": lambda: make_dirt_heap(46),
        "column_stub": lambda: make_column_stub(48),
        "wall_slump": lambda: make_wall_slump(47),
        "ledger_stone": lambda: make_ledger_stone(49),
        "crypt_entrance": lambda: make_crypt_entrance(50),
        "great_pillar": lambda: make_great_pillar(51),
        "crypt_stair": lambda: make_crypt_stair(52),
    }
