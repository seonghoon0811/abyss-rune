"""잿불 야영지 건물·시설 — ruins_kit.py가 불러 같은 방식(Blender, 재질 이름만)으로 짓는다.

세계관 바이블 3-2·3-4, 아트 규칙 0-5: 야영지는 천막촌이 아니라 **무너진 옛 건물의 돌·목재로 지은 쉼터 겸 요새**.
가운데 거대한 룬 횃불, 둘레로 숙소·기록실·대장간·행상인 수레·우물이 퍼진다(초반 화면 그림 사양서: 요새형 쉼터 안뜰).
- rune_torch: 룬 횃불(높이 약 5m) — 세 단 팔각 돌 받침 + 룬 홈이 빛나는 돌 기둥 + 쇠 팔이 받친 불 그릇(불꽃은 게임)
- camp_lodge: 숙소(9 × 4.6m) — 옛 성채 돌로 쌓은 아랫벽 + 나무 기둥·들보 + 판자 윗벽 + 판자 맞배지붕(가죽 덧댐)
- archive_hut: 기록실(5 × 4.2m) — 통째로 남은 돌벽 + 외쪽 판자 지붕, 열린 문 안과 창에 촛불 빛, 문 옆 꺼진 룬 돌판
- smithy: 대장간(5.2 × 4m) — 통나무 기둥 헛간 + 돌 화덕(달군 숯) + 굴뚝 + 풀무 + 그루터기 위 모루 + 담금 물통 + 숫돌
- merchant_wagon: 행상인의 수레(3 × 1.5m) — 바퀴 넷 + 테 + 갈색 가죽 덮개 + 짐 + 매단 등불
- camp_well: 우물 — 돌 둘레 + 기둥·도르래 + 작은 지붕 + 두레박
- fort_wall / fort_wall_low: 요새 담 한 칸(4m) — 굵은 돌 기초 + 말뚝 / 카메라 쪽 낮은 담(돌 기초 + 부러진 말뚝)
- weapon_rack: 무기 거치대 — 받침 둘 + 가로대 + 창 4 + 검 2 + 둥근 방패
재질: ruins_kit.MATS 이름(게임 EnvKit.MATS가 질감·빛으로 바꿈). 앞 = -y, 바닥 가운데 = 원점.
"""
from __future__ import annotations

import math
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
from mathutils import Matrix, Vector  # noqa: E402

R = None   # ruins_kit 모듈(makers()가 채운다 — __main__으로 돌 때 같은 재질 표 M을 쓰게)
I = Matrix.Identity(4)


def _blk(bm, rng, at, size, rot, mat: int) -> None:
    """모서리를 깎은 돌덩이(재질 번호 지정)."""
    before = set(bm.faces)
    R._block(bm, rng, Vector(at), Vector(size), rot)
    for f in bm.faces:
        if f not in before:
            f.material_index = mat


def _flat(rings) -> None:
    for ring in rings:
        for v in ring:
            for f in v.link_faces:
                f.smooth = False


def _course_wall(bm, rng, p0: Vector, p1: Vector, thick: float, z0: float, z1: float, mat: int,
                 course: float = 0.34, gaps: list | None = None, jag: float = 0.0) -> None:
    """돌을 줄줄이 쌓은 벽(p0 → p1, 바닥 좌표). 줄마다 길이가 다른 돌, 윗단은 jag만큼 들쭉날쭉. gaps = [(t0, t1)] 비울 구간."""
    d = p1 - p0
    length = d.length
    ang = math.atan2(d.y, d.x)
    rot = Matrix.Rotation(ang, 4, "Z")
    z = z0
    row = 0
    while z < z1 - 0.05:
        h = min(course * rng.uniform(0.85, 1.15), z1 - z)
        t = -rng.uniform(0.0, 0.3) if row % 2 else 0.0
        while t < length:
            ln = rng.uniform(0.42, 0.78)
            a, b = max(t, 0.0), min(t + ln, length)
            if b - a > 0.12 and not any(g0 < (a + b) / 2 < g1 for g0, g1 in (gaps or [])):
                top_cut = rng.uniform(0, jag) if z + h > z1 - jag else 0.0
                hh = h - top_cut
                if hh > 0.08:
                    c = p0 + d.normalized() * ((a + b) / 2)
                    _blk(bm, rng, (c.x, c.y, z + hh / 2), (b - a - 0.02, thick * rng.uniform(0.92, 1.0), hh),
                         rot @ Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Z"), mat)
            t += ln
        z += h
        row += 1


def _planks(bm, rng, p0: Vector, p1: Vector, z0: float, z1, mat: int, width: float = 0.24, thick: float = 0.06,
            missing: float = 0.0, offset: float = 0.0) -> None:
    """세운 판자 줄(p0 → p1). z1은 수(같은 높이) 또는 함수(t → 높이, 박공용). missing = 빠진 판자 비율."""
    d = p1 - p0
    length = d.length
    n = max(1, round(length / width))
    w = length / n
    rot = Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z")
    nrm = Vector((-d.y, d.x)).normalized()
    for k in range(n):
        if rng.random() < missing:
            continue
        t = (k + 0.5) * w
        top = z1(t / length) if callable(z1) else z1
        top += rng.uniform(-0.04, 0.03)
        if top - z0 < 0.1:
            continue
        c = p0 + d.normalized() * t + nrm * offset
        _box(bm, (c.x, c.y, (z0 + top) / 2), (w - 0.015, thick, top - z0), rot @ Matrix.Rotation(rng.uniform(-0.01, 0.01), 4, "Y"), mat)


def _box(bm, center, size, rot, mat: int, bevel: float = 0.0) -> None:
    R._box_into(bm, Vector(center), size, rot, mat, bevel)


def _post(bm, rng, x: float, y: float, z0: float, z1: float, r: float, mat: int, sides: int = 7) -> None:
    """통나무 기둥(살짝 기움)."""
    rings = R._lathe(bm, [(z0, r), ((z0 + z1) / 2, r * rng.uniform(0.94, 1.04)), (z1, r * 0.92)], sides, 1, 1, mat)
    tilt = Matrix.Rotation(rng.uniform(-0.025, 0.025), 4, "X") @ Matrix.Rotation(rng.uniform(-0.025, 0.025), 4, "Y")
    for ring in rings:
        for v in ring:
            v.co = tilt @ v.co + Vector((x, y, 0))


def _beam(bm, p0, p1, w: float, h: float, mat: int) -> None:
    """두 점 사이 각목(단면 w × h, 위아래가 z 쪽)."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    yaw = math.atan2(d.y, d.x)
    pitch = math.atan2(d.z, Vector((d.x, d.y)).length)
    rot = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(-pitch, 4, "Y")
    _box(bm, (p0 + p1) / 2, (d.length, w, h), rot, mat)


def _roof_side(bm, rng, x0: float, x1: float, y_eave: float, z_eave: float, y_ridge: float, z_ridge: float,
               mat: int, patch_mat: int | None = None, holes: float = 0.0, board: float = 0.3) -> None:
    """지붕 한쪽: 처마(y_eave, z_eave) → 용마루(y_ridge, z_ridge)로 기운 판자(x 방향으로 판자를 나란히)."""
    n = max(1, round((x1 - x0) / board))
    w = (x1 - x0) / n
    run = Vector((0, y_ridge - y_eave, z_ridge - z_eave))
    pitch = math.atan2(run.z, abs(run.y))
    sgn = 1 if y_ridge > y_eave else -1
    rot = Matrix.Rotation(sgn * pitch, 4, "X")
    for k in range(n):
        if rng.random() < holes:
            continue
        x = x0 + (k + 0.5) * w
        lift = rng.uniform(-0.02, 0.02)
        mid = Vector((x, (y_eave + y_ridge) / 2, (z_eave + z_ridge) / 2 + lift))
        _box(bm, mid, (w - 0.012, run.length + rng.uniform(-0.08, 0.04), 0.07), rot, mat)
    if patch_mat is not None:   # 가죽 덧댐(구멍 난 지붕을 가죽으로 기움)
        for _ in range(2):
            px = rng.uniform(x0 + 1.0, x1 - 1.0)
            t = rng.uniform(0.25, 0.7)
            c = Vector((px, y_eave + run.y * t, z_eave + run.z * t + 0.06))
            _box(bm, c, (rng.uniform(0.9, 1.5), rng.uniform(0.8, 1.2), 0.03), rot @ Matrix.Rotation(rng.uniform(-0.15, 0.15), 4, "Z"), patch_mat)


def _lantern(bm, at: Vector, iron: int, glow: int, s: float = 1.0) -> None:
    """작은 쇠 등(네 기둥 + 위아래 판 + 빛나는 속)."""
    _box(bm, at + Vector((0, 0, 0.17 * s)), (0.2 * s, 0.2 * s, 0.04 * s), I, iron)
    _box(bm, at - Vector((0, 0, 0.13 * s)), (0.18 * s, 0.18 * s, 0.035 * s), I, iron)
    for px in (-0.08, 0.08):
        for py in (-0.08, 0.08):
            _box(bm, at + Vector((px * s, py * s, 0.02 * s)), (0.025 * s, 0.025 * s, 0.3 * s), I, iron)
    _box(bm, at + Vector((0, 0, 0.02 * s)), (0.12 * s, 0.12 * s, 0.2 * s), I, glow)


def _finish(name: str, bm, mats: list, uv: float = 0.7):
    # 닫힌 덩어리만 법선을 다시 맞춘다(tag 붙인 면 = 열린 천: 만들 때 바깥을 정해 둠)
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if not f.tag])
    o = R._link(name, bm)
    for m in mats:
        o.data.materials.append(R.M[m])
    R._cube_uv(o, uv)
    return o


# ------------------------------------------------------------------ 룬 횃불

def make_rune_torch(seed: int):
    """룬 횃불(높이 약 5m, 야영지 한가운데): 세 단 팔각 돌 받침 → 가늘어지는 룬 돌 기둥(네 면에 빛나는 룬 홈:
    태양핵 마름모 + 줄기 + 가지 — 아트 규칙 0-4 룬 문법) → 쇠 깃 + 네 팔 → 불 그릇(달군 숯). 불꽃·빛은 게임이 그릇 위
    (0, 0, 5.0)에 붙인다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 rune_slab · 2 lamp_iron · 3 rune_ember · 4 forge_coal
    for z0, z1, r in ((0.0, 0.36, 2.05), (0.36, 0.66, 1.62), (0.66, 0.94, 1.22)):
        _flat(R._lathe(bm, [(z0, r), (z1, r)], 8, 1, 1, 0))
    # 맨 아래 단 둘레에 깨진 돌 몇 개(오래된 받침)
    for k in range(7):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(2.0, 2.4)
        _blk(bm, rng, (math.cos(a) * rr, math.sin(a) * rr, 0.12), (rng.uniform(0.3, 0.55), rng.uniform(0.25, 0.4), 0.26),
             Matrix.Rotation(a, 4, "Z"), 0)
    r_at = lambda z: 0.6 + (0.5 - 0.6) * (z - 1.2) / 2.7
    _flat(R._lathe(bm, [(0.94, 0.68), (1.2, 0.6), (3.9, 0.5), (4.02, 0.6), (4.2, 0.6)], 8, 1, 1, 1))
    # 룬 홈: 팔각 면 가운데(각 (k+0.5)·45°) 네 면에 빛나는 획
    for k in (0, 2, 4, 6):
        a = math.tau * (k + 0.5) / 8
        nrm = Vector((math.cos(a), math.sin(a), 0))
        tan = Vector((-math.sin(a), math.cos(a), 0))
        rot = Matrix.Rotation(a, 4, "Z")

        def at(u: float, z: float) -> Vector:
            return nrm * (r_at(z) * math.cos(math.pi / 8) + 0.004) + tan * u + Vector((0, 0, z))
        # 줄기
        for z0, z1 in ((1.45, 2.35), (2.55, 3.4)):
            c = at(0, (z0 + z1) / 2)
            _box(bm, c, (0.035, 0.07, z1 - z0), rot, 3)
        # 태양핵 마름모(줄기 위)
        c = at(0, 3.58)
        _box(bm, c, (0.035, 0.16, 0.16), rot @ Matrix.Rotation(math.pi / 4, 4, "X"), 3)
        # 가지(양쪽으로 비스듬히)
        for z, side, ln in ((1.75, 1, 0.2), (2.05, -1, 0.22), (2.85, 1, 0.18), (3.15, -1, 0.2)):
            c = at(side * ln * 0.45, z + 0.06)
            _box(bm, c, (0.035, ln, 0.05), rot @ Matrix.Rotation(side * 0.6, 4, "X"), 3)
    # 쇠 깃 + 네 팔 + 불 그릇
    _flat(R._lathe(bm, [(4.18, 0.66), (4.34, 0.66), (4.34, 0.5)], 12, 1, 1, 2))
    for k in range(4):
        a = math.tau * k / 4 + math.pi / 4
        d = Vector((math.cos(a), math.sin(a), 0))
        pts = [d * 0.55 + Vector((0, 0, 4.26)), d * 0.8 + Vector((0, 0, 4.45)), d * 0.95 + Vector((0, 0, 4.7))]
        R._tube_line(bm, pts, [0.06, 0.05, 0.045], 6, 2)
    R._lathe(bm, [(4.5, 0.3), (4.58, 0.72), (4.76, 1.0), (4.92, 1.1), (4.98, 1.04), (4.86, 0.9), (4.74, 0.5), (4.7, 0.05)],
             18, 1, 1, 2)
    R._lathe(bm, [(4.7, 0.86), (4.8, 0.76), (4.86, 0.45), (4.9, 0.05)], 14, 1, 1, 4)
    return _finish("rune_torch", bm, ["ruin_block", "rune_slab", "lamp_iron", "rune_ember", "forge_coal"], 0.6)


# ------------------------------------------------------------------ 숙소

def make_lodge(seed: int):
    """숙소(9 × 4.6m, 앞 = -y): 옛 성채 돌로 쌓은 아랫벽(1.3m) + 통나무 기둥·들보 + 판자 윗벽 + 판자 맞배지붕
    (구멍은 가죽으로 덧댐) + 열린 판자 문 + 문 옆 매단 등(빛). 폐허 자재로 다시 지은 집(바이블 3-2)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 ruin_wood · 2 plank · 3 hide · 4 lamp_iron · 5 window_glow · 6 tent_inner
    L, W, H0, H1, HR = 9.0, 4.6, 1.3, 2.7, 4.2
    x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
    door = (L / 2 - 0.75, L / 2 + 0.75)   # 앞벽 길이 방향 t 구간(가운데)
    win = (L / 2 + 2.0, L / 2 + 3.0)
    _course_wall(bm, rng, Vector((x0, y0)), Vector((x1, y0)), 0.55, 0.0, H0, 0, gaps=[door], jag=0.25)
    _course_wall(bm, rng, Vector((x1, y1)), Vector((x0, y1)), 0.55, 0.0, H0 + 0.2, 0, jag=0.3)
    _course_wall(bm, rng, Vector((x0, y1)), Vector((x0, y0)), 0.55, 0.0, H0, 0, jag=0.2)
    _course_wall(bm, rng, Vector((x1, y0)), Vector((x1, y1)), 0.55, 0.0, H0, 0, jag=0.2)
    # 기둥: 네 모서리 + 앞뒤 가운데 + 문틀
    for x in (x0 + 0.1, 0.0, x1 - 0.1):
        for y in (y0 + 0.05, y1 - 0.05):
            _post(bm, rng, x, y, 0.0, H1 + 0.1, 0.15, 1)
    for x in (-0.82, 0.82):
        _post(bm, rng, x, y0, 0.0, H1, 0.11, 1)
    # 들보(앞뒤 · 옆) + 문 위 상인방
    for y in (y0, y1):
        _beam(bm, (x0 - 0.3, y, H1), (x1 + 0.3, y, H1), 0.22, 0.24, 1)
    for x in (x0, x1):
        _beam(bm, (x, y0 - 0.3, H1 - 0.05), (x, y1 + 0.3, H1 - 0.05), 0.2, 0.22, 1)
    _beam(bm, (-0.9, y0 - 0.02, 2.05), (0.9, y0 - 0.02, 2.05), 0.16, 0.16, 1)
    # 판자 윗벽(앞: 문·창 빼고, 뒤·옆: 몇 장 빠짐)
    _planks(bm, rng, Vector((x0, y0 - 0.02)), Vector((-0.95, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2, missing=0.05)
    _planks(bm, rng, Vector((0.95, y0 - 0.02)), Vector((2.0, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2)
    _planks(bm, rng, Vector((3.0, y0 - 0.02)), Vector((x1, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2)
    _planks(bm, rng, Vector((2.0, y0 - 0.02)), Vector((3.0, y0 - 0.02)), H0 - 0.05, H0 + 0.2, 2)   # 창 아래
    _planks(bm, rng, Vector((2.0, y0 - 0.02)), Vector((3.0, y0 - 0.02)), H1 - 0.45, H1 - 0.12, 2)  # 창 위
    _planks(bm, rng, Vector((-0.8, y0 - 0.02)), Vector((0.8, y0 - 0.02)), 2.13, H1 - 0.12, 2)      # 문 위
    _box(bm, (2.5, y0 + 0.25, (H0 + 0.2 + H1 - 0.45) / 2), (0.98, 0.04, H1 - 0.45 - H0 - 0.2), I, 5)  # 창 안 빛
    _beam(bm, (2.0, y0 - 0.07, (H0 + H1) / 2), (3.0, y0 - 0.07, (H0 + H1) / 2), 0.05, 0.05, 1)        # 창살
    _planks(bm, rng, Vector((x1, y1 + 0.02)), Vector((x0, y1 + 0.02)), H0 + 0.1, H1 - 0.12, 2, missing=0.08)
    for xs, ys, xe, ye in ((x0 - 0.02, y1, x0 - 0.02, y0), (x1 + 0.02, y0, x1 + 0.02, y1)):
        _planks(bm, rng, Vector((xs, ys)), Vector((xe, ye)), H0 - 0.05, H1 - 0.12, 2, missing=0.06)
        # 박공(삼각): 들보 위 → 용마루
        _planks(bm, rng, Vector((xs, ys)), Vector((xe, ye)), H1 + 0.08,
                lambda t: H1 + 0.08 + (HR - 0.15 - H1 - 0.08) * (1 - abs(2 * t - 1)), 2)
    # 지붕: 처마 0.5m 밖 → 용마루, 판자 + 가죽 덧댐, 용마루 들보
    _roof_side(bm, rng, x0 - 0.45, x1 + 0.45, y0 - 0.55, H1 - 0.12, 0.0, HR, 2, 3, holes=0.03)
    _roof_side(bm, rng, x0 - 0.45, x1 + 0.45, y1 + 0.55, H1 - 0.12, 0.0, HR, 2, 3, holes=0.03)
    _beam(bm, (x0 - 0.5, 0, HR + 0.05), (x1 + 0.5, 0, HR + 0.05), 0.22, 0.22, 1)
    # 열린 문(안쪽으로 60°) + 문 안 어둠
    hinge = Vector((-0.75, y0 + 0.1, 0))
    rot = Matrix.Rotation(math.radians(60), 4, "Z")
    for k in range(5):
        c = hinge + rot @ Vector((0.15 + k * 0.3, 0, 0))
        _box(bm, (c.x, c.y, 1.02), (0.29, 0.06, 1.98), rot, 2)
    _box(bm, (0, y0 + 0.9, 1.05), (1.6, 0.05, 2.1), I, 6)
    # 문 옆 매단 등
    _beam(bm, (1.05, y0 - 0.05, 2.25), (1.05, y0 - 0.5, 2.25), 0.05, 0.05, 4)
    _box(bm, (1.05, y0 - 0.5, 2.15), (0.02, 0.02, 0.2), I, 4)
    _lantern(bm, Vector((1.05, y0 - 0.5, 1.9)), 4, 5)
    return _finish("camp_lodge", bm, ["ruin_block", "ruin_wood", "plank", "hide", "lamp_iron", "window_glow", "tent_inner"])


# ------------------------------------------------------------------ 기록실

def make_archive(seed: int):
    """기록실(5 × 4.2m, 앞 = -y): 통째로 남은 옛 돌벽(2.8m) + 앞이 높은 외쪽 판자 지붕. 열린 문 안과 창에 촛불 빛,
    문 옆에 꺼진 룬 돌판(벽에 새겨진 꺼진 룬, 바이블 3-4)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_stone · 1 ruin_wood · 2 plank · 3 window_glow · 4 tent_inner · 5 rune_slab · 6 rune_glyph
    L, W = 5.0, 4.2
    x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
    hf, hb = 3.0, 2.5
    _course_wall(bm, rng, Vector((x0, y0)), Vector((x1, y0)), 0.6, 0.0, hf - 0.15, 0, gaps=[(0.9, 2.0), (3.3, 4.1)], jag=0.2)
    _course_wall(bm, rng, Vector((x1, y1)), Vector((x0, y1)), 0.6, 0.0, hb - 0.15, 0, jag=0.2)
    _course_wall(bm, rng, Vector((x0, y1)), Vector((x0, y0)), 0.6, 0.0, hb, 0, jag=0.15)
    _course_wall(bm, rng, Vector((x1, y0)), Vector((x1, y1)), 0.6, 0.0, hb, 0, jag=0.15)
    # 문(0.9~2.0)·창(3.3~4.1, 1.0~2.0m) 위 돌 + 창 아래 돌
    _course_wall(bm, rng, Vector((x0 + 0.9, y0)), Vector((x0 + 2.0, y0)), 0.6, 2.15, hf - 0.15, 0)
    _course_wall(bm, rng, Vector((x0 + 3.3, y0)), Vector((x0 + 4.1, y0)), 0.6, 0.0, 1.0, 0)
    _course_wall(bm, rng, Vector((x0 + 3.3, y0)), Vector((x0 + 4.1, y0)), 0.6, 2.0, hf - 0.15, 0)
    _beam(bm, (x0 + 0.8, y0 - 0.05, 2.12), (x0 + 2.1, y0 - 0.05, 2.12), 0.2, 0.14, 1)
    _beam(bm, (x0 + 3.2, y0 - 0.05, 2.02), (x0 + 4.2, y0 - 0.05, 2.02), 0.2, 0.12, 1)
    # 안쪽 어둠 + 촛불 빛(창 안·문 안 벽)
    _box(bm, (0, 0, 0.03), (L - 1.2, W - 1.2, 0.04), I, 4)
    _box(bm, (x0 + 3.7, y0 + 0.32, 1.5), (0.8, 0.04, 1.0), I, 3)
    _box(bm, (x0 + 1.45, y1 - 0.4, 1.1), (1.1, 0.04, 1.6), I, 3)
    # 외쪽 지붕(앞 높고 뒤 낮게): 판자 + 서까래
    n = 16
    for k in range(n):
        x = x0 - 0.35 + (k + 0.5) * (L + 0.7) / n
        if rng.random() < 0.04:
            continue
        _beam(bm, (x, y0 - 0.55, hf + 0.08 + rng.uniform(-0.02, 0.02)), (x, y1 + 0.45, hb - 0.12), (L + 0.7) / n - 0.012, 0.07, 2)
    for x in (x0 - 0.2, 0, x1 + 0.2):
        _beam(bm, (x, y0 - 0.6, hf - 0.02), (x, y1 + 0.5, hb - 0.2), 0.14, 0.16, 1)
    # 문 옆 꺼진 룬 돌판(기대 세움) + 새긴 획
    slab_rot = Matrix.Rotation(-0.12, 4, "X")
    _box(bm, (x0 + 2.6, y0 - 0.45, 0.75), (0.7, 0.16, 1.5), slab_rot, 5, 0.03)
    for z, w, h in ((0.55, 0.05, 0.7), (0.95, 0.3, 0.05), (1.2, 0.14, 0.14)):
        _box(bm, (x0 + 2.6, y0 - 0.54 + (z - 0.75) * 0.12, z), (w, 0.03, h), slab_rot, 6)
    return _finish("archive_hut", bm, ["ruin_stone", "ruin_wood", "plank", "window_glow", "tent_inner", "rune_slab", "rune_glyph"])


# ------------------------------------------------------------------ 대장간

def make_smithy(seed: int):
    """대장간(5.2 × 4m, 앞 = -y): 통나무 기둥 헛간 + 앞이 높은 판자 지붕, 뒤는 낮은 돌벽. 왼쪽 뒤 돌 화덕(달군 숯)
    + 지붕을 뚫는 돌 굴뚝 + 가죽 풀무, 앞 가운데 그루터기 위 모루, 오른쪽 담금 물통·숫돌, 뒷벽 연장 걸이."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 ruin_wood · 2 plank · 3 lamp_iron · 4 forge_coal · 5 hide · 6 water · 7 ruin_stone
    L, W = 5.2, 4.0
    x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
    hf, hb = 3.1, 2.4
    for x in (x0 + 0.15, x1 - 0.15):
        _post(bm, rng, x, y0 + 0.15, 0.0, hf, 0.14, 1)
        _post(bm, rng, x, y1 - 0.15, 0.0, hb, 0.14, 1)
    _post(bm, rng, 0.0, y1 - 0.15, 0.0, hb, 0.13, 1)
    _beam(bm, (x0 - 0.2, y0 + 0.15, hf), (x1 + 0.2, y0 + 0.15, hf), 0.2, 0.22, 1)
    _beam(bm, (x0 - 0.2, y1 - 0.15, hb), (x1 + 0.2, y1 - 0.15, hb), 0.2, 0.2, 1)
    n = 17
    for k in range(n):
        x = x0 - 0.3 + (k + 0.5) * (L + 0.6) / n
        if rng.random() < 0.05 or (-1.55 < x < -0.75):   # 굴뚝 자리 비움
            continue
        _beam(bm, (x, y0 - 0.45, hf + 0.15), (x, y1 + 0.4, hb + 0.05), (L + 0.6) / n - 0.012, 0.07, 2)
    # 뒷벽: 낮은 돌 + 위 판자
    _course_wall(bm, rng, Vector((x1, y1)), Vector((x0, y1)), 0.5, 0.0, 1.1, 0, jag=0.2)
    _planks(bm, rng, Vector((x1, y1 + 0.05)), Vector((x0, y1 + 0.05)), 1.05, hb - 0.1, 2, missing=0.12)
    _course_wall(bm, rng, Vector((x0, y1)), Vector((x0, y1 - 1.6)), 0.5, 0.0, 0.9, 0, jag=0.3)
    # 화덕(왼쪽 뒤) + 숯 + 굴뚝
    fx, fy = -1.15, 0.95
    _course_wall(bm, rng, Vector((fx - 0.85, fy - 0.6)), Vector((fx + 0.85, fy - 0.6)), 0.3, 0.0, 0.85, 7)
    _course_wall(bm, rng, Vector((fx - 0.85, fy + 0.55)), Vector((fx + 0.85, fy + 0.55)), 0.3, 0.0, 0.85, 7)
    _course_wall(bm, rng, Vector((fx - 0.85, fy - 0.6)), Vector((fx - 0.85, fy + 0.55)), 0.3, 0.0, 0.85, 7)
    _course_wall(bm, rng, Vector((fx + 0.85, fy - 0.6)), Vector((fx + 0.85, fy + 0.55)), 0.3, 0.0, 0.85, 7)
    _box(bm, (fx, fy, 0.4), (1.5, 1.0, 0.8), I, 7)
    _box(bm, (fx, fy - 0.05, 0.83), (1.05, 0.65, 0.06), I, 4)
    for k in range(6):   # 숯덩이
        _blk(bm, rng, (fx + rng.uniform(-0.4, 0.4), fy + rng.uniform(-0.25, 0.2), 0.88), (0.16, 0.13, 0.08),
             Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), 4)
    for z0, z1, w in ((1.15, 2.0, 1.25), (2.0, 4.3, 0.7)):   # 갓 + 굴뚝
        _course_wall(bm, rng, Vector((fx - w / 2, fy + 0.05)), Vector((fx + w / 2, fy + 0.05)), w * 0.9, z0, z1, 7, course=0.3)
    for px in (-0.55, 0.55):   # 갓을 받치는 쇠 띠
        _beam(bm, (fx + px, fy - 0.45, 0.9), (fx + px * 0.9, fy - 0.3, 1.2), 0.05, 0.05, 3)
    # 풀무(화덕 오른쪽): 두 판 사이 가죽 주름
    bx, by = fx + 1.2, fy + 0.1
    _box(bm, (bx, by, 0.55), (0.5, 0.9, 0.05), Matrix.Rotation(0.12, 4, "X"), 2)
    _box(bm, (bx, by, 0.35), (0.5, 0.9, 0.05), I, 2)
    _box(bm, (bx, by + 0.05, 0.45), (0.46, 0.75, 0.16), I, 5)
    _beam(bm, (bx, by - 0.45, 0.45), (fx + 0.7, fy - 0.1, 0.65), 0.06, 0.06, 3)
    # 모루(앞 가운데 그루터기 위)
    ax, ay = 0.55, -0.6
    _post(bm, rng, ax, ay, 0.0, 0.62, 0.3, 1, sides=9)
    _box(bm, (ax, ay, 0.68), (0.5, 0.22, 0.1), I, 3, 0.02)
    _box(bm, (ax, ay, 0.8), (0.34, 0.16, 0.14), I, 3, 0.01)
    _box(bm, (ax, ay, 0.93), (0.58, 0.22, 0.12), I, 3, 0.015)
    horn = [Vector((ax + 0.29, ay, 0.93)), Vector((ax + 0.45, ay, 0.92)), Vector((ax + 0.58, ay, 0.9))]
    R._tube_line(bm, horn, [0.075, 0.045, 0.012], 7, 3)
    _box(bm, (ax - 0.05, ay - 0.05, 1.02), (0.05, 0.05, 0.3), Matrix.Rotation(1.2, 4, "Y"), 1)   # 망치 자루
    _box(bm, (ax + 0.07, ay - 0.05, 1.04), (0.12, 0.06, 0.06), I, 3)
    # 담금 물통 + 숫돌(오른쪽)
    tx, ty = 1.75, 0.6
    _box(bm, (tx, ty, 0.3), (1.2, 0.6, 0.6), I, 2)
    _box(bm, (tx, ty, 0.56), (1.08, 0.48, 0.04), I, 6)
    gx, gy = 1.85, -0.9
    for px in (-0.22, 0.22):
        _beam(bm, (gx + px, gy - 0.25, 0.0), (gx + px, gy + 0.05, 0.75), 0.07, 0.07, 1)
        _beam(bm, (gx + px, gy + 0.25, 0.0), (gx + px, gy + 0.05, 0.75), 0.07, 0.07, 1)
    wheel = R._lathe(bm, [(-0.07, 0.42), (0.07, 0.42)], 14, 1, 1, 0)
    for ring in wheel:
        for v in ring:
            v.co = Matrix.Rotation(math.pi / 2, 4, "Y") @ v.co + Vector((gx, gy + 0.05, 0.78))
    # 연장 걸이(뒷벽 오른쪽): 가로대 + 매단 집게·망치
    _beam(bm, (0.3, y1 - 0.35, 1.75), (2.2, y1 - 0.35, 1.75), 0.08, 0.08, 1)
    for k, x in enumerate((0.5, 0.85, 1.2, 1.55, 1.9)):
        ln = rng.uniform(0.45, 0.7)
        _box(bm, (x, y1 - 0.4, 1.75 - ln / 2), (0.035, 0.035, ln), Matrix.Rotation(rng.uniform(-0.08, 0.08), 4, "Y"), 3 if k % 2 else 1)
        if k % 2 == 0:
            _box(bm, (x, y1 - 0.4, 1.75 - ln), (0.14, 0.07, 0.07), I, 3)
    return _finish("smithy", bm, ["ruin_block", "ruin_wood", "plank", "lamp_iron", "forge_coal", "hide", "water", "ruin_stone"])


# ------------------------------------------------------------------ 행상인의 수레

def _wheel(bm, c: Vector, r: float, mat_wood: int, mat_iron: int) -> None:
    """바큇살 바퀴(축 = y)."""
    rot = Matrix.Rotation(math.pi / 2, 4, "X")
    rings = R._lathe(bm, [(-0.05, r), (0.05, r)], 16, 1, 1, mat_iron)
    for ring in rings:
        for v in ring:
            v.co = rot @ v.co + c
    rings = R._lathe(bm, [(-0.06, r - 0.06), (0.06, r - 0.06)], 16, 1, 1, mat_wood)
    for ring in rings:
        for v in ring:
            v.co = rot @ v.co + c
    hub = R._lathe(bm, [(-0.12, 0.09), (0.12, 0.09)], 8, 1, 1, mat_wood)
    for ring in hub:
        for v in ring:
            v.co = rot @ v.co + c
    for k in range(8):
        a = math.tau * k / 8
        _box(bm, c + Vector((math.cos(a), 0, math.sin(a))) * (r * 0.5), (r * 0.85, 0.04, 0.04), Matrix.Rotation(-a, 4, "Y"), mat_wood)


def make_wagon(seed: int):
    """행상인의 수레(3 × 1.5m, 앞 = -x 끌채): 바퀴 넷 + 짐칸 + 뒤 2/3를 덮은 갈색 가죽 덮개(테 다섯) + 열린 앞쪽 짐
    (상자·자루) + 덮개 앞 테에 매단 등(빛) + 방울. 가면 쓴 행상인의 수레(바이블 3-4)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_wood · 1 plank · 2 lamp_iron · 3 hide · 4 window_glow · 5 tent_inner · 6 tent_rope
    L, W, zb = 3.0, 1.5, 0.8
    _box(bm, (0, 0, zb), (L, W, 0.1), I, 1)
    for y in (-W / 2, W / 2):
        _box(bm, (0, y, zb + 0.22), (L, 0.06, 0.36), I, 1)
    _box(bm, (L / 2, 0, zb + 0.22), (0.06, W, 0.36), I, 1)
    for x in (-L / 2 + 0.55, L / 2 - 0.55):   # 축
        _box(bm, (x, 0, 0.55), (0.1, W + 0.4, 0.1), I, 0)
        for y in (-W / 2 - 0.15, W / 2 + 0.15):
            _wheel(bm, Vector((x, y, 0.55)), 0.55, 0, 2)
    for y in (-0.35, 0.35):   # 끌채(앞으로 내려와 땅에 닿음)
        _beam(bm, (-L / 2 + 0.2, y, zb - 0.05), (-L / 2 - 1.6, y * 0.7, 0.08), 0.08, 0.08, 0)
    # 덮개: 테 다섯 + 처진 가죽(뒤 2/3)
    hx = [-0.45 + k * (L / 2 + 0.4) / 4 for k in range(5)]
    arch = lambda a: Vector((0, math.cos(a) * (W / 2 + 0.03), zb + 0.4 + math.sin(a) * 0.95))
    for x in hx:
        pts = [Vector((x, 0, 0)) + arch(math.pi * k / 8) for k in range(9)]
        R._tube_line(bm, pts, [0.03] * 9, 5, 0)
    segs = 10
    grid = []
    for i, x in enumerate(hx):
        row = []
        for k in range(segs + 1):
            a = math.pi * k / segs
            p = Vector((x, 0, 0)) + arch(a) * 1.0
            sag = 0.0 if i in (0, len(hx) - 1) else 0.0
            row.append(p + Vector((0, 0, sag)))
        grid.append(row)
    # 테 사이는 안쪽으로 처지게: 사이 줄을 하나씩 더 넣는다
    rows = []
    for i in range(len(grid)):
        rows.append(grid[i])
        if i < len(grid) - 1:
            mid = [(a + b) / 2 for a, b in zip(grid[i], grid[i + 1])]
            ctr = Vector((mid[0].x, 0, zb + 0.4))
            rows.append([p + (ctr - p).normalized() * 0.06 * math.sin(math.pi * k / segs) for k, p in enumerate(mid)])
    vs = [[bm.verts.new(p) for p in row] for row in rows]
    vi = [[bm.verts.new(p + (Vector((p.x, 0, zb + 0.4)) - p).normalized() * 0.012) for p in row] for row in rows]   # 안쪽 면
    for i in range(len(vs) - 1):
        for k in range(segs):
            q = (vs[i][k], vs[i + 1][k], vs[i + 1][k + 1], vs[i][k + 1])
            c = sum((v.co for v in q), Vector()) / 4
            R._face_out(bm, q, c - Vector((c.x, 0, zb + 0.4)), 3).tag = True
            qi = (vi[i][k], vi[i + 1][k], vi[i + 1][k + 1], vi[i][k + 1])
            R._face_out(bm, qi, Vector((c.x, 0, zb + 0.4)) - c, 5).tag = True
    # 뒤 덮개 막(가죽, 말아 올린 아래 자락)
    back = hx[-1] + 0.02
    pts = [Vector((back, 0, 0)) + arch(math.pi * k / 8) for k in range(9)]
    ctr = bm.verts.new(Vector((back, 0, zb + 0.7)))
    ring = [bm.verts.new(p) for p in pts]
    for k in range(8):
        R._face_out(bm, (ring[k], ring[k + 1], ctr), Vector((1, 0, 0)), 3).tag = True
    # 앞쪽 짐: 상자 둘·자루 셋
    for at, size in (((-1.05, -0.35, zb + 0.3), (0.55, 0.5, 0.5)), ((-0.6, 0.38, zb + 0.24), (0.45, 0.45, 0.38))):
        _box(bm, at, size, Matrix.Rotation(rng.uniform(-0.2, 0.2), 4, "Z"), 1, 0.02)
    for k in range(3):
        c = Vector((-1.2 + k * 0.35, 0.3 - k * 0.25, zb + 0.22))
        s = R._lathe(bm, [(0.0, 0.17), (0.12, 0.22), (0.3, 0.18), (0.42, 0.06), (0.47, 0.02)], 8, 1, 0.85, 3)
        for rr in s:
            for v in rr:
                v.co = Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "X") @ v.co + c
    # 매단 등 + 방울(덮개 앞 테)
    _beam(bm, (hx[0], -W / 2 - 0.05, zb + 1.2), (hx[0] - 0.35, -W / 2 - 0.2, zb + 1.3), 0.04, 0.04, 2)
    _box(bm, (hx[0] - 0.35, -W / 2 - 0.2, zb + 1.18), (0.015, 0.015, 0.2), I, 6)
    _lantern(bm, Vector((hx[0] - 0.35, -W / 2 - 0.2, zb + 0.95)), 2, 4, 0.9)
    for k in range(3):
        _box(bm, (hx[0] - 0.05, -0.2 + k * 0.2, zb + 1.25 - k * 0.05), (0.06, 0.06, 0.07), I, 2, 0.015)
    return _finish("merchant_wagon", bm, ["ruin_wood", "plank", "lamp_iron", "hide", "window_glow", "tent_inner", "tent_rope"])


# ------------------------------------------------------------------ 우물

def make_well(seed: int):
    """순례자의 우물: 돌 둘레(지름 1.9m, 높이 0.85m) + 기둥 둘·도르래 가로대 + 작은 판자 맞배지붕 + 두레박."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 ruin_wood · 2 plank · 3 water · 4 lamp_iron · 5 tent_rope
    n = 14
    for row in range(3):
        for k in range(n):
            a = math.tau * (k + (0.5 if row % 2 else 0)) / n
            rr = 0.82
            _blk(bm, rng, (math.cos(a) * rr, math.sin(a) * rr, 0.14 + row * 0.27), (0.42, 0.3, 0.27),
                 Matrix.Rotation(a + math.pi / 2, 4, "Z"), 0)
    _box(bm, (0, 0, 0.45), (1.1, 1.1, 0.04), Matrix.Rotation(math.pi / 4, 4, "Z"), 3)
    for x in (-0.95, 0.95):
        _post(bm, rng, x, 0, 0.0, 2.2, 0.09, 1)
    _beam(bm, (-1.1, 0, 1.75), (1.1, 0, 1.75), 0.1, 0.1, 1)
    rings = R._lathe(bm, [(-0.35, 0.12), (0.35, 0.12)], 8, 1, 1, 1)
    for ring in rings:
        for v in ring:
            v.co = Matrix.Rotation(math.pi / 2, 4, "Y") @ v.co + Vector((0, 0, 1.75))
    _box(bm, (0.0, 0.0, 1.3), (0.02, 0.02, 0.85), I, 5)
    bucket = R._lathe(bm, [(0.0, 0.14), (0.28, 0.17), (0.3, 0.17)], 10, 1, 1, 2)
    for ring in bucket:
        for v in ring:
            v.co += Vector((0, 0, 0.72))
    _roof_side(bm, rng, -1.3, 1.3, -0.85, 2.05, 0.0, 2.6, 2, board=0.26)
    _roof_side(bm, rng, -1.3, 1.3, 0.85, 2.05, 0.0, 2.6, 2, board=0.26)
    _beam(bm, (-1.35, 0, 2.62), (1.35, 0, 2.62), 0.12, 0.12, 1)
    return _finish("camp_well", bm, ["ruin_block", "ruin_wood", "plank", "water", "lamp_iron", "tent_rope"])


# ------------------------------------------------------------------ 요새 담

def make_fort_wall(seed: int, low: bool = False):
    """요새 담 한 칸(x 방향 4m, 앞 = -y): 무너진 성채의 큰 돌로 쌓은 기초(1.4m, 낮은 담 0.8m) + 끝을 깎은 말뚝 줄
    (낮은 담은 부러지고 빠진 말뚝) + 묶은 띠. 이어 놓으면 요새 둘레가 된다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 ruin_wood
    hb = 0.75 if low else 1.4
    _course_wall(bm, rng, Vector((-2.0, 0)), Vector((2.0, 0)), 1.05, 0.0, hb, 0, course=0.42, jag=0.35 if low else 0.25)
    n = 14
    for k in range(n):
        if low and rng.random() < 0.45:
            continue
        x = -2.0 + (k + 0.5) * 4.0 / n + rng.uniform(-0.03, 0.03)
        h = rng.uniform(0.4, 1.0) if low else rng.uniform(2.0, 2.5)
        b2 = bmesh.new()
        R._stake(b2, rng, 0.0, 0.0, h, rng.uniform(0.11, 0.14), 1)
        bmesh.ops.translate(b2, vec=Vector((x, rng.uniform(-0.05, 0.08), hb - 0.25)), verts=b2.verts[:])
        me = R.bpy.data.meshes.new("tmp_stake")
        b2.to_mesh(me)
        b2.free()
        bm.from_mesh(me)
        R.bpy.data.meshes.remove(me)
    if not low:
        for z in (hb + 0.55, hb + 1.45):
            _box(bm, (0, -0.18, z + rng.uniform(-0.05, 0.05)), (4.05, 0.1, 0.14), Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Y"), 1)
    return _finish("fort_wall_low" if low else "fort_wall", bm, ["ruin_block", "ruin_wood"])


# ------------------------------------------------------------------ 무기 거치대

def make_weapon_rack(seed: int):
    """무기 거치대(2.2m): X자 받침 둘 + 가로대, 기대 세운 창 넷·검 둘, 앞에 기댄 둥근 방패(쇠 돌기)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_wood · 1 lamp_iron · 2 plank · 3 hide
    for x in (-1.0, 1.0):
        for s in (-1, 1):
            _beam(bm, (x, s * 0.35, 0.0), (x, -s * 0.05, 1.25), 0.08, 0.08, 0)
    _beam(bm, (-1.15, 0.12, 1.12), (1.15, 0.12, 1.12), 0.09, 0.09, 0)
    _beam(bm, (-1.1, 0.3, 0.25), (1.1, 0.3, 0.25), 0.07, 0.07, 0)
    for k, x in enumerate((-0.75, -0.4, 0.35, 0.7)):   # 창
        top = Vector((x + rng.uniform(-0.05, 0.05), 0.0, 2.25 + rng.uniform(-0.1, 0.1)))
        bot = Vector((x + rng.uniform(-0.1, 0.1), 0.42, 0.0))
        _beam(bm, bot, top, 0.045, 0.045, 0)
        d = (top - bot).normalized()
        _beam(bm, top, top + d * 0.28, 0.07, 0.02, 1)
    for x in (-0.05, 0.12):   # 검(날 위로 기대 세움)
        bot = Vector((x, 0.38, 0.05))
        top = Vector((x + 0.02, 0.05, 1.3))
        _beam(bm, bot, top, 0.06, 0.012, 1)
        d = (top - bot).normalized()
        g = top + d * 0.02
        _beam(bm, g - Vector((0.13, 0, 0)), g + Vector((0.13, 0, 0)), 0.035, 0.035, 1)
        _beam(bm, g, g + d * 0.24, 0.035, 0.035, 3)
    # 둥근 방패(앞에 기댐)
    sh = R._lathe(bm, [(0.0, 0.42), (0.05, 0.42), (0.05, 0.12), (0.1, 0.1), (0.12, 0.0)], 16, 1, 1, 2)
    for ring in sh:
        for v in ring:
            v.co = Matrix.Rotation(-1.25, 4, "X") @ v.co + Vector((0.95, -0.45, 0.42))
    return _finish("weapon_rack", bm, ["ruin_wood", "lamp_iron", "plank", "hide"])



# ------------------------------------------------------------------ 통나무 의자

def make_log_bench(seed: int):
    """통나무 의자(길이 1.8m): 윗면을 평평하게 깎은 통나무 + 받침 토막 둘. 모닥불 둘레에 둘러놓는다(앉는 자리)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_wood(껍질) · 1 plank(깎은 면·자른 끝)
    L, r = 2.0, 0.28
    rings = R._lathe(bm, [(-L / 2, r), (-L / 4, r * 1.04), (L / 4, r * 0.97), (L / 2, r * 0.94)], 10, 1, 1, 0)
    rot = Matrix.Rotation(math.pi / 2, 4, "Y")
    top = r * 0.74
    for ring in rings:
        for v in ring:
            co = rot @ v.co
            co.z = min(co.z, top)
            v.co = co + Vector((0, 0, 0.3))
    for f in bm.faces:
        if len(f.verts) == 10:          # 자른 끝(나이테 면)
            f.material_index = 1
        elif all(v.co.z > 0.3 + top - 1e-4 for v in f.verts):   # 깎은 윗면
            f.material_index = 1
    for x in (-0.55, 0.55):
        _blk(bm, rng, (x + rng.uniform(-0.05, 0.05), 0, 0.07), (0.22, 0.42, 0.14), Matrix.Rotation(rng.uniform(-0.2, 0.2), 4, "Z"), 0)
    return _finish("log_bench", bm, ["ruin_wood", "plank"])



# ------------------------------------------------------------------ 땅 꾸밈(들판·길가)

def make_flagstones(seed: int):
    """반쯤 묻힌 판석 무리(약 2.4 × 1.4m): 깨진 옛길 돌. 큰길 가장자리를 줄 대신 들쭉날쭉하게 덮는다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    x = -1.1
    while x < 1.1:
        w = rng.uniform(0.45, 0.8)
        for row in (-0.35, 0.35):
            if rng.random() < 0.22:
                continue
            d = rng.uniform(0.45, 0.7)
            _blk(bm, rng, (x + w / 2 + rng.uniform(-0.06, 0.06), row + rng.uniform(-0.08, 0.08), rng.uniform(-0.03, 0.015)),
                 (w - 0.06, d - 0.06, 0.12), Matrix.Rotation(rng.uniform(-0.18, 0.18), 4, "Z")
                 @ Matrix.Rotation(rng.uniform(-0.06, 0.06), 4, "X"), 0)
        x += w
    return _finish("flagstones", bm, ["flag_stone"])


def _blade_tuft(bm, rng, n: int, h0: float, h1: float, spread: float, mat: int) -> None:
    """풀 포기: 가늘어지는 잎 n개(앞뒤 면을 따로 지어 양면, 바깥으로 휨)."""
    for k in range(n):
        a = rng.uniform(0, math.tau)
        h = rng.uniform(h0, h1)
        w = rng.uniform(0.018, 0.032)
        base = Vector((math.cos(a) * rng.uniform(0, spread), math.sin(a) * rng.uniform(0, spread), -0.02))
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-out.y, out.x, 0)) * w
        lean = rng.uniform(0.15, 0.45) * h
        mid = base + out * lean * 0.35 + Vector((0, 0, h * 0.55))
        tip = base + out * lean + Vector((0, 0, h))
        for sgn in (1, -1):
            vs = [bm.verts.new(base - side), bm.verts.new(base + side), bm.verts.new(mid + side * 0.6),
                  bm.verts.new(mid - side * 0.6), bm.verts.new(tip)]
            faces = [(0, 1, 2, 3), (3, 2, 4)] if sgn > 0 else [(3, 2, 1, 0), (4, 2, 3)]
            for idx in faces:
                f = bm.faces.new([vs[i] for i in idx])
                f.material_index = mat
                f.tag = True


def make_grass_tuft(seed: int, short: bool = False):
    """마른 풀 포기(높이 0.3~0.6m, 잿빛 세계의 죽은 풀): 잎 14개. 짧은 것은 더 어둡고 낮게 엎드림."""
    rng = random.Random(seed)
    bm = bmesh.new()
    if short:
        _blade_tuft(bm, rng, 14, 0.12, 0.28, 0.2, 0)
    else:
        _blade_tuft(bm, rng, 18, 0.28, 0.6, 0.14, 0)
    return _finish("grass_short" if short else "grass_tuft", bm, ["grass_dead" if short else "grass_dry"])


def makers(ruins_kit) -> dict:
    global R
    R = ruins_kit
    return {
        "rune_torch": lambda: make_rune_torch(21),
        "camp_lodge": lambda: make_lodge(22),
        "archive_hut": lambda: make_archive(23),
        "smithy": lambda: make_smithy(24),
        "merchant_wagon": lambda: make_wagon(25),
        "camp_well": lambda: make_well(26),
        "fort_wall": lambda: make_fort_wall(27),
        "fort_wall_low": lambda: make_fort_wall(28, low=True),
        "weapon_rack": lambda: make_weapon_rack(29),
        "log_bench": lambda: make_log_bench(30),
        "flagstones": lambda: make_flagstones(31),
        "grass_tuft": lambda: make_grass_tuft(32),
        "grass_short": lambda: make_grass_tuft(33, short=True),
    }
