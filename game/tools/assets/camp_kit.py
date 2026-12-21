"""잿불 야영지 건물·시설 — ruins_kit.py가 불러 같은 방식(Blender, 재질 이름만)으로 짓는다.

세계관 바이블 3-2·3-4, 아트 규칙 0-5: 야영지는 천막촌이 아니라 **무너진 옛 건물의 돌·목재로 지은 쉼터 겸 요새**.
가운데 거대한 룬 횃불, 둘레로 숙소·기록실·대장간·행상인 수레·우물이 퍼진다(초반 화면 그림 사양서: 요새형 쉼터 안뜰).
- camp_hearth: 잿불 화톳불(「룬 횃불」, g1.2.1) — 판석 단 + 깬 돌 화덕 고리 + 룬 홈 쇠 띠 + 재·숯 + 기대 세운 장작(불꽃은 게임)
- rune_menhir: 룬 선돌(높이 약 1.4m) — 화톳불 둘레 고리, 앞면 룬 홈이 희미하게 빛남
- camp_lodge: 숙소(9 × 4.6m) — 옛 성채 돌로 쌓은 아랫벽 + 나무 기둥·들보 + 판자 윗벽 + 판자 맞배지붕(가죽 덧댐)
- archive_hut: 기록실(5 × 4.2m) — 통째로 남은 돌벽 + 외쪽 판자 지붕, 열린 문 안과 창에 촛불 빛, 문 옆 꺼진 룬 돌판
- smithy: 대장간(5.2 × 4m) — 통나무 기둥 헛간 + 돌 화덕(달군 숯) + 굴뚝 + 풀무 + 그루터기 위 모루 + 담금 물통 + 숫돌
- merchant_wagon: 행상인의 수레(3 × 1.5m) — 바퀴 넷 + 테 + 갈색 가죽 덮개 + 짐 + 매단 등불
- camp_well: 우물 — 돌 둘레 + 기둥·도르래 + 작은 지붕 + 두레박
- fort_wall / fort_wall_low: 요새 담 한 칸(4m) — 굵은 돌 기초 + 말뚝 / 카메라 쪽 낮은 담(돌 기초 + 부러진 말뚝)
- weapon_rack: 무기 거치대 — 받침 둘 + 가로대 + 창 4 + 검 2 + 둥근 방패
- firewood / hide_rack / cauldron / sacks: 야영지 살림(g1.3.24) — 장작더미·패는 그루터기, 가죽 말리는 틀, 솥 걸이, 짐 자루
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
    """룬 등불(g1.3.90, 시안 o01 「룬 등불 — 호박색 결정」): 여섯 모 쇠 등 — 아래로 좁아지는 받침 + 속 호박 결정 빛이 비치는
    여섯 면 유리(빛나는 재질) + 모서리 쇠 기둥 + 벌어진 여섯 모 갓 + 꼭지 고리. 예전 네 기둥 상자 등(g1.2.0)은 멀리서
    네모 판으로만 읽혔다. at = 유리 가운데, 크기 약 0.24 × 0.47m(s = 1)."""
    before = set(bm.faces)

    def hexp(prof: list, mat: int) -> None:
        rings = R._lathe(bm, [(at.z + z * s, r * s) for z, r in prof], 6, 1, 1, mat)
        for ring in rings:
            for v in ring:
                v.co.x += at.x
                v.co.y += at.y

    hexp([(-0.165, 0.07), (-0.145, 0.108), (-0.118, 0.108)], iron)               # 받침
    hexp([(-0.118, 0.084), (0.112, 0.084)], glow)                                 # 유리(속 결정 빛)
    for k in range(6):                                                            # 모서리 기둥
        t = math.tau * k / 6
        _box(bm, at + Vector((math.cos(t) * 0.088 * s, math.sin(t) * 0.088 * s, -0.003 * s)),
             (0.022 * s, 0.022 * s, 0.235 * s), Matrix.Rotation(t, 4, "Z"), iron)
    hexp([(0.11, 0.104), (0.13, 0.122), (0.146, 0.122), (0.232, 0.046), (0.248, 0.034)], iron)   # 갓
    hexp([(0.248, 0.021), (0.29, 0.021), (0.3, 0.03)], iron)                      # 꼭지
    _box(bm, at + Vector((0, 0, 0.33 * s)), (0.06 * s, 0.014 * s, 0.06 * s), I, iron)   # 고리
    for f in bm.faces:
        if f not in before:
            f.smooth = False


def _finish(name: str, bm, mats: list, uv: float = 0.7):
    # 닫힌 덩어리만 법선을 다시 맞춘다(tag 붙인 면 = 열린 천: 만들 때 바깥을 정해 둠)
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if not f.tag])
    o = R._link(name, bm)
    for m in mats:
        o.data.materials.append(R.M[m])
    R._cube_uv(o, uv)
    return o


# ------------------------------------------------------------------ 룬 등불(길가 등 기둥 · 귀환 등불)

LANTERN_AT = (0.64, 0.0, 1.9)   # 등 속 결정 가운데(블렌더 좌표) — map_view.LANTERN_AT(Godot: x, z, -y)와 맞춘다


def make_rune_lantern(seed: int):
    """룬 등불(g1.2.1, 높이 약 2.45m): 돌무더기에 박은 불탄 나무 기둥 + 옆으로 뻗은 팔·버팀목 + 쇠고리에 매단 쇠 등.
    큰 돌기둥 위 불(어색하다는 지적) 대신 디아블로·POE 길가 등처럼 사람 키 높이에 매단 작은 등.
    등 속 결정(lamp_crystal)만 따로 재질 — 게임이 켠 등불은 그 면을 빛나게 하고 등 둘레에 빛 원을 둔다.
    기둥 앞면(-y)에 새긴 룬, 팔에 매단 해진 천 두 가닥(지나간 방랑자들이 묶은 표식)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    st, iron, glow, wood, glyph, cloth = range(6)
    # 돌무더기: 아랫단 7개 고리 + 윗단 3개
    for k in range(7):
        a = math.tau * k / 7 + rng.uniform(-0.2, 0.2)
        r = rng.uniform(0.24, 0.32)
        sz = (rng.uniform(0.24, 0.34), rng.uniform(0.18, 0.26), rng.uniform(0.14, 0.24))
        _blk(bm, rng, (math.cos(a) * r, math.sin(a) * r, sz[2] * 0.42), sz, Matrix.Rotation(a + rng.uniform(-0.4, 0.4), 4, "Z"), st)
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        sz = (rng.uniform(0.18, 0.24), rng.uniform(0.14, 0.2), rng.uniform(0.12, 0.17))
        _blk(bm, rng, (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.25), sz, Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(0.25, 4, "X"), st)
    # 기둥(살짝 기운 통나무, 윗머리는 비스듬히 잘림)
    rings = R._lathe(bm, [(-0.05, 0.105), (1.2, 0.098), (2.3, 0.09), (2.44, 0.088)], 7, 1, 1, wood)
    for v in rings[-1]:
        v.co.z += v.co.x * 0.35
    lean = Matrix.Rotation(0.025, 4, "Y") @ Matrix.Rotation(-0.015, 4, "X")
    for ring in rings:
        for v in ring:
            v.co = lean @ v.co
    # 팔 + 버팀목 + 쇠띠
    _beam(bm, (-0.08, 0, 2.27), (0.78, 0, 2.31), 0.085, 0.1, wood)
    _beam(bm, (0.04, 0, 1.86), (0.46, 0, 2.27), 0.06, 0.07, wood)
    _box(bm, (0.02, 0, 2.27), (0.24, 0.23, 0.06), I, iron)
    _box(bm, (0.08, 0, 1.88), (0.07, 0.21, 0.05), Matrix.Rotation(0.75, 4, "Y"), iron)
    # 쇠고리 + 등
    lx, _, lz = LANTERN_AT
    _box(bm, (lx, 0, 2.31), (0.05, 0.11, 0.12), I, iron)
    _box(bm, (lx, 0, 2.17), (0.022, 0.022, 0.2), I, iron)
    _box(bm, (lx, 0, lz + 0.27), (0.1, 0.1, 0.06), Matrix.Rotation(math.pi / 4, 4, "Z"), iron)   # 등 꼭지
    _lantern(bm, Vector((lx, 0, lz)), iron, glow, 1.15)
    # 앞면 룬 새김: 태양핵 + 줄기 + 가지 2
    fy = -0.108
    for (x0, z0), (x1, z1) in (((0, 0.95), (0, 1.62)), ((0, 1.38), (0.075, 1.27)), ((0, 1.16), (-0.075, 1.05))):
        ln = math.hypot(x1 - x0, z1 - z0)
        ang = math.atan2(z1 - z0, x1 - x0)
        _box(bm, ((x0 + x1) / 2, fy, (z0 + z1) / 2), (ln + 0.03, 0.014, 0.035), Matrix.Rotation(-ang, 4, "Y"), glyph)
    _box(bm, (0, fy, 1.76), (0.08, 0.014, 0.08), Matrix.Rotation(math.pi / 4, 4, "Y"), glyph)
    # 해진 천 두 가닥(팔에 묶어 늘어뜨림, 끝이 바람에 살짝 젖힘)
    for x, ln, sw in ((0.3, 0.62, 0.06), (0.4, 0.44, -0.05)):
        _box(bm, (x, 0, 2.22), (0.07, 0.12, 0.05), I, cloth)
        segs = 3
        for j in range(segs):
            t0, t1 = j / segs, (j + 1) / segs
            z0, z1 = 2.2 - ln * t0, 2.2 - ln * t1
            x0, x1 = x + sw * t0 * t0, x + sw * t1 * t1
            mid = ((x0 + x1) / 2, 0.0, (z0 + z1) / 2)
            ang = math.atan2(x1 - x0, z0 - z1)
            _box(bm, mid, (0.075 - 0.012 * j, 0.012, (z0 - z1) + 0.01), Matrix.Rotation(ang, 4, "Y"), cloth)
    return _finish("rune_lamp", bm, ["ruin_stone", "lamp_iron", "lamp_crystal", "ruin_wood", "rune_glyph", "hide"], 0.6)


# ------------------------------------------------------------------ 잿불 화톳불(룬 횃불)

def _poisson_annulus(rng, r0: float, r1: float, gap: float, tries: int = 3000) -> list:
    """고리(r0~r1) 안에 서로 gap 이상 떨어진 점들(다트 던지기)."""
    pts: list = []
    for _ in range(tries):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.uniform(r0 * r0, r1 * r1))
        p = Vector((math.cos(a) * r, math.sin(a) * r))
        if all((p - q).length >= gap for q in pts):
            pts.append(p)
    return pts


def _clip_half(poly: list, n: Vector, off: float) -> list:
    """다각형을 반평면 n·p <= off 로 자른다(서덜랜드-호지먼)."""
    out: list = []
    for i, a in enumerate(poly):
        b = poly[(i + 1) % len(poly)]
        da, db = n.dot(a) - off, n.dot(b) - off
        if da <= 0:
            out.append(a)
        if (da < 0 < db) or (db < 0 < da):
            out.append(a + (b - a) * (da / (da - db)))
    return out


def _paving(bm, rng, r0: float, r1: float, size: float, mat: int) -> None:
    """둥근 판석 단: 고리 안 점들의 보로노이 칸을 줄눈만큼 줄여 판석으로 깐다. 안쪽 경계는 보이지 않는 점 고리
    (화덕 돌 밑으로 숨음), 바깥은 칸마다 반지름을 조금씩 달리한 원으로 자른다."""
    sites = _poisson_annulus(rng, r0, r1, size)
    ghosts = [Vector((math.cos(a), math.sin(a))) * (r0 - 0.5) for a in [math.tau * k / 14 for k in range(14)]]
    ghosts += [Vector((math.cos(a), math.sin(a))) * (r1 + 0.75) for a in [math.tau * k / 30 for k in range(30)]]
    allp = sites + ghosts
    for s in sites:
        poly = [Vector((s.x - 2, s.y - 2)), Vector((s.x + 2, s.y - 2)), Vector((s.x + 2, s.y + 2)), Vector((s.x - 2, s.y + 2))]
        for t in allp:
            if t is s or (t - s).length > size * 3.2:
                continue
            d = t - s
            n = d.normalized()
            poly = _clip_half(poly, n, n.dot((s + t) / 2) - 0.016)      # 줄눈 3cm(양쪽 1.6cm)
            if len(poly) < 3:
                break
        rr = r1 + rng.uniform(-0.12, 0.1)
        for k in range(24):
            a = math.tau * k / 24
            poly = _clip_half(poly, Vector((math.cos(a), math.sin(a))), rr) if len(poly) >= 3 else poly
        if len(poly) < 3 or (s.length > r1 - 0.45 and rng.random() < 0.28):
            continue
        c = sum(poly, Vector((0, 0))) / len(poly)
        area = 0.0
        for i, a in enumerate(poly):
            b = poly[(i + 1) % len(poly)]
            area += a.x * b.y - b.x * a.y
        if abs(area) < 0.03:
            continue
        top = rng.uniform(0.03, 0.055) - (0.015 if s.length > r1 - 0.45 else 0.0)
        tilt = Vector((rng.uniform(-0.02, 0.02), rng.uniform(-0.02, 0.02)))
        def z_at(p: Vector, base: float) -> float:
            return base + tilt.dot(p - c)
        lo = [bm.verts.new((p.x, p.y, -0.05)) for p in poly]
        mid = [bm.verts.new((p.x, p.y, z_at(p, top - 0.018))) for p in poly]
        hi = [bm.verts.new((c.x + (p.x - c.x) * 0.93, c.y + (p.y - c.y) * 0.93, z_at(p, top))) for p in poly]
        m = len(poly)
        for i in range(m):
            j = (i + 1) % m
            for ra, rb in ((lo, mid), (mid, hi)):
                f = bm.faces.new((ra[i], ra[j], rb[j], rb[i]))
                f.material_index = mat
                f.smooth = False
        f = bm.faces.new(hi)
        f.material_index = mat
        f.smooth = False


def make_camp_hearth(seed: int):
    """잿불 화톳불(야영지 한가운데 「룬 횃불」, 판석 단 지름 약 5.6m) — g1.2.1. 성훈 님 12-16 "큰 기둥 위 횃불 어색"
    → 땅에 놓인 큰 불(아트 규칙 5장 야영지 「큰 화톳불」). 판석 세 줄로 깐 낮은 단 → 깬 돌 두 단으로 쌓은 화덕 고리
    (반지름 1.25m, 높이 0.55m) + 윗단을 두른 쇠 띠(빛나는 룬 홈 8개: 이 불이 룬 횃불임을 알리는 표식) → 안에 재 더미 +
    가운데 숯 + 서로 기대 세운 장작 9개(원뿔) + 눕힌 장작 3개. 불꽃·불티·빛은 게임이 (0, 0.3, 0)에 붙인다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 flag_stone · 1 ruin_block · 2 ruin_wood · 3 ember_bed · 4 lamp_iron · 5 rune_ember · 6 ruin_dirt(재)
    # 판석 단(g1.4.0): 부채꼴 상자 세 줄은 "흩어진 검은 타일"로 보였다(높이 0.1m 상자마다 불빛 반대편으로 그림자) →
    # 불규칙한 다각형 판석(보로노이 칸)을 줄눈 3cm로 맞물려 깔고 높이는 3~5cm만(그림자 거의 없음) + 윗모서리 깎음.
    # 바깥 테두리는 칸마다 들쭉날쭉 + 바깥 줄 몇 개는 빠짐(흙에 묻혀 끝이 흐려짐)
    _paving(bm, rng, 1.42, 2.88, 0.56, 0)
    # 화덕 고리: 깬 돌 두 단(윗단은 반 칸 어긋남, 조금 안쪽)
    for row, (z0, hgt, rmid, th) in enumerate(((0.0, 0.3, 1.1, 0.4), (0.3, 0.25, 1.07, 0.36))):
        n = 13 if row == 0 else 12
        off = rng.uniform(0, math.tau) if row == 0 else math.pi / n
        for k in range(n):
            a = off + math.tau * (k + rng.uniform(-0.06, 0.06)) / n
            ln = math.tau * rmid / n - 0.05
            h = hgt * rng.uniform(0.88, 1.06)
            _blk(bm, rng, (math.cos(a) * rmid, math.sin(a) * rmid, z0 + h / 2),
                 (th * rng.uniform(0.9, 1.05), ln, h), Matrix.Rotation(a + rng.uniform(-0.05, 0.05), 4, "Z"), 1)
    # 쇠 띠(윗단 바깥 면) + 룬 홈 8개
    n = 20
    for k in range(n):
        a = math.tau * (k + 0.5) / n
        ln = math.tau * 1.27 / n + 0.02
        _box(bm, (math.cos(a) * 1.27, math.sin(a) * 1.27, 0.43), (0.035, ln, 0.11), Matrix.Rotation(a, 4, "Z"), 4)
    for k in range(8):
        a = math.tau * k / 8 + 0.2
        rot = Matrix.Rotation(a, 4, "Z")
        c = Vector((math.cos(a), math.sin(a), 0)) * 1.292
        _box(bm, c + Vector((0, 0, 0.43)), (0.012, 0.022, 0.075), rot, 5)          # 줄기
        _box(bm, c + Vector((0, 0, 0.455)) + Vector((-math.sin(a), math.cos(a), 0)) * 0.022,
             (0.012, 0.04, 0.016), rot @ Matrix.Rotation(0.6, 4, "X"), 5)            # 가지
    # 재 더미(고리 안을 채움) + 가운데 숯
    R._lathe(bm, [(0.0, 0.92), (0.16, 0.9), (0.24, 0.7), (0.28, 0.35), (0.29, 0.0)], 14, 1, 1, 6)
    R._lathe(bm, [(0.2, 0.5), (0.27, 0.46), (0.33, 0.2), (0.34, 0.0)], 12, 1, 1, 3)
    # 서로 기대 세운 장작(원뿔): 아래는 재에 묻히고 끝이 가운데로 모인다
    for k in range(9):
        a = math.tau * k / 9 + rng.uniform(-0.12, 0.12)
        d = Vector((math.cos(a), math.sin(a), 0))
        base = d * rng.uniform(0.58, 0.7) + Vector((0, 0, 0.16))
        top = d * rng.uniform(0.04, 0.12) + Vector((0, 0, rng.uniform(1.05, 1.3)))
        mid = base.lerp(top, 0.5) + d * 0.03
        r = rng.uniform(0.075, 0.1)
        R._tube_line(bm, [base, mid, top], [r, r * 0.95, r * 0.75], 6, 2)
    # 눕힌 장작(재 위에 걸친 것)
    for k in range(3):
        a = rng.uniform(0, math.pi)
        d = Vector((math.cos(a), math.sin(a), 0))
        c = Vector((rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), 0.34))
        R._tube_line(bm, [c - d * 0.5, c + d * 0.5], [0.08, 0.07], 6, 2)
    return _finish("camp_hearth", bm, ["flag_stone", "ruin_block", "ruin_wood", "ember_bed", "lamp_iron", "rune_ember",
                                       "ruin_dirt"], 0.6)


def make_rune_menhir(seed: int):
    """룬 선돌(높이 약 1.4m): 거칠게 깬 길쭉한 돌, 평평한 앞면(-y)에 새긴 룬(줄기 + 가지 3 + 태양핵 — 아트 규칙 0-4).
    홈 안은 희미한 잿불빛(rune_faint). 지상에서 주워 온 꺼진 룬 돌을 화톳불 둘레에 고리로 세워 둔 것(바이블 3-2 —
    불가에 둔 룬이 조금씩 빛을 머금는다). 게임은 높이·방향을 바꿔 여러 개 놓는다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    h = 1.45
    sec = [(-0.23, -0.17), (0.23, -0.17), (0.34, -0.03), (0.27, 0.16), (0.02, 0.22), (-0.28, 0.15), (-0.35, -0.02)]
    levels = [(0.0, 1.0), (0.35, 1.0), (0.72, 0.93), (1.08, 0.8), (1.3, 0.6)]
    rings = []
    for z, k in levels:
        ring = []
        for i, (x, y) in enumerate(sec):
            j = 0.0 if i < 2 else 0.025
            ring.append(bm.verts.new((x * k + rng.uniform(-j, j), y * k + rng.uniform(-j, j) * (0 if i < 2 else 1),
                                      z * h / 1.3 + rng.uniform(-0.02, 0.02) * (z > 0))))
        rings.append(ring)
    # 꼭대기: 비스듬히 깨진 면(앞이 높고 뒤가 낮게)
    for v in rings[-1]:
        v.co.z -= (v.co.y + 0.2) * 0.35
    m = len(sec)
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(m):
            f = bm.faces.new((r0[i], r0[(i + 1) % m], r1[(i + 1) % m], r1[i]))
            f.material_index = 0
    bm.faces.new(rings[0][::-1]).material_index = 0
    bm.faces.new(rings[-1]).material_index = 0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])

    def front_y(z: float) -> float:
        t = z / h * 1.3
        k = 1.0
        for (z0, k0), (z1, k1) in zip(levels, levels[1:]):
            if z0 <= t <= z1:
                k = k0 + (k1 - k0) * (t - z0) / (z1 - z0)
        return -0.17 * k - 0.004
    # g1.3.3: 둥근 핵을 줄기 꼭대기에 두니 "막대 사람"처럼 읽혀서 → 위는 갈래(ᛉ 꼴) 둘, 아래 가지 하나는 한쪽으로만,
    # 태양핵은 줄기 가운데를 꿰는 고리(사람 머리 자리가 아님). 획도 가늘게.
    strokes = [((0, 0.28), (0, 1.02)), ((0, 0.84), (0.13, 1.0)), ((0, 0.84), (-0.13, 1.0)),
               ((0, 0.5), (0.12, 0.62)), ((0, 0.38), (0.12, 0.5))]
    for (x0, z0), (x1, z1) in strokes:
        c = Vector(((x0 + x1) / 2, front_y((z0 + z1) / 2), (z0 + z1) / 2))
        ln = math.hypot(x1 - x0, z1 - z0)
        ang = math.atan2(z1 - z0, x1 - x0)
        _box(bm, c, (ln + 0.02, 0.014, 0.021), Matrix.Rotation(-ang, 4, "Y"), 1)
    c = Vector((0, front_y(0.66), 0.66))
    R._lathe(bm, [(-0.007, 0.065), (0.007, 0.065)], 12, 1, 1, 1)
    for v in bm.verts[-24:]:
        v.co = Matrix.Rotation(math.pi / 2, 4, "X") @ v.co + c
    # 살짝 기울고 조금 묻힘
    tilt = Matrix.Rotation(math.radians(rng.uniform(-5, 5)), 4, "X") @ Matrix.Rotation(math.radians(rng.uniform(-4, 4)), 4, "Y")
    for v in bm.verts:
        v.co = tilt @ v.co + Vector((0, 0, -0.08))
    for f in bm.faces:
        f.smooth = False
    return _finish("rune_menhir", bm, ["rune_slab", "rune_faint"], 0.55)


# ------------------------------------------------------------------ 숙소

def make_lodge(seed: int):
    """숙소(9 × 4.6m, 앞 = -y): 옛 성채 돌로 쌓은 아랫벽(1.3m) + 통나무 기둥·들보 + 판자 윗벽 + 판자 맞배지붕
    (구멍은 가죽으로 덧댐) + 열린 판자 문 + 문 옆 매단 등(빛). 폐허 자재로 다시 지은 집(바이블 3-2)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 ruin_wood · 2 plank · 3 hide · 4 lamp_iron · 5 window_glow · 6 tent_inner
    L, W, H0, H1, HR = 9.0, 4.6, 1.3, 2.7, 4.2
    x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
    door = (L / 2 - 0.95, L / 2 + 0.95)   # 앞벽 길이 방향 t 구간(가운데) — g1.3.44 들어갈 수 있게 1.9m
    win = (L / 2 + 2.0, L / 2 + 3.0)
    _course_wall(bm, rng, Vector((x0, y0)), Vector((x1, y0)), 0.55, 0.0, H0, 0, gaps=[door], jag=0.25)
    _course_wall(bm, rng, Vector((x1, y1)), Vector((x0, y1)), 0.55, 0.0, H0 + 0.2, 0, jag=0.3)
    _course_wall(bm, rng, Vector((x0, y1)), Vector((x0, y0)), 0.55, 0.0, H0, 0, jag=0.2)
    _course_wall(bm, rng, Vector((x1, y0)), Vector((x1, y1)), 0.55, 0.0, H0, 0, jag=0.2)
    # 기둥: 네 모서리 + 앞뒤 가운데 + 문틀
    for x in (x0 + 0.1, 0.0, x1 - 0.1):
        for y in (y0 + 0.05, y1 - 0.05):
            _post(bm, rng, x, y, 0.0, H1 + 0.1, 0.15, 1)
    for x in (-1.02, 1.02):
        _post(bm, rng, x, y0, 0.0, H1, 0.11, 1)
    # 들보(앞뒤 · 옆) + 문 위 상인방
    for y in (y0, y1):
        _beam(bm, (x0 - 0.3, y, H1), (x1 + 0.3, y, H1), 0.22, 0.24, 1)
    for x in (x0, x1):
        _beam(bm, (x, y0 - 0.3, H1 - 0.05), (x, y1 + 0.3, H1 - 0.05), 0.2, 0.22, 1)
    _beam(bm, (-1.1, y0 - 0.02, 2.05), (1.1, y0 - 0.02, 2.05), 0.16, 0.16, 1)
    # 판자 윗벽(앞: 문·창 빼고, 뒤·옆: 몇 장 빠짐)
    _planks(bm, rng, Vector((x0, y0 - 0.02)), Vector((-1.12, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2, missing=0.05)
    _planks(bm, rng, Vector((1.12, y0 - 0.02)), Vector((2.0, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2)
    _planks(bm, rng, Vector((3.0, y0 - 0.02)), Vector((x1, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2)
    _planks(bm, rng, Vector((2.0, y0 - 0.02)), Vector((3.0, y0 - 0.02)), H0 - 0.05, H0 + 0.2, 2)   # 창 아래
    _planks(bm, rng, Vector((2.0, y0 - 0.02)), Vector((3.0, y0 - 0.02)), H1 - 0.45, H1 - 0.12, 2)  # 창 위
    _planks(bm, rng, Vector((-1.0, y0 - 0.02)), Vector((1.0, y0 - 0.02)), 2.13, H1 - 0.12, 2)      # 문 위
    _box(bm, (2.5, y0 + 0.25, (H0 + 0.2 + H1 - 0.45) / 2), (0.98, 0.04, H1 - 0.45 - H0 - 0.2), I, 5)  # 창 안 빛
    _beam(bm, (2.0, y0 - 0.07, (H0 + H1) / 2), (3.0, y0 - 0.07, (H0 + H1) / 2), 0.05, 0.05, 1)        # 창살
    _planks(bm, rng, Vector((x1, y1 + 0.02)), Vector((x0, y1 + 0.02)), H0 + 0.1, H1 - 0.12, 2, missing=0.08)
    for xs, ys, xe, ye in ((x0 - 0.02, y1, x0 - 0.02, y0), (x1 + 0.02, y0, x1 + 0.02, y1)):
        _planks(bm, rng, Vector((xs, ys)), Vector((xe, ye)), H0 - 0.05, H1 - 0.12, 2, missing=0.06)
        # 박공(삼각): 들보 위 → 용마루
        _planks(bm, rng, Vector((xs, ys)), Vector((xe, ye)), H1 + 0.08,
                lambda t: H1 + 0.08 + (HR - 0.15 - H1 - 0.08) * (1 - abs(2 * t - 1)), 2)
    # 지붕: 처마 0.5m 밖 → 용마루, 판자 + 가죽 덧댐, 용마루 들보 — 지붕 전용 재질(7·8·9, 집 안에 들면 게임이 옅게 지움)
    _roof_side(bm, rng, x0 - 0.45, x1 + 0.45, y0 - 0.55, H1 - 0.12, 0.0, HR, 7, 8, holes=0.03)
    _roof_side(bm, rng, x0 - 0.45, x1 + 0.45, y1 + 0.55, H1 - 0.12, 0.0, HR, 7, 8, holes=0.03)
    _beam(bm, (x0 - 0.5, 0, HR + 0.05), (x1 + 0.5, 0, HR + 0.05), 0.22, 0.22, 9)
    # 집 안(g1.3.44, 들어갈 수 있게): 뒷벽 따라 깔개 셋(털가죽 + 둘둘 만 담요) · 오른쪽 낮은 탁자 · 왼쪽 끝 짐 선반
    for bx in (-3.0, -0.9, 1.2):
        _box(bm, (bx, y1 - 0.95, 0.06), (1.85, 0.8, 0.1), Matrix.Rotation(rng.uniform(-0.06, 0.06), 4, "Z"), 10)
        _box(bm, (bx - 0.75, y1 - 0.95, 0.2), (0.32, 0.72, 0.22), I, 3)
    _box(bm, (3.1, -0.1, 0.62), (1.1, 0.7, 0.07), I, 2)
    for lx, ly in ((2.65, -0.38), (3.55, -0.38), (2.65, 0.18), (3.55, 0.18)):
        _box(bm, (lx, ly, 0.3), (0.07, 0.07, 0.6), I, 1)
    _box(bm, (x0 + 0.55, -0.4, 0.9), (0.35, 1.6, 0.05), I, 2)
    _box(bm, (x0 + 0.55, -0.4, 1.5), (0.35, 1.6, 0.05), I, 2)
    for sy in (-1.15, 0.35):
        _box(bm, (x0 + 0.55, sy, 0.9), (0.38, 0.05, 1.8), I, 1)
    # 열린 문: 안쪽으로 활짝(앞벽 안쪽에 거의 붙게, 들어가는 길을 막지 않음)
    hinge = Vector((-0.92, y0 + 0.36, 0))
    rot = Matrix.Rotation(math.radians(168), 4, "Z")
    for k in range(6):
        c = hinge + rot @ Vector((0.15 + k * 0.3, 0, 0))
        _box(bm, (c.x, c.y, 1.02), (0.29, 0.06, 1.98), rot, 2)
    # 문 옆 매단 등
    _beam(bm, (1.3, y0 - 0.05, 2.25), (1.3, y0 - 0.5, 2.25), 0.05, 0.05, 4)
    _box(bm, (1.3, y0 - 0.5, 2.15), (0.02, 0.02, 0.2), I, 4)
    _lantern(bm, Vector((1.3, y0 - 0.5, 1.9)), 4, 5)
    return _finish("camp_lodge", bm, ["ruin_block", "ruin_wood", "plank", "hide", "lamp_iron", "window_glow", "tent_inner",
                                      "roof_plank", "roof_hide", "roof_wood", "fur"])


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
    _course_wall(bm, rng, Vector((x0, y0)), Vector((x1, y0)), 0.6, 0.0, hf - 0.15, 0, gaps=[(0.38, 2.45), (3.3, 4.1)], jag=0.2)
    _course_wall(bm, rng, Vector((x1, y1)), Vector((x0, y1)), 0.6, 0.0, hb - 0.15, 0, jag=0.2)
    _course_wall(bm, rng, Vector((x0, y1)), Vector((x0, y0)), 0.6, 0.0, hb, 0, jag=0.15)
    _course_wall(bm, rng, Vector((x1, y0)), Vector((x1, y1)), 0.6, 0.0, hb, 0, jag=0.15)
    # 문(0.9~2.0)·창(3.3~4.1, 1.0~2.0m) 위 돌 + 창 아래 돌
    _course_wall(bm, rng, Vector((x0 + 0.38, y0)), Vector((x0 + 2.45, y0)), 0.6, 2.15, hf - 0.15, 0)
    _course_wall(bm, rng, Vector((x0 + 3.3, y0)), Vector((x0 + 4.1, y0)), 0.6, 0.0, 1.0, 0)
    _course_wall(bm, rng, Vector((x0 + 3.3, y0)), Vector((x0 + 4.1, y0)), 0.6, 2.0, hf - 0.15, 0)
    _beam(bm, (x0 + 0.28, y0 - 0.05, 2.12), (x0 + 2.55, y0 - 0.05, 2.12), 0.2, 0.14, 1)
    _beam(bm, (x0 + 3.2, y0 - 0.05, 2.02), (x0 + 4.2, y0 - 0.05, 2.02), 0.2, 0.12, 1)
    # 안쪽 어둠 + 촛불 빛(창 안·문 안 벽)
    # (g1.3.44) 벽에 붙인 빛 판 대신 진짜 초: 책상 위·선반 끝 — 집 안이 보이게 되어 판이 어색함
    for cx, cy, cz in ((1.42, -0.05, 0.9), (1.45, y1 - 0.52, 1.66), (-0.3, y1 - 0.52, 0.56)):
        _box(bm, (cx, cy, cz + 0.07), (0.06, 0.06, 0.14), I, 9)
        _box(bm, (cx, cy, cz + 0.17), (0.035, 0.035, 0.06), I, 3)
    # 외쪽 지붕(앞 높고 뒤 낮게): 판자 + 서까래
    n = 16
    for k in range(n):
        x = x0 - 0.35 + (k + 0.5) * (L + 0.7) / n
        if rng.random() < 0.04:
            continue
        _beam(bm, (x, y0 - 0.55, hf + 0.08 + rng.uniform(-0.02, 0.02)), (x, y1 + 0.45, hb - 0.12), (L + 0.7) / n - 0.012, 0.07, 7)
    for x in (x0 - 0.2, 0, x1 + 0.2):
        _beam(bm, (x, y0 - 0.6, hf - 0.02), (x, y1 + 0.5, hb - 0.2), 0.14, 0.16, 8)
    # 집 안(g1.3.44): 뒷벽 두루마리 선반(칸 셋) · 가운데 기울인 책상 + 펼친 기록 · 의자 대신 통
    for z in (0.5, 1.05, 1.6):
        _box(bm, (0.6, y1 - 0.52, z), (2.0, 0.42, 0.05), I, 2)
    for sx in (-0.42, 1.62):
        _box(bm, (sx, y1 - 0.52, 0.95), (0.06, 0.42, 1.9), I, 1)
    for k in range(9):
        _box(bm, (-0.2 + k * 0.2, y1 - 0.52, 1.13 + (k % 3) * 0.55 - 0.55), (0.1, 0.3, 0.1), I, 9)
    _box(bm, (0.95, 0.15, 0.82), (1.2, 0.75, 0.06), Matrix.Rotation(0.12, 4, "X"), 2)   # 창 밑(문 앞 길은 비움)
    for lx, ly in ((0.45, -0.15), (1.45, -0.15), (0.45, 0.45), (1.45, 0.45)):
        _box(bm, (lx, ly, 0.4), (0.07, 0.07, 0.8), I, 1)
    _box(bm, (1.0, 0.12, 0.87), (0.5, 0.36, 0.01), Matrix.Rotation(0.12, 4, "X"), 9)
    # 문 옆 꺼진 룬 돌판(기대 세움) + 새긴 획
    slab_rot = Matrix.Rotation(-0.12, 4, "X")
    _box(bm, (x0 + 4.55, y0 - 0.45, 0.75), (0.7, 0.16, 1.5), slab_rot, 5, 0.03)
    for z, w, h in ((0.55, 0.05, 0.7), (0.95, 0.3, 0.05), (1.2, 0.14, 0.14)):
        _box(bm, (x0 + 4.55, y0 - 0.54 + (z - 0.75) * 0.12, z), (w, 0.03, h), slab_rot, 6)
    return _finish("archive_hut", bm, ["ruin_stone", "ruin_wood", "plank", "window_glow", "tent_inner", "rune_slab", "rune_glyph",
                                        "roof_plank", "roof_wood", "wax"])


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


# ------------------------------------------------------------------ 야영지 살림(g1.3.24, 대조표 G-5)

def _log(bm, rng, p0: Vector, p1: Vector, r: float, bark: int, cut: int) -> None:
    """쪼갠 장작 하나: 6각 관(껍질) + 자른 끝 두 면(밝은 나이테)."""
    before = set(bm.faces)
    R._tube_line(bm, [p0, p0.lerp(p1, 0.5) + Vector((0, 0, rng.uniform(-0.01, 0.01))), p1],
                 [r, r * rng.uniform(0.92, 1.05), r * rng.uniform(0.9, 1.0)], 6, bark)
    for f in bm.faces:
        if f not in before and len(f.verts) == 6:
            f.material_index = cut


def make_firewood(seed: int):
    """장작더미(1.6 × 0.9m, 높이 약 0.75m): 양끝 말뚝 사이에 쪼갠 장작을 네 단으로 쌓고(위로 갈수록 적게),
    옆에 도끼를 박아 둔 패는 그루터기 + 흩어진 장작 둘. 불을 꺼뜨리지 않는 야영지(바이블 3-2)의 살림."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_wood · 1 wood_cut(자른 면) · 2 lamp_iron(도끼날)
    for x in (-0.81, 0.81):
        for y in (-0.2, 0.2):
            _post(bm, rng, x, y, -0.05, 0.7, 0.04, 0)
    # 짧게 자른 장작(길이 0.42~0.5m)을 앞뒤로 눕혀 자른 면(나이테)이 앞에서 보이게, 위로 갈수록 적게
    for k, n in enumerate((10, 10, 9, 8, 6)):
        for i in range(n):
            x = (i - (n - 1) / 2) * 0.15 + rng.uniform(-0.012, 0.012)
            r = rng.uniform(0.058, 0.074)
            z = 0.07 + k * 0.128 + rng.uniform(-0.01, 0.01)
            ln = rng.uniform(0.42, 0.52)
            y0 = rng.uniform(-0.05, 0.05)
            _log(bm, rng, Vector((x, y0 - ln / 2, z)), Vector((x + rng.uniform(-0.03, 0.03), y0 + ln / 2, z)), r, 0, 1)
    # 패는 그루터기 + 박힌 도끼 + 흩어진 장작
    before = set(bm.faces)
    R._lathe(bm, [(0.0, 0.27), (0.38, 0.25), (0.42, 0.24)], 9, 1, 1, 0)
    stump = [f for f in bm.faces if f not in before]
    for f in stump:
        if len(f.verts) == 9 and f.calc_center_median().z > 0.4:
            f.material_index = 1
    bmesh.ops.translate(bm, vec=Vector((1.25, 0.15, 0)), verts=list({v for f in stump for v in f.verts}))
    hx, hy = 1.25, 0.15
    _beam(bm, (hx - 0.05, hy, 0.42), (hx - 0.42, hy - 0.06, 0.78), 0.035, 0.035, 0)          # 자루
    _box(bm, (hx + 0.02, hy, 0.43), (0.16, 0.025, 0.11), Matrix.Rotation(-0.45, 4, "Y"), 2)   # 박힌 날
    _log(bm, rng, Vector((1.05, -0.55, 0.07)), Vector((1.6, -0.35, 0.07)), 0.075, 0, 1)
    _log(bm, rng, Vector((1.5, 0.55, 0.07)), Vector((1.9, 0.2, 0.08)), 0.07, 0, 1)
    return _finish("firewood", bm, ["ruin_wood", "wood_cut", "lamp_iron"])


def make_hide_rack(seed: int):
    """가죽 말리는 틀(폭 2m, 높이 1.9m): 기둥 둘 + 윗대 하나에, 나뭇가지 네모 틀에 끈으로 팽팽히 묶은 짐승 가죽
    한 장(가장자리 들쭉날쭉) + 윗대에 걸쳐 늘어뜨린 털가죽 한 장. 사냥으로 버티는 야영지(바이블 3-4 모닥불가 사냥꾼)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_wood · 1 hide · 2 tent_rope · 3 fur
    for x in (-0.95, 0.95):
        _post(bm, rng, x, 0, -0.05, 1.95, 0.06, 0)
    _beam(bm, (-1.08, 0, 1.78), (1.08, 0, 1.8), 0.07, 0.07, 0)
    for x in (-0.95, 0.95):
        _box(bm, (x, 0, 1.79), (0.15, 0.15, 0.05), Matrix.Rotation(0.5, 4, "Z"), 2)
    # 네모 틀(조금 앞으로 기울임) + 팽팽한 가죽
    tilt = Matrix.Translation((0, -0.12, 0.95)) @ Matrix.Rotation(0.16, 4, "X")
    W2, H2 = 0.62, 0.62
    for (a, b) in (((-W2, -H2), (W2, -H2)), ((W2, -H2), (W2, H2)), ((W2, H2), (-W2, H2)), ((-W2, H2), (-W2, -H2))):
        p0 = tilt @ Vector((a[0] * 1.08, 0, a[1] * 1.08))
        p1 = tilt @ Vector((b[0] * 1.08, 0, b[1] * 1.08))
        _beam(bm, p0, p1, 0.035, 0.035, 0)
    nx, nz = 7, 7
    off = Vector((rng.uniform(0, 30), rng.uniform(0, 30), 0))
    rows = []
    for j in range(nz + 1):
        row = []
        for i in range(nx + 1):
            u, v = i / nx * 2 - 1, j / nz * 2 - 1
            edge = max(abs(u), abs(v))
            th = math.atan2(v, u)
            k = 0.66 + 0.24 * abs(math.sin(2 * th)) ** 2 + 0.12 * max(0.0, math.sin(th)) ** 8 \
                + 0.04 * math.sin(th * 7 + off.x)
            k = 0.86 + (k - 0.86) * edge
            row.append(tilt @ Vector((u * W2 * k, -0.015 - 0.025 * (1 - edge * edge), v * H2 * k)))
        rows.append(row)
    import road_kit
    road_kit._cloth_sheet(bm, rows, Vector((0, -1, 0.2)), 1)
    # 가죽을 틀에 묶은 끈(네 변에 둘씩)
    for a in (-0.45, 0.45):
        for (u, v) in ((a, -1), (a, 1), (-1, a), (1, a)):
            pin = tilt @ Vector((u * W2 * 0.86, -0.02, v * H2 * 0.86))
            frame = tilt @ Vector((u * W2 * 1.08, 0, v * H2 * 1.08))
            R._rod(bm, pin, frame, 0.012, 2)
    # 윗대에 걸친 털가죽: 대(윗면 1.825m, 두께 ±0.035)를 감싸 넘어 앞뒤로 늘어짐
    for side in (-1, 1):
        rows = []
        for s_ in (0.0, 0.035, 0.08, 0.2, 0.36, 0.52, 0.66):
            row = []
            for i in range(5):
                hang = 0.5 + 0.14 * math.sin(i * 1.9 + side)
                x = 0.15 + (i / 4 - 0.5) * 0.62
                if s_ <= 0.08:
                    a_ = s_ / 0.08 * math.pi / 2
                    y, z = 0.055 * math.sin(a_), 1.8 + 0.05 * math.cos(a_)
                else:
                    d = min(s_, hang) - 0.08
                    y, z = 0.055 + d * 0.09, 1.8 - d
                row.append(Vector((x, y * side, z)))
            rows.append(row)
        road_kit._cloth_sheet(bm, rows, Vector((0, side, 0.4)), 3)
    return _finish("hide_rack", bm, ["ruin_wood", "hide", "tent_rope", "fur"])


def make_cauldron(seed: int):
    """솥 걸이(높이 1.5m): 세 다리 장대를 묶은 꼭대기에서 쇠사슬로 무쇠 솥을 매달고, 아래 돌 고리 안에
    어둡게 빛나는 숯(빛은 내지 않음 — 불빛 수를 늘리지 않음). 솥 안은 어두운 국물."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_wood · 1 lamp_iron · 2 tent_inner(국물) · 3 ember_bed · 4 rubble_stone · 5 tent_rope · 6 ember_ash
    apex = Vector((0, 0, 1.5))
    for k in range(3):
        a = math.tau * k / 3 + 0.3
        foot = Vector((math.cos(a) * 0.78, math.sin(a) * 0.78, -0.03))
        _beam(bm, foot, apex + (apex - foot).normalized() * 0.16, 0.045, 0.045, 0)
    _box(bm, apex + Vector((0, 0, -0.03)), (0.12, 0.12, 0.08), Matrix.Rotation(0.4, 4, "Z"), 5)
    for i in range(5):                                      # 사슬(번갈아 돌린 고리 대신 납작한 마디)
        z = 1.42 - i * 0.12
        _box(bm, (0, 0, z), (0.035, 0.012, 0.1), Matrix.Rotation(i * math.pi / 2, 4, "Z"), 1)
    prof = [(0.3, 0.12), (0.34, 0.24), (0.45, 0.31), (0.6, 0.32), (0.74, 0.28), (0.78, 0.29)]
    R._lathe(bm, prof, 12, 1, 1, 1, cap_top=False)
    R._lathe(bm, [(0.69, 0.265), (0.7, 0.265)], 12, 1, 1, 2)                       # 국물 면
    R._rod(bm, Vector((-0.29, 0, 0.77)), Vector((0, 0, 0.96)), 0.012, 1)           # 손잡이
    R._rod(bm, Vector((0.29, 0, 0.77)), Vector((0, 0, 0.96)), 0.012, 1)
    # 돌 고리 + 숯
    for k in range(9):
        a = math.tau * k / 9 + rng.uniform(-0.1, 0.1)
        before = set(bm.faces)
        R._rock(bm, rng, Vector((math.cos(a) * 0.48, math.sin(a) * 0.48, 0.06)),
                Vector((0.2, 0.17, 0.14)), Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"))
        for f in set(bm.faces) - before:
            f.material_index = 4
    # 숯불(g1.3.99): 재 둔덕 + 숯 조각 무더기 + 안쪽 끝이 타 들어간 장작 넷. 예전 = 납작한 숯 원판 + 통째로 빛나는 장작
    # (게임 화면에서 솥 밑 '고른 주황 원판', 12-21 성훈 님 지적). 숯·재는 게임의 숯불 셰이더(원점 = 숯불 가운데)가 빛을 입힌다.
    R._lathe(bm, [(0.0, 0.37), (0.012, 0.34), (0.03, 0.24), (0.045, 0.1), (0.05, 0.0)], 14, 1, 1, 6)   # 재 둔덕
    for k in range(11):
        r = 0.16 * math.sqrt(rng.random())
        a = rng.uniform(0, math.tau)
        s = rng.uniform(0.035, 0.06) * (1.1 - r * 2.0)
        before = set(bm.faces)
        R._rock(bm, rng, Vector((math.cos(a) * r, math.sin(a) * r, 0.045 + s * 0.15)), Vector((s * 1.25, s, s * 0.75)),
                Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"))
        for f in set(bm.faces) - before:
            f.material_index = 3
    for k in range(4):
        a = math.tau * k / 4 + 0.6 + rng.uniform(-0.15, 0.15)
        d = Vector((math.cos(a), math.sin(a), 0))
        p0 = d * 0.34 + Vector((0, 0, 0.05))
        mid = d * 0.17 + Vector((0, 0, 0.085))
        _log(bm, rng, p0, mid, 0.045, 0, 0)                                          # 그을린 껍질 쪽
        R._tube_line(bm, [mid, d * 0.04 + Vector((0, 0, 0.1))], [0.04, 0.027], 6, 3)  # 타 들어간 숯 끝
    return _finish("cauldron", bm, ["ruin_wood", "lamp_iron", "tent_inner", "ember_bed", "rubble_stone", "tent_rope",
                                    "ember_ash"])


def make_sacks(seed: int):
    """짐 자루 더미(약 1.4 × 1m): 위를 끈으로 묶은 불룩한 자루 넷(둘은 서고 하나는 기대고 하나는 누움). 거친 자루천."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 tent_cloth(잿빛 거친 천) · 1 tent_dirt(흙 밴 갈색 자루천) · 2 tent_rope
    spots = [((-0.38, 0.12), 0.0, 0.0, 0), ((0.2, 0.2), 0.12, 2.0, 1), ((-0.08, -0.34), 0.38, 0.4, 1),
             ((0.62, -0.22), 1.45, 0.6, 0)]
    for (x, y), lean, yaw, mat in spots:
        h = rng.uniform(0.56, 0.68)
        prof = [(0.0, 0.22), (0.05, 0.32), (h * 0.28, 0.35), (h * 0.55, 0.3), (h * 0.74, 0.19), (h * 0.84, 0.07),
                (h * 0.88, 0.06), (h * 0.95, 0.1), (h * 1.02, 0.14)]
        ph = rng.uniform(0, math.tau)
        before = set(bm.verts)
        # 단면을 납작하게(0.72) + 큰 혹 셋(곡물이 한쪽으로 쏠림) → 위에서 봐도 동그란 항아리처럼 보이지 않게
        R._lathe(bm, prof, 10, 1.0, 0.72, mat, cap_top=False,
                 fold=lambda t, z, ph=ph, h=h: (0.045 * math.sin(t * 3 + z * 6 + ph) + 0.015 * math.sin(t * 7 + ph))
                 * (1.0 if z < h * 0.8 else 0.0) + (0.035 * math.sin(t * 5 + ph) if z > h * 0.9 else 0.0))
        R._lathe(bm, [(h * 0.83, 0.078), (h * 0.89, 0.074)], 10, 1.0, 0.72, 2)
        new = [v for v in bm.verts if v not in before]
        for v in new:                                        # 위가 한쪽으로 처짐(묶은 목이 기욺)
            k = max(0.0, v.co.z / h - 0.5) * 2
            v.co.x += 0.07 * k * k * math.cos(ph)
            v.co.y += 0.07 * k * k * math.sin(ph)
        rot = Matrix.Translation((x, y, 0.0 if lean < 1 else 0.2)) @ Matrix.Rotation(yaw, 4, "Z") @ \
            Matrix.Rotation(lean, 4, "Y")
        bmesh.ops.transform(bm, matrix=rot, verts=new)
    return _finish("sacks", bm, ["tent_cloth", "tent_dirt", "tent_rope"])


def makers(ruins_kit) -> dict:
    global R
    R = ruins_kit
    return {
        "camp_hearth": lambda: make_camp_hearth(21),
        "rune_menhir": lambda: make_rune_menhir(34),
        "rune_lamp": lambda: make_rune_lantern(13),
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
        "firewood": lambda: make_firewood(35),
        "hide_rack": lambda: make_hide_rack(36),
        "cauldron": lambda: make_cauldron(37),
        "sacks": lambda: make_sacks(38),
    }
